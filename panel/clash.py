#!/usr/bin/env python3
"""panel.clash — modular component extracted from sb-user.py."""

from __future__ import annotations

import argparse
import base64
import calendar
import concurrent.futures
import contextlib
import copy
import datetime as dt
import decimal
import html
import http.server
import io
import hmac
import hashlib
from http import cookies as http_cookies
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import ipaddress
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import signal
import socket
import sqlite3
import ssl
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from concurrent.futures import ThreadPoolExecutor

from . import _runtime, telemetry
from ._runtime import rt
from .db import ManagerError, WebRequestError

def subscription_usage(
    row: sqlite3.Row,
    everyone: list[sqlite3.Row],
    server_quota: int,
    server_usage: tuple[int, int] | None = None,
) -> dict[str, object]:
    is_admin = bool(row["is_admin"])
    shared = is_admin or row["quota_bytes"] == 0
    if is_admin:
        if server_usage is not None:
            upload, download = int(server_usage[0]), int(server_usage[1])
        else:
            upload = sum(item["upload_bytes"] for item in everyone)
            download = sum(item["download_bytes"] for item in everyone)
        total = server_quota
    elif row["quota_bytes"] == 0:
        upload = row["upload_bytes"]
        download = row["download_bytes"]
        total = server_quota
    else:
        upload = row["upload_bytes"]
        download = row["download_bytes"]
        total = row["quota_bytes"]
    used = upload + download
    return {
        "upload_bytes": upload,
        "download_bytes": download,
        "used_bytes": used,
        "total_bytes": total,
        "remaining_bytes": max(total - used, 0),
        "uses_server_quota": shared,
    }


def subscription_userinfo_header(
    row: sqlite3.Row,
    everyone: list[sqlite3.Row],
    server_quota: int,
    server_usage: tuple[int, int] | None = None,
) -> str:
    usage = rt.subscription_usage(row, everyone, server_quota, server_usage=server_usage)
    header = (
        f"upload={usage['upload_bytes']}; download={usage['download_bytes']}; "
        f"total={usage['total_bytes']}"
    )
    expire_ts = rt.expires_at_unix_ts(row["expires_at"]) if not row["is_admin"] else None
    if expire_ts is not None:
        header += f"; expire={expire_ts}"
    return header


def subscription_content_disposition(row: sqlite3.Row, *, sub_mode_override: str | None = None) -> str:
    """Return RFC 5987 Content-Disposition filename so Clash clients show clean mode-specific names."""
    sub_mode = (
        sub_mode_override
        if sub_mode_override in {"campus", "normal"}
        else (row["sub_mode"] if "sub_mode" in row.keys() else "campus")
    )
    if sub_mode == "normal":
        ascii_name = "normal-proxy"
        utf8_name = "科学上网"
    else:
        ascii_name = "campus-free"
        utf8_name = "校园免流"
    encoded = urllib.parse.quote(utf8_name, safe="")
    return f'attachment; filename="{ascii_name}"; filename*=UTF-8\'\'{encoded}'


def usage_status(row: sqlite3.Row, *, compact: bool = False) -> str:
    used = row["upload_bytes"] + row["download_bytes"]
    if not row["enabled"]:
        return f"{row['username']} 已停用 已用{rt.fmt_gb(used)}"
    quota = row["quota_bytes"]
    if quota == 0:
        return f"{row['username']} 已用{rt.fmt_gb(used)} 可用不限量"
    remaining = max(quota - used, 0)
    prefix = "⚠️超额 " if used >= quota else ""
    if compact:
        return f"{prefix}{row['username']} 已用{rt.fmt_gb(used)} 可用{rt.fmt_gb(remaining)} 限额{rt.fmt_gb(quota)}"
    return f"{prefix}{row['username']} 已用{rt.fmt_gb(used)} 剩余{rt.fmt_gb(remaining)} 限额{rt.fmt_gb(quota)}"


def base_proxy_lines() -> list[str]:
    path = rt.SUBSCRIBE_DIR / "proxies"
    if not path.exists():
        raise ManagerError("未找到 subscribe/proxies，请先启用订阅并生成节点信息。")
    result = [
        line for line in path.read_text(encoding="utf-8").splitlines()
        if ("type: hysteria2" in line or "type: tuic" in line)
        and line.lstrip().startswith("-")
    ]
    if not any("type: hysteria2" in line for line in result):
        raise ManagerError("基础订阅中没有 Hysteria2 节点。")
    if rt.find_base_tuic_config() is not None and not any("type: tuic" in line for line in result):
        raise ManagerError("已安装 TUIC，但基础订阅中没有 TUIC 节点。")

    # Clash 会默认选中 select 组里的第一个节点。无论安装时网卡地址的
    # 原始顺序如何，都把双协议的 IPv6 节点放在 IPv4 节点前面；同一
    # 地址族内仍保持 Hysteria2/TUIC 和各地址原有的稳定顺序。
    def is_ipv6_proxy(line: str) -> bool:
        match = re.search(r"(?:^|,\s*)server:\s*(\"[^\"]*\"|'[^']*'|[^,}\s]+)", line)
        if match is None:
            return False
        server = match.group(1).strip("\"'[]")
        return ":" in server

    return (
        [line for line in result if is_ipv6_proxy(line)]
        + [line for line in result if not is_ipv6_proxy(line)]
    )


def base_hy2_proxy_lines() -> list[str]:
    return [line for line in rt.base_proxy_lines() if "type: hysteria2" in line]


def subscription_base_url_state_path() -> Path:
    """Return the root-only state file written by the installer.

    Strict multi-user installations intentionally have no public subscription
    URL, so the manager must not try to reconstruct its own address from an
    externally reachable subscription path.
    """
    return rt.USERS_DIR / "subscription-base-url"


_BASE_URL_CACHE_LOCK = threading.Lock()
_BASE_URL_CACHE: tuple[str, int, str] | None = None
_SUB_YAML_CACHE_LOCK = threading.Lock()
_SUB_YAML_CACHE: dict[tuple[str, str], tuple[int, int, bytes, str]] = {}


def _write_if_changed(path: Path, content: str, mode: int = 0o600) -> bool:
    raw = content.encode("utf-8")
    try:
        if path.is_file() and path.read_bytes() == raw:
            return False
    except OSError:
        pass
    rt.atomic_write(path, content, mode=mode)
    return True


def invalidate_subscription_cache() -> None:
    with _SUB_YAML_CACHE_LOCK:
        _SUB_YAML_CACHE.clear()


