#!/usr/bin/env python3
"""panel.rules — modular component extracted from sb-user.py."""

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

from . import _runtime
from ._runtime import rt
from .db import ManagerError, WebRequestError

DIRECT_RULES_META_KEY = "direct_rules_json"


DIRECT_IP_GROUP_ID = "direct_ips"


DIRECT_CN_IPV6_GROUP_ID = "cn_ipv6"


REMOTE_APPS_GROUP_ID = "remote_apps"


DIRECT_RULE_GROUP_IDS = (
    "cn_papers",
    "en_papers",
    "campus_common",
    "custom",
    DIRECT_IP_GROUP_ID,
    DIRECT_CN_IPV6_GROUP_ID,
    REMOTE_APPS_GROUP_ID,
)


DEFAULT_USER_DIRECT_RULE_GROUPS_JSON = json.dumps(
    [gid for gid in DIRECT_RULE_GROUP_IDS if gid != REMOTE_APPS_GROUP_ID],
    separators=(",", ":"),
)


DEFAULT_GLOBAL_DIRECT_RULES: dict[str, object] = {
    "enabled_groups": ["custom"],
    "disabled_domains": [],
    "custom_entries": [],
}


DIRECT_RULE_PRESETS: dict[str, dict[str, object]] = {
    "cn_papers": {
        "id": "cn_papers",
        "name": "中文论文库",
        "mode_hint": "dual_stack",
        "domains": [
            {"domain": "cnki.net", "label": "中国知网"},
            {"domain": "wanfangdata.com.cn", "label": "万方数据"},
            {"domain": "cqvip.com", "label": "维普期刊"},
            {"domain": "chaoxing.com", "label": "超星发现"},
            {"domain": "duxiu.com", "label": "读秀学术"},
            {"domain": "nstl.gov.cn", "label": "国家科技图书文献中心"},
        ],
    },
    "en_papers": {
        "id": "en_papers",
        "name": "英文论文库",
        "mode_hint": "dual_stack",
        "domains": [
            {"domain": "ieee.org", "label": "IEEE Xplore"},
            {"domain": "sciencedirect.com", "label": "ScienceDirect"},
            {"domain": "elsevier.com", "label": "Elsevier"},
            {"domain": "springer.com", "label": "Springer"},
            {"domain": "springerlink.com", "label": "SpringerLink"},
            {"domain": "webofscience.com", "label": "Web of Science"},
            {"domain": "clarivate.com", "label": "Clarivate 科睿唯安"},
            {"domain": "acm.org", "label": "ACM Digital Library"},
            {"domain": "nature.com", "label": "Nature"},
            {"domain": "wiley.com", "label": "Wiley"},
            {"domain": "tandfonline.com", "label": "Taylor & Francis"},
            {"domain": "mdpi.com", "label": "MDPI"},
            {"domain": "acs.org", "label": "ACS 美国化学会"},
            {"domain": "aps.org", "label": "APS 美国物理学会"},
            {"domain": "iop.org", "label": "IOP 英国物理学会"},
            {"domain": "oxfordjournals.org", "label": "Oxford Journals"},
            {"domain": "oup.com", "label": "牛津大学出版社 OUP"},
            {"domain": "cambridge.org", "label": "剑桥大学出版社"},
            {"domain": "sagepub.com", "label": "SAGE Publications"},
            {"domain": "sciencedirectassets.com", "label": "ScienceDirect 静态资源"},
        ],
    },
    "campus_common": {
        "id": "campus_common",
        "name": "教育网 edu.cn",
        "mode_hint": "dual_stack",
        "domains": [
            {"domain": "edu.cn", "label": "全国高校及科研院所域名"},
        ],
    },
    "custom": {
        "id": "custom",
        "name": "自定义直连网站",
        "mode_hint": "mixed",
        "domains": [],
    },
    "direct_ips": {
        "id": "direct_ips",
        "name": "IP直连",
        "mode_hint": "dual_stack",
        "domains": [],
    },
    "cn_ipv6": {
        "id": "cn_ipv6",
        "name": "国内IPv6直连",
        "mode_hint": "pure_ipv6",
        "domains": [
            {"domain": "bilivideo.com", "label": "B站视频CDN"},
            {"domain": "hdslb.com", "label": "B站图片与静态CDN"},
            {"domain": "zhihu.com", "label": "知乎"},
            {"domain": "zhimg.com", "label": "知乎图片CDN"},
            {"domain": "taobao.com", "label": "淘宝"},
            {"domain": "tmall.com", "label": "天猫"},
            {"domain": "alicdn.com", "label": "阿里CDN"},
            {"domain": "jd.com", "label": "京东"},
            {"domain": "360buyimg.com", "label": "京东图片CDN"},
            {"domain": "weibo.com", "label": "微博"},
            {"domain": "sinaimg.cn", "label": "微博图床CDN"},
            {"domain": "163.com", "label": "网易 / 网易云音乐"},
            {"domain": "126.net", "label": "网易静态CDN"},
            {"domain": "douyin.com", "label": "抖音"},
            {"domain": "xiaohongshu.com", "label": "小红书"},
            {"domain": "iqiyi.com", "label": "爱奇艺"},
            {"domain": "youku.com", "label": "优酷"},
            {"domain": "byr.pt", "label": "北邮人PT"},
        ],
    },
    "remote_apps": {
        "id": "remote_apps",
        "name": "远控软件进程",
        "mode_hint": "dual_stack",
        "domains": [
            {"domain": "GameViewer.exe", "label": "UU远程客户端"},
            {"domain": "GameViewerServer.exe", "label": "UU远程服务"},
            {"domain": "Moonlight.exe", "label": "Moonlight串流"},
            {"domain": "Sunshine.exe", "label": "Sunshine串流"},
            {"domain": "ToDesk.exe", "label": "ToDesk远控"},
        ],
    },
}


