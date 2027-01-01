#!/usr/bin/env python3
"""panel.monitor — modular component extracted from sb-user.py."""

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

_speed_sample: tuple[float, dict[int, int]] | None = None


_cpu_sample: tuple[int, int] | None = None


_SYS_STATUS_CACHE_LOCK = threading.Lock()
_SYS_STATUS_CACHE: tuple[float, dict[str, object]] | None = None
_USAGE_EPOCH = 0


def _bump_usage_epoch() -> None:
    global _USAGE_EPOCH
    _USAGE_EPOCH += 1


def _is_partial_counter_read(ok_families: set[str] | None) -> bool:
    return (
        ok_families is not None
        and len(ok_families) < 2
        and (
            (rt.command_exists("iptables-save") and "v4" not in ok_families)
            or (rt.command_exists("ip6tables-save") and "v6" not in ok_families)
        )
    )


def _flush_counters_inner(
    conn: sqlite3.Connection,
) -> tuple[set[tuple[int, str]], list[sqlite3.Row], str]:
    before_mono = telemetry.state.get_counter_snapshot()[4]
    counters, seen = rt.read_counters()
    _, _, family_counters, ok_families, after_mono = telemetry.state.get_counter_snapshot()
    if after_mono == before_mono:
        family_counters = getattr(rt, "_last_family_counters", None) or {}
        ok_families = getattr(rt, "_last_family_ok", None)
    users = rt.active_users(conn)
    today_cn = rt.today_cn_str()
    if _is_partial_counter_read(ok_families):
        return seen, users, today_cn
    rt.update_access_stacks(family_counters, [int(row["id"]) for row in users])
    wrote_usage = False
    server_delta_up = 0
    server_delta_down = 0
    night_active = rt.is_night_free_active_now(conn)
    alert_mb = rt.ipv4_leak_alert_mb(conn)
    alert_threshold_bytes = alert_mb * 1024 * 1024 if alert_mb > 0 else 0

    stamp = rt.now_iso()
    existing_daytime_v4: dict[int, int] = {}
    if alert_threshold_bytes > 0:
        for drow in conn.execute(
            "SELECT user_id, daytime_ipv4_bytes FROM daily_usage WHERE day=?",
            (today_cn,),
        ).fetchall():
            existing_daytime_v4[int(drow["user_id"])] = int(drow["daytime_ipv4_bytes"])
    for row in users:
        uid = int(row["id"])
        if rt.DRY_RUN and uid not in counters and uid not in family_counters:
            continue
        row_keys = row.keys()
        current = counters.get(uid, {"up": 0, "down": 0})
        old_up = row["last_upload_counter"]
        old_down = row["last_download_counter"]
        delta_up = current["up"] - old_up if current["up"] >= old_up else current["up"]
        delta_down = current["down"] - old_down if current["down"] >= old_down else current["down"]

        fam = family_counters.get(uid, {"v4": 0, "v6": 0})
        cur_v4 = int(fam.get("v4", 0))
        cur_v6 = int(fam.get("v6", 0))
        old_v4 = int(row["last_ipv4_counter"]) if "last_ipv4_counter" in row_keys else 0
        old_v6 = int(row["last_ipv6_counter"]) if "last_ipv6_counter" in row_keys else 0
        dv4 = cur_v4 - old_v4 if cur_v4 >= old_v4 else cur_v4
        dv6 = cur_v6 - old_v6 if cur_v6 >= old_v6 else cur_v6
        daytime_dv4 = 0 if night_active else dv4

        if (
            delta_up == 0 and delta_down == 0
            and current["up"] == old_up and current["down"] == old_down
            and dv4 == 0 and dv6 == 0
            and cur_v4 == old_v4 and cur_v6 == old_v6
        ):
            continue
        conn.execute(
            """UPDATE users SET upload_bytes=upload_bytes+?, download_bytes=download_bytes+?,
               last_upload_counter=?, last_download_counter=?,
               last_ipv4_counter=?, last_ipv6_counter=?,
               updated_at=? WHERE id=?""",
            (delta_up, delta_down, current["up"], current["down"], cur_v4, cur_v6, stamp, uid),
        )
        if delta_up > 0 or delta_down > 0 or dv4 > 0 or dv6 > 0:
            server_delta_up += delta_up
            server_delta_down += delta_down
            conn.execute(
                """INSERT INTO daily_usage(day, user_id, upload_bytes, download_bytes, ipv4_bytes, ipv6_bytes, daytime_ipv4_bytes)
                   VALUES (?, ?, ?, ?, ?, ?, ?)
                   ON CONFLICT(day, user_id) DO UPDATE SET
                       upload_bytes = upload_bytes + excluded.upload_bytes,
                       download_bytes = download_bytes + excluded.download_bytes,
                       ipv4_bytes = ipv4_bytes + excluded.ipv4_bytes,
                       ipv6_bytes = ipv6_bytes + excluded.ipv6_bytes,
                       daytime_ipv4_bytes = daytime_ipv4_bytes + excluded.daytime_ipv4_bytes""",
                (today_cn, uid, delta_up, delta_down, dv4, dv6, daytime_dv4),
            )
            if alert_threshold_bytes > 0 and daytime_dv4 > 0 and not row["is_admin"]:
                new_daytime_v4 = existing_daytime_v4.get(uid, 0) + daytime_dv4
                existing_daytime_v4[uid] = new_daytime_v4
                if new_daytime_v4 >= alert_threshold_bytes:
                    conn.execute(
                        "UPDATE users SET last_ipv4_leak_at=? WHERE id=?",
                        (stamp, uid),
                    )
        wrote_usage = True
    if server_delta_up > 0 or server_delta_down > 0:
        rt.add_server_cycle_usage(conn, server_delta_up, server_delta_down)
    if wrote_usage:
        conn.commit()
        _bump_usage_epoch()
    return seen, users, today_cn