def get_cached_subscription_yaml(token: str, resource: str) -> tuple[bytes, str] | None:
    """Return cached (yaml_bytes, etag) if fresh for current config_version and file mtime."""
    target = rt.USERS_DIR / token / resource
    try:
        mtime_ns = target.stat().st_mtime_ns
    except OSError:
        return None
    ver = telemetry.state.config_version
    key = (token, resource)
    with _SUB_YAML_CACHE_LOCK:
        cached = _SUB_YAML_CACHE.get(key)
        if cached is not None and cached[0] == ver and cached[1] == mtime_ns:
            return cached[2], cached[3]
    try:
        body = target.read_bytes()
    except OSError:
        return None
    etag = f'"{hashlib.sha256(body).hexdigest()[:24]}"'
    with _SUB_YAML_CACHE_LOCK:
        if len(_SUB_YAML_CACHE) > 512:
            _SUB_YAML_CACHE.clear()
        _SUB_YAML_CACHE[key] = (ver, mtime_ns, body, etag)
    return body, etag


def subscription_base_url() -> str:
    global _BASE_URL_CACHE
    state_path = rt.subscription_base_url_state_path()
    if state_path.exists():
        try:
            mtime_ns = state_path.stat().st_mtime_ns
        except OSError:
            mtime_ns = -1
        path_key = str(state_path)
        with _BASE_URL_CACHE_LOCK:
            if (
                _BASE_URL_CACHE is not None
                and _BASE_URL_CACHE[0] == path_key
                and _BASE_URL_CACHE[1] == mtime_ns
            ):
                return _BASE_URL_CACHE[2]
        value = state_path.read_text(encoding="utf-8", errors="strict").strip().rstrip("/")
        if re.fullmatch(r"https?://(?:\[[^]/\s]+\]|[A-Za-z0-9.-]+)(?::[0-9]{1,5})?", value):
            with _BASE_URL_CACHE_LOCK:
                _BASE_URL_CACHE = (path_key, mtime_ns, value)
            return value
        raise ManagerError(f"订阅服务器地址状态文件无效：{state_path}")

    # Compatibility with installations created before strict multi-user mode.
    sources = [rt.WORK_DIR / "list", rt.SUBSCRIBE_DIR / "base-template.yaml", rt.SUBSCRIBE_DIR / "clash-campus-free", rt.SUBSCRIBE_DIR / "clash"]
    patterns = [
        re.compile(r"(https?://(?:\[[^]]+\]|[^/\s]+?)(?::\d+)?)/[^/\s]+/(?:campus|normal|clash-campus-free)"),
        re.compile(r"url:\s*(https?://(?:\[[^]]+\]|[^/\s]+?)(?::\d+)?)/[^/\s]+/proxies"),
    ]
    for path in sources:
        if not path.exists():
            continue
        text = rt.ANSI_RE.sub("", path.read_text(encoding="utf-8", errors="ignore"))
        for pattern in patterns:
            match = pattern.search(text)
            if match:
                return match.group(1).rstrip("/")
    raise ManagerError("无法从现有订阅文件确定订阅服务器地址。请先运行主脚本查看节点信息。")


def subscription_provider_base_url(sub_mode: str = "campus") -> str:
    """Return IPv6 base URL for campus internal provider polling (keeps normal IPv4-safe)."""
    base_url = rt.subscription_base_url()
    if sub_mode == "normal":
        return base_url
    parsed = urllib.parse.urlsplit(base_url)
    host = (parsed.hostname or "").strip("[]")
    if ":" in host:
        return base_url
    try:
        ips = rt.available_server_ips()
    except Exception:
        ips = []
    v6_candidates = [entry["ip"] for entry in ips if entry.get("family") == "ipv6"]
    if not v6_candidates:
        return base_url
    port_suffix = f":{parsed.port}" if parsed.port else ""
    scheme = parsed.scheme or "http"
    return f"{scheme}://[{v6_candidates[0]}]{port_suffix}"


LEGACY_HARDCODED_REMOTE_PROCESSES = (
    "GameViewer.exe",
    "GameViewerServer.exe",
    "Moonlight.exe",
    "Sunshine.exe",
    "ToDesk.exe",
)


def apply_campus_dns(config: str) -> str:
    """Set campus DNS to IPv6-first with IPv4 fallback for both flow and block YAML styles."""
    servers = ("2400:3200::1", "2402:4e00::", "223.5.5.5", "119.29.29.29")

    def _replace_dns_key(text: str, key: str) -> str:
        # Match either inline flow value or block list items following `key:`.
        pattern = re.compile(
            rf"(?m)^([ \t]{{2}}{re.escape(key)}):[ \t]*(?:\[[^\n]*\]|[^\n]*)\n(?:[ \t]{{4,}}-[^\n]*\n?)*"
        )
        block_lines = "\n".join(f'    - "{srv}"' for srv in servers)
        return pattern.sub(lambda m: f"{m.group(1)}:\n{block_lines}\n", text)

    config = _replace_dns_key(config, "default-nameserver")
    config = _replace_dns_key(config, "nameserver")
    return config


def yaml_quote(value: str) -> str:
    return json.dumps(value, ensure_ascii=False)


def tuic_uuid(row: sqlite3.Row) -> str:
    """Derive a stable non-secret TUIC UUID from the rotatable user password."""
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f"sb-user-tuic:{row['password']}"))


def customize_proxy_line(line: str, row: sqlite3.Row, name: str) -> str:
    quoted_name = rt.yaml_quote(name)
    updated = re.sub(r'name:\s*"[^"]*"', lambda _m: f"name: {quoted_name}", line, count=1)
    if "type: tuic" in line:
        if not row["tuic_port"]:
            raise ManagerError(f"用户 {row['username']} 尚未分配 TUIC 端口。")
        quoted_uuid = rt.yaml_quote(rt.tuic_uuid(row))
        updated = re.sub(r"(?<![\w-])port:\s*[0-9]+", lambda _m: f"port: {row['tuic_port']}", updated, count=1)
        updated = re.sub(r"(?<![\w-])uuid:\s*[^,}]+", lambda _m: f"uuid: {quoted_uuid}", updated, count=1)
    else:
        updated = re.sub(r"(?<![\w-])port:\s*[0-9]+", lambda _m: f"port: {row['port']}", updated, count=1)
        if not row["is_admin"]:
            user_up = int(row["up_mbps"]) if "up_mbps" in row.keys() else 0
            user_down = int(row["down_mbps"]) if "down_mbps" in row.keys() else 0
            if user_up > 0:
                updated, up_n = re.subn(
                    r'(?<![\w-])up:\s*(?:"[^"]*"|\'[^\']*\'|[^,}]+)',
                    lambda _m: f'up: "{user_up} Mbps"',
                    updated,
                    count=1,
                )
                if up_n == 0 and updated.rstrip().endswith("}"):
                    updated = re.sub(r"\}\s*$", lambda _m: f', up: "{user_up} Mbps"}}', updated, count=1)
            if user_down > 0:
                updated, down_n = re.subn(
                    r'(?<![\w-])down:\s*(?:"[^"]*"|\'[^\']*\'|[^,}]+)',
                    lambda _m: f'down: "{user_down} Mbps"',
                    updated,
                    count=1,
                )
                if down_n == 0 and updated.rstrip().endswith("}"):
                    updated = re.sub(r"\}\s*$", lambda _m: f', down: "{user_down} Mbps"}}', updated, count=1)
    quoted_pw = rt.yaml_quote(row["password"])
    updated = re.sub(r"(?<![\w-])password:\s*[^,}]+", lambda _m: f"password: {quoted_pw}", updated, count=1)
    updated = re.sub(r",?\s*ports:\s*[^,]+,\s*hop-interval:\s*[^,]+", "", updated, count=1)
    updated = re.sub(r",\s*realm-opts:\s*\{[^{}]*\}(?=\s*\})", "", updated, count=1)
    return updated


