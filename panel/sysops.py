#!/usr/bin/env python3
"""panel.sysops — modular component extracted from sb-user.py."""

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
import tarfile
import tempfile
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

MANAGED_SERVICES = ("sing-box.service", "sb-user-nginx.service", "sb-user-web.service")
ALLOWED_SERVICE_ACTIONS = ("start", "stop", "restart", "reload")

_reload_local = threading.local()


_reload_timer_lock = threading.Lock()


_reload_timer: threading.Timer | None = None


def reload_sing_box() -> None:
    if rt.DRY_RUN:
        return
    if not rt.command_exists("systemctl"):
        raise ManagerError("未找到 systemctl，无法重载 sing-box。")
    result = rt.run(["systemctl", "reload", "sing-box"], check=False)
    if result.returncode != 0:
        rt.run(["systemctl", "restart", "sing-box"])


def schedule_deferred_sing_box_reload(delay_seconds: float = 0.35) -> None:
    """Reload sing-box shortly after HTTP response finishes flushing.

    When an administrator accesses the web console through the VPS's own proxy,
    reloading sing-box synchronously inside a write handler drops the in-flight
    HTTP response and causes the browser/proxy to transparently replay POST/DELETE
    requests (manifesting as spurious 409/404 errors).
    """
    if rt.DRY_RUN:
        return

    def _run_reload() -> None:
        with rt._reload_timer_lock:
            rt._reload_timer = None
        try:
            with rt.process_lock():
                rt.reload_sing_box()
        except Exception as exc:
            sys.stderr.write(f"[sb-user] deferred sing-box reload failed: {type(exc).__name__}: {exc}\n")

    with rt._reload_timer_lock:
        if rt._reload_timer is not None:
            rt._reload_timer.cancel()
        timer = threading.Timer(delay_seconds, _run_reload)
        timer.daemon = True
        rt._reload_timer = timer
        timer.start()


def validate_and_reload() -> None:
    if rt.DRY_RUN:
        return
    result = rt.run([str(rt.SING_BOX), "check", "-C", str(rt.CONF_DIR)], check=False, capture=True)
    if result.returncode != 0:
        raise ManagerError(f"sing-box 配置检查失败：\n{result.stderr.strip()}")
    if getattr(rt._reload_local, "defer", False):
        rt._reload_local.pending = True
        return
    rt.reload_sing_box()


def apply_runtime(conn: sqlite3.Connection, removed_ports: list[int] | None = None) -> None:
    rt.ensure_tuic_ports(conn)
    rt.render_inbounds(conn)
    rt.render_subscriptions(conn)
    rt.validate_and_reload()
    udp_ports, tcp_ports = rt.active_firewall_ports(conn)
    from . import netops as _netops_mod
    if (
        not rt.DRY_RUN
        and _netops_mod._run_is_unmocked()
        and rt.command_exists("iptables-restore")
        and rt.qos_enabled(conn)
    ):
        if _netops_mod.apply_firewall_batch(conn, udp_ports, tcp_ports=tcp_ports, flush_counters=True):
            return
    rt.sync_firewall_allow_rules(udp_ports, tcp_ports=tcp_ports)
    rt.sync_counter_rules(conn)
    rt.sync_qos_and_tc_limits(conn)


def _normalize_service_unit(unit: str) -> str:
    cleaned = unit.strip()
    if cleaned in ("sing-box", "sb-user-nginx", "sb-user-web"):
        cleaned = f"{cleaned}.service"
    if cleaned not in MANAGED_SERVICES:
        raise ManagerError(f"不支持管理的服务单元：{unit}")
    return cleaned


def service_status(unit: str) -> dict[str, object]:
    target = _normalize_service_unit(unit)
    if rt.DRY_RUN:
        return {
            "unit": target,
            "active_state": "dry-run",
            "sub_state": "dry-run",
            "uptime_seconds": None,
            "available": False,
        }
    if not rt.command_exists("systemctl"):
        return {
            "unit": target,
            "active_state": "unknown",
            "sub_state": "unknown",
            "uptime_seconds": None,
            "available": False,
        }
    result = rt.run(
        [
            "systemctl", "show",
            "-p", "ActiveState",
            "-p", "SubState",
            "-p", "ActiveEnterTimestampMonotonic",
            target,
        ],
        check=False,
        capture=True,
    )
    props: dict[str, str] = {}
    for line in (result.stdout or "").splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            props[k.strip()] = v.strip()
    active_state = props.get("ActiveState") or "unknown"
    sub_state = props.get("SubState") or "unknown"
    uptime_seconds: int | None = None
    raw_enter = props.get("ActiveEnterTimestampMonotonic", "")
    if active_state == "active" and raw_enter.isdigit() and int(raw_enter) > 0:
        try:
            now_mono = time.monotonic()
            enter_sec = int(raw_enter) / 1_000_000.0
            if now_mono >= enter_sec:
                uptime_seconds = int(now_mono - enter_sec)
        except OSError:
            uptime_seconds = None
    return {
        "unit": target,
        "active_state": active_state,
        "sub_state": sub_state,
        "uptime_seconds": uptime_seconds,
        "available": True,
    }