def flush_counter_deltas(conn: sqlite3.Connection) -> bool:
    """Persist pending firewall counter deltas without altering rules or policies."""
    _seen, _users, _today_cn = rt._flush_counters_inner(conn)
    return True


def collect_usage(
    conn: sqlite3.Connection, *, render: bool = True, enforce_policy: bool = True
) -> None:
    state_changed = False
    removed_ports: list[int] = []
    if enforce_policy:
        _rolled_over, reenabled = rt.rollover_monthly_usage(conn)
        if reenabled:
            state_changed = True
    seen, users, today_cn = rt._flush_counters_inner(conn)
    if enforce_policy:
        cutoff_day = (
            dt.date.fromisoformat(today_cn) - dt.timedelta(days=rt.DAILY_USAGE_RETENTION_DAYS)
        ).isoformat()
        pruned = conn.execute("DELETE FROM daily_usage WHERE day < ?", (cutoff_day,))
        if pruned.rowcount > 0:
            conn.commit()
        expected = {(row["id"], direction) for row in users for direction in ("up", "down")}
        partial_read = _is_partial_counter_read(getattr(rt, "_last_family_ok", None))
        if not partial_read and not expected.issubset(seen):
            udp_ports, tcp_ports = rt.active_firewall_ports(conn)
            rt.sync_firewall_allow_rules(udp_ports, tcp_ports=tcp_ports)
            rt.sync_counter_rules(conn, flush=False)
            rt.sync_qos_and_tc_limits(conn)
        policy_changed, policy_removed_ports = rt.enforce_user_policies(conn)
        if policy_changed:
            state_changed = True
            removed_ports.extend(policy_removed_ports)
    if state_changed:
        rt.apply_runtime(conn, removed_ports=removed_ports or None)
    elif render and rt.all_users(conn):
        rt.render_subscriptions(conn)


def measure_speeds(
    rows: list[sqlite3.Row], now: float | None = None
) -> tuple[int | None, dict[int, int | None]]:
    """Bytes per second of upload plus download since the previous sample."""
    current = {
        int(row["id"]): int(row["upload_bytes"]) + int(row["download_bytes"]) for row in rows
    }
    if rt._speed_sample is None:
        telemetry.state.reset_speed_sample()
    total, per_user = telemetry.state.measure_speeds(current, now=now)
    rt._speed_sample = telemetry.state._speed_sample
    return total, per_user