CN_IPV6_PROBE_HOSTS: dict[str, str] = {
    "bilivideo.com": "upos-sz-mirrorcos.bilivideo.com",
    "hdslb.com": "i0.hdslb.com",
    "zhimg.com": "pic1.zhimg.com",
    "alicdn.com": "img.alicdn.com",
    "360buyimg.com": "img10.360buyimg.com",
    "sinaimg.cn": "wx1.sinaimg.cn",
    "126.net": "p1.music.126.net",
}


CN_IPV6_DOH_ECS = "202.118.1.1/24"


NEU_CAMPUS_BUILTIN_RULES: tuple[str, ...] = (
    "PROCESS-NAME,tailscaled.exe,DIRECT",
    "IP-CIDR,202.118.0.0/19,DIRECT,no-resolve",
    "IP-CIDR,202.199.0.0/20,DIRECT,no-resolve",
    "IP-CIDR,210.30.192.0/20,DIRECT,no-resolve",
    "IP-CIDR,219.216.64.0/18,DIRECT,no-resolve",
    "IP-CIDR,58.154.160.0/19,DIRECT,no-resolve",
    "IP-CIDR,58.154.192.0/18,DIRECT,no-resolve",
    "IP-CIDR,118.202.0.0/19,DIRECT,no-resolve",
    "IP-CIDR,118.202.32.0/20,DIRECT,no-resolve",
)


MULTI_PART_PUBLIC_SUFFIXES = frozenset({
    "edu.cn", "gov.cn", "com.cn", "net.cn", "org.cn", "ac.cn", "mil.cn",
    "co.uk", "ac.uk", "org.uk", "gov.uk",
    "co.jp", "ac.jp", "ne.jp", "or.jp", "go.jp",
    "com.hk", "edu.hk", "gov.hk", "org.hk",
    "com.tw", "edu.tw", "gov.tw", "org.tw",
    "com.au", "edu.au", "gov.au",
    "com.sg", "edu.sg",
    "co.kr", "ac.kr",
})


DOMAIN_LABEL_RE = re.compile(r"^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$")


def normalize_direct_domain(raw: object) -> str:
    """Extract and normalize an eTLD+1 root domain from a URL, rule line, or host."""
    if not isinstance(raw, str):
        raise ManagerError("域名必须是字符串。")
    text = raw.strip()
    if not text:
        raise ManagerError("域名不能为空。")
    if text.startswith("- "):
        text = text[2:].strip()
    upper = text.upper()
    if upper.startswith("DOMAIN-SUFFIX,") or upper.startswith("DOMAIN,"):
        parts = text.split(",", 2)
        text = parts[1].strip().strip("\"'") if len(parts) >= 2 else ""
    if not text:
        raise ManagerError(f"无效的域名或网址：{raw}")
    if "://" in text:
        parsed = urllib.parse.urlsplit(text)
    else:
        parsed = urllib.parse.urlsplit("http://" + text)
    host = (parsed.hostname or "").strip().lower().rstrip(".")
    if not host or len(host) > 253 or "." not in host or ":" in host:
        raise ManagerError(f"无效的域名或网址：{raw}")
    labels = host.split(".")
    if any(not rt.DOMAIN_LABEL_RE.fullmatch(label) for label in labels):
        raise ManagerError(f"无效的域名或网址：{raw}")
    if labels[-1].isdigit():
        raise ManagerError(f"仅支持域名，不支持 IP 地址：{raw}")
    if host in rt.MULTI_PART_PUBLIC_SUFFIXES:
        return host
    if len(labels) >= 3 and ".".join(labels[-2:]) in rt.MULTI_PART_PUBLIC_SUFFIXES:
        return ".".join(labels[-3:])
    return ".".join(labels[-2:])