def _synthesize_proxy_line_for_ip(template_line: str, ip_str: str) -> str:
    """Clone a base proxy line for an assigned NIC IP that isn't listed in subscribe/proxies."""
    yaml_ip = f'"{ip_str}"' if ":" in ip_str else ip_str
    updated = re.sub(
        r"(server:\s*)(?:\"[^\"]*\"|'[^']*'|[^,}\s]+)",
        lambda m: f"{m.group(1)}{yaml_ip}",
        template_line,
        count=1,
    )
    name_match = re.search(r'name:\s*"([^"]*)"', updated)
    if name_match:
        old_name = name_match.group(1)
        if re.search(r"\[[^\]]+\]", old_name):
            new_name = re.sub(r"\[[^\]]+\]", lambda _m: f"[{ip_str}]", old_name, count=1)
        else:
            new_name = f"{old_name} [{ip_str}]"
        quoted_new_name = rt.yaml_quote(new_name)
        updated = re.sub(r'name:\s*"[^"]*"', lambda _m: f"name: {quoted_new_name}", updated, count=1)
    return updated


def user_proxy_lines(row: sqlite3.Row, everyone: list[sqlite3.Row]) -> list[str]:
    base_lines = rt.base_proxy_lines()
    assigned_raw = "[]" if row["is_admin"] else (row["assigned_ips"] if "assigned_ips" in row.keys() else "[]")
    assigned_list = rt.parse_user_assigned_ips(assigned_raw)
    if assigned_list:
        assigned_set = set(assigned_list)
        filtered = [line for line in base_lines if rt.extract_proxy_server_ip(line) in assigned_set]
        covered_ips = {
            ip for line in filtered for ip in (rt.extract_proxy_server_ip(line),) if ip is not None
        }
        missing_ips = [ip for ip in assigned_list if ip not in covered_ips]
        if missing_ips:
            hy2_tpl = next((line for line in base_lines if "type: hysteria2" in line), None)
            tuic_tpl = next((line for line in base_lines if "type: tuic" in line), None)
            for ip_str in missing_ips:
                if hy2_tpl is not None:
                    filtered.append(rt._synthesize_proxy_line_for_ip(hy2_tpl, ip_str))
                if tuic_tpl is not None:
                    filtered.append(rt._synthesize_proxy_line_for_ip(tuic_tpl, ip_str))
        if filtered:
            v6_lines = [
                line for line in filtered
                if (rt.extract_proxy_server_ip(line) or "").find(":") != -1
            ]
            v4_lines = [
                line for line in filtered
                if (rt.extract_proxy_server_ip(line) or "").find(":") == -1
            ]
            base_lines = v6_lines + v4_lines
    result = []
    for index, line in enumerate(base_lines, 1):
        match = re.search(r'name:\s*"([^"]*)"', line)
        protocol = "TUIC" if "type: tuic" in line else "Hysteria2"
        original_name = match.group(1) if match else f"{protocol} #{index}"
        # 真实节点只保留正常名称。流量信息单独放入一个不参与测速或分流的代理组。
        result.append(rt.customize_proxy_line(line, row, original_name))
    return result


def _fmt_compact_traffic(num_bytes: int) -> str:
    """Format bytes compactly for Clash status cards (e.g. 0.0G, 11.0G, 300G, 4.00T)."""
    value = max(0, int(num_bytes))
    if value >= rt.TIB:
        return f"{value / float(rt.TIB):.2f}T"
    gb = value / float(rt.GIB)
    if gb > 0 and abs(gb - round(gb)) < 0.05:
        return f"{int(round(gb))}G"
    return f"{gb:.1f}G"


def usage_proxy_name(row: sqlite3.Row, server_quota: int, server_remaining: int) -> str:
    """Return one concise display-only proxy name for one visible user's usage."""
    used = int(row["upload_bytes"]) + int(row["download_bytes"])
    quota = int(row["quota_bytes"])
    used_str = _fmt_compact_traffic(used)
    if row["is_admin"]:
        suffix = " [停用]" if not row["enabled"] else ""
        return f"👑 {row['username']}: {used_str}{suffix}"
    if quota == 0:
        suffix = " [停用]" if not row["enabled"] else ""
        return f"👤 {row['username']}: {used_str} (共享){suffix}"
    tags: list[str] = []
    if not row["enabled"]:
        tags.append("停用")
    elif used >= quota:
        tags.append("超额")
    suffix = f" [{'/'.join(tags)}]" if tags else ""
    return f"👤 {row['username']}: {used_str} / {_fmt_compact_traffic(quota)}{suffix}"


def subscription_summary_proxy_name(
    row: sqlite3.Row, everyone: list[sqlite3.Row], server_quota: int
) -> str:
    server_used = sum(int(item["upload_bytes"]) + int(item["download_bytes"]) for item in everyone)
    server_remaining = max(server_quota - server_used, 0)
    if row["is_admin"]:
        pct = (server_used * 100.0 / server_quota) if server_quota > 0 else 0.0
        return f"🌐 全服: {_fmt_compact_traffic(server_used)} / {_fmt_compact_traffic(server_quota)} ({pct:.1f}%)"
    return rt.usage_proxy_name(row, server_quota, server_remaining)