def read_sing_box_status() -> dict[str, object]:
    global _SYS_STATUS_CACHE
    if rt.DRY_RUN:
        return {"active_state": "dry-run", "uptime_seconds": None, "available": False}
    now_m = time.monotonic()
    with _SYS_STATUS_CACHE_LOCK:
        if _SYS_STATUS_CACHE is not None and (now_m - _SYS_STATUS_CACHE[0]) < 3.0:
            return dict(_SYS_STATUS_CACHE[1])
    if not rt.command_exists("systemctl"):
        return {"active_state": "unknown", "uptime_seconds": None, "available": False}
    result = rt.run(
        [
            "systemctl",
            "show",
            "-p",
            "ActiveState",
            "-p",
            "ActiveEnterTimestampMonotonic",
            "sing-box",
        ],
        check=False,
        capture=True,
    )
    if result.returncode != 0:
        return {"active_state": "unknown", "uptime_seconds": None, "available": False}
    props: dict[str, str] = {}
    for line in result.stdout.splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            props[k.strip()] = v.strip()
    active_state = props.get("ActiveState", "unknown") or "unknown"
    uptime_seconds: int | None = None
    try:
        enter_mono_us = int(props.get("ActiveEnterTimestampMonotonic", "0") or "0")
    except ValueError:
        enter_mono_us = 0
    if active_state == "active" and enter_mono_us > 0:
        uptime_seconds = max(0, int(time.monotonic() - enter_mono_us / 1_000_000))
    status = {
        "active_state": active_state,
        "uptime_seconds": uptime_seconds,
        "available": True,
    }
    with _SYS_STATUS_CACHE_LOCK:
        _SYS_STATUS_CACHE = (now_m, status)
    return dict(status)


def read_cpu_percent() -> float | None:
    try:
        with open("/proc/stat", encoding="utf-8") as fh:
            first_line = fh.readline()
    except OSError:
        return None
    parts = first_line.split()
    if len(parts) < 5 or parts[0] != "cpu":
        return None
    try:
        fields = [int(x) for x in parts[1:]]
    except ValueError:
        return None
    idle = fields[3] + (fields[4] if len(fields) > 4 else 0)
    total = sum(fields)
    if rt._cpu_sample is None:
        telemetry.state.reset_cpu_sample()
    pct = telemetry.state.compute_cpu_percent(total, idle)
    rt._cpu_sample = (idle, total)
    return pct


def read_memory_info() -> dict[str, object] | None:
    values: dict[str, int] = {}
    try:
        with open("/proc/meminfo", encoding="utf-8") as fh:
            for line in fh:
                if ":" not in line:
                    continue
                key, rest = line.split(":", 1)
                k = key.strip()
                if k not in ("MemTotal", "MemAvailable"):
                    continue
                tokens = rest.split()
                if not tokens:
                    continue
                try:
                    values[k] = int(tokens[0]) * 1024
                except ValueError:
                    continue
                if "MemTotal" in values and "MemAvailable" in values:
                    break
    except OSError:
        return None
    total = values.get("MemTotal")
    available = values.get("MemAvailable")
    if not total or available is None or total <= 0:
        return None
    used = max(0, total - available)
    return {
        "total_bytes": total,
        "used_bytes": used,
        "available_bytes": available,
        "percent": round(used / total * 100.0, 1),
    }


def read_disk_info() -> dict[str, object] | None:
    try:
        usage = shutil.disk_usage("/")
    except OSError:
        return None
    percent = round(usage.used / usage.total * 100.0, 1) if usage.total > 0 else 0.0
    return {
        "total_bytes": usage.total,
        "used_bytes": usage.used,
        "free_bytes": usage.free,
        "percent": percent,
    }


def collector_health_payload() -> dict[str, object]:
    collector = getattr(rt, "_active_collector", None)
    if collector is None:
        return {
            "state": "dry-run" if rt.DRY_RUN else "stopped",
            "alive": False,
            "sample_count": 0,
            "flush_count": 0,
            "last_flush_ago_seconds": None,
            "last_error": "",
        }
    return collector.health_snapshot()


def web_system_payload() -> dict[str, object]:
    return {
        "sing_box": rt.read_sing_box_status(),
        "collector": rt.collector_health_payload(),
        "cpu_percent": rt.read_cpu_percent(),
        "memory": rt.read_memory_info(),
        "disk": rt.read_disk_info(),
        "refreshed_at": rt.now_iso(),
    }


