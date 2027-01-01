#!/usr/bin/env python3
"""panel.netops — modular component extracted from sb-user.py."""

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

from . import _runtime, db as _db_mod, telemetry
from ._runtime import rt
from .db import ManagerError, WebRequestError

PORT_MIN = 30000


PORT_MAX = 39999


TUIC_PORT_MIN = 40000


TUIC_PORT_MAX = 49999


# Phase 2 extension slot: TCP / VLESS Reality port range
TCP_REALITY_PORT_MIN = 20000


TCP_REALITY_PORT_MAX = 29999


COUNTER_IN = "SBU_IN"


COUNTER_OUT = "SBU_OUT"


COUNTER_PREFIX = "SBU"


FIREWALL_ALLOW_CHAIN = "SB_USER_ALLOW"


TC_MANGLE_CHAIN = "SBU_TC"


TC_MARK_BASE = 10000


BT_BLOCK_ROUTE_CONF_NAME = "05_sbuser_bt_block_route.json"


OUTBOUND_ROUTES_CONF_NAME = "35_sbuser_outbound_routes.json"


MANAGED_CONF_GLOBS = (
    "30_sbuser_*_hysteria2_inbounds.json",
    "31_sbuser_*_tuic_inbounds.json",
    OUTBOUND_ROUTES_CONF_NAME,
)


# Phase 2 extension slot: callables (conn, row) -> list[tuple[Path, dict, str]]
EXTRA_INBOUND_BUILDERS: list[object] = []


STACK_WINDOW_SECONDS = 60.0


_last_family_counters: dict[int, dict[str, int]] = {}


_last_family_ok: set[str] | None = None


_stack_prev_counters: dict[int, dict[str, int]] = {}
_stack_window: dict[int, list[tuple[float, int, int]]] = {}
_last_access_stack: dict[int, str] = {}
telemetry.state.bind_access_stack_dicts(_stack_prev_counters, _stack_window, _last_access_stack)


def find_base_hy2_config() -> tuple[Path, dict]:
    preferred = rt.CONF_DIR / "12_hysteria2_inbounds.json"
    candidates = [preferred] if preferred.exists() else []
    candidates.extend(
        p for p in sorted(rt.CONF_DIR.glob("*hysteria2_inbounds.json"))
        if p != preferred and not p.name.startswith("30_sbuser_")
    )
    for path in candidates:
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
            inbound = data.get("inbounds", [])[0]
            if inbound.get("type") == "hysteria2":
                return path, inbound
        except (OSError, json.JSONDecodeError, IndexError, TypeError):
            continue
    raise ManagerError("未找到基础 Hysteria2 入站配置，请先用主脚本安装 Hysteria2。")


def find_base_tuic_config() -> tuple[Path, dict] | None:
    preferred = rt.CONF_DIR / "13_tuic_inbounds.json"
    candidates = [preferred] if preferred.exists() else []
    candidates.extend(
        p for p in sorted(rt.CONF_DIR.glob("*tuic_inbounds.json"))
        if p != preferred and not p.name.startswith("31_sbuser_")
    )
    for path in candidates:
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
            inbound = data.get("inbounds", [])[0]
            if inbound.get("type") == "tuic":
                return path, inbound
        except (OSError, json.JSONDecodeError, IndexError, TypeError):
            continue
    return None


def render_inbounds(conn: sqlite3.Connection) -> None:
    _, base = rt.find_base_hy2_config()
    tuic_base_result = rt.find_base_tuic_config()
    tuic_base = tuic_base_result[1] if tuic_base_result is not None else None
    expected: set[Path] = set()
    custom_outbounds: list[dict[str, object]] = []
    custom_route_rules: list[dict[str, object]] = []
    for row in rt.active_users(conn):
        hy2_tag = f"sb-user-{row['id']}-{row['username']}"
        inbound = copy.deepcopy(base)
        inbound["tag"] = hy2_tag
        # The base inbound is kept on loopback as an internal template in
        # strict mode.  Managed users must explicitly listen on the public
        # dual-stack address; omitting `listen` makes sing-box use loopback.
        inbound["listen"] = "::"
        inbound["listen_port"] = row["port"]
        inbound["users"] = [{"name": row["username"], "password": row["password"]}]
        inbound.pop("realm", None)
        # Hysteria2 server bandwidth direction:
        # server up_mbps caps client download; server down_mbps caps client upload.
        # Admin always enjoys unlimited speed and unrestricted IPs.
        user_down = 0 if row["is_admin"] else (int(row["down_mbps"]) if "down_mbps" in row.keys() else 0)
        user_up = 0 if row["is_admin"] else (int(row["up_mbps"]) if "up_mbps" in row.keys() else 0)
        if user_down > 0 or user_up > 0:
            inbound["ignore_client_bandwidth"] = False
            if user_down > 0:
                inbound["up_mbps"] = user_down
            else:
                inbound.pop("up_mbps", None)
            if user_up > 0:
                inbound["down_mbps"] = user_up
            else:
                inbound.pop("down_mbps", None)
        else:
            inbound.pop("up_mbps", None)
            inbound.pop("down_mbps", None)
        target = rt.CONF_DIR / f"30_sbuser_{row['id']}_hysteria2_inbounds.json"
        expected.add(target)
        _write_json_if_changed(target, {"inbounds": [inbound]})
        inbound_tags = [hy2_tag]
        if tuic_base is not None:
            tuic_tag = f"sb-user-tuic-{row['id']}-{row['username']}"
            tuic_inbound = copy.deepcopy(tuic_base)
            tuic_inbound["tag"] = tuic_tag
            tuic_inbound["listen"] = "::"
            tuic_inbound["listen_port"] = row["tuic_port"]
            tuic_inbound["users"] = [{
                "name": row["username"],
                "uuid": rt.tuic_uuid(row),
                "password": row["password"],
            }]
            tuic_target = rt.CONF_DIR / f"31_sbuser_{row['id']}_tuic_inbounds.json"
            expected.add(tuic_target)
            _write_json_if_changed(tuic_target, {"inbounds": [tuic_inbound]})
            inbound_tags.append(tuic_tag)
        assigned_ips = (
            []
            if row["is_admin"]
            else rt.parse_user_assigned_ips(
                row["assigned_ips"] if "assigned_ips" in row.keys() else "[]"
            )
        )
        if assigned_ips:
            v4_bind = next((ip for ip in assigned_ips if ipaddress.ip_address(ip).version == 4), None)
            v6_bind = next((ip for ip in assigned_ips if ipaddress.ip_address(ip).version == 6), None)
            if v4_bind or v6_bind:
                out_tag = f"sb-out-{row['id']}-{row['username']}"
                out_obj: dict[str, object] = {"type": "direct", "tag": out_tag}
                if v4_bind:
                    out_obj["inet4_bind_address"] = v4_bind
                if v6_bind:
                    out_obj["inet6_bind_address"] = v6_bind
                custom_outbounds.append(out_obj)
                custom_route_rules.append({"inbound": inbound_tags, "outbound": out_tag})
        for builder in EXTRA_INBOUND_BUILDERS:
            for extra_path, extra_payload, extra_tag in builder(conn, row):
                expected.add(extra_path)
                rt.atomic_write(
                    extra_path,
                    json.dumps(extra_payload, ensure_ascii=False, indent=2) + "\n",
                )
                if extra_tag:
                    inbound_tags.append(extra_tag)
    ensure_bt_block_route()
    out_routes_path = rt.CONF_DIR / rt.OUTBOUND_ROUTES_CONF_NAME
    if custom_outbounds:
        expected.add(out_routes_path)
        rt.atomic_write(
            out_routes_path,
            json.dumps(
                {"outbounds": custom_outbounds, "route": {"rules": custom_route_rules}},
                ensure_ascii=False,
                indent=2,
            )
            + "\n",
        )
    else:
        out_routes_path.unlink(missing_ok=True)
    for pattern in rt.MANAGED_CONF_GLOBS:
        for path in rt.CONF_DIR.glob(pattern):
            if path not in expected:
                path.unlink(missing_ok=True)