def add_usage_proxy_group(
    config: str, row: sqlite3.Row, everyone: list[sqlite3.Row], server_quota: int
) -> str:
    """Insert one fixed usage group backed only by local direct display items."""
    server_used = sum(int(item["upload_bytes"]) + int(item["download_bytes"]) for item in everyone)
    server_remaining = max(server_quota - server_used, 0)
    if row["is_admin"]:
        group_name = ADMIN_TRAFFIC_GROUP_NAME
        names = [rt.subscription_summary_proxy_name(row, everyone, server_quota)]
        names.extend(
            rt.usage_proxy_name(item, server_quota, server_remaining)
            for item in everyone
        )
    else:
        group_name = "📊 整体流量检测"
        names = [rt.usage_proxy_name(row, server_quota, server_remaining)]
    display_proxies = "".join(
        f"  - name: {rt.yaml_quote(name)}\n"
        "    type: direct\n"
        "    udp: true\n"
        for name in names
    )
    group = (
        f"  - name: {rt.yaml_quote(group_name)}\n"
        "    type: select\n"
        "    proxies:\n"
        + "".join(f"      - {rt.yaml_quote(name)}\n" for name in names)
    )
    updated, proxies_count = re.subn(
        r"(?m)^proxies:[ \t]*$", f"proxies:\n{display_proxies}", config, count=1
    )
    if proxies_count != 1:
        raise ManagerError("订阅模板缺少 proxies，无法加入流量信息展示项。")
    updated, groups_count = re.subn(
        r"(?m)^proxy-groups:[ \t]*$", f"proxy-groups:\n{group}", updated, count=1
    )
    if groups_count != 1:
        raise ManagerError("订阅模板缺少 proxy-groups，无法加入流量信息代理组。")
    return updated


def apply_campus_mode(
    config: str,
    provider_url: str | None = None,
    direct_rules_url: str | None = None,
) -> str:
    """Idempotently configure campus mode: QQ/WeChat split, dynamic auto-pool & night-free direct rules."""
    if not provider_url:
        url_match = re.search(r"(?m)^\s*url:\s*(\S+/user/[a-f0-9]{64}/proxies)(?:\?\S+)?\s*$", config)
        if url_match:
            provider_url = url_match.group(1)
    if not direct_rules_url and provider_url and provider_url.endswith("/proxies"):
        direct_rules_url = provider_url[:-len("/proxies")] + "/direct-rules"

    if provider_url:
        auto_pool_url = f"{provider_url}?pool=auto"

        def _rewrite_v6_provider(match: re.Match) -> str:
            header = match.group(1)
            body = match.group(2)
            body = re.sub(
                r"(?m)^([ \t]{4}url:[ \t]*)\S+[ \t]*$",
                lambda m: f"{m.group(1)}{auto_pool_url}",
                body,
            )
            body = re.sub(r"(?m)^([ \t]{4}interval:)[ \t]*\d+[ \t]*$", r"\1 60", body)
            body = re.sub(r"(?m)^[ \t]{4}#[^\n]*过滤发生在加后缀之前[^\n]*\n", "", body)
            body = re.sub(r"(?m)^[ \t]{4}filter:[ \t]*[^\n]*\n", "", body)
            body = re.sub(
                r'(?m)^([ \t]{6}additional-suffix:[ \t]*)" \|v6"[ \t]*$',
                r'\1" |auto"',
                body,
            )
            return header + body

        config = re.sub(
            r"(?m)^([ \t]{2}仅IPv6节点:[ \t]*\n)((?:[ \t]{4,}[^\n]*\n)*)",
            _rewrite_v6_provider,
            config,
            count=1,
        )

    # Remove unused dual-stack provider from campus mode so IPv4 nodes cannot be selected by mistake.
    config = re.sub(
        r"(?m)^[ \t]{2}所有节点:[ \t]*\n(?:[ \t]{4,}[^\n]*\n)*",
        "",
        config,
    )
    # Strip legacy hardcoded remote-desktop PROCESS-NAME rules (now an opt-in admin group).
    for proc_name in LEGACY_HARDCODED_REMOTE_PROCESSES:
        config = re.sub(
            rf"(?m)^[ \t]*-[ \t]*PROCESS-NAME,{re.escape(proc_name)},DIRECT[ \t]*\n?",
            "",
            config,
        )
    # Strictly isolate campus routing selectors to dynamic IPv6 pool (expands to dual-stack only during night-free).
    config = re.sub(
        r"(?m)(^[ \t]{2}-[ \t]*name:[ \t]*['\"]?🚀 节点选择['\"]?[ \t]*\n(?:[ \t]{4,}[^\n]*\n)*?[ \t]{4}use:[ \t]*)\[[^\]]*所有节点[^\]]*\][ \t]*$",
        r"\1['仅IPv6节点']",
        config,
    )
    config = re.sub(
        r"(?m)(^[ \t]{2}-[ \t]*name:[ \t]*['\"]?🆓 免流节点['\"]?[ \t]*\n(?:[ \t]{4,}[^\n]*\n)*?)[ \t]{4}use:[ \t]*\[[^\]]*所有节点[^\]]*\][ \t]*\n?",
        r"\1",
        config,
    )
    config = apply_campus_dns(config)

    config = re.sub(
        r"(?m)^[ \t]{2}night-cn-direct:[ \t]*\n(?:[ \t]{4,}[^\n]*\n)*",
        "",
        config,
    )
    if direct_rules_url:
        night_provider_block = (
            "  night-cn-direct:\n"
            "    type: http\n"
            "    behavior: classical\n"
            "    format: yaml\n"
            f"    url: {rt.yaml_quote(direct_rules_url + '?mode=night-cn')}\n"
            "    path: ./ruleset/night-cn-direct.yaml\n"
            "    interval: 60\n"
        )
        if re.search(r"(?m)^rule-providers:[ \t]*$", config):
            def _append_night_provider(match: re.Match) -> str:
                section = match.group(1)
                stripped = section.rstrip("\n")
                trailing_newlines = section[len(stripped):] or "\n"
                return f"{stripped}\n{night_provider_block.rstrip()}{trailing_newlines}"

            config, count = re.subn(
                r"(?ms)(^rule-providers:[ \t]*\n.*?)(?=^[A-Za-z0-9_-]+:[ \t]*(?:\n|$))",
                _append_night_provider,
                config,
                count=1,
            )
            if count == 0:
                config = config.rstrip("\n") + "\n" + night_provider_block
        else:
            config, _ = re.subn(
                r"(?m)^proxies:[ \t]*$",
                f"rule-providers:\n{night_provider_block}proxies:",
                config,
                count=1,
            )

    def _ensure_auto_select_eager(match: re.Match) -> str:
        block = match.group(0)
        if re.search(r"(?m)^[ \t]{4}lazy:[ \t]*", block):
            return block
        if re.search(r"(?m)^[ \t]{4}use:[ \t]*", block):
            return re.sub(
                r"(?m)^([ \t]{4}use:[ \t]*)",
                r"    lazy: false\n\1",
                block,
                count=1,
            )
        return block

    config = re.sub(
        r"(?m)^[ \t]{2}-[ \t]*name:[ \t]*['\"]?♻️ 自动选择['\"]?[ \t]*\n(?:[ \t]{4,}[^\n]*\n)*",
        _ensure_auto_select_eager,
        config,
        count=1,
    )

    if not re.search(r"(?m)^\s*-\s*name:\s*['\"]?💬 QQ/微信分流['\"]?\s*$", config):
        qq_group = (
            "  - name: 💬 QQ/微信分流\n"
            "    type: select\n"
            "    proxies: ['🆓 免流节点', DIRECT]\n"
        )
        config, _ = re.subn(
            r"(?m)^proxy-groups:[ \t]*$",
            f"proxy-groups:\n{qq_group.rstrip()}",
            config,
            count=1,
        )

    config = re.sub(
        r"(?m)^[ \t]*-[ \t]*RULE-SET,night-cn-direct,DIRECT[ \t]*\n?",
        "",
        config,
    )
    config = re.sub(
        r"(?m)^[ \t]*-[ \t]*PROCESS-NAME,QQ\.exe,💬 QQ/微信分流[ \t]*\n?",
        "",
        config,
    )
    config = re.sub(
        r"(?m)^[ \t]*-[ \t]*PROCESS-NAME,Weixin\.exe,💬 QQ/微信分流[ \t]*\n?",
        "",
        config,
    )
    missing_campus_rules = [
        f"  - {rule}" for rule in rt.NEU_CAMPUS_BUILTIN_RULES if rule not in config
    ]
    if missing_campus_rules:
        campus_block = "\n".join(missing_campus_rules)
        if re.search(r"(?m)^[ \t]*-[ \t]*IP-CIDR,172\.16\.0\.0/12,", config):
            config, _ = re.subn(
                r"(?m)^([ \t]*-[ \t]*IP-CIDR,172\.16\.0\.0/12,)",
                lambda m: f"{campus_block}\n{m.group(1)}",
                config,
                count=1,
            )
        elif re.search(r"(?m)^[ \t]*-[ \t]*MATCH,", config):
            config, _ = re.subn(
                r"(?m)^([ \t]*-[ \t]*MATCH,)",
                lambda m: f"{campus_block}\n{m.group(1)}",
                config,
                count=1,
            )
        else:
            config, _ = re.subn(
                r"(?m)^rules:[ \t]*$",
                lambda _m: f"rules:\n{campus_block}",
                config,
                count=1,
            )

    tail_rules: list[str] = []
    if direct_rules_url or "night-cn-direct:" in config:
        tail_rules.append("  - RULE-SET,night-cn-direct,DIRECT")
    tail_rules.append("  - PROCESS-NAME,QQ.exe,💬 QQ/微信分流")
    tail_rules.append("  - PROCESS-NAME,Weixin.exe,💬 QQ/微信分流")
    tail_block = "\n".join(tail_rules)
    if re.search(r"(?m)^[ \t]*-[ \t]*MATCH,", config):
        config, _ = re.subn(
            r"(?m)^([ \t]*-[ \t]*MATCH,)",
            lambda m: f"{tail_block}\n{m.group(1)}",
            config,
            count=1,
        )
    else:
        config, _ = re.subn(
            r"(?m)^rules:[ \t]*$",
            f"rules:\n{tail_block}",
            config,
            count=1,
        )
    return config