def normalize_direct_ip(raw: object) -> str:
    """Normalize a single IPv4/IPv6 address, CIDR subnet, or Clash IP-CIDR(6) rule line."""
    if not isinstance(raw, str):
        raise ManagerError("IP或网段必须是字符串。")
    text = raw.strip()
    if not text:
        raise ManagerError("IP或网段不能为空。")
    if text.startswith("- "):
        text = text[2:].strip()
    upper = text.upper()
    if upper.startswith("IP-CIDR6,") or upper.startswith("IP-CIDR,"):
        parts = text.split(",", 2)
        text = parts[1].strip().strip("\"'") if len(parts) >= 2 else ""
    text = text.strip().strip("\"'")
    if text.startswith("["):
        end_bracket = text.find("]")
        if end_bracket > 1:
            suffix = text[end_bracket + 1:].strip()
            if suffix.startswith("/"):
                text = text[1:end_bracket] + suffix
            else:
                text = text[1:end_bracket]
    if not text:
        raise ManagerError(f"无效的IP地址或CIDR网段：{raw}")
    try:
        network = ipaddress.ip_network(text, strict=False)
    except ValueError as exc:
        raise ManagerError(f"无效的IP地址或CIDR网段：{raw}") from exc
    if network.prefixlen == 0:
        raise ManagerError("禁止添加0.0.0.0/0或::/0全网段规则，否则会导致全部流量直连。")
    return str(network)


PROCESS_NAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._\-]{0,127}$")


def normalize_process_name(raw: object) -> str:
    """Normalize a Clash PROCESS-NAME rule value safely."""
    if not isinstance(raw, str):
        raise ManagerError("进程名必须是字符串。")
    text = raw.strip()
    if text.startswith("- "):
        text = text[2:].strip()
    upper = text.upper()
    if upper.startswith("PROCESS-NAME,"):
        parts = text.split(",", 2)
        text = parts[1].strip().strip("\"'") if len(parts) >= 2 else ""
    text = text.strip().strip("\"'")
    if not text or not rt.PROCESS_NAME_RE.fullmatch(text):
        raise ManagerError(f"无效的进程名：{raw}")
    return text


def normalize_direct_rule_value(group: str, raw: object) -> str:
    if group == rt.DIRECT_IP_GROUP_ID:
        return rt.normalize_direct_ip(raw)
    if group == rt.REMOTE_APPS_GROUP_ID:
        return rt.normalize_process_name(raw)
    return rt.normalize_direct_domain(raw)


def normalize_direct_entry_mode(group: str, raw: object) -> str:
    if group == rt.DIRECT_CN_IPV6_GROUP_ID:
        return "pure_ipv6"
    if isinstance(raw, str) and raw.strip() in {"pure_ipv6", "dual_stack"}:
        if group == "custom":
            return raw.strip()
    return "dual_stack"


def format_direct_ip_rule(cidr: str, *, with_target: bool = True) -> str:
    rule_type = "IP-CIDR6" if ":" in cidr else "IP-CIDR"
    if with_target:
        return f"{rule_type},{cidr},DIRECT,no-resolve"
    return f"{rule_type},{cidr},no-resolve"


def parse_user_direct_rule_groups(raw: object) -> list[str]:
    if isinstance(raw, list):
        items = raw
    elif isinstance(raw, str):
        try:
            parsed = json.loads(raw)
        except json.JSONDecodeError:
            return []
        if not isinstance(parsed, list):
            return []
        items = parsed
    else:
        return []
    allowed = {item for item in items if isinstance(item, str) and item in rt.DIRECT_RULE_GROUP_IDS}
    return [gid for gid in rt.DIRECT_RULE_GROUP_IDS if gid in allowed]


def validate_direct_rule_groups_input(groups: object) -> list[str]:
    if not isinstance(groups, list):
        raise ManagerError("groups 必须是分组 ID 数组。")
    seen: set[str] = set()
    for item in groups:
        if not isinstance(item, str) or item not in rt.DIRECT_RULE_GROUP_IDS:
            raise ManagerError(f"无效的直连规则分组：{item}")
        seen.add(item)
    return [gid for gid in rt.DIRECT_RULE_GROUP_IDS if gid in seen]