def lock_base_inbound(protocol: str) -> None:
    """Make an original protocol inbound an internal-only template.

    This invalidates cached legacy public nodes: user-specific inbounds are
    the only managed protocol endpoints reachable from the Internet.
    """
    if protocol == "hysteria2":
        path, inbound = rt.find_base_hy2_config()
    else:
        result = rt.find_base_tuic_config()
        if result is None:
            return
        path, inbound = result
    if inbound.get("listen") == "127.0.0.1":
        return
    data = json.loads(path.read_text(encoding="utf-8"))
    for candidate in data.get("inbounds", []):
        if candidate.get("type") == protocol and candidate.get("tag") == inbound.get("tag"):
            candidate["listen"] = "127.0.0.1"
            rt.atomic_write(path, json.dumps(data, ensure_ascii=False, indent=2) + "\n")
            return
    raise ManagerError(f"无法锁定基础 {protocol} 入站：{path}")


def lock_base_hy2_inbound() -> None:
    rt.lock_base_inbound("hysteria2")


def lock_base_tuic_inbound() -> None:
    rt.lock_base_inbound("tuic")


def is_port_available(port: int) -> bool:
    with socket.socket(socket.AF_INET6, socket.SOCK_DGRAM) as sock:
        try:
            sock.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 0)
            sock.bind(("::", port))
            return True
        except OSError:
            return False


def allocate_port(conn: sqlite3.Connection) -> int:
    used = {
        value
        for row in conn.execute("SELECT port,tuic_port FROM users")
        for value in row
        if value
    }
    for port in range(rt.PORT_MIN, rt.PORT_MAX + 1):
        if port not in used and rt.is_port_available(port):
            return port
    raise ManagerError(f"{rt.PORT_MIN}-{rt.PORT_MAX} 范围内没有可用 UDP 端口。")


def allocate_tuic_port(conn: sqlite3.Connection) -> int:
    used = {
        value
        for row in conn.execute("SELECT port,tuic_port FROM users")
        for value in row
        if value
    }
    for port in range(rt.TUIC_PORT_MIN, rt.TUIC_PORT_MAX + 1):
        if port not in used and rt.is_port_available(port):
            return port
    raise ManagerError(f"{rt.TUIC_PORT_MIN}-{rt.TUIC_PORT_MAX} 范围内没有可用 TUIC UDP 端口。")


def ensure_tuic_ports(conn: sqlite3.Connection) -> bool:
    """Allocate TUIC ports lazily so existing Hysteria2-only databases migrate safely."""
    if rt.find_base_tuic_config() is None:
        return False
    changed = False
    for row in conn.execute("SELECT * FROM users WHERE tuic_port=0 ORDER BY id").fetchall():
        conn.execute(
            "UPDATE users SET tuic_port=?,updated_at=? WHERE id=?",
            (rt.allocate_tuic_port(conn), rt.now_iso(), row["id"]),
        )
        changed = True
    if changed:
        conn.commit()
    return True


def user_ports(row: sqlite3.Row, *, include_stale_tuic: bool = False) -> list[int]:
    ports = [row["port"]]
    if row["tuic_port"] and (include_stale_tuic or rt.find_base_tuic_config() is not None):
        ports.append(row["tuic_port"])
    return ports


def active_firewall_ports(conn: sqlite3.Connection) -> tuple[list[int], list[int]]:
    udp_ports: list[int] = []
    tcp_ports: list[int] = []
    for row in rt.active_users(conn):
        udp_ports.extend(rt.user_ports(row))
        if "tcp_port" in row.keys() and row["tcp_port"]:
            tcp_port = int(row["tcp_port"])
            if tcp_port > 0:
                tcp_ports.append(tcp_port)
    return udp_ports, tcp_ports


def firewall_backend() -> str:
    return "iptables"