def apply_normal_mode(config: str) -> str:
    """Render dynamic normal split-routing config with simplified 4-group layout."""
    # Remove unused IPv6-only proxy provider, legacy direct-whitelist, and campus night-cn-direct provider in normal mode.
    config = re.sub(
        r"(?m)^[ \t]{2}仅IPv6节点:[ \t]*\n(?:(?:[ \t]{4,}.*|[ \t]*)\n)*",
        "",
        config,
    )
    config = re.sub(
        r"(?m)^[ \t]{2}direct-whitelist:[ \t]*\n(?:[ \t]{4,}[^\n]*\n)*",
        "",
        config,
    )
    config = re.sub(
        r"(?m)^[ \t]{2}night-cn-direct:[ \t]*\n(?:[ \t]{4,}[^\n]*\n)*",
        "",
        config,
    )
    normal_groups = (
        "proxy-groups:\n"
        "  - name: 🚀 节点选择\n"
        "    type: select\n"
        "    proxies: ['♻️ 自动选择', DIRECT]\n"
        "    use: ['所有节点']\n"
        "\n"
        "  - name: ♻️ 自动选择\n"
        "    type: url-test\n"
        "    url: http://www.gstatic.com/generate_204\n"
        "    interval: 300\n"
        "    tolerance: 50\n"
        "    lazy: false\n"
        "    use: ['所有节点']\n"
        "\n"
        "  - name: 🛑 全球拦截\n"
        "    type: select\n"
        "    proxies: [REJECT, DIRECT]\n"
        "\n"
    )
    config, replaced_groups = re.subn(
        r"(?ms)^proxy-groups:[ \t]*\n.*?(?=^[A-Za-z0-9_-]+:[ \t]*(?:\n|$))",
        normal_groups,
        config,
        count=1,
    )
    if replaced_groups == 0:
        config, _ = re.subn(
            r"(?ms)^proxy-groups:[ \t]*(?:\n.*)?$",
            normal_groups,
            config,
            count=1,
        )
    normal_rules: list[str] = []
    if re.search(r"(?m)^\s{2}reject:\s*$", config):
        normal_rules.append("  - RULE-SET,reject,🛑 全球拦截")
    normal_rules.extend([
        "  - IP-CIDR,172.16.0.0/12,DIRECT,no-resolve",
        "  - IP-CIDR,100.64.0.0/10,DIRECT,no-resolve",
        "  - IP-CIDR,192.168.0.0/16,DIRECT,no-resolve",
        "  - IP-CIDR,10.0.0.0/8,DIRECT,no-resolve",
        "  - IP-CIDR,127.0.0.0/8,DIRECT,no-resolve",
        "  - IP-CIDR,169.254.0.0/16,DIRECT,no-resolve",
        "  - IP-CIDR,224.0.0.0/4,DIRECT,no-resolve",
        "  - GEOSITE,cn,DIRECT",
        "  - GEOIP,CN,DIRECT",
        "  - MATCH,🚀 节点选择",
    ])
    rules_block = "rules:\n" + "\n".join(normal_rules) + "\n"
    config, _ = re.subn(r"(?ms)^rules:[ \t]*(?:\n.*)?$", rules_block, config, count=1)
    return config