def web_history_payload(
    conn: sqlite3.Connection, *, days: int = 30, username: str = ""
) -> dict[str, object]:
    if not 1 <= days <= rt.DAILY_USAGE_RETENTION_DAYS:
        raise WebRequestError(400, f"days 必须是 1 到 {rt.DAILY_USAGE_RETENTION_DAYS} 之间的整数。")
    today_cn = rt.today_cn_str()
    end_date = dt.date.fromisoformat(today_cn)
    start_date = end_date - dt.timedelta(days=days - 1)
    start_str = start_date.isoformat()
    cleaned_user = username.strip()
    by_day: dict[str, tuple[int, int, int, int, int]] = {}
    if cleaned_user:
        if not rt.USERNAME_RE.fullmatch(cleaned_user):
            raise WebRequestError(400, "用户名格式无效。")
        user_row = conn.execute(
            "SELECT id FROM users WHERE username=?", (cleaned_user,)
        ).fetchone()
        if user_row is None:
            raise WebRequestError(404, "用户不存在。")
        rows = conn.execute(
            """SELECT day, upload_bytes, download_bytes,
                      ipv4_bytes, ipv6_bytes, daytime_ipv4_bytes
               FROM daily_usage
               WHERE user_id=? AND day>=? AND day<=?""",
            (user_row["id"], start_str, today_cn),
        ).fetchall()
    else:
        rows = conn.execute(
            """SELECT day, COALESCE(SUM(upload_bytes), 0) AS upload_bytes,
                      COALESCE(SUM(download_bytes), 0) AS download_bytes,
                      COALESCE(SUM(ipv4_bytes), 0) AS ipv4_bytes,
                      COALESCE(SUM(ipv6_bytes), 0) AS ipv6_bytes,
                      COALESCE(SUM(daytime_ipv4_bytes), 0) AS daytime_ipv4_bytes
               FROM daily_usage
               WHERE day>=? AND day<=?
               GROUP BY day""",
            (start_str, today_cn),
        ).fetchall()
    for row in rows:
        by_day[row["day"]] = (
            int(row["upload_bytes"]),
            int(row["download_bytes"]),
            int(row["ipv4_bytes"]),
            int(row["ipv6_bytes"]),
            int(row["daytime_ipv4_bytes"]),
        )
    series: list[dict[str, object]] = []
    total_up = 0
    total_down = 0
    total_v4 = 0
    total_v6 = 0
    total_daytime_v4 = 0
    for offset in range(days):
        day_str = (start_date + dt.timedelta(days=offset)).isoformat()
        up, down, v4, v6, dt_v4 = by_day.get(day_str, (0, 0, 0, 0, 0))
        total_up += up
        total_down += down
        total_v4 += v4
        total_v6 += v6
        total_daytime_v4 += dt_v4
        series.append({
            "day": day_str,
            "upload_bytes": up,
            "download_bytes": down,
            "used_bytes": up + down,
            "ipv4_bytes": v4,
            "ipv6_bytes": v6,
            "daytime_ipv4_bytes": dt_v4,
        })
    return {
        "days": days,
        "username": cleaned_user,
        "today_cn": today_cn,
        "total_upload_bytes": total_up,
        "total_download_bytes": total_down,
        "total_used_bytes": total_up + total_down,
        "total_ipv4_bytes": total_v4,
        "total_ipv6_bytes": total_v6,
        "total_daytime_ipv4_bytes": total_daytime_v4,
        "series": series,
    }