def firewall_open(port: int) -> None:
    if rt.DRY_RUN:
        return
    for tool in ("iptables", "ip6tables"):
        if not rt.command_exists(tool):
            continue
        if rt.run([tool, "-nL", rt.FIREWALL_ALLOW_CHAIN], check=False).returncode != 0:
            rt.run([tool, "-N", rt.FIREWALL_ALLOW_CHAIN], check=False)
        if rt.run([tool, "-C", "INPUT", "-j", rt.FIREWALL_ALLOW_CHAIN], check=False).returncode != 0:
            pos = (
                "2"
                if rt.run([tool, "-C", "INPUT", "-j", rt.COUNTER_IN], check=False).returncode == 0
                else "1"
            )
            rt.run([tool, "-I", "INPUT", pos, "-j", rt.FIREWALL_ALLOW_CHAIN], check=False)
        comment = f"Sing-box multi-user {port}"
        rule = [
            rt.FIREWALL_ALLOW_CHAIN, "-p", "udp", "--dport", str(port),
            "-m", "comment", "--comment", comment, "-j", "ACCEPT",
        ]
        if rt.run([tool, "-C", *rule], check=False).returncode != 0:
            rt.run([tool, "-A", *rule], check=False)


def firewall_close(port: int) -> None:
    if rt.DRY_RUN:
        return
    for tool in ("iptables", "ip6tables"):
        if not rt.command_exists(tool):
            continue
        comment = f"Sing-box multi-user {port}"
        rule = [
            rt.FIREWALL_ALLOW_CHAIN, "-p", "udp", "--dport", str(port),
            "-m", "comment", "--comment", comment, "-j", "ACCEPT",
        ]
        for _ in range(64):
            if rt.run([tool, "-C", *rule], check=False).returncode != 0:
                break
            rt.run([tool, "-D", *rule], check=False)


def ensure_chain(tool: str, chain: str, hook: str) -> None:
    if not rt.command_exists(tool):
        return
    if rt.run([tool, "-nL", chain], check=False).returncode != 0:
        rt.run([tool, "-N", chain])
    if rt.run([tool, "-C", hook, "-j", chain], check=False).returncode != 0:
        rt.run([tool, "-I", hook, "1", "-j", chain])
    rt.run([tool, "-F", chain])


def _input_chain_targets(tool: str) -> list[str]:
    res = rt.run([tool, "-S", "INPUT"], check=False, capture=True)
    lines = res.stdout.splitlines() if res.returncode == 0 and res.stdout else []
    if not lines:
        save_tool = f"{tool}-save"
        if rt.command_exists(save_tool):
            save_res = rt.run([save_tool, "-t", "filter"], check=False, capture=True)
            if save_res.returncode == 0 and save_res.stdout:
                lines = save_res.stdout.splitlines()
    targets: list[str] = []
    for line in lines:
        match = re.match(r"^-A\s+INPUT\b.*?\s-j\s+(\S+)", line.strip())
        if match:
            targets.append(match.group(1))
    return targets


def _ensure_counter_before_allow(tool: str) -> None:
    if rt.DRY_RUN:
        return
    targets = _input_chain_targets(tool)
    if not targets:
        return
    allow_idx = [i for i, target in enumerate(targets) if target == rt.FIREWALL_ALLOW_CHAIN]
    if not allow_idx:
        return
    counter_idx = [i for i, target in enumerate(targets) if target == rt.COUNTER_IN]
    if not counter_idx or min(allow_idx) < min(counter_idx) or len(counter_idx) > 1:
        for _ in range(len(counter_idx)):
            if rt.run([tool, "-C", "INPUT", "-j", rt.COUNTER_IN], check=False).returncode != 0:
                break
            rt.run([tool, "-D", "INPUT", "-j", rt.COUNTER_IN], check=False)
        rt.run([tool, "-I", "INPUT", "1", "-j", rt.COUNTER_IN])


def sync_counter_rules(conn: sqlite3.Connection, *, flush: bool = True) -> None:
    if flush:
        rt.flush_counter_deltas(conn)
    users = rt.active_users(conn)
    for tool in ("iptables", "ip6tables"):
        if not rt.command_exists(tool):
            continue
        rt.ensure_chain(tool, rt.COUNTER_IN, "INPUT")
        _ensure_counter_before_allow(tool)
        rt.ensure_chain(tool, rt.COUNTER_OUT, "OUTPUT")
        for row in users:
            for port in rt.user_ports(row):
                rt.run([
                    tool, "-A", rt.COUNTER_IN, "-p", "udp", "--dport", str(port),
                    "-m", "comment", "--comment", f"{rt.COUNTER_PREFIX}:{row['id']}:up", "-j", "RETURN",
                ])
                rt.run([
                    tool, "-A", rt.COUNTER_OUT, "-p", "udp", "--sport", str(port),
                    "-m", "comment", "--comment", f"{rt.COUNTER_PREFIX}:{row['id']}:down", "-j", "RETURN",
                ])
    conn.execute(
        "UPDATE users SET last_upload_counter=0, last_download_counter=0, "
        "last_ipv4_counter=0, last_ipv6_counter=0 WHERE enabled=1"
    )
    conn.commit()


def remove_counter_rules() -> None:
    for tool in ("iptables", "ip6tables"):
        if not rt.command_exists(tool):
            continue
        for hook, chain in (("INPUT", rt.COUNTER_IN), ("OUTPUT", rt.COUNTER_OUT)):
            for _ in range(64):
                if rt.run([tool, "-C", hook, "-j", chain], check=False).returncode != 0:
                    break
                rt.run([tool, "-D", hook, "-j", chain], check=False)
            rt.run([tool, "-F", chain], check=False)
            rt.run([tool, "-X", chain], check=False)


def default_network_interface() -> str | None:
    global _IFACE_CACHE
    if rt.DRY_RUN or not rt.command_exists("ip"):
        return None
    use_cache = _run_is_unmocked()
    now_m = time.monotonic()
    if use_cache:
        with _NET_CACHE_LOCK:
            if _IFACE_CACHE is not None and (now_m - _IFACE_CACHE[0]) < 30.0:
                return _IFACE_CACHE[1]
    found: str | None = None
    for cmd in (["ip", "route", "show", "default"], ["ip", "-6", "route", "show", "default"]):
        res = rt.run(cmd, check=False, capture=True)
        match = re.search(r"\bdev\s+([^\s]+)", res.stdout)
        if match and rt.IFACE_RE.fullmatch(match.group(1)):
            found = match.group(1)
            break
    if use_cache:
        with _NET_CACHE_LOCK:
            _IFACE_CACHE = (now_m, found)
    return found