def load_direct_rules_config(conn: sqlite3.Connection) -> dict[str, object]:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.DIRECT_RULES_META_KEY,)
    ).fetchone()
    raw: dict[str, object] = {}
    if row is not None:
        try:
            parsed = json.loads(row["value"])
            if isinstance(parsed, dict):
                raw = parsed
        except json.JSONDecodeError:
            raw = {}
    raw_enabled = raw.get("enabled_groups", rt.DEFAULT_GLOBAL_DIRECT_RULES["enabled_groups"])
    if isinstance(raw_enabled, list):
        enabled_set = {g for g in raw_enabled if isinstance(g, str) and g in rt.DIRECT_RULE_GROUP_IDS}
        enabled_groups = [gid for gid in rt.DIRECT_RULE_GROUP_IDS if gid in enabled_set]
    else:
        enabled_groups = ["custom"]
    raw_disabled = raw.get("disabled_domains", [])
    disabled_domains: list[str] = []
    remote_preset_map = {
        str(item["domain"]).lower(): str(item["domain"])
        for item in rt.DIRECT_RULE_PRESETS.get(rt.REMOTE_APPS_GROUP_ID, {}).get("domains", [])
    }
    if isinstance(raw_disabled, list):
        seen_disabled: set[str] = set()
        for item in raw_disabled:
            if isinstance(item, str):
                stripped = item.strip()
                if not stripped:
                    continue
                if stripped.lower() in remote_preset_map:
                    dom = remote_preset_map[stripped.lower()]
                else:
                    try:
                        dom = rt.normalize_process_name(stripped) if rt.PROCESS_NAME_RE.fullmatch(stripped) and "." not in stripped else rt.normalize_direct_domain(stripped)
                    except ManagerError:
                        try:
                            dom = rt.normalize_process_name(stripped)
                        except ManagerError:
                            continue
                if dom not in seen_disabled:
                    seen_disabled.add(dom)
                    disabled_domains.append(dom)
        disabled_domains.sort()
    raw_custom = raw.get("custom_entries", [])
    custom_entries: list[dict[str, object]] = []
    if isinstance(raw_custom, list):
        seen_pairs: set[tuple[str, str]] = set()
        for entry in raw_custom:
            if not isinstance(entry, dict):
                continue
            group = entry.get("group")
            if not isinstance(group, str) or group not in rt.DIRECT_RULE_GROUP_IDS:
                continue
            try:
                domain = rt.normalize_direct_rule_value(group, entry.get("domain"))
            except ManagerError:
                continue
            pair = (group, domain)
            if pair in seen_pairs:
                continue
            seen_pairs.add(pair)
            label = entry.get("label", "")
            label_str = label.strip()[:rt.MAX_NOTE_LENGTH] if isinstance(label, str) else ""
            enabled_val = entry.get("enabled", True)
            entry_mode = rt.normalize_direct_entry_mode(group, entry.get("mode"))
            custom_entries.append({
                "group": group,
                "domain": domain,
                "label": label_str,
                "enabled": bool(enabled_val),
                "mode": entry_mode,
            })
    return {
        "enabled_groups": enabled_groups,
        "disabled_domains": disabled_domains,
        "custom_entries": custom_entries,
    }


DIRECT_CHECK_MAX_DOMAINS = 150


def _is_public_ip(ip_str: str) -> bool:
    try:
        ip_obj = ipaddress.ip_address(ip_str)
    except ValueError:
        return False
    if isinstance(ip_obj, ipaddress.IPv6Address) and ip_obj.ipv4_mapped is not None:
        ip_obj = ip_obj.ipv4_mapped
    return bool(
        ip_obj.is_global
        and not (
            ip_obj.is_private
            or ip_obj.is_loopback
            or ip_obj.is_link_local
            or ip_obj.is_multicast
            or ip_obj.is_reserved
            or ip_obj.is_unspecified
        )
    )


_SHARED_SSL_CTX_LOCK = threading.Lock()
_SHARED_SSL_CTX: ssl.SSLContext | None = None
_DOH_MAX_BYTES = 65536


def _get_shared_ssl_ctx() -> ssl.SSLContext:
    global _SHARED_SSL_CTX
    with _SHARED_SSL_CTX_LOCK:
        if _SHARED_SSL_CTX is None:
            _SHARED_SSL_CTX = ssl.create_default_context()
        return _SHARED_SSL_CTX