def all_services_status() -> dict[str, dict[str, object]]:
    return {unit: service_status(unit) for unit in MANAGED_SERVICES}


def service_action(unit: str, action: str) -> dict[str, object]:
    target = _normalize_service_unit(unit)
    act = action.strip().lower()
    if act not in ALLOWED_SERVICE_ACTIONS:
        raise ManagerError(f"不支持的服务操作：{action}（可选：{', '.join(ALLOWED_SERVICE_ACTIONS)}）")
    if rt.DRY_RUN:
        return {"ok": True, "unit": target, "action": act, "dry_run": True}
    if not rt.command_exists("systemctl"):
        raise ManagerError("未找到 systemctl，无法执行服务操作。")
    result = rt.run(["systemctl", act, target], check=False, capture=True)
    if result.returncode != 0:
        detail = (result.stderr or result.stdout or "").strip()
        raise ManagerError(f"执行 systemctl {act} {target} 失败：{detail}")
    return {"ok": True, "unit": target, "action": act, "status": service_status(target)}


def read_service_logs(unit: str, lines: int = 40) -> str:
    target = _normalize_service_unit(unit)
    safe_lines = max(1, min(500, int(lines)))
    if rt.DRY_RUN:
        return f"[dry-run] journalctl -u {target} -n {safe_lines} --no-pager"
    if not rt.command_exists("journalctl"):
        raise ManagerError("未找到 journalctl，无法读取服务日志。")
    result = rt.run(
        ["journalctl", "-u", target, "-n", str(safe_lines), "--no-pager"],
        check=False,
        capture=True,
    )
    if result.returncode != 0:
        detail = (result.stderr or "").strip()
        raise ManagerError(f"读取 {target} 日志失败：{detail}")
    return result.stdout or ""


def schedule_safe_reload(delay_seconds: float = 1.0) -> dict[str, object]:
    """Schedule sing-box render/reload via systemd-run so SSH-over-proxy is not dropped."""
    if rt.DRY_RUN:
        return {"scheduled": False, "method": "dry-run"}
    sec = max(1, int(round(delay_seconds)))
    if rt.command_exists("systemd-run") and Path("/usr/bin/sb-user").exists():
        result = rt.run(
            ["systemd-run", f"--on-active={sec}s", "/usr/bin/sb-user", "render"],
            check=False,
            capture=True,
        )
        if result.returncode == 0:
            return {"scheduled": True, "method": "systemd-run", "delay_seconds": sec}
    rt.validate_and_reload()
    return {"scheduled": False, "method": "direct"}


def _check_iptables_order(tool: str) -> dict[str, object]:
    if rt.DRY_RUN:
        return {"tool": tool, "ok": True, "status": "dry-run", "detail": "沙盒跳过防火墙实查"}
    if not rt.command_exists(tool):
        return {"tool": tool, "ok": False, "status": "missing", "detail": f"未找到 {tool}"}
    targets = rt._input_chain_targets(tool)
    if not targets:
        return {"tool": tool, "ok": True, "status": "empty", "detail": "INPUT 链暂无跳转规则"}
    allow_idx = [i for i, t in enumerate(targets) if t == rt.FIREWALL_ALLOW_CHAIN]
    counter_idx = [i for i, t in enumerate(targets) if t == rt.COUNTER_IN]
    if allow_idx and (not counter_idx or min(allow_idx) < min(counter_idx)):
        return {
            "tool": tool,
            "ok": False,
            "status": "bad_order",
            "detail": f"{rt.FIREWALL_ALLOW_CHAIN} 位于 {rt.COUNTER_IN} 之前，可能导致计数丢失",
        }
    return {
        "tool": tool,
        "ok": True,
        "status": "ok",
        "detail": f"SBU_IN={counter_idx or 'none'}, SB_USER_ALLOW={allow_idx or 'none'}",
    }