def inline_direct_rules(
    config: str,
    domains: list[str],
    ip_cidrs: list[str] | None = None,
    process_names: list[str] | None = None,
) -> str:
    """Strip legacy remote direct-whitelist/custom-direct rules and inline DOMAIN-SUFFIX, IP-CIDR(6) & PROCESS-NAME direct rules."""
    config = re.sub(
        r"(?m)^[ \t]{2}(?:custom-direct|direct-whitelist):[ \t]*\n(?:[ \t]{4,}.*\n)*",
        "",
        config,
    )
    config = re.sub(
        r"(?m)^[ \t]*-[ \t]*RULE-SET,(?:custom-direct|direct-whitelist),DIRECT[ \t]*\n?",
        "",
        config,
    )
    existing_rule_lines = {
        re.sub(r"^[ \t]*-[ \t]*", "", line.strip())
        for line in config.splitlines()
        if line.lstrip().startswith("-")
    }
    to_insert = []
    for dom in domains:
        rule_line = f"DOMAIN-SUFFIX,{dom},DIRECT"
        if rule_line not in existing_rule_lines:
            existing_rule_lines.add(rule_line)
            to_insert.append(f"  - {rule_line}")
    for cidr in (ip_cidrs or []):
        rule_line = rt.format_direct_ip_rule(cidr, with_target=True)
        if rule_line not in existing_rule_lines:
            existing_rule_lines.add(rule_line)
            to_insert.append(f"  - {rule_line}")
    for proc in (process_names or []):
        rule_line = f"PROCESS-NAME,{proc},DIRECT"
        if rule_line not in existing_rule_lines:
            existing_rule_lines.add(rule_line)
            to_insert.append(f"  - {rule_line}")
    if not to_insert:
        return config
    block = "\n".join(to_insert)
    config, _ = re.subn(
        r"(?m)^rules:[ \t]*$",
        lambda _match: f"rules:\n{block}",
        config,
        count=1,
    )
    return config


def inline_cn_ipv6_rules(config: str, domains: list[str]) -> str:
    """Idempotently inject or strip IPv6-only domestic direct outbound, group, and rules (campus mode)."""
    proxy_name = "🆓 纯IPv6直连"
    group_name = "6️⃣ 国内IPv6直连"
    config = re.sub(
        r"(?m)^[ \t]{2}-[ \t]*name:[ \t]*['\"]?🆓 纯IPv6直连['\"]?[ \t]*\n(?:[ \t]{4,}[^\n]*\n)*",
        "",
        config,
    )
    config = re.sub(
        r"(?m)^[ \t]{2}-[ \t]*name:[ \t]*['\"]?(?:6️⃣|🇨🇳) 国内IPv6直连['\"]?[ \t]*\n(?:[ \t]{4,}[^\n]*\n)*",
        "",
        config,
    )
    config = re.sub(
        r"(?m)^[ \t]*-[ \t]*DOMAIN-SUFFIX,[^,\s]+,(?:6️⃣|🇨🇳) 国内IPv6直连[ \t]*\n?",
        "",
        config,
    )
    if not domains:
        return config

    v6_proxy_block = (
        f"  - name: {rt.yaml_quote(proxy_name)}\n"
        "    type: direct\n"
        "    ip-version: ipv6\n"
        "    udp: true\n"
    )
    config, _ = re.subn(
        r"(?m)^proxies:[ \t]*(?:\[\])?[ \t]*$",
        lambda _m: f"proxies:\n{v6_proxy_block.rstrip()}",
        config,
        count=1,
    )
    v6_group_block = (
        f"  - name: {rt.yaml_quote(group_name)}\n"
        "    type: select\n"
        f"    proxies: [{rt.yaml_quote(proxy_name)}, '🆓 免流节点']\n"
    )
    config, _ = re.subn(
        r"(?m)^proxy-groups:[ \t]*$",
        lambda _m: f"proxy-groups:\n{v6_group_block.rstrip()}",
        config,
        count=1,
    )
    rule_block = "\n".join(f"  - DOMAIN-SUFFIX,{dom},{group_name}" for dom in domains)
    if re.search(r"(?m)^[ \t]*-[ \t]*RULE-SET,night-cn-direct,DIRECT[ \t]*$", config):
        config, _ = re.subn(
            r"(?m)^([ \t]*-[ \t]*RULE-SET,night-cn-direct,DIRECT[ \t]*)$",
            lambda m: f"{m.group(1)}\n{rule_block}",
            config,
            count=1,
        )
    elif re.search(r"(?m)^[ \t]*-[ \t]*PROCESS-NAME,QQ\.exe,", config):
        config, _ = re.subn(
            r"(?m)^([ \t]*-[ \t]*PROCESS-NAME,QQ\.exe,)",
            lambda m: f"{rule_block}\n{m.group(1)}",
            config,
            count=1,
        )
    elif re.search(r"(?m)^[ \t]*-[ \t]*MATCH,", config):
        config, _ = re.subn(
            r"(?m)^([ \t]*-[ \t]*MATCH,)",
            lambda m: f"{rule_block}\n{m.group(1)}",
            config,
            count=1,
        )
    else:
        config, _ = re.subn(
            r"(?m)^rules:[ \t]*$",
            lambda _m: f"rules:\n{rule_block}",
            config,
            count=1,
        )
    return config


EXTERNAL_NODE_HOOKS: list[object] = []
EXTRA_PROXY_GROUP_HOOKS: list[object] = []
PERSONAL_STATUS_GROUP_NAME = "📊 本人状态"
ADMIN_STATUS_GROUP_NAME = "🖥️ 管理状态"
ADMIN_TRAFFIC_GROUP_NAME = "📈 流量统计"


def _fmt_gb_1dp(num_bytes: int) -> str:
    """Format bytes rounded to 0.1 GB for ETag/304-friendly Clash status items."""
    gb = max(0, int(num_bytes)) / float(rt.GIB)
    return f"{gb:.1f} GB"


def _days_until_next_billing_reset(conn: sqlite3.Connection | None) -> int | None:
    if conn is None:
        return None
    try:
        reset_day = int(rt.billing_reset_day(conn))
        today = rt.now_cn().date()

        def _clamp(year: int, month: int) -> dt.date:
            last = calendar.monthrange(year, month)[1]
            return dt.date(year, month, min(max(reset_day, 1), last))

        candidate = _clamp(today.year, today.month)
        if candidate < today:
            if today.month == 12:
                candidate = _clamp(today.year + 1, 1)
            else:
                candidate = _clamp(today.year, today.month + 1)
        return (candidate - today).days
    except Exception:
        return None


def _night_free_status_line(conn: sqlite3.Connection | None) -> str:
    night_line = "🌙 夜间直连: 未开启"
    if conn is not None:
        try:
            nf = rt.night_free_status(conn)
            if nf.get("enabled"):
                eff_start = nf.get("effective_start") or nf.get("start_time", rt.DEFAULT_NIGHT_FREE_START)
                eff_end = nf.get("effective_end") or nf.get("end_time", rt.DEFAULT_NIGHT_FREE_END)
                if nf.get("active_now"):
                    night_line = f"🌙 夜间直连: 生效中 ({eff_start}-{eff_end})"
                else:
                    night_line = f"🌙 夜间直连: {eff_start}-{eff_end}"
        except Exception:
            pass
    return night_line