def web_user_payload(
    row: sqlite3.Row,
    everyone: list[sqlite3.Row],
    monthly_quota: int,
    speed_bps: int | None = None,
    server_usage: tuple[int, int] | None = None,
    cycle_info: dict[str, object] | None = None,
    today_family: tuple[int, int, int] | None = None,
    leak_alert_mb: int = 0,
) -> dict[str, object]:
    used = row["upload_bytes"] + row["download_bytes"]
    quota = row["quota_bytes"]
    display = rt.subscription_usage(row, everyone, monthly_quota, server_usage=server_usage)
    access_stack, last_access_stack = rt.get_user_access_stack(int(row["id"]))
    direct_groups_raw = (
        row["direct_rule_groups"]
        if "direct_rule_groups" in row.keys()
        else rt.DEFAULT_USER_DIRECT_RULE_GROUPS_JSON
    )
    info = cycle_info or {}
    t_v4, t_v6, t_dt_v4 = today_family if today_family is not None else (0, 0, 0)
    fam_total = t_v4 + t_v6
    v4_ratio = round((t_v4 * 100.0) / fam_total, 1) if fam_total > 0 else 0.0
    leak_at = row["last_ipv4_leak_at"] if "last_ipv4_leak_at" in row.keys() else ""
    leak_alert = bool(
        not row["is_admin"]
        and leak_alert_mb > 0
        and t_dt_v4 >= leak_alert_mb * 1024 * 1024
    )
    return {
        "username": row["username"],
        "is_admin": bool(row["is_admin"]),
        "enabled": bool(row["enabled"]),
        "disabled_reason": row["disabled_reason"],
        "note": row["note"],
        "expires_at": "" if row["is_admin"] else row["expires_at"],
        "traffic_cycle_start": info.get("traffic_cycle_start") or (
            row["traffic_cycle_start"] if "traffic_cycle_start" in row.keys() else ""
        ),
        "reset_day": info.get("reset_day"),
        "reset_source": info.get("reset_source") or ("server" if (row["is_admin"] or not row["expires_at"]) else "expires_at"),
        "next_reset_date": info.get("next_reset_date") or "",
        "sub_mode": row["sub_mode"],
        "allowed_modes": rt.user_allowed_modes(row),
        "priority": "admin" if row["is_admin"] else (row["priority"] if "priority" in row.keys() else "standard"),
        "direct_rule_groups": rt.parse_user_direct_rule_groups(direct_groups_raw),
        "assigned_ips": [] if row["is_admin"] else rt.parse_user_assigned_ips(
            row["assigned_ips"] if "assigned_ips" in row.keys() else "[]"
        ),
        "down_mbps": 0 if row["is_admin"] else (int(row["down_mbps"]) if "down_mbps" in row.keys() else 0),
        "up_mbps": 0 if row["is_admin"] else (int(row["up_mbps"]) if "up_mbps" in row.keys() else 0),
        "access_stack": access_stack,
        "last_access_stack": last_access_stack,
        "today_ipv4_bytes": t_v4,
        "today_ipv6_bytes": t_v6,
        "today_daytime_ipv4_bytes": t_dt_v4,
        "ipv4_ratio_percent": v4_ratio,
        "last_ipv4_leak_at": leak_at,
        "ipv4_leak_alert": leak_alert,
        "hysteria2_port": row["port"],
        "tuic_port": row["tuic_port"],
        "upload_bytes": row["upload_bytes"],
        "download_bytes": row["download_bytes"],
        "used_bytes": used,
        "quota_bytes": quota,
        "remaining_bytes": max(quota - used, 0) if quota else 0,
        "quota_gb": round(quota / rt.GIB, 6),
        "display_used_bytes": display["used_bytes"],
        "display_total_bytes": display["total_bytes"],
        "display_remaining_bytes": display["remaining_bytes"],
        "uses_server_quota": display["uses_server_quota"],
        "speed_bps": speed_bps,
        "subscription": rt.user_link(row),
        "subscription_campus": rt.user_link(row, "campus"),
        "subscription_normal": rt.user_link(row, "normal"),
    }