class _NoRedirectHandler(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise urllib.error.HTTPError(req.full_url, code, "Redirect blocked", headers, fp)


def _probe_host_tcp_tls(
    host: str, timeout: float = 2.5, *, ipv6_only: bool = False
) -> tuple[bool, int | None, str]:
    family_filter = socket.AF_INET6 if ipv6_only else socket.AF_UNSPEC
    try:
        addr_infos = socket.getaddrinfo(
            host, None, family=family_filter, proto=socket.IPPROTO_TCP
        )
    except (socket.gaierror, OSError):
        return False, None, "无IPv6(AAAA)记录" if ipv6_only else "DNS 解析失败"

    targets: list[tuple[int, str]] = []
    seen_ips: set[str] = set()
    for family, _socktype, _proto, _canon, sockaddr in addr_infos:
        if ipv6_only and family != socket.AF_INET6:
            continue
        ip_str = sockaddr[0]
        if ip_str in seen_ips:
            continue
        seen_ips.add(ip_str)
        if rt._is_public_ip(ip_str):
            targets.append((family, ip_str))

    if not targets:
        return False, None, "无公网IPv6地址" if ipv6_only else "已拦截非公网 IP"

    ssl_ctx = _get_shared_ssl_ctx()
    last_err = "连接超时或被拒绝"
    for port, use_tls in ((443, True), (80, False)):
        for family, ip_str in targets[:2]:
            sock: socket.socket | None = None
            t0 = time.monotonic()
            try:
                sock = socket.socket(family, socket.SOCK_STREAM)
                sock.settimeout(timeout)
                sock.connect((ip_str, port))
                if use_tls:
                    with ssl_ctx.wrap_socket(sock, server_hostname=host) as tls_sock:
                        tls_sock.getpeercert(binary_form=True)
                elapsed_ms = max(1, int((time.monotonic() - t0) * 1000))
                return True, elapsed_ms, ""
            except ssl.SSLError:
                # TLS reached the peer server even if cert differs on apex domain
                elapsed_ms = max(1, int((time.monotonic() - t0) * 1000))
                return True, elapsed_ms, "证书异常但可连通"
            except OSError:
                last_err = "连接超时或被拒绝"
            finally:
                if sock is not None:
                    try:
                        sock.close()
                    except OSError:
                        pass
    return False, None, last_err


def _probe_cn_ipv6_doh(host: str, timeout: float = 3.0) -> tuple[bool, int | None, str]:
    """Query AliDNS DoH with CERNET ECS to check real China/campus AAAA availability."""
    url = (
        f"https://dns.alidns.com/resolve?name={urllib.parse.quote(host)}"
        f"&type=28&edns_client_subnet={urllib.parse.quote(rt.CN_IPV6_DOH_ECS)}"
    )
    t0 = time.monotonic()
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "sb-user/1.1"})
        opener = urllib.request.build_opener(_NoRedirectHandler())
        with opener.open(req, timeout=timeout) as resp:
            raw_body = resp.read(_DOH_MAX_BYTES + 1)
            if len(raw_body) > _DOH_MAX_BYTES:
                return False, None, "DoH响应超出限制"
            data = json.loads(raw_body.decode("utf-8"))
        elapsed_ms = max(1, int((time.monotonic() - t0) * 1000))
        answers = data.get("Answer") if isinstance(data, dict) else None
        v6_ips = [
            str(a.get("data", "")).strip()
            for a in (answers or [])
            if isinstance(a, dict)
            and a.get("type") == 28
            and rt._is_public_ip(str(a.get("data", "")).strip())
        ]
        if v6_ips:
            return True, elapsed_ms, f"教育网IPv6可用 ({v6_ips[0]})"
        return False, None, "教育网无IPv6(AAAA)记录"
    except Exception:
        return rt._probe_host_tcp_tls(host, timeout=timeout, ipv6_only=True)


def check_direct_domain(
    domain: str, timeout: float = 2.5, *, ipv6_only: bool = False
) -> dict[str, object]:
    normalized = rt.normalize_direct_domain(domain)
    if normalized in rt.MULTI_PART_PUBLIC_SUFFIXES:
        return {
            "domain": normalized,
            "ok": True,
            "latency_ms": None,
            "status": "suffix",
            "message": "公共后缀规则",
        }
    if ipv6_only:
        probe_host = rt.CN_IPV6_PROBE_HOSTS.get(normalized)
        candidates = [probe_host] if probe_host else [normalized]
        if not probe_host and not normalized.startswith("www."):
            candidates.append(f"www.{normalized}")
        last_err = "教育网无IPv6(AAAA)记录"
        for cand in candidates:
            ok_v6, lat_v6, msg_v6 = rt._probe_cn_ipv6_doh(cand, timeout=max(timeout, 3.0))
            if ok_v6:
                return {
                    "domain": normalized,
                    "ok": True,
                    "latency_ms": lat_v6,
                    "status": "ok",
                    "message": msg_v6,
                }
            last_err = msg_v6 or last_err
        return {
            "domain": normalized,
            "ok": False,
            "latency_ms": None,
            "status": "fail",
            "message": last_err,
        }
    ok, latency_ms, err = rt._probe_host_tcp_tls(normalized, timeout=timeout)
    if ok:
        return {
            "domain": normalized,
            "ok": True,
            "latency_ms": latency_ms,
            "status": "ok",
            "message": "",
        }
    if not normalized.startswith("www."):
        ok2, latency2, err2 = rt._probe_host_tcp_tls(f"www.{normalized}", timeout=timeout)
        if ok2:
            return {
                "domain": normalized,
                "ok": True,
                "latency_ms": latency2,
                "status": "ok",
                "message": "",
            }
        err = err2 or err
    return {
        "domain": normalized,
        "ok": False,
        "latency_ms": None,
        "status": "fail",
        "message": err or "无法连接",
    }