def build_personal_status_items(
    conn: sqlite3.Connection | None,
    row: sqlite3.Row,
    sub_mode: str,
) -> list[str]:
    """Build role- and mode-aware virtual status items for Clash status groups.

    Admin cards (🖥️ 管理状态) focus on runtime state without duplicating traffic
    cards shown under 📈 流量统计. Values use compact rounding with no
    minute-level timestamps so Clash clients benefit from ETag / 304 caching.
    """
    uid = int(row["id"])
    active_stack, last_stack = rt.get_user_access_stack(uid)
    effective_stack = active_stack if active_stack != "idle" else last_stack
    stack_label_map = {
        "ipv4": "IPv4",
        "ipv6": "纯IPv6",
        "dual": "双栈",
    }

    if row["is_admin"]:
        stack_label = stack_label_map.get(effective_stack, "待连接")
        mode_label = "科学上网" if sub_mode == "normal" else "校园免流"
        items = [
            f"📡 当前接入: {stack_label}",
            f"🌐 订阅模式: {mode_label}",
        ]
        if sub_mode != "normal":
            items.append(_night_free_status_line(conn))
        days_left = _days_until_next_billing_reset(conn)
        if days_left is not None:
            reset_label = "今日重置" if days_left == 0 else f"{days_left}天后"
            items.append(f"⏳ 月池重置: {reset_label}")
        return items

    used_bytes = int(row["upload_bytes"]) + int(row["download_bytes"])
    quota_bytes = int(row["quota_bytes"])
    used_str = _fmt_compact_traffic(used_bytes)
    usage_line = (
        f"📈 本月已用: {used_str} (共享)"
        if quota_bytes == 0
        else f"📈 本月已用: {used_str} / {_fmt_compact_traffic(quota_bytes)}"
    )
    expires_raw = row["expires_at"] if "expires_at" in row.keys() else ""
    expiry_line = (
        "📅 有效期: 永久有效"
        if not expires_raw
        else f"📅 有效期: {expires_raw}"
    )

    if sub_mode == "normal":
        stack_label = stack_label_map.get(effective_stack, "待连接")
        return [
            "🌐 订阅模式: 科学上网",
            f"📡 当前接入: {stack_label}",
            usage_line,
            expiry_line,
        ]

    # campus mode (non-admin): retain IPv4 warning + night-free effective window
    if effective_stack in ("ipv4", "dual"):
        stack_line = "⚠️ 警告: 检测到IPv4流量!"
    else:
        stack_line = "📡 当前接入: 纯IPv6免流"

    return [
        stack_line,
        _night_free_status_line(conn),
        usage_line,
        expiry_line,
    ]


def add_personal_status_group(
    config: str,
    conn: sqlite3.Connection | None,
    row: sqlite3.Row,
    sub_mode: str,
) -> str:
    """Inject unreferenced status select group backed by local direct placeholders."""
    items = build_personal_status_items(conn, row, sub_mode)
    if not items:
        return config
    group_name = ADMIN_STATUS_GROUP_NAME if row["is_admin"] else PERSONAL_STATUS_GROUP_NAME
    placeholder_proxies = "".join(
        f"  - name: {rt.yaml_quote(name)}\n"
        "    type: direct\n"
        "    udp: true\n"
        for name in items
    )
    group_block = (
        f"  - name: {rt.yaml_quote(group_name)}\n"
        "    type: select\n"
        "    proxies:\n"
        + "".join(f"      - {rt.yaml_quote(name)}\n" for name in items)
    )
    updated, p_cnt = re.subn(
        r"(?m)^proxies:[ \t]*$", f"proxies:\n{placeholder_proxies}", config, count=1
    )
    if p_cnt != 1:
        return config
    updated, g_cnt = re.subn(
        r"(?m)^proxy-groups:[ \t]*$", f"proxy-groups:\n{group_block}", updated, count=1
    )
    if g_cnt != 1:
        return config
    return updated


CAMPUS_GROUP_ORDER = (
    "🆓 免流节点",
    "♻️ 自动选择",
    "🚀 节点选择",
    "💬 QQ/微信分流",
    "6️⃣ 国内IPv6直连",
    "🛑 全球拦截",
)
NORMAL_GROUP_ORDER = (
    "🚀 节点选择",
    "♻️ 自动选择",
    "🛑 全球拦截",
)


def reorder_proxy_groups(config: str, sub_mode: str) -> str:
    """Reorder proxy-groups so the primary routing selector is always first.

    Returns config unchanged if the proxy-groups section contains layouts this
    sorter cannot split losslessly (flow-style items, standalone comments, or
    non-standard child indentation).
    """
    section_match = re.search(
        r"(?ms)(^proxy-groups:[ \t]*\n)(.*?)(?=^[A-Za-z0-9_-]+:[ \t]*(?:\n|$)|\Z)",
        config,
    )
    if not section_match:
        return config
    header, body = section_match.group(1), section_match.group(2)
    start_re = re.compile(r"(?m)^[ \t]{2}-[ \t]*name:[ \t]*(.+?)[ \t]*$")
    starts = list(start_re.finditer(body))
    if not starts:
        return config

    # Refuse to reorder if anything non-blank precedes the first block entry
    # (e.g. a flow-style entry or standalone comment).
    if body[:starts[0].start()].strip():
        return config

    def _clean_name(raw: str) -> str:
        text = raw.strip()
        if len(text) >= 2 and text[0] in ("'", '"'):
            quote = text[0]
            idx = 1
            while idx < len(text):
                if quote == '"' and text[idx] == "\\" and idx + 1 < len(text):
                    idx += 2
                    continue
                if quote == "'" and text[idx] == "'" and idx + 1 < len(text) and text[idx + 1] == "'":
                    idx += 2
                    continue
                if text[idx] == quote:
                    inner = text[1:idx]
                    return inner.replace('\\"', '"') if quote == '"' else inner.replace("''", "'")
                idx += 1
        return re.sub(r"[ \t]+#.*$", "", text).strip()

    parsed: list[tuple[int, str, str]] = []
    for idx, match in enumerate(starts):
        end = starts[idx + 1].start() if idx + 1 < len(starts) else len(body)
        block = body[match.start():end]
        for line in block.splitlines()[1:]:
            if not line.strip():
                continue
            # Bail out rather than drop lines on non-standard indent (e.g. 2-space lists/comments).
            if not re.match(r"^[ \t]{4,}", line):
                return config
        parsed.append((idx, _clean_name(match.group(1)), block.rstrip("\n") + "\n"))

    desired = CAMPUS_GROUP_ORDER if sub_mode != "normal" else NORMAL_GROUP_ORDER
    last_group = "🛑 全球拦截"
    order_index = {name: idx for idx, name in enumerate(desired)}
    unknown_rank = len(desired) - (1 if last_group in order_index else 0)

    def _sort_key(item: tuple[int, str, str]) -> tuple[int, int]:
        pos, name, _block = item
        if name == last_group:
            return (len(desired) + 1, pos)
        if name in order_index:
            return (order_index[name], pos)
        return (unknown_rank, pos)

    parsed.sort(key=_sort_key)
    new_body = "".join(block for _idx, _name, block in parsed)
    trailing = "\n" if body.endswith("\n\n") else ""
    replacement = f"{header}{new_body}{trailing}"
    return config[:section_match.start()] + replacement + config[section_match.end():]