def tc_supported() -> bool:
    global _TC_SUPPORTED_CACHE
    if rt.DRY_RUN:
        return False
    use_cache = _run_is_unmocked()
    now_m = time.monotonic()
    if use_cache:
        with _NET_CACHE_LOCK:
            if _TC_SUPPORTED_CACHE is not None and (now_m - _TC_SUPPORTED_CACHE[0]) < 30.0:
                return _TC_SUPPORTED_CACHE[1]
    supported = rt.command_exists("tc") and rt.command_exists("ip") and rt.default_network_interface() is not None
    if use_cache:
        with _NET_CACHE_LOCK:
            _TC_SUPPORTED_CACHE = (now_m, supported)
    return supported


def remove_tuic_tc_limits() -> None:
    if rt.DRY_RUN:
        return
    for tool in ("iptables", "ip6tables"):
        if not rt.command_exists(tool):
            continue
        for _ in range(64):
            if rt.run([tool, "-t", "mangle", "-C", "OUTPUT", "-j", rt.TC_MANGLE_CHAIN], check=False).returncode != 0:
                break
            rt.run([tool, "-t", "mangle", "-D", "OUTPUT", "-j", rt.TC_MANGLE_CHAIN], check=False)
        rt.run([tool, "-t", "mangle", "-F", rt.TC_MANGLE_CHAIN], check=False)
        rt.run([tool, "-t", "mangle", "-X", rt.TC_MANGLE_CHAIN], check=False)
    iface = rt.default_network_interface()
    if iface and rt.command_exists("tc"):
        cur = rt.run(["tc", "qdisc", "show", "dev", iface], check=False, capture=True)
        if "qdisc htb 1:" in cur.stdout:
            rt.run(["tc", "qdisc", "del", "dev", iface, "root"], check=False)