def check_direct_domains(
    domains: list[str], timeout: float = 2.5, *, ipv6_only: bool = False
) -> dict[str, object]:
    unique_domains: list[str] = []
    seen: set[str] = set()
    for raw in domains:
        if not isinstance(raw, str) or not raw.strip():
            continue
        try:
            d = rt.normalize_direct_domain(raw)
        except ManagerError:
            continue
        if d not in seen:
            seen.add(d)
            unique_domains.append(d)
    if not unique_domains:
        raise WebRequestError(400, "请至少提供一个合法域名。")
    if len(unique_domains) > rt.DIRECT_CHECK_MAX_DOMAINS:
        raise WebRequestError(400, f"单次最多检测 {rt.DIRECT_CHECK_MAX_DOMAINS} 个域名。")

    results_map: dict[str, dict[str, object]] = {}
    workers = min(10, len(unique_domains))
    with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as pool:
        futures = {
            pool.submit(rt.check_direct_domain, d, timeout, ipv6_only=ipv6_only): d
            for d in unique_domains
        }
        for fut in concurrent.futures.as_completed(futures):
            d = futures[fut]
            try:
                results_map[d] = fut.result()
            except Exception:
                results_map[d] = {
                    "domain": d,
                    "ok": False,
                    "latency_ms": None,
                    "status": "fail",
                    "message": "检测异常",
                }

    ordered = [results_map[d] for d in unique_domains]
    ok_count = sum(1 for item in ordered if item["ok"])
    fail_count = len(ordered) - ok_count
    latencies = [int(item["latency_ms"]) for item in ordered if isinstance(item.get("latency_ms"), int)]
    avg_latency = int(round(sum(latencies) / len(latencies))) if latencies else None
    return {
        "results": ordered,
        "summary": {
            "total": len(ordered),
            "ok": ok_count,
            "fail": fail_count,
            "avg_latency_ms": avg_latency,
        },
    }


def direct_rules_api_payload(conn: sqlite3.Connection) -> dict[str, object]:
    cfg = rt.load_direct_rules_config(conn)
    return {
        "presets": copy.deepcopy(rt.DIRECT_RULE_PRESETS),
        "enabled_groups": cfg["enabled_groups"],
        "disabled_domains": cfg["disabled_domains"],
        "custom_entries": cfg["custom_entries"],
        "all_groups": list(rt.DIRECT_RULE_GROUP_IDS),
    }


def save_direct_rules_config(
    conn: sqlite3.Connection, data: dict[str, object]
) -> dict[str, object]:
    enabled_groups = rt.validate_direct_rule_groups_input(data.get("enabled_groups", []))
    raw_disabled = data.get("disabled_domains", [])
    if not isinstance(raw_disabled, list):
        raise ManagerError("disabled_domains 必须是域名数组。")
    disabled_set: set[str] = set()
    remote_preset_map = {
        str(item["domain"]).lower(): str(item["domain"])
        for item in rt.DIRECT_RULE_PRESETS.get(rt.REMOTE_APPS_GROUP_ID, {}).get("domains", [])
    }
    for item in raw_disabled:
        if isinstance(item, str) and item.strip().lower() in remote_preset_map:
            disabled_set.add(remote_preset_map[item.strip().lower()])
        elif isinstance(item, str) and rt.PROCESS_NAME_RE.fullmatch(item.strip()) and item.strip().lower().endswith(".exe"):
            disabled_set.add(rt.normalize_process_name(item))
        else:
            disabled_set.add(rt.normalize_direct_domain(item))
    disabled_domains = sorted(disabled_set)

    raw_custom = data.get("custom_entries", [])
    if not isinstance(raw_custom, list):
        raise ManagerError("custom_entries 必须是条目数组。")
    custom_entries: list[dict[str, object]] = []
    seen_pairs: set[tuple[str, str]] = set()
    for entry in raw_custom:
        if not isinstance(entry, dict):
            raise ManagerError("custom_entries 中的每一项必须是对象。")
        group = entry.get("group")
        if not isinstance(group, str) or group not in rt.DIRECT_RULE_GROUP_IDS:
            raise ManagerError(f"无效的直连规则分组：{group}")
        domain = rt.normalize_direct_rule_value(group, entry.get("domain"))
        label = rt.parse_note(entry.get("label", ""))
        enabled_val = entry.get("enabled", True)
        if not isinstance(enabled_val, bool):
            raise ManagerError("custom_entries[].enabled 必须是布尔值。")
        raw_mode = entry.get("mode")
        if raw_mode is not None and (not isinstance(raw_mode, str) or raw_mode.strip() not in {"dual_stack", "pure_ipv6"}):
            raise ManagerError("custom_entries[].mode 必须是 dual_stack 或 pure_ipv6。")
        entry_mode = rt.normalize_direct_entry_mode(group, raw_mode)
        pair = (group, domain)
        if pair in seen_pairs:
            continue
        seen_pairs.add(pair)
        custom_entries.append({
            "group": group,
            "domain": domain,
            "label": label,
            "enabled": enabled_val,
            "mode": entry_mode,
        })
    normalized = {
        "enabled_groups": enabled_groups,
        "disabled_domains": disabled_domains,
        "custom_entries": custom_entries,
    }
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (
            rt.DIRECT_RULES_META_KEY,
            json.dumps(normalized, ensure_ascii=False, separators=(",", ":")),
        ),
    )
    conn.commit()
    return rt.direct_rules_api_payload(conn)