def run_health_check(conn: sqlite3.Connection) -> dict[str, object]:
    """Run non-destructive admin health diagnostics across core, services, DB, firewall, and tc."""
    checks: list[dict[str, object]] = []

    # 1. sing-box binary & config
    sb_exists = rt.SING_BOX.is_file()
    if rt.DRY_RUN:
        checks.append({"name": "sing-box 配置", "ok": True, "status": "dry-run", "detail": "沙盒跳过二进制校验"})
    elif not sb_exists:
        checks.append({"name": "sing-box 配置", "ok": False, "status": "missing", "detail": f"未找到 {rt.SING_BOX}"})
    else:
        chk = rt.run([str(rt.SING_BOX), "check", "-C", str(rt.CONF_DIR)], check=False, capture=True)
        checks.append({
            "name": "sing-box 配置",
            "ok": chk.returncode == 0,
            "status": "ok" if chk.returncode == 0 else "error",
            "detail": "校验通过" if chk.returncode == 0 else (chk.stderr or chk.stdout or "").strip()[:200],
        })

    # 2. Managed services
    services = all_services_status()
    for unit, info in services.items():
        st = str(info.get("active_state", "unknown"))
        ok = st in ("active", "dry-run")
        checks.append({
            "name": f"服务 {unit}",
            "ok": ok,
            "status": st,
            "detail": f"state={st}, sub={info.get('sub_state', 'unknown')}",
        })

    # 3. Legacy timer absence
    timer_exists = Path("/etc/systemd/system/sb-user-collect.timer").exists()
    checks.append({
        "name": "采集定时器清理",
        "ok": not timer_exists,
        "status": "ok" if not timer_exists else "warn",
        "detail": "无遗留 sb-user-collect.timer" if not timer_exists else "检测到旧版 sb-user-collect.timer，建议停用移除",
    })

    # 4. Firewall chain order (IPv4 + IPv6)
    for tool in ("iptables", "ip6tables"):
        fw = _check_iptables_order(tool)
        checks.append({
            "name": f"防火墙链序 ({tool})",
            "ok": bool(fw["ok"]),
            "status": str(fw["status"]),
            "detail": str(fw["detail"]),
        })

    # 5. tc QoS availability
    tc_ok = bool(rt.tc_supported()) if hasattr(rt, "tc_supported") else rt.command_exists("tc")
    checks.append({
        "name": "内核 tc QoS",
        "ok": tc_ok or rt.DRY_RUN,
        "status": "ok" if tc_ok else ("dry-run" if rt.DRY_RUN else "warn"),
        "detail": "内核 tc 可用" if tc_ok else "不可用（将仅保留 Hy2 协议限速）",
    })

    # 6. Public IP detection
    ips = rt.available_server_ips() if hasattr(rt, "available_server_ips") else []
    has_v4 = any(item.get("family") == "ipv4" for item in ips)
    has_v6 = any(item.get("family") == "ipv6" for item in ips)
    checks.append({
        "name": "公网地址栈",
        "ok": bool(ips) or rt.DRY_RUN,
        "status": "ok" if (has_v4 and has_v6) else ("partial" if ips else ("dry-run" if rt.DRY_RUN else "warn")),
        "detail": f"IPv4={'有' if has_v4 else '无'}, IPv6={'有' if has_v6 else '无'} (共 {len(ips)} 个)",
    })

    # 7. SQLite integrity quick check
    try:
        row = conn.execute("PRAGMA quick_check").fetchone()
        db_msg = str(row[0]) if row else "unknown"
        checks.append({
            "name": "数据库完整性",
            "ok": db_msg.lower() == "ok",
            "status": "ok" if db_msg.lower() == "ok" else "error",
            "detail": db_msg,
        })
    except sqlite3.Error as exc:
        checks.append({
            "name": "数据库完整性",
            "ok": False,
            "status": "error",
            "detail": str(exc)[:160],
        })

    # 8. Collector health
    col = rt.collector_health_payload() if hasattr(rt, "collector_health_payload") else {"state": "unknown"}
    col_state = str(col.get("state", "unknown"))
    checks.append({
        "name": "常驻采集器",
        "ok": col_state in ("running", "dry-run", "stopped"),
        "status": col_state,
        "detail": f"state={col_state}, samples={col.get('sample_count', 0)}, flushes={col.get('flush_count', 0)}",
    })

    passed = sum(1 for item in checks if item["ok"])
    return {
        "ok": passed == len(checks),
        "passed": passed,
        "total": len(checks),
        "checks": checks,
        "checked_at": rt.now_iso(),
    }