def _render_user_clash_config(
    conn: sqlite3.Connection,
    row: sqlite3.Row,
    everyone: list[sqlite3.Row],
    monthly_quota: int,
    direct_rules_cfg: dict[str, object],
    template: str,
    base_url: str,
    sub_mode: str,
) -> str:
    provider_base = rt.subscription_provider_base_url(sub_mode)
    provider_url = f"{provider_base}/user/{row['token']}/proxies"
    direct_rules_url = f"{provider_base}/user/{row['token']}/direct-rules"
    config = re.sub(
        r"(?m)^(\s*url:\s*)\S+/proxies(?:\?pool=auto)?\s*$",
        lambda match: f"{match.group(1)}{provider_url}",
        template,
    )
    config = re.sub(
        r"(?ms)(^proxy-providers:[ \t]*\n.*?)(?=^[A-Za-z0-9_-]+:[ \t]*(?:\n|$)|\Z)",
        lambda m: re.sub(r"(?m)^(\s*interval:)\s*3600\s*$", r"\1 300", m.group(1)),
        config,
        count=1,
    )
    if sub_mode == "normal":
        config = rt.apply_normal_mode(config)
    else:
        config = rt.apply_campus_mode(
            config,
            provider_url=provider_url,
            direct_rules_url=direct_rules_url,
        )
    direct_domains = rt.user_effective_direct_domains(conn, row, direct_rules_cfg)
    direct_ips = rt.user_effective_direct_ips(conn, row, direct_rules_cfg)
    process_names = (
        []
        if sub_mode == "normal"
        else rt.user_effective_process_rules(conn, row, direct_rules_cfg)
    )
    config = rt.inline_direct_rules(config, direct_domains, direct_ips, process_names)
    cn_ipv6_domains = (
        []
        if sub_mode == "normal"
        else rt.user_effective_cn_ipv6_domains(conn, row, direct_rules_cfg)
    )
    config = rt.inline_cn_ipv6_rules(config, cn_ipv6_domains)
    for group_hook in EXTRA_PROXY_GROUP_HOOKS:
        config = group_hook(config, conn, row, sub_mode)
    # Keep routing groups cleanly ordered without fake status/traffic placeholder nodes.
    config = reorder_proxy_groups(config, sub_mode)
    # Emit an explicit empty list instead of YAML null when no direct proxies are injected.
    config = re.sub(
        r"(?m)^proxies:[ \t]*\n(?=[ \t]*(?:[A-Za-z0-9_-]+:|\Z))",
        "proxies: []\n",
        config,
        count=1,
    )
    return config


def _resolve_base_template_path() -> Path:
    preferred = rt.SUBSCRIBE_DIR / "base-template.yaml"
    if preferred.exists():
        return preferred
    # Smooth upgrade fallback for existing VPS instances that still have the old template name.
    legacy = rt.SUBSCRIBE_DIR / "clash-campus-free"
    if legacy.exists():
        return legacy
    raise ManagerError("未找到 base-template.yaml 订阅模板，请先启用订阅。")


def render_subscriptions(conn: sqlite3.Connection) -> None:
    template_path = _resolve_base_template_path()
    rt.ensure_tuic_ports(conn)
    template = template_path.read_text(encoding="utf-8")
    base_url = rt.subscription_base_url()
    everyone = rt.all_users(conn)
    monthly_quota = rt.server_monthly_quota(conn)
    direct_rules_cfg = rt.load_direct_rules_config(conn)
    rt.USERS_DIR.mkdir(parents=True, exist_ok=True)
    os.chmod(rt.USERS_DIR, 0o700)
    valid_tokens = {row["token"] for row in everyone}

    for entry in rt.USERS_DIR.iterdir():
        if entry.is_dir() and rt.TOKEN_RE.fullmatch(entry.name) and entry.name not in valid_tokens:
            shutil.rmtree(entry)

    for row in everyone:
        user_dir = rt.USERS_DIR / row["token"]
        user_dir.mkdir(parents=True, exist_ok=True)
        os.chmod(user_dir, 0o700)
        campus_cfg = _render_user_clash_config(
            conn, row, everyone, monthly_quota, direct_rules_cfg, template, base_url, "campus"
        )
        normal_cfg = _render_user_clash_config(
            conn, row, everyone, monthly_quota, direct_rules_cfg, template, base_url, "normal"
        )
        sub_mode = row["sub_mode"] if "sub_mode" in row.keys() else "campus"
        proxy_lines = rt.user_proxy_lines(row, everyone)
        for node_hook in EXTERNAL_NODE_HOOKS:
            proxy_lines.extend(node_hook(conn, row, sub_mode))
        proxies = "proxies:\n" + "\n".join(proxy_lines) + "\n"
        _write_if_changed(user_dir / "campus", campus_cfg)
        _write_if_changed(user_dir / "normal", normal_cfg)
        _write_if_changed(user_dir / "proxies", proxies)
        old_legacy_file = user_dir / "clash-campus-free"
        if old_legacy_file.exists():
            old_legacy_file.unlink(missing_ok=True)
    invalidate_subscription_cache()

__all__ = [
    'EXTERNAL_NODE_HOOKS', 'EXTRA_PROXY_GROUP_HOOKS', 'PERSONAL_STATUS_GROUP_NAME',
    'ADMIN_STATUS_GROUP_NAME', 'ADMIN_TRAFFIC_GROUP_NAME',
    'CAMPUS_GROUP_ORDER', 'NORMAL_GROUP_ORDER', 'reorder_proxy_groups',
    '_fmt_gb_1dp', '_fmt_compact_traffic', 'build_personal_status_items', 'add_personal_status_group',
    'subscription_usage', 'subscription_userinfo_header', 'subscription_content_disposition',
    'usage_status', 'base_proxy_lines', 'base_hy2_proxy_lines',
    'subscription_base_url_state_path', 'subscription_base_url', 'subscription_provider_base_url', 'LEGACY_HARDCODED_REMOTE_PROCESSES', 'apply_campus_dns', 'yaml_quote', 'tuic_uuid',
    'customize_proxy_line', '_synthesize_proxy_line_for_ip', 'user_proxy_lines',
    'usage_proxy_name', 'subscription_summary_proxy_name', 'add_usage_proxy_group',
    'apply_campus_mode', 'apply_normal_mode', 'inline_direct_rules', 'inline_cn_ipv6_rules',
    'render_subscriptions',
]

_runtime.register_module('clash', sys.modules[__name__], __all__)