def user_effective_direct_domains(
    conn: sqlite3.Connection,
    row: sqlite3.Row,
    cfg: dict[str, object] | None = None,
) -> list[str]:
    config = rt.load_direct_rules_config(conn) if cfg is None else cfg
    global_enabled = set(config["enabled_groups"])
    user_groups_raw = (
        row["direct_rule_groups"]
        if "direct_rule_groups" in row.keys()
        else rt.DEFAULT_USER_DIRECT_RULE_GROUPS_JSON
    )
    user_enabled = set(rt.parse_user_direct_rule_groups(user_groups_raw))
    active_groups = global_enabled & user_enabled
    disabled_domains = set(config["disabled_domains"])
    domains: set[str] = set()
    for gid in active_groups:
        if gid in (rt.DIRECT_IP_GROUP_ID, rt.DIRECT_CN_IPV6_GROUP_ID, rt.REMOTE_APPS_GROUP_ID):
            continue
        preset = rt.DIRECT_RULE_PRESETS.get(gid)
        if not preset:
            continue
        for item in preset["domains"]:
            dom = item["domain"]
            if dom not in disabled_domains:
                domains.add(dom)
    for entry in config["custom_entries"]:
        if (
            entry["enabled"]
            and entry["group"] in active_groups
            and entry["group"] not in (rt.DIRECT_IP_GROUP_ID, rt.DIRECT_CN_IPV6_GROUP_ID, rt.REMOTE_APPS_GROUP_ID)
            and entry.get("mode", "dual_stack") != "pure_ipv6"
        ):
            domains.add(entry["domain"])
    return sorted(domains)


def user_effective_process_rules(
    conn: sqlite3.Connection,
    row: sqlite3.Row,
    cfg: dict[str, object] | None = None,
) -> list[str]:
    config = rt.load_direct_rules_config(conn) if cfg is None else cfg
    global_enabled = set(config["enabled_groups"])
    if rt.REMOTE_APPS_GROUP_ID not in global_enabled:
        return []
    user_groups_raw = (
        row["direct_rule_groups"]
        if "direct_rule_groups" in row.keys()
        else rt.DEFAULT_USER_DIRECT_RULE_GROUPS_JSON
    )
    user_enabled = set(rt.parse_user_direct_rule_groups(user_groups_raw))
    if rt.REMOTE_APPS_GROUP_ID not in user_enabled:
        return []
    disabled_raw = set(config["disabled_domains"])
    procs: set[str] = set()
    preset = rt.DIRECT_RULE_PRESETS.get(rt.REMOTE_APPS_GROUP_ID)
    if preset:
        for item in preset["domains"]:
            proc = item["domain"]
            if proc not in disabled_raw and proc.lower() not in {d.lower() for d in disabled_raw}:
                procs.add(proc)
    for entry in config["custom_entries"]:
        if entry["enabled"] and entry["group"] == rt.REMOTE_APPS_GROUP_ID:
            procs.add(entry["domain"])
    return sorted(procs)


def user_effective_cn_ipv6_domains(
    conn: sqlite3.Connection,
    row: sqlite3.Row,
    cfg: dict[str, object] | None = None,
) -> list[str]:
    config = rt.load_direct_rules_config(conn) if cfg is None else cfg
    global_enabled = set(config["enabled_groups"])
    user_groups_raw = (
        row["direct_rule_groups"]
        if "direct_rule_groups" in row.keys()
        else rt.DEFAULT_USER_DIRECT_RULE_GROUPS_JSON
    )
    user_enabled = set(rt.parse_user_direct_rule_groups(user_groups_raw))
    active_groups = global_enabled & user_enabled
    disabled_domains = set(config["disabled_domains"])
    domains: set[str] = set()
    if rt.DIRECT_CN_IPV6_GROUP_ID in active_groups:
        preset = rt.DIRECT_RULE_PRESETS.get(rt.DIRECT_CN_IPV6_GROUP_ID)
        if preset:
            for item in preset["domains"]:
                dom = item["domain"]
                if dom not in disabled_domains:
                    domains.add(dom)
        for entry in config["custom_entries"]:
            if entry["enabled"] and entry["group"] == rt.DIRECT_CN_IPV6_GROUP_ID:
                domains.add(entry["domain"])
    if "custom" in active_groups:
        for entry in config["custom_entries"]:
            if (
                entry["enabled"]
                and entry["group"] == "custom"
                and entry.get("mode") == "pure_ipv6"
            ):
                domains.add(entry["domain"])
    return sorted(domains)