def sync_qos_and_tc_limits(conn: sqlite3.Connection) -> None:
    """Apply 3-tier HTB + prio 0/1/2 + fq_codel QoS across Hy2/TUIC ports (or TUIC-only caps when QoS is off)."""
    if rt.DRY_RUN:
        return
    users = rt.active_users(conn)
    if rt.qos_enabled(conn):
        iface = rt.default_network_interface()
        if not iface or not rt.command_exists("tc"):
            return
        total = rt.qos_total_mbps(conn)
        admin_users = [row for row in users if row["is_admin"]]
        vip_users = [
            row for row in users
            if not row["is_admin"]
            and (row["priority"] if "priority" in row.keys() else "standard") == "vip"
        ]
        std_users = [
            row for row in users
            if not row["is_admin"]
            and (row["priority"] if "priority" in row.keys() else "standard") != "vip"
        ]
        weights = rt.qos_weights_for(rt.qos_profile(conn))
        # Normalize rates so sys + admin + vip + std never oversubscribes parent 1:1.
        sys_rate = min(max(1, total // 10), max(1, total - 3)) if total >= 4 else 1
        allocatable = max(1, total - sys_rate)
        admin_rate = max(1, (allocatable * weights["admin"]) // 100) if allocatable >= 3 else 1
        vip_rate = max(1, (allocatable * weights["vip"]) // 100) if allocatable >= 3 else 1
        std_rate = max(1, allocatable - admin_rate - vip_rate)

        mark_rules: list[tuple[list[int], str]] = []
        admin_ports: list[int] = []
        for row in admin_users:
            admin_ports.extend(rt.user_ports(row))
        if admin_ports:
            mark_rules.append((admin_ports, "0x10000"))
        for idx, row in enumerate(vip_users):
            mark_rules.append((rt.user_ports(row), f"0x{0x20000 + idx:x}"))
        for idx, row in enumerate(std_users):
            mark_rules.append((rt.user_ports(row), f"0x{0x30000 + idx:x}"))

        for tool in ("iptables", "ip6tables"):
            if not rt.command_exists(tool):
                continue
            if rt.run([tool, "-t", "mangle", "-N", rt.TC_MANGLE_CHAIN], check=False).returncode != 0:
                rt.run([tool, "-t", "mangle", "-F", rt.TC_MANGLE_CHAIN], check=False)
            if rt.run([tool, "-t", "mangle", "-C", "OUTPUT", "-j", rt.TC_MANGLE_CHAIN], check=False).returncode != 0:
                rt.run([tool, "-t", "mangle", "-I", "OUTPUT", "1", "-j", rt.TC_MANGLE_CHAIN], check=False)
            for ports, mark_hex in mark_rules:
                for port in ports:
                    rt.run(
                        [
                            tool, "-t", "mangle", "-A", rt.TC_MANGLE_CHAIN,
                            "-p", "udp", "--sport", str(port),
                            "-j", "MARK", "--set-mark", mark_hex,
                        ],
                        check=False,
                    )

        cur_qdisc = rt.run(["tc", "qdisc", "show", "dev", iface], check=False, capture=True)
        if "qdisc htb 1:" in getattr(cur_qdisc, "stdout", ""):
            rt.run(["tc", "qdisc", "del", "dev", iface, "root"], check=False)
        if rt.run(["tc", "qdisc", "add", "dev", iface, "root", "handle", "1:", "htb", "default", "99"], check=False).returncode != 0:
            rt.remove_tuic_tc_limits()
            return
        rt.run(
            ["tc", "class", "add", "dev", iface, "parent", "1:", "classid", "1:1", "htb", "rate", f"{total}mbit", "ceil", f"{total}mbit"],
            check=False,
        )
        rt.run(
            ["tc", "class", "add", "dev", iface, "parent", "1:1", "classid", "1:99", "htb", "prio", "0", "rate", f"{sys_rate}mbit", "ceil", f"{total}mbit"],
            check=False,
        )
        # Tier 0: Admin (prio 0)
        rt.run(
            ["tc", "class", "add", "dev", iface, "parent", "1:1", "classid", "1:10", "htb", "prio", "0", "rate", f"{admin_rate}mbit", "ceil", f"{total}mbit"],
            check=False,
        )
        rt.run(["tc", "qdisc", "add", "dev", iface, "parent", "1:10", "handle", "10:", "fq_codel"], check=False)
        rt.run(
            ["tc", "filter", "add", "dev", iface, "parent", "1:", "protocol", "all", "prio", "1", "handle", "0x10000", "fw", "flowid", "1:10"],
            check=False,
        )
        # Tier 1: VIP pool (prio 1)
        rt.run(
            ["tc", "class", "add", "dev", iface, "parent", "1:1", "classid", "1:20", "htb", "prio", "1", "rate", f"{vip_rate}mbit", "ceil", f"{total}mbit"],
            check=False,
        )
        if vip_users:
            per_vip_rate = max(1, vip_rate // len(vip_users))
            for idx, row in enumerate(vip_users):
                minor = 0x1000 + idx
                class_id = f"1:{minor:x}"
                mark_hex = f"0x{0x20000 + idx:x}"
                down_mbps = int(row["down_mbps"]) if "down_mbps" in row.keys() else 0
                ceil_mbps = min(down_mbps, total) if down_mbps > 0 else total
                user_rate = min(per_vip_rate, ceil_mbps)
                rt.run(
                    ["tc", "class", "add", "dev", iface, "parent", "1:20", "classid", class_id, "htb", "prio", "1", "rate", f"{user_rate}mbit", "ceil", f"{ceil_mbps}mbit"],
                    check=False,
                )
                rt.run(["tc", "qdisc", "add", "dev", iface, "parent", class_id, "handle", f"{minor:x}:", "fq_codel"], check=False)
                rt.run(
                    ["tc", "filter", "add", "dev", iface, "parent", "1:", "protocol", "all", "prio", "1", "handle", mark_hex, "fw", "flowid", class_id],
                    check=False,
                )
        # Tier 2: Standard pool (prio 2)
        rt.run(
            ["tc", "class", "add", "dev", iface, "parent", "1:1", "classid", "1:30", "htb", "prio", "2", "rate", f"{std_rate}mbit", "ceil", f"{total}mbit"],
            check=False,
        )
        if std_users:
            per_std_rate = max(1, std_rate // len(std_users))
            for idx, row in enumerate(std_users):
                minor = 0x2000 + idx
                class_id = f"1:{minor:x}"
                mark_hex = f"0x{0x30000 + idx:x}"
                down_mbps = int(row["down_mbps"]) if "down_mbps" in row.keys() else 0
                ceil_mbps = min(down_mbps, total) if down_mbps > 0 else total
                user_rate = min(per_std_rate, ceil_mbps)
                rt.run(
                    ["tc", "class", "add", "dev", iface, "parent", "1:30", "classid", class_id, "htb", "prio", "2", "rate", f"{user_rate}mbit", "ceil", f"{ceil_mbps}mbit"],
                    check=False,
                )
                rt.run(["tc", "qdisc", "add", "dev", iface, "parent", class_id, "handle", f"{minor:x}:", "fq_codel"], check=False)
                rt.run(
                    ["tc", "filter", "add", "dev", iface, "parent", "1:", "protocol", "all", "prio", "1", "handle", mark_hex, "fw", "flowid", class_id],
                    check=False,
                )
        return

    # QoS disabled: degrade to per-user TUIC HTB caps only for non-admin users with down_mbps > 0.
    limited = [
        row
        for row in users
        if not row["is_admin"]
        and row["tuic_port"]
        and ("down_mbps" in row.keys() and int(row["down_mbps"]) > 0)
    ]
    if not limited:
        rt.remove_tuic_tc_limits()
        return
    iface = rt.default_network_interface()
    if not iface or not rt.command_exists("tc"):
        return
    for tool in ("iptables", "ip6tables"):
        if not rt.command_exists(tool):
            continue
        if rt.run([tool, "-t", "mangle", "-N", rt.TC_MANGLE_CHAIN], check=False).returncode != 0:
            rt.run([tool, "-t", "mangle", "-F", rt.TC_MANGLE_CHAIN], check=False)
        if rt.run([tool, "-t", "mangle", "-C", "OUTPUT", "-j", rt.TC_MANGLE_CHAIN], check=False).returncode != 0:
            rt.run([tool, "-t", "mangle", "-I", "OUTPUT", "1", "-j", rt.TC_MANGLE_CHAIN], check=False)
        for idx, row in enumerate(limited):
            mark_hex = f"0x{rt.TC_MARK_BASE + idx:x}"
            rt.run(
                [
                    tool, "-t", "mangle", "-A", rt.TC_MANGLE_CHAIN,
                    "-p", "udp", "--sport", str(row["tuic_port"]),
                    "-j", "MARK", "--set-mark", mark_hex,
                ],
                check=False,
            )
    cur_qdisc = rt.run(["tc", "qdisc", "show", "dev", iface], check=False, capture=True)
    if "qdisc htb 1:" in getattr(cur_qdisc, "stdout", ""):
        rt.run(["tc", "qdisc", "del", "dev", iface, "root"], check=False)
    if rt.run(["tc", "qdisc", "add", "dev", iface, "root", "handle", "1:", "htb", "default", "1"], check=False).returncode != 0:
        rt.remove_tuic_tc_limits()
        return
    rt.run(["tc", "class", "add", "dev", iface, "parent", "1:", "classid", "1:1", "htb", "rate", "10gbit", "ceil", "10gbit"], check=False)
    for idx, row in enumerate(limited):
        down_mbps = int(row["down_mbps"])
        class_id = f"1:{0x10 + idx:x}"
        mark_hex = f"0x{rt.TC_MARK_BASE + idx:x}"
        rate = f"{down_mbps}mbit"
        rt.run(
            [
                "tc", "class", "add", "dev", iface, "parent", "1:",
                "classid", class_id, "htb", "rate", rate, "ceil", rate,
            ],
            check=False,
        )
        rt.run(
            [
                "tc", "filter", "add", "dev", iface, "parent", "1:",
                "protocol", "all", "prio", "1", "handle", mark_hex,
                "fw", "flowid", class_id,
            ],
            check=False,
        )


sync_tuic_tc_limits = sync_qos_and_tc_limits


def _write_json_if_changed(path: Path, payload: dict) -> bool:
    text = json.dumps(payload, ensure_ascii=False, indent=2) + "\n"
    raw = text.encode("utf-8")
    try:
        if path.is_file() and path.read_bytes() == raw:
            return False
    except OSError:
        pass
    rt.atomic_write(path, text)
    return True


_NET_CACHE_LOCK = threading.Lock()
_IFACE_CACHE: tuple[float, str | None] | None = None
_TC_SUPPORTED_CACHE: tuple[float, bool] | None = None


_ORIG_DB_RUN = _db_mod.run


def _run_is_unmocked() -> bool:
    return rt.run is _ORIG_DB_RUN


def _run_stdin(cmd: list[str], script: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, input=script, text=True, check=False, capture_output=True)


_COUNTER_LINE_RE = re.compile(r"^\[[0-9]+:([0-9]+)\].*--comment\s+\"?SBU:([0-9]+):(up|down)\"?")


def build_iptables_restore_script(
    users: list[sqlite3.Row],
    udp_ports: list[int],
    tcp_ports: list[int],
    mark_rules: list[tuple[list[int], str]] | None = None,
) -> str:
    """Build a single atomic iptables-restore --noflush script covering *filter and *mangle.

    Reduces 22+12N sequential subprocess forks to 1 commit per IP family.
    """
    unique_udp = sorted({int(p) for p in udp_ports if 1 <= int(p) <= 65535})
    unique_tcp = sorted({int(p) for p in tcp_ports if 1 <= int(p) <= 65535})
    lines: list[str] = [
        "*filter",
        f":{rt.COUNTER_IN} - [0:0]",
        f":{rt.COUNTER_OUT} - [0:0]",
        f":{rt.FIREWALL_ALLOW_CHAIN} - [0:0]",
        f"-F {rt.COUNTER_IN}",
        f"-F {rt.COUNTER_OUT}",
        f"-F {rt.FIREWALL_ALLOW_CHAIN}",
    ]
    for row in users:
        for port in rt.user_ports(row):
            lines.append(
                f'-A {rt.COUNTER_IN} -p udp --dport {port} -m comment --comment "{rt.COUNTER_PREFIX}:{row["id"]}:up" -j RETURN'
            )
            lines.append(
                f'-A {rt.COUNTER_OUT} -p udp --sport {port} -m comment --comment "{rt.COUNTER_PREFIX}:{row["id"]}:down" -j RETURN'
            )
    for port in unique_udp:
        lines.append(
            f'-A {rt.FIREWALL_ALLOW_CHAIN} -p udp --dport {port} -m comment --comment "Sing-box multi-user {port}" -j ACCEPT'
        )
    for port in unique_tcp:
        lines.append(
            f'-A {rt.FIREWALL_ALLOW_CHAIN} -p tcp --dport {port} -m comment --comment "Sing-box multi-user tcp {port}" -j ACCEPT'
        )
    lines.append("COMMIT")
    if mark_rules is not None:
        lines.extend([
            "*mangle",
            f":{rt.TC_MANGLE_CHAIN} - [0:0]",
            f"-F {rt.TC_MANGLE_CHAIN}",
        ])
        for ports, mark_hex in mark_rules:
            for port in ports:
                lines.append(
                    f"-A {rt.TC_MANGLE_CHAIN} -p udp --sport {port} -j MARK --set-mark {mark_hex}"
                )
        lines.append("COMMIT")
    return "\n".join(lines) + "\n"


def build_tc_batch_script(
    iface: str,
    total: int,
    sys_rate: int,
    admin_rate: int,
    vip_rate: int,
    std_rate: int,
    vip_users: list[sqlite3.Row],
    std_users: list[sqlite3.Row],
    *,
    delete_existing_root: bool = False,
) -> str:
    """Build a single atomic `tc -batch -` script for 3-tier HTB + fq_codel QoS."""
    lines: list[str] = []
    if delete_existing_root:
        lines.append(f"qdisc del dev {iface} root")
    lines.extend([
        f"qdisc add dev {iface} root handle 1: htb default 99",
        f"class add dev {iface} parent 1: classid 1:1 htb rate {total}mbit ceil {total}mbit",
        f"class add dev {iface} parent 1:1 classid 1:99 htb prio 0 rate {sys_rate}mbit ceil {total}mbit",
        f"class add dev {iface} parent 1:1 classid 1:10 htb prio 0 rate {admin_rate}mbit ceil {total}mbit",
        f"qdisc add dev {iface} parent 1:10 handle 10: fq_codel",
        f"filter add dev {iface} parent 1: protocol all prio 1 handle 0x10000 fw flowid 1:10",
        f"class add dev {iface} parent 1:1 classid 1:20 htb prio 1 rate {vip_rate}mbit ceil {total}mbit",
    ])
    if vip_users:
        per_vip = max(1, vip_rate // len(vip_users))
        for idx, row in enumerate(vip_users):
            minor = 0x1000 + idx
            cid = f"1:{minor:x}"
            mark_hex = f"0x{0x20000 + idx:x}"
            down_mbps = int(row["down_mbps"]) if "down_mbps" in row.keys() else 0
            ceil_mbps = min(down_mbps, total) if down_mbps > 0 else total
            u_rate = min(per_vip, ceil_mbps)
            lines.append(f"class add dev {iface} parent 1:20 classid {cid} htb prio 1 rate {u_rate}mbit ceil {ceil_mbps}mbit")
            lines.append(f"qdisc add dev {iface} parent {cid} handle {minor:x}: fq_codel")
            lines.append(f"filter add dev {iface} parent 1: protocol all prio 1 handle {mark_hex} fw flowid {cid}")
    lines.append(f"class add dev {iface} parent 1:1 classid 1:30 htb prio 2 rate {std_rate}mbit ceil {total}mbit")
    if std_users:
        per_std = max(1, std_rate // len(std_users))
        for idx, row in enumerate(std_users):
            minor = 0x2000 + idx
            cid = f"1:{minor:x}"
            mark_hex = f"0x{0x30000 + idx:x}"
            down_mbps = int(row["down_mbps"]) if "down_mbps" in row.keys() else 0
            ceil_mbps = min(down_mbps, total) if down_mbps > 0 else total
            u_rate = min(per_std, ceil_mbps)
            lines.append(f"class add dev {iface} parent 1:30 classid {cid} htb prio 2 rate {u_rate}mbit ceil {ceil_mbps}mbit")
            lines.append(f"qdisc add dev {iface} parent {cid} handle {minor:x}: fq_codel")
            lines.append(f"filter add dev {iface} parent 1: protocol all prio 1 handle {mark_hex} fw flowid {cid}")
    return "\n".join(lines) + "\n"


def _compute_qos_plan(conn: sqlite3.Connection, users: list[sqlite3.Row]):
    total = rt.qos_total_mbps(conn)
    admin_users = [row for row in users if row["is_admin"]]
    vip_users = [
        row for row in users
        if not row["is_admin"]
        and (row["priority"] if "priority" in row.keys() else "standard") == "vip"
    ]
    std_users = [
        row for row in users
        if not row["is_admin"]
        and (row["priority"] if "priority" in row.keys() else "standard") != "vip"
    ]
    weights = rt.qos_weights_for(rt.qos_profile(conn))
    sys_rate = min(max(1, total // 10), max(1, total - 3)) if total >= 4 else 1
    allocatable = max(1, total - sys_rate)
    admin_rate = max(1, (allocatable * weights["admin"]) // 100) if allocatable >= 3 else 1
    vip_rate = max(1, (allocatable * weights["vip"]) // 100) if allocatable >= 3 else 1
    std_rate = max(1, allocatable - admin_rate - vip_rate)
    mark_rules: list[tuple[list[int], str]] = []
    admin_ports: list[int] = []
    for row in admin_users:
        admin_ports.extend(rt.user_ports(row))
    if admin_ports:
        mark_rules.append((admin_ports, "0x10000"))
    for idx, row in enumerate(vip_users):
        mark_rules.append((rt.user_ports(row), f"0x{0x20000 + idx:x}"))
    for idx, row in enumerate(std_users):
        mark_rules.append((rt.user_ports(row), f"0x{0x30000 + idx:x}"))
    return total, sys_rate, admin_rate, vip_rate, std_rate, vip_users, std_users, mark_rules


def apply_firewall_batch(
    conn: sqlite3.Connection,
    udp_ports: list[int],
    *,
    tcp_ports: list[int] | None = None,
    flush_counters: bool = True,
    runner=None,
) -> bool:
    """Apply allow rules, counter rules, and 3-tier QoS in ~5-7 atomic subprocess calls."""
    if rt.DRY_RUN and runner is None:
        return False
    exec_stdin = runner or _run_stdin
    if flush_counters:
        rt.flush_counter_deltas(conn)
    users = rt.active_users(conn)
    qos_on = rt.qos_enabled(conn)
    mark_rules: list[tuple[list[int], str]] | None = None
    tc_plan = None
    if qos_on:
        tc_plan = _compute_qos_plan(conn, users)
        mark_rules = tc_plan[-1]
    script = build_iptables_restore_script(users, udp_ports, tcp_ports or [], mark_rules=mark_rules)

    applied_any = False
    for tool, restore_tool in (("iptables", "iptables-restore"), ("ip6tables", "ip6tables-restore")):
        if runner is None and not rt.command_exists(restore_tool):
            continue
        res = exec_stdin([restore_tool, "--noflush"], script)
        if getattr(res, "returncode", 1) != 0:
            continue
        applied_any = True
        if runner is None:
            # Ensure INPUT/OUTPUT jumps exist once (idempotent check).
            _ensure_counter_before_allow(tool)
            if rt.run([tool, "-C", "OUTPUT", "-j", rt.COUNTER_OUT], check=False).returncode != 0:
                rt.run([tool, "-I", "OUTPUT", "1", "-j", rt.COUNTER_OUT], check=False)
            if mark_rules is not None:
                if rt.run([tool, "-t", "mangle", "-C", "OUTPUT", "-j", rt.TC_MANGLE_CHAIN], check=False).returncode != 0:
                    rt.run([tool, "-t", "mangle", "-I", "OUTPUT", "1", "-j", rt.TC_MANGLE_CHAIN], check=False)

    if applied_any:
        conn.execute(
            "UPDATE users SET last_upload_counter=0, last_download_counter=0, "
            "last_ipv4_counter=0, last_ipv6_counter=0 WHERE enabled=1"
        )
        conn.commit()
        if tc_plan is not None and (runner is not None or rt.tc_supported()):
            iface = "eth0" if runner is not None else rt.default_network_interface()
            if iface:
                total, sys_rate, admin_rate, vip_rate, std_rate, vip_users, std_users, _mr = tc_plan
                has_htb = False
                if runner is None:
                    cur = rt.run(["tc", "qdisc", "show", "dev", iface], check=False, capture=True)
                    has_htb = "qdisc htb 1:" in getattr(cur, "stdout", "")
                tc_script = build_tc_batch_script(
                    iface, total, sys_rate, admin_rate, vip_rate, std_rate,
                    vip_users, std_users, delete_existing_root=has_htb,
                )
                tc_res = exec_stdin(["tc", "-batch", "-"], tc_script)
                if getattr(tc_res, "returncode", 1) != 0 and runner is None:
                    rt.remove_tuic_tc_limits()
    return applied_any


def read_counters() -> tuple[dict[int, dict[str, int]], set[tuple[int, str]]]:
    totals: dict[int, dict[str, int]] = {}
    family_totals: dict[int, dict[str, int]] = {}
    seen: set[tuple[int, str]] = set()
    ok_families: set[str] = set()
    for tool in ("iptables-save", "ip6tables-save"):
        if not rt.command_exists(tool):
            continue
        family = "v4" if tool == "iptables-save" else "v6"
        result = rt.run([tool, "-c", "-t", "filter"], check=False, capture=True)
        if getattr(result, "returncode", 0) != 0:
            continue
        ok_families.add(family)
        for line in result.stdout.splitlines():
            match = _COUNTER_LINE_RE.search(line)
            if not match:
                continue
            count, user_id, direction = int(match.group(1)), int(match.group(2)), match.group(3)
            totals.setdefault(user_id, {"up": 0, "down": 0})[direction] += count
            family_totals.setdefault(user_id, {"v4": 0, "v6": 0})[family] += count
            seen.add((user_id, direction))
    telemetry.state.record_counter_read(totals, seen, family_totals, ok_families)
    rt._last_family_counters = family_totals
    rt._last_family_ok = ok_families
    return totals, seen


def update_access_stacks(
    family_counters: dict[int, dict[str, int]],
    user_ids: list[int],
    now: float | None = None,
) -> None:
    telemetry.state.bind_access_stack_dicts(
        rt._stack_prev_counters, rt._stack_window, rt._last_access_stack
    )
    telemetry.state.update_access_stacks(
        family_counters, user_ids, now=now, window_seconds=rt.STACK_WINDOW_SECONDS
    )


def get_user_access_stack(user_id: int, now: float | None = None) -> tuple[str, str]:
    telemetry.state.bind_access_stack_dicts(
        rt._stack_prev_counters, rt._stack_window, rt._last_access_stack
    )
    return telemetry.state.get_user_access_stack(
        user_id, now=now, window_seconds=rt.STACK_WINDOW_SECONDS
    )


def render_bt_block_route() -> dict[str, object]:
    """Return default sing-box route fragment blocking BitTorrent / DMCA traffic."""
    return {
        "route": {
            "rules": [
                {"protocol": "bittorrent", "action": "reject"},
            ]
        }
    }


def ensure_bt_block_route() -> Path:
    """Write the default BitTorrent blocking route fragment atomically."""
    target = rt.CONF_DIR / BT_BLOCK_ROUTE_CONF_NAME
    rt.atomic_write(
        target,
        json.dumps(render_bt_block_route(), ensure_ascii=False, indent=2) + "\n",
    )
    return target


def ensure_firewall_allow_chain(tool: str) -> None:
    """Create/flush our isolated INPUT allow chain without touching UFW/SSH rules."""
    if not rt.command_exists(tool):
        return
    if rt.run([tool, "-nL", rt.FIREWALL_ALLOW_CHAIN], check=False).returncode != 0:
        rt.run([tool, "-N", rt.FIREWALL_ALLOW_CHAIN])
    if rt.run([tool, "-C", "INPUT", "-j", rt.FIREWALL_ALLOW_CHAIN], check=False).returncode != 0:
        pos = (
            "2"
            if rt.run([tool, "-C", "INPUT", "-j", rt.COUNTER_IN], check=False).returncode == 0
            else "1"
        )
        rt.run([tool, "-I", "INPUT", pos, "-j", rt.FIREWALL_ALLOW_CHAIN])
    rt.run([tool, "-F", rt.FIREWALL_ALLOW_CHAIN])


def sync_firewall_allow_rules(
    udp_ports: list[int],
    *, 
    tcp_ports: list[int] | None = None,
) -> None:
    """Atomically sync dual-stack (IPv4 + IPv6) custom-chain allow rules.

    Works identically with iptables-legacy and iptables-nft on Ubuntu/Debian,
    never flushing or altering host UFW / SSH / system chains.
    """
    if rt.DRY_RUN:
        return
    unique_udp = sorted({int(p) for p in udp_ports if 1 <= int(p) <= 65535})
    unique_tcp = sorted({int(p) for p in (tcp_ports or []) if 1 <= int(p) <= 65535})
    for tool in ("iptables", "ip6tables"):
        if not rt.command_exists(tool):
            continue
        ensure_firewall_allow_chain(tool)
        for port in unique_udp:
            rt.run([
                tool, "-A", FIREWALL_ALLOW_CHAIN, "-p", "udp", "--dport", str(port),
                "-m", "comment", "--comment", f"Sing-box multi-user {port}", "-j", "ACCEPT",
            ], check=False)
        for port in unique_tcp:
            rt.run([
                tool, "-A", FIREWALL_ALLOW_CHAIN, "-p", "tcp", "--dport", str(port),
                "-m", "comment", "--comment", f"Sing-box multi-user tcp {port}", "-j", "ACCEPT",
            ], check=False)


def remove_firewall_allow_rules() -> None:
    """Cleanly unhook and delete the isolated dual-stack allow chain."""
    if rt.DRY_RUN:
        return
    for tool in ("iptables", "ip6tables"):
        if not rt.command_exists(tool):
            continue
        for _ in range(64):
            if rt.run([tool, "-C", "INPUT", "-j", FIREWALL_ALLOW_CHAIN], check=False).returncode != 0:
                break
            rt.run([tool, "-D", "INPUT", "-j", FIREWALL_ALLOW_CHAIN], check=False)
        rt.run([tool, "-F", FIREWALL_ALLOW_CHAIN], check=False)
        rt.run([tool, "-X", FIREWALL_ALLOW_CHAIN], check=False)


__all__ = [
    'PORT_MIN', 'PORT_MAX', 'TUIC_PORT_MIN', 'TUIC_PORT_MAX',
    'TCP_REALITY_PORT_MIN', 'TCP_REALITY_PORT_MAX',
    'COUNTER_IN', 'COUNTER_OUT', 'COUNTER_PREFIX', 'FIREWALL_ALLOW_CHAIN',
    'TC_MANGLE_CHAIN', 'TC_MARK_BASE', 'BT_BLOCK_ROUTE_CONF_NAME',
    'OUTBOUND_ROUTES_CONF_NAME', 'MANAGED_CONF_GLOBS', 'EXTRA_INBOUND_BUILDERS',
    'STACK_WINDOW_SECONDS', '_last_family_counters', '_last_family_ok', '_stack_prev_counters',
    '_stack_window', '_last_access_stack', 'find_base_hy2_config',
    'find_base_tuic_config', 'render_inbounds', 'render_bt_block_route',
    'ensure_bt_block_route', 'lock_base_inbound', 'lock_base_hy2_inbound',
    'lock_base_tuic_inbound', 'is_port_available', 'allocate_port',
    'allocate_tuic_port', 'ensure_tuic_ports', 'user_ports', 'active_firewall_ports', 'firewall_backend',
    'build_iptables_restore_script', 'build_tc_batch_script', 'apply_firewall_batch',
    'firewall_open', 'firewall_close', 'ensure_chain',
    'ensure_firewall_allow_chain', 'sync_firewall_allow_rules',
    'remove_firewall_allow_rules', '_input_chain_targets',
    'sync_counter_rules', 'remove_counter_rules',
    'default_network_interface', 'tc_supported', 'remove_tuic_tc_limits',
    'sync_qos_and_tc_limits', 'sync_tuic_tc_limits', 'read_counters',
    'update_access_stacks', 'get_user_access_stack',
]

_runtime.register_module('netops', sys.modules[__name__], __all__)