def export_backup_archive(output_path: str | Path | None = None) -> dict[str, object]:
    """Create a consistent tar.gz backup of users.db, conf/, subscribe/, and base URL state."""
    stamp = dt.datetime.now(rt.TZ_CN).strftime("%Y%m%d_%H%M%S")
    if output_path is not None and str(output_path).strip():
        dest = Path(str(output_path).strip()).expanduser().resolve()
    else:
        backup_dir = rt.WORK_DIR / "backups"
        backup_dir.mkdir(parents=True, exist_ok=True)
        os.chmod(backup_dir, 0o700)
        dest = backup_dir / f"sb-panel-backup-{stamp}.tar.gz"
    dest.parent.mkdir(parents=True, exist_ok=True)

    included: list[str] = []
    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        with tarfile.open(dest, "w:gz") as tar:
            if rt.DB_PATH.is_file():
                snap_db = tmp_path / "users.db"
                src_conn = sqlite3.connect(str(rt.DB_PATH), timeout=30)
                dst_conn = sqlite3.connect(str(snap_db), timeout=30)
                try:
                    src_conn.backup(dst_conn)
                finally:
                    dst_conn.close()
                    src_conn.close()
                tar.add(snap_db, arcname="users.db")
                included.append("users.db")

            for rel in ("conf", "subscribe", "nginx.conf", "users/subscription-base-url"):
                candidate = rt.WORK_DIR / rel
                if candidate.exists():
                    tar.add(candidate, arcname=rel)
                    included.append(rel)

    os.chmod(dest, 0o600)
    size = dest.stat().st_size if dest.exists() else 0
    return {
        "ok": True,
        "path": str(dest),
        "size_bytes": size,
        "included": included,
        "created_at": rt.now_iso(),
    }


def backup_sing_box_binary() -> Path:
    if not rt.SING_BOX.is_file():
        raise ManagerError(f"未找到 sing-box 二进制：{rt.SING_BOX}")
    bak = rt.WORK_DIR / "sing-box.bak"
    shutil.copy2(str(rt.SING_BOX), str(bak))
    os.chmod(bak, 0o755)
    return bak


def rollback_sing_box_binary() -> dict[str, object]:
    bak = rt.WORK_DIR / "sing-box.bak"
    if not bak.is_file():
        raise ManagerError(f"未找到可回滚的备份文件：{bak}")
    if not rt.DRY_RUN:
        chk = rt.run([str(bak), "check", "-C", str(rt.CONF_DIR)], check=False, capture=True)
        if chk.returncode != 0:
            raise ManagerError(f"备份内核无法通过当前配置校验：\n{(chk.stderr or chk.stdout).strip()}")
    tmp_bin = rt.WORK_DIR / "sing-box.rollback.tmp"
    shutil.copy2(str(bak), str(tmp_bin))
    os.chmod(tmp_bin, 0o755)
    os.replace(str(tmp_bin), str(rt.SING_BOX))
    if not rt.DRY_RUN:
        rt.reload_sing_box()
    return {"ok": True, "binary": str(rt.SING_BOX), "restored_from": str(bak)}


def read_sing_box_version() -> str:
    if rt.DRY_RUN:
        return "dry-run"
    if not rt.SING_BOX.is_file():
        return "missing"
    res = rt.run([str(rt.SING_BOX), "version"], check=False, capture=True)
    if res.returncode != 0:
        return "unknown"
    first = (res.stdout or "").splitlines()[0].strip() if (res.stdout or "").strip() else "unknown"
    return first


__all__ = [
    'MANAGED_SERVICES', 'ALLOWED_SERVICE_ACTIONS',
    '_reload_local', '_reload_timer_lock', '_reload_timer',
    'reload_sing_box', 'schedule_deferred_sing_box_reload',
    'validate_and_reload', 'apply_runtime',
    'service_status', 'all_services_status', 'service_action',
    'read_service_logs', 'schedule_safe_reload',
    'run_health_check', 'export_backup_archive',
    'backup_sing_box_binary', 'rollback_sing_box_binary', 'read_sing_box_version',
]

_runtime.register_module('sysops', sys.modules[__name__], __all__)