def user_effective_direct_ips(
    conn: sqlite3.Connection,
    row: sqlite3.Row,
    cfg: dict[str, object] | None = None,
) -> list[str]:
    config = rt.load_direct_rules_config(conn) if cfg is None else cfg
    global_enabled = set(config["enabled_groups"])
    if rt.DIRECT_IP_GROUP_ID not in global_enabled:
        return []
    user_groups_raw = (
        row["direct_rule_groups"]
        if "direct_rule_groups" in row.keys()
        else rt.DEFAULT_USER_DIRECT_RULE_GROUPS_JSON
    )
    user_enabled = set(rt.parse_user_direct_rule_groups(user_groups_raw))
    if rt.DIRECT_IP_GROUP_ID not in user_enabled:
        return []
    ips: set[str] = set()
    for entry in config["custom_entries"]:
        if entry["enabled"] and entry["group"] == rt.DIRECT_IP_GROUP_ID:
            ips.add(entry["domain"])
    return sorted(ips)


def render_user_direct_rules_yaml(conn: sqlite3.Connection, row: sqlite3.Row) -> str:
    cfg = rt.load_direct_rules_config(conn)
    domains = rt.user_effective_direct_domains(conn, row, cfg)
    ips = rt.user_effective_direct_ips(conn, row, cfg)
    procs = rt.user_effective_process_rules(conn, row, cfg)
    lines = [f"  - DOMAIN-SUFFIX,{d}" for d in domains]
    lines.extend(f"  - {rt.format_direct_ip_rule(cidr, with_target=False)}" for cidr in ips)
    lines.extend(f"  - PROCESS-NAME,{p}" for p in procs)
    if not lines:
        return "payload: []\n"
    return "payload:\n" + "\n".join(lines) + "\n"


def render_user_night_cn_rules_yaml(
    conn: sqlite3.Connection, row: sqlite3.Row, *, now: dt.datetime | None = None
) -> str:
    if "campus" in rt.user_allowed_modes(row) and rt.is_night_free_active_now(conn, now=now):
        return "payload:\n  - GEOSITE,cn\n  - GEOIP,CN\n"
    return "payload: []\n"


def render_user_auto_pool_proxies_yaml(
    conn: sqlite3.Connection, row: sqlite3.Row, *, now: dt.datetime | None = None
) -> str:
    proxies_file = rt.USERS_DIR / row["token"] / "proxies"
    if proxies_file.is_file():
        raw_lines = [
            line
            for line in proxies_file.read_text(encoding="utf-8").splitlines()
            if line.lstrip().startswith("- ")
        ]
    else:
        raw_lines = rt.user_proxy_lines(row, rt.all_users(conn))
    if not raw_lines:
        return "proxies: []\n"
    if "campus" in rt.user_allowed_modes(row) and rt.is_night_free_active_now(conn, now=now):
        chosen = raw_lines
    else:
        v6_lines = [
            line for line in raw_lines if ":" in (rt.extract_proxy_server_ip(line) or "")
        ]
        # Fail closed in daytime campus mode: never leak IPv4 proxy nodes when no IPv6 node exists.
        chosen = v6_lines
    if not chosen:
        return "proxies: []\n"
    return "proxies:\n" + "\n".join(chosen) + "\n"

__all__ = ['DIRECT_RULES_META_KEY', 'DIRECT_IP_GROUP_ID', 'DIRECT_CN_IPV6_GROUP_ID', 'REMOTE_APPS_GROUP_ID', 'DIRECT_RULE_GROUP_IDS', 'DEFAULT_USER_DIRECT_RULE_GROUPS_JSON', 'DEFAULT_GLOBAL_DIRECT_RULES', 'DIRECT_RULE_PRESETS', 'CN_IPV6_PROBE_HOSTS', 'CN_IPV6_DOH_ECS', 'NEU_CAMPUS_BUILTIN_RULES', 'MULTI_PART_PUBLIC_SUFFIXES', 'DOMAIN_LABEL_RE', 'PROCESS_NAME_RE', 'DIRECT_CHECK_MAX_DOMAINS', 'normalize_direct_domain', 'normalize_direct_ip', 'normalize_process_name', 'normalize_direct_rule_value', 'normalize_direct_entry_mode', 'format_direct_ip_rule', 'parse_user_direct_rule_groups', 'validate_direct_rule_groups_input', 'load_direct_rules_config', '_is_public_ip', '_probe_host_tcp_tls', '_probe_cn_ipv6_doh', 'check_direct_domain', 'check_direct_domains', 'direct_rules_api_payload', 'save_direct_rules_config', 'user_effective_direct_domains', 'user_effective_process_rules', 'user_effective_cn_ipv6_domains', 'user_effective_direct_ips', 'render_user_direct_rules_yaml', 'render_user_night_cn_rules_yaml', 'render_user_auto_pool_proxies_yaml']

_runtime.register_module('rules', sys.modules[__name__], __all__)