def web_users_payload(
    conn: sqlite3.Connection, admin: sqlite3.Row, *, live_read: bool = True
) -> dict[str, object]:
    # When CollectorThread runs with active-viewer boost, live_read=False serves
    # from the in-memory counter snapshot + read-only SQLite (0 forks, 0 write locks).
    live_deltas: dict[int, tuple[int, int]] = {}
    extra_srv_up = 0
    extra_srv_down = 0
    if live_read:
        rt.collect_usage(conn, render=False, enforce_policy=False)
        rows = rt.all_users(conn)
        total_speed, speeds = rt.measure_speeds(rows)
    else:
        rows = rt.all_users(conn)
        snap_counters, _snap_seen, _snap_fam, _snap_ok, snap_at = telemetry.state.get_counter_snapshot()
        totals_for_speed: dict[int, int] = {}
        for row in rows:
            uid = int(row["id"])
            up = int(row["upload_bytes"])
            down = int(row["download_bytes"])
            cur = snap_counters.get(uid)
            if cur is not None:
                old_up = int(row["last_upload_counter"])
                old_down = int(row["last_download_counter"])
                dup = cur["up"] - old_up if cur["up"] >= old_up else cur["up"]
                ddown = cur["down"] - old_down if cur["down"] >= old_down else cur["down"]
                if dup > 0 or ddown > 0:
                    live_deltas[uid] = (dup, ddown)
                    extra_srv_up += dup
                    extra_srv_down += ddown
                    up += dup
                    down += ddown
            totals_for_speed[uid] = up + down
        total_speed, speeds = telemetry.state.measure_speeds(
            totals_for_speed,
            now=snap_at if snap_at > 0 else None,
            hold_on_short=True,
        )
    monthly_quota = rt.server_monthly_quota(conn)
    srv_reset_day = rt.billing_reset_day(conn)
    today_str = rt.today_cn_str()
    today_date = dt.date.fromisoformat(today_str)
    leak_alert_mb = rt.ipv4_leak_alert_mb(conn)
    family_by_user: dict[int, tuple[int, int, int]] = {}
    for drow in conn.execute(
        "SELECT user_id, ipv4_bytes, ipv6_bytes, daytime_ipv4_bytes FROM daily_usage WHERE day=?",
        (today_str,),
    ).fetchall():
        family_by_user[int(drow["user_id"])] = (
            int(drow["ipv4_bytes"]),
            int(drow["ipv6_bytes"]),
            int(drow["daytime_ipv4_bytes"]),
        )
    server_up, server_down = rt.server_cycle_usage(conn)
    total_up = server_up + extra_srv_up
    total_down = server_down + extra_srv_down
    total_used = total_up + total_down
    server_usage = (total_up, total_down)
    qos_prof = rt.qos_profile(conn)
    user_payloads: list[dict[str, object]] = []
    for row in rows:
        uid = int(row["id"])
        p = rt.web_user_payload(
            row,
            rows,
            monthly_quota,
            speeds.get(uid),
            server_usage=server_usage,
            cycle_info=rt.user_cycle_info(
                conn, row, server_reset_day=srv_reset_day, today=today_date
            ),
            today_family=family_by_user.get(uid, (0, 0, 0)),
            leak_alert_mb=leak_alert_mb,
        )
        if uid in live_deltas:
            dup, ddown = live_deltas[uid]
            p["upload_bytes"] = int(p["upload_bytes"]) + dup
            p["download_bytes"] = int(p["download_bytes"]) + ddown
            p["used_bytes"] = int(p["upload_bytes"]) + int(p["download_bytes"])
            if int(p["quota_bytes"]):
                p["remaining_bytes"] = max(int(p["quota_bytes"]) - int(p["used_bytes"]), 0)
            if not p["uses_server_quota"] or not row["is_admin"]:
                p["display_used_bytes"] = p["used_bytes"]
                p["display_remaining_bytes"] = max(int(p["display_total_bytes"]) - int(p["used_bytes"]), 0)
        user_payloads.append(p)
    return {
        "admin": admin["username"],
        "refreshed_at": rt.now_iso(),
        "today_cn": today_str,
        "traffic_month": rt.current_billing_cycle(conn),
        "billing_reset_day": srv_reset_day,
        "auto_disable_over_quota": rt.auto_disable_over_quota(conn),
        "ipv4_leak_alert_mb": leak_alert_mb,
        "server_monthly_quota_bytes": monthly_quota,
        "server_monthly_quota_tb": round(monthly_quota / rt.TIB, 6),
        "server_monthly_remaining_bytes": max(monthly_quota - total_used, 0),
        "available_ips": rt.available_server_ips(),
        "tc_supported": rt.tc_supported(),
        "qos_enabled": rt.qos_enabled(conn),
        "qos_total_mbps": rt.qos_total_mbps(conn),
        "qos_profile": qos_prof,
        "qos_weights": rt.qos_weights_for(qos_prof),
        "night_free": rt.night_free_status(conn),
        "totals": {
            "user_count": len(rows),
            "upload_bytes": total_up,
            "download_bytes": total_down,
            "used_bytes": total_used,
            "speed_bps": total_speed,
        },
        "users": user_payloads,
    }

__all__ = ['_speed_sample', '_cpu_sample', '_flush_counters_inner', 'flush_counter_deltas', 'collect_usage', 'measure_speeds', 'read_sing_box_status', 'read_cpu_percent', 'read_memory_info', 'read_disk_info', 'collector_health_payload', 'web_system_payload', 'web_history_payload', 'web_user_payload', 'web_users_payload']

_runtime.register_module('monitor', sys.modules[__name__], __all__)
