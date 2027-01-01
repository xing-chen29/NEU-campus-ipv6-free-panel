#!/usr/bin/env python3
"""panel.policy — modular component extracted from sb-user.py."""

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
from .db import GIB, TIB, TZ_CN

DEFAULT_SERVER_MONTHLY_QUOTA = 4 * TIB


SERVER_QUOTA_META_KEY = "server_monthly_quota_bytes"


TRAFFIC_MONTH_META_KEY = "traffic_cycle_month"


SERVER_CYCLE_UPLOAD_META_KEY = "server_cycle_upload_bytes"


SERVER_CYCLE_DOWNLOAD_META_KEY = "server_cycle_download_bytes"


BILLING_RESET_DAY_META_KEY = "billing_reset_day"


AUTO_DISABLE_META_KEY = "auto_disable_over_quota"


QOS_ENABLED_META_KEY = "qos_enabled"


QOS_TOTAL_MBPS_META_KEY = "qos_total_mbps"


QOS_PROFILE_META_KEY = "qos_profile"


NIGHT_FREE_ENABLED_META_KEY = "night_free_enabled"


NIGHT_FREE_START_META_KEY = "night_free_start"


NIGHT_FREE_END_META_KEY = "night_free_end"


NIGHT_FREE_START_DELAY_META_KEY = "night_free_start_delay_min"


NIGHT_FREE_END_LEAD_META_KEY = "night_free_end_lead_min"


IPV4_LEAK_ALERT_MB_META_KEY = "ipv4_leak_alert_mb"


DEFAULT_NIGHT_FREE_START = "00:00"


DEFAULT_NIGHT_FREE_END = "05:00"


NIGHT_FREE_START_DELAY_MIN = 2


NIGHT_FREE_END_LEAD_MIN = 5


MIN_NIGHT_FREE_BUFFER_MIN = 0


MAX_NIGHT_FREE_BUFFER_MIN = 30


DEFAULT_IPV4_LEAK_ALERT_MB = 10


MAX_IPV4_LEAK_ALERT_MB = 102400


MIN_NIGHT_FREE_DURATION_MIN = 10


TIME_HHMM_RE = re.compile(r"^(?:(?:[01]\d|2[0-3]):[0-5]\d|24:00)$")


DEFAULT_BILLING_RESET_DAY = 1


DEFAULT_QOS_TOTAL_MBPS = 500


MIN_QOS_TOTAL_MBPS = 10


MAX_QOS_TOTAL_MBPS = 10000


DEFAULT_QOS_PROFILE = "balanced"


QOS_PROFILES: dict[str, dict[str, object]] = {
    "balanced": {"label": "均衡", "admin": 45, "vip": 35, "standard": 20},
    "admin_first": {"label": "管理员优先", "admin": 60, "vip": 25, "standard": 15},
    "dual_high": {"label": "高优双保", "admin": 40, "vip": 45, "standard": 15},
    "fair": {"label": "多人平分", "admin": 34, "vip": 33, "standard": 33},
}


QOS_WEIGHTS: dict[str, int] = {"admin": 45, "vip": 35, "standard": 20}


VALID_PRIORITIES = ("admin", "vip", "standard")


VALID_NON_ADMIN_PRIORITIES = ("vip", "standard")


MAX_NOTE_LENGTH = 64


MAX_SPEED_MBPS = 100000


VALID_SUB_MODES = ("campus", "normal")


def parse_quota_gb(value: str) -> int:
    try:
        amount = decimal.Decimal(value)
    except decimal.InvalidOperation as exc:
        raise ManagerError("流量额度必须是数字，单位为 GB；0 表示不限量。") from exc
    if not amount.is_finite():
        raise ManagerError("流量额度必须是有限数字，单位为 GB；0 表示不限量。")
    if amount < 0:
        raise ManagerError("流量额度不能小于 0。")
    quota_bytes = int(amount * rt.GIB)
    if quota_bytes > 2 ** 63 - 1:
        raise ManagerError("流量额度过大。")
    return quota_bytes


def parse_server_quota_tb(value: str) -> int:
    try:
        amount = decimal.Decimal(value)
    except decimal.InvalidOperation as exc:
        raise ManagerError("服务器月流量必须是数字，单位为 TB。") from exc
    if not amount.is_finite() or amount <= 0:
        raise ManagerError("服务器月流量必须是大于 0 的有限数字，单位为 TB。")
    quota_bytes = int(amount * rt.TIB)
    if quota_bytes > 2 ** 63 - 1:
        raise ManagerError("服务器月流量上限过大。")
    return quota_bytes


def fmt_gb(value: int) -> str:
    return f"{value / rt.GIB:.2f} GB"


def fmt_traffic(value: int) -> str:
    if value >= rt.TIB:
        return f"{value / rt.TIB:.2f} TB"
    return rt.fmt_gb(value)


def now_cn() -> dt.datetime:
    return dt.datetime.now(rt.TZ_CN)


def today_cn_str() -> str:
    return rt.now_cn().strftime("%Y-%m-%d")


def parse_billing_reset_day(value: object) -> int:
    if isinstance(value, bool):
        raise ManagerError("账单重置日必须是 1 到 31 之间的整数。")
    if isinstance(value, int):
        day = value
    elif isinstance(value, str) and value.strip().isdigit():
        day = int(value.strip())
    else:
        raise ManagerError("账单重置日必须是 1 到 31 之间的整数。")
    if not 1 <= day <= 31:
        raise ManagerError("账单重置日必须是 1 到 31 之间的整数。")
    return day


def parse_note(value: object) -> str:
    if value is None:
        return ""
    if not isinstance(value, str):
        raise ManagerError("备注必须是字符串。")
    cleaned = value.strip()
    if len(cleaned) > rt.MAX_NOTE_LENGTH:
        raise ManagerError(f"备注长度不能超过 {rt.MAX_NOTE_LENGTH} 个字符。")
    return cleaned


def parse_expires_at(value: object) -> str:
    if value is None:
        return ""
    if not isinstance(value, str):
        raise ManagerError("到期日期格式无效，应为 YYYY-MM-DD 或留空。")
    cleaned = value.strip()
    if not cleaned:
        return ""
    if not rt.DATE_RE.fullmatch(cleaned):
        raise ManagerError("到期日期格式无效，应为 YYYY-MM-DD 或留空。")
    try:
        dt.date.fromisoformat(cleaned)
    except ValueError as exc:
        raise ManagerError("到期日期不是有效的公历日期。") from exc
    return cleaned


def parse_sub_mode(value: object) -> str:
    if not isinstance(value, str) or value not in rt.VALID_SUB_MODES:
        raise ManagerError("订阅模式只能是 campus 或 normal。")
    return value


def parse_allowed_modes(value: object) -> list[str]:
    items: list[str]
    if isinstance(value, str):
        raw = value.strip().lower()
        if raw in {"both", "all", "campus+normal", "normal+campus"}:
            return ["campus", "normal"]
        items = [part.strip() for part in raw.replace("+", ",").split(",") if part.strip()]
    elif isinstance(value, (list, tuple, set)):
        items = [str(part).strip().lower() for part in value if str(part).strip()]
    else:
        raise ManagerError("启用模式只能是 campus、normal 或 both。")
    result: list[str] = []
    for item in items:
        if item not in rt.VALID_SUB_MODES:
            raise ManagerError("启用模式只能包含 campus 或 normal。")
        if item not in result:
            result.append(item)
    if not result:
        raise ManagerError("至少需要启用一种订阅模式（campus 或 normal）。")
    return [mode for mode in rt.VALID_SUB_MODES if mode in result]


def format_allowed_modes(modes: list[str]) -> str:
    return ",".join(mode for mode in rt.VALID_SUB_MODES if mode in modes)


def user_allowed_modes(row: sqlite3.Row) -> list[str]:
    keys = row.keys()
    if "allowed_modes" in keys and row["allowed_modes"]:
        try:
            return parse_allowed_modes(row["allowed_modes"])
        except ManagerError:
            pass
    if "sub_mode" in keys and row["sub_mode"] in rt.VALID_SUB_MODES:
        return [str(row["sub_mode"])]
    return ["campus"]


def parse_priority(value: object, *, is_admin: bool = False) -> str:
    if is_admin:
        if value is None or value == "" or value == "admin":
            return "admin"
        raise ManagerError("管理员享有最高优先级，不受限速、IP 分配、分级或到期限制。")
    if value is None or value == "":
        return "standard"
    if not isinstance(value, str) or value not in rt.VALID_NON_ADMIN_PRIORITIES:
        raise ManagerError("普通用户优先级只能是 vip 或 standard。")
    return value


def parse_qos_total_mbps(value: object) -> int:
    if isinstance(value, bool):
        raise ManagerError(f"服务器出站总带宽基准必须是 {rt.MIN_QOS_TOTAL_MBPS} 到 {rt.MAX_QOS_TOTAL_MBPS} 之间的整数（Mbps）。")
    if isinstance(value, int):
        mbps = value
    elif isinstance(value, float):
        if not value.is_integer():
            raise ManagerError(f"服务器出站总带宽基准必须是 {rt.MIN_QOS_TOTAL_MBPS} 到 {rt.MAX_QOS_TOTAL_MBPS} 之间的整数（Mbps）。")
        mbps = int(value)
    elif isinstance(value, str) and re.fullmatch(r"\d+", value.strip()):
        mbps = int(value.strip())
    else:
        raise ManagerError(f"服务器出站总带宽基准必须是 {rt.MIN_QOS_TOTAL_MBPS} 到 {rt.MAX_QOS_TOTAL_MBPS} 之间的整数（Mbps）。")
    if not rt.MIN_QOS_TOTAL_MBPS <= mbps <= rt.MAX_QOS_TOTAL_MBPS:
        raise ManagerError(f"服务器出站总带宽基准必须是 {rt.MIN_QOS_TOTAL_MBPS} 到 {rt.MAX_QOS_TOTAL_MBPS} 之间的整数（Mbps）。")
    return mbps


def parse_speed_mbps(value: object, label: str = "网速上限") -> int:
    if value is None or value == "":
        return 0
    if isinstance(value, bool):
        raise ManagerError(f"{label}必须是非负整数（Mbps）。")
    if isinstance(value, int):
        mbps = value
    elif isinstance(value, float):
        if not value.is_integer():
            raise ManagerError(f"{label}必须是整数（Mbps）。")
        mbps = int(value)
    elif isinstance(value, str):
        cleaned = value.strip()
        if not cleaned:
            return 0
        if not re.fullmatch(r"\d+", cleaned):
            raise ManagerError(f"{label}必须是非负整数（Mbps）。")
        mbps = int(cleaned)
    else:
        raise ManagerError(f"{label}必须是非负整数（Mbps）。")
    if mbps < 0 or mbps > rt.MAX_SPEED_MBPS:
        raise ManagerError(f"{label}范围必须在 0 到 {rt.MAX_SPEED_MBPS} Mbps 之间。")
    return mbps


def extract_proxy_server_ip(line: str) -> str | None:
    match = re.search(r"server:\s*([^,\}]+)", line)
    if not match:
        return None
    raw = match.group(1).strip().strip("'\"").strip("[]")
    try:
        return str(ipaddress.ip_address(raw))
    except ValueError:
        return None


_available_ips_cache: tuple[float, str, list[dict[str, str]]] | None = None


def available_server_ips() -> list[dict[str, str]]:
    """Discover public server IPv4/IPv6 addresses from proxy template and live NICs."""
    now_mono = time.monotonic()
    cache_key = str(rt.SUBSCRIBE_DIR)
    if (
        not rt.DRY_RUN
        and rt._available_ips_cache is not None
        and rt._available_ips_cache[1] == cache_key
        and (now_mono - rt._available_ips_cache[0]) < 10.0
    ):
        return copy.deepcopy(rt._available_ips_cache[2])

    seen: set[str] = set()
    items: list[dict[str, str]] = []

    def _add(raw_ip: str) -> None:
        try:
            addr = ipaddress.ip_address(raw_ip.strip("[] "))
        except ValueError:
            return
        if addr.is_loopback or addr.is_link_local or addr.is_multicast or addr.is_unspecified:
            return
        norm = str(addr)
        if norm in seen:
            return
        seen.add(norm)
        items.append({"ip": norm, "family": "ipv6" if addr.version == 6 else "ipv4"})

    try:
        for line in rt.base_proxy_lines():
            ip_val = rt.extract_proxy_server_ip(line)
            if ip_val:
                _add(ip_val)
    except ManagerError:
        pass

    if not rt.DRY_RUN and rt.command_exists("ip"):
        res = rt.run(["ip", "-o", "addr", "show", "scope", "global"], check=False, capture=True)
        for line in res.stdout.splitlines():
            if re.search(r"\b(?:tentative|dadfailed)\b", line):
                continue
            m = re.search(r"\binet6?\s+([0-9a-fA-F:.]+)/\d+", line)
            if not m:
                continue
            try:
                addr = ipaddress.ip_address(m.group(1))
            except ValueError:
                continue
            if addr.is_private or not addr.is_global:
                continue
            _add(str(addr))

    if not rt.DRY_RUN:
        rt._available_ips_cache = (now_mono, cache_key, copy.deepcopy(items))
    return items


def parse_assigned_ips(value: object, *, validate_available: bool = False) -> list[str]:
    if value is None or value == "":
        return []
    raw_list: object = value
    if isinstance(value, str):
        try:
            raw_list = json.loads(value)
        except json.JSONDecodeError as exc:
            raise ManagerError("assigned_ips 必须是 IP 地址数组。") from exc
    if not isinstance(raw_list, list):
        raise ManagerError("assigned_ips 必须是 IP 地址数组。")
    normalized: list[str] = []
    seen: set[str] = set()
    for item in raw_list:
        if not isinstance(item, str):
            raise ManagerError("assigned_ips 中的每一项都必须是字符串形式的 IP 地址。")
        cleaned = item.strip().strip("[]")
        if not cleaned:
            continue
        try:
            ip_str = str(ipaddress.ip_address(cleaned))
        except ValueError as exc:
            raise ManagerError(f"无效的 IP 地址：{item}") from exc
        if ip_str not in seen:
            seen.add(ip_str)
            normalized.append(ip_str)
    if validate_available and normalized:
        avail = {entry["ip"] for entry in rt.available_server_ips()}
        if avail:
            unknown = [ip for ip in normalized if ip not in avail]
            if unknown:
                raise ManagerError(f"所选 IP 不在当前服务器可用地址列表中：{', '.join(unknown)}")
    return normalized


def parse_user_assigned_ips(raw: object) -> list[str]:
    try:
        return rt.parse_assigned_ips(raw, validate_available=False)
    except ManagerError:
        return []


def is_user_expired(row: sqlite3.Row, today: str | None = None) -> bool:
    if row["is_admin"]:
        return False
    expires_at = row["expires_at"]
    if not expires_at:
        return False
    ref = rt.today_cn_str() if today is None else today
    return ref > expires_at


def expires_at_unix_ts(expires_at: str) -> int | None:
    if not expires_at:
        return None
    date_obj = dt.date.fromisoformat(expires_at)
    end_of_day = dt.datetime(
        date_obj.year, date_obj.month, date_obj.day, 23, 59, 59, tzinfo=rt.TZ_CN
    )
    return int(end_of_day.timestamp())


def billing_cycle_start(reset_day: int, today: dt.date | None = None) -> str:
    ref = rt.now_cn().date() if today is None else today
    clamped = min(reset_day, calendar.monthrange(ref.year, ref.month)[1])
    if ref.day >= clamped:
        return dt.date(ref.year, ref.month, clamped).isoformat()
    if ref.month == 1:
        prev_year, prev_month = ref.year - 1, 12
    else:
        prev_year, prev_month = ref.year, ref.month - 1
    prev_clamped = min(reset_day, calendar.monthrange(prev_year, prev_month)[1])
    return dt.date(prev_year, prev_month, prev_clamped).isoformat()


def current_traffic_month(reset_day: int | None = None) -> str:
    day = rt.DEFAULT_BILLING_RESET_DAY if reset_day is None else reset_day
    return rt.billing_cycle_start(day)


def billing_reset_day(conn: sqlite3.Connection) -> int:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.BILLING_RESET_DAY_META_KEY,)
    ).fetchone()
    try:
        value = int(row["value"]) if row is not None else rt.DEFAULT_BILLING_RESET_DAY
    except (TypeError, ValueError):
        value = rt.DEFAULT_BILLING_RESET_DAY
    if not 1 <= value <= 31:
        value = rt.DEFAULT_BILLING_RESET_DAY
    return value


def current_billing_cycle(conn: sqlite3.Connection) -> str:
    day = rt.billing_reset_day(conn)
    if day == rt.DEFAULT_BILLING_RESET_DAY:
        return rt.current_traffic_month()
    try:
        return rt.current_traffic_month(day)
    except TypeError:
        return rt.current_traffic_month()


def set_billing_reset_day(conn: sqlite3.Connection, day: int) -> None:
    valid_day = rt.parse_billing_reset_day(day)
    new_cycle = rt.billing_cycle_start(valid_day)
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.BILLING_RESET_DAY_META_KEY, str(valid_day)),
    )
    # Protect current month usage from accidental reset when changing billing day.
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.TRAFFIC_MONTH_META_KEY, new_cycle),
    )
    # Keep users following the server cycle aligned so they do not reset immediately.
    conn.execute(
        "UPDATE users SET traffic_cycle_start=? WHERE is_admin=1 OR expires_at=''",
        (new_cycle,),
    )
    conn.commit()


def auto_disable_over_quota(conn: sqlite3.Connection) -> bool:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.AUTO_DISABLE_META_KEY,)
    ).fetchone()
    return row is not None and row["value"] == "1"


def set_auto_disable_over_quota(conn: sqlite3.Connection, enabled: bool) -> None:
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.AUTO_DISABLE_META_KEY, "1" if enabled else "0"),
    )
    conn.commit()


def qos_enabled(conn: sqlite3.Connection) -> bool:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.QOS_ENABLED_META_KEY,)
    ).fetchone()
    if row is None:
        return True
    return row["value"] == "1"


def set_qos_enabled(conn: sqlite3.Connection, enabled: bool) -> None:
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.QOS_ENABLED_META_KEY, "1" if enabled else "0"),
    )
    conn.commit()


def qos_total_mbps(conn: sqlite3.Connection) -> int:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.QOS_TOTAL_MBPS_META_KEY,)
    ).fetchone()
    try:
        value = int(row["value"]) if row is not None else rt.DEFAULT_QOS_TOTAL_MBPS
    except (TypeError, ValueError):
        value = rt.DEFAULT_QOS_TOTAL_MBPS
    if not rt.MIN_QOS_TOTAL_MBPS <= value <= rt.MAX_QOS_TOTAL_MBPS:
        value = rt.DEFAULT_QOS_TOTAL_MBPS
    return value


def set_qos_total_mbps(conn: sqlite3.Connection, mbps: int) -> None:
    valid = rt.parse_qos_total_mbps(mbps)
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.QOS_TOTAL_MBPS_META_KEY, str(valid)),
    )
    conn.commit()


def parse_qos_profile(value: object) -> str:
    if not isinstance(value, str) or value not in rt.QOS_PROFILES:
        raise ManagerError("qos_profile 必须是 balanced、admin_first、dual_high 或 fair。")
    return value


def qos_weights_for(profile: str) -> dict[str, int]:
    spec = rt.QOS_PROFILES.get(profile, rt.QOS_PROFILES[rt.DEFAULT_QOS_PROFILE])
    return {
        "admin": int(spec["admin"]),
        "vip": int(spec["vip"]),
        "standard": int(spec["standard"]),
    }


def qos_profile(conn: sqlite3.Connection) -> str:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.QOS_PROFILE_META_KEY,)
    ).fetchone()
    if row is not None and row["value"] in rt.QOS_PROFILES:
        return row["value"]
    return rt.DEFAULT_QOS_PROFILE


def set_qos_profile(conn: sqlite3.Connection, profile: str) -> None:
    valid = rt.parse_qos_profile(profile)
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.QOS_PROFILE_META_KEY, valid),
    )
    conn.commit()


def parse_night_free_time(value: object, label: str = "时间") -> str:
    if not isinstance(value, str):
        raise ManagerError(f"{label}格式无效，请使用HH:MM（如00:00）。")
    cleaned = value.strip()
    if not rt.TIME_HHMM_RE.fullmatch(cleaned):
        raise ManagerError(f"{label}格式无效，请使用24小时制HH:MM（00:00–23:59）。")
    if cleaned == "24:00":
        return "00:00"
    return cleaned


def _hhmm_to_minutes(hhmm: str) -> int:
    hour_str, minute_str = hhmm.split(":", 1)
    return int(hour_str) * 60 + int(minute_str)


def _minutes_to_hhmm(minutes: int) -> str:
    norm = minutes % 1440
    return f"{norm // 60:02d}:{norm % 60:02d}"


def validate_night_free_window(start_raw: object, end_raw: object) -> tuple[str, str]:
    start_hhmm = rt.parse_night_free_time(start_raw, "免费时段开始时间")
    end_hhmm = rt.parse_night_free_time(end_raw, "免费时段结束时间")
    start_min = rt._hhmm_to_minutes(start_hhmm)
    end_min = rt._hhmm_to_minutes(end_hhmm)
    if start_min == end_min:
        raise ManagerError("免费时段开始时间与结束时间不能相同。")
    duration = (end_min - start_min) % 1440
    if duration < rt.MIN_NIGHT_FREE_DURATION_MIN or duration > 1440 - rt.MIN_NIGHT_FREE_DURATION_MIN:
        raise ManagerError("免费时段总时长需在10分钟至23小时50分钟之间。")
    return start_hhmm, end_hhmm


def night_free_enabled(conn: sqlite3.Connection) -> bool:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.NIGHT_FREE_ENABLED_META_KEY,)
    ).fetchone()
    return row is not None and row["value"] == "1"


def set_night_free_enabled(conn: sqlite3.Connection, enabled: bool) -> None:
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.NIGHT_FREE_ENABLED_META_KEY, "1" if enabled else "0"),
    )
    conn.commit()


def night_free_window(conn: sqlite3.Connection) -> tuple[str, str]:
    s_row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.NIGHT_FREE_START_META_KEY,)
    ).fetchone()
    e_row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.NIGHT_FREE_END_META_KEY,)
    ).fetchone()
    raw_start = s_row["value"] if s_row is not None else rt.DEFAULT_NIGHT_FREE_START
    raw_end = e_row["value"] if e_row is not None else rt.DEFAULT_NIGHT_FREE_END
    try:
        return rt.validate_night_free_window(raw_start, raw_end)
    except ManagerError:
        return rt.DEFAULT_NIGHT_FREE_START, rt.DEFAULT_NIGHT_FREE_END


def set_night_free_window(conn: sqlite3.Connection, start_raw: object, end_raw: object) -> tuple[str, str]:
    start_hhmm, end_hhmm = rt.validate_night_free_window(start_raw, end_raw)
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.NIGHT_FREE_START_META_KEY, start_hhmm),
    )
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.NIGHT_FREE_END_META_KEY, end_hhmm),
    )
    conn.commit()
    return start_hhmm, end_hhmm


def parse_night_free_buffer_minutes(value: object, label: str = "缓冲分钟数") -> int:
    if isinstance(value, bool):
        raise ManagerError(f"{label}必须是 {rt.MIN_NIGHT_FREE_BUFFER_MIN} 到 {rt.MAX_NIGHT_FREE_BUFFER_MIN} 之间的整数。")
    if isinstance(value, int):
        num = value
    elif isinstance(value, str) and re.fullmatch(r"\d+", value.strip()):
        num = int(value.strip())
    else:
        raise ManagerError(f"{label}必须是 {rt.MIN_NIGHT_FREE_BUFFER_MIN} 到 {rt.MAX_NIGHT_FREE_BUFFER_MIN} 之间的整数。")
    if not rt.MIN_NIGHT_FREE_BUFFER_MIN <= num <= rt.MAX_NIGHT_FREE_BUFFER_MIN:
        raise ManagerError(f"{label}必须是 {rt.MIN_NIGHT_FREE_BUFFER_MIN} 到 {rt.MAX_NIGHT_FREE_BUFFER_MIN} 之间的整数。")
    return num


def night_free_buffers(conn: sqlite3.Connection) -> tuple[int, int]:
    s_row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.NIGHT_FREE_START_DELAY_META_KEY,)
    ).fetchone()
    e_row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.NIGHT_FREE_END_LEAD_META_KEY,)
    ).fetchone()
    try:
        start_delay = int(s_row["value"]) if s_row is not None else rt.NIGHT_FREE_START_DELAY_MIN
    except (TypeError, ValueError):
        start_delay = rt.NIGHT_FREE_START_DELAY_MIN
    try:
        end_lead = int(e_row["value"]) if e_row is not None else rt.NIGHT_FREE_END_LEAD_MIN
    except (TypeError, ValueError):
        end_lead = rt.NIGHT_FREE_END_LEAD_MIN
    start_delay = min(max(start_delay, rt.MIN_NIGHT_FREE_BUFFER_MIN), rt.MAX_NIGHT_FREE_BUFFER_MIN)
    end_lead = min(max(end_lead, rt.MIN_NIGHT_FREE_BUFFER_MIN), rt.MAX_NIGHT_FREE_BUFFER_MIN)
    return start_delay, end_lead


def set_night_free_buffers(
    conn: sqlite3.Connection, start_delay_raw: object, end_lead_raw: object
) -> tuple[int, int]:
    start_delay = rt.parse_night_free_buffer_minutes(start_delay_raw, "开启延后缓冲")
    end_lead = rt.parse_night_free_buffer_minutes(end_lead_raw, "结束提前缓冲")
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.NIGHT_FREE_START_DELAY_META_KEY, str(start_delay)),
    )
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.NIGHT_FREE_END_LEAD_META_KEY, str(end_lead)),
    )
    conn.commit()
    return start_delay, end_lead


def parse_ipv4_leak_alert_mb(value: object) -> int:
    if isinstance(value, bool):
        raise ManagerError(f"白天IPv4告警阈值必须是 0 到 {rt.MAX_IPV4_LEAK_ALERT_MB} 之间的整数（MB，0表示关闭）。")
    if isinstance(value, int):
        num = value
    elif isinstance(value, str) and re.fullmatch(r"\d+", value.strip()):
        num = int(value.strip())
    else:
        raise ManagerError(f"白天IPv4告警阈值必须是 0 到 {rt.MAX_IPV4_LEAK_ALERT_MB} 之间的整数（MB，0表示关闭）。")
    if not 0 <= num <= rt.MAX_IPV4_LEAK_ALERT_MB:
        raise ManagerError(f"白天IPv4告警阈值必须是 0 到 {rt.MAX_IPV4_LEAK_ALERT_MB} 之间的整数（MB，0表示关闭）。")
    return num


def ipv4_leak_alert_mb(conn: sqlite3.Connection) -> int:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.IPV4_LEAK_ALERT_MB_META_KEY,)
    ).fetchone()
    try:
        num = int(row["value"]) if row is not None else rt.DEFAULT_IPV4_LEAK_ALERT_MB
    except (TypeError, ValueError):
        num = rt.DEFAULT_IPV4_LEAK_ALERT_MB
    return min(max(num, 0), rt.MAX_IPV4_LEAK_ALERT_MB)


def set_ipv4_leak_alert_mb(conn: sqlite3.Connection, value: object) -> int:
    valid = rt.parse_ipv4_leak_alert_mb(value)
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.IPV4_LEAK_ALERT_MB_META_KEY, str(valid)),
    )
    conn.commit()
    return valid


def night_free_status(
    conn: sqlite3.Connection, *, now: dt.datetime | None = None
) -> dict[str, object]:
    enabled = rt.night_free_enabled(conn)
    start_hhmm, end_hhmm = rt.night_free_window(conn)
    start_delay, end_lead = rt.night_free_buffers(conn)
    start_min = rt._hhmm_to_minutes(start_hhmm)
    end_min = rt._hhmm_to_minutes(end_hhmm)
    raw_duration = (end_min - start_min) % 1440
    if start_delay + end_lead >= raw_duration:
        eff_duration = 0
        eff_start_min = start_min
        eff_end_min = start_min
    else:
        eff_start_min = (start_min + start_delay) % 1440
        eff_end_min = (end_min - end_lead) % 1440
        eff_duration = (eff_end_min - eff_start_min) % 1440
    current = now.astimezone(rt.TZ_CN) if now is not None else rt.now_cn()
    cur_min = current.hour * 60 + current.minute
    in_window = eff_duration > 0 and (((cur_min - eff_start_min) % 1440) < eff_duration)
    return {
        "enabled": enabled,
        "start_time": start_hhmm,
        "end_time": end_hhmm,
        "effective_start": rt._minutes_to_hhmm(eff_start_min),
        "effective_end": rt._minutes_to_hhmm(eff_end_min),
        "start_delay_minutes": start_delay,
        "end_lead_minutes": end_lead,
        "in_window_now": in_window,
        "active_now": bool(enabled and in_window),
    }


def is_night_free_active_now(
    conn: sqlite3.Connection, *, now: dt.datetime | None = None
) -> bool:
    return bool(rt.night_free_status(conn, now=now)["active_now"])


def server_monthly_quota(conn: sqlite3.Connection) -> int:
    row = conn.execute("SELECT value FROM meta WHERE key=?", (rt.SERVER_QUOTA_META_KEY,)).fetchone()
    try:
        value = int(row["value"]) if row is not None else rt.DEFAULT_SERVER_MONTHLY_QUOTA
    except (TypeError, ValueError):
        value = rt.DEFAULT_SERVER_MONTHLY_QUOTA
    if value <= 0 or value > 2 ** 63 - 1:
        value = rt.DEFAULT_SERVER_MONTHLY_QUOTA
    return value


def set_server_monthly_quota(conn: sqlite3.Connection, quota_bytes: int) -> None:
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.SERVER_QUOTA_META_KEY, str(quota_bytes)),
    )
    conn.commit()


def server_cycle_usage(conn: sqlite3.Connection) -> tuple[int, int]:
    """Return (upload_bytes, download_bytes) accumulated in the current server billing cycle."""
    rows = conn.execute(
        "SELECT key, value FROM meta WHERE key IN (?, ?)",
        (rt.SERVER_CYCLE_UPLOAD_META_KEY, rt.SERVER_CYCLE_DOWNLOAD_META_KEY),
    ).fetchall()
    values = {str(r["key"]): r["value"] for r in rows}

    def _parse(raw: object) -> int:
        try:
            num = int(raw) if raw is not None else 0
        except (TypeError, ValueError):
            num = 0
        return max(num, 0)

    return (
        _parse(values.get(rt.SERVER_CYCLE_UPLOAD_META_KEY)),
        _parse(values.get(rt.SERVER_CYCLE_DOWNLOAD_META_KEY)),
    )


def set_server_cycle_usage(
    conn: sqlite3.Connection, upload_bytes: int, download_bytes: int
) -> None:
    up_val = max(int(upload_bytes), 0)
    down_val = max(int(download_bytes), 0)
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.SERVER_CYCLE_UPLOAD_META_KEY, str(up_val)),
    )
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (rt.SERVER_CYCLE_DOWNLOAD_META_KEY, str(down_val)),
    )


def add_server_cycle_usage(
    conn: sqlite3.Connection, delta_up: int, delta_down: int
) -> None:
    up_inc = max(int(delta_up), 0)
    down_inc = max(int(delta_down), 0)
    if up_inc == 0 and down_inc == 0:
        return
    cur_up, cur_down = rt.server_cycle_usage(conn)
    rt.set_server_cycle_usage(conn, cur_up + up_inc, cur_down + down_inc)


def init_server_cycle_usage_if_missing(conn: sqlite3.Connection) -> None:
    existing = {
        str(r["key"])
        for r in conn.execute(
            "SELECT key FROM meta WHERE key IN (?, ?)",
            (rt.SERVER_CYCLE_UPLOAD_META_KEY, rt.SERVER_CYCLE_DOWNLOAD_META_KEY),
        ).fetchall()
    }
    if (
        rt.SERVER_CYCLE_UPLOAD_META_KEY in existing
        and rt.SERVER_CYCLE_DOWNLOAD_META_KEY in existing
    ):
        return
    cycle_start = rt.current_billing_cycle(conn)
    daily_row = conn.execute(
        "SELECT COUNT(*) AS cnt, COALESCE(SUM(upload_bytes), 0) AS up, "
        "COALESCE(SUM(download_bytes), 0) AS down FROM daily_usage WHERE day >= ?",
        (cycle_start,),
    ).fetchone()
    if daily_row is not None and int(daily_row["cnt"]) > 0:
        init_up = int(daily_row["up"])
        init_down = int(daily_row["down"])
    else:
        users_row = conn.execute(
            "SELECT COALESCE(SUM(upload_bytes), 0) AS up, "
            "COALESCE(SUM(download_bytes), 0) AS down FROM users"
        ).fetchone()
        init_up = int(users_row["up"]) if users_row is not None else 0
        init_down = int(users_row["down"]) if users_row is not None else 0
    if rt.SERVER_CYCLE_UPLOAD_META_KEY not in existing:
        conn.execute(
            "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
            (rt.SERVER_CYCLE_UPLOAD_META_KEY, str(max(init_up, 0))),
        )
    if rt.SERVER_CYCLE_DOWNLOAD_META_KEY not in existing:
        conn.execute(
            "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
            (rt.SERVER_CYCLE_DOWNLOAD_META_KEY, str(max(init_down, 0))),
        )


def user_cycle_start_for_expiry(
    conn: sqlite3.Connection, expires_at: str, *, is_admin: bool = False, today: dt.date | None = None
) -> str:
    """Return the UTC+8 cycle start date (YYYY-MM-DD) for a user given their expires_at."""
    if is_admin or not expires_at:
        if today is None:
            return rt.current_billing_cycle(conn)
        return rt.billing_cycle_start(rt.billing_reset_day(conn), today)
    try:
        reset_day = dt.date.fromisoformat(expires_at).day
    except ValueError:
        if today is None:
            return rt.current_billing_cycle(conn)
        return rt.billing_cycle_start(rt.billing_reset_day(conn), today)
    return rt.billing_cycle_start(reset_day, today)


def should_reset_user_cycle(
    is_admin: bool, expires_at: str, target_cycle: str, prev_cycle: str
) -> bool:
    """Determine whether a user with an explicit expires_at should roll over."""
    if not prev_cycle or target_cycle <= prev_cycle:
        return False
    # Never reset in the final expiry month (or after expiry) so the user does not
    # gain a fresh full quota on their last valid day.
    if not is_admin and expires_at and target_cycle >= expires_at:
        return False
    return True


def next_billing_date(reset_day: int, ref_date: dt.date | None = None) -> dt.date:
    """Return the next UTC+8 date strictly after ref_date falling on reset_day (clamped)."""
    ref = rt.now_cn().date() if ref_date is None else ref_date
    clamped = min(max(reset_day, 1), calendar.monthrange(ref.year, ref.month)[1])
    if ref.day < clamped:
        return dt.date(ref.year, ref.month, clamped)
    if ref.month == 12:
        next_year, next_month = ref.year + 1, 1
    else:
        next_year, next_month = ref.year, ref.month + 1
    next_clamped = min(max(reset_day, 1), calendar.monthrange(next_year, next_month)[1])
    return dt.date(next_year, next_month, next_clamped)


def user_cycle_info(
    conn: sqlite3.Connection,
    row: sqlite3.Row,
    *,
    server_reset_day: int | None = None,
    today: dt.date | None = None,
) -> dict[str, object]:
    """Compute effective reset metadata for UI display and API responses."""
    ref = rt.now_cn().date() if today is None else today
    today_str = ref.isoformat()
    srv_day = rt.billing_reset_day(conn) if server_reset_day is None else server_reset_day
    is_admin = bool(row["is_admin"])
    expires_at = "" if is_admin else (row["expires_at"] or "")
    cycle_start = (
        (row["traffic_cycle_start"] if "traffic_cycle_start" in row.keys() else "") or ""
    )
    if not expires_at:
        nxt = rt.next_billing_date(srv_day, ref).isoformat()
        return {
            "traffic_cycle_start": cycle_start or rt.billing_cycle_start(srv_day, ref),
            "reset_day": srv_day,
            "reset_source": "server",
            "next_reset_date": nxt,
        }
    try:
        reset_day = dt.date.fromisoformat(expires_at).day
    except ValueError:
        nxt = rt.next_billing_date(srv_day, ref).isoformat()
        return {
            "traffic_cycle_start": cycle_start or rt.billing_cycle_start(srv_day, ref),
            "reset_day": srv_day,
            "reset_source": "server",
            "next_reset_date": nxt,
        }
    effective_cycle_start = cycle_start or rt.billing_cycle_start(reset_day, ref)
    nxt = rt.next_billing_date(reset_day, ref).isoformat()
    if today_str > expires_at or nxt >= expires_at:
        return {
            "traffic_cycle_start": effective_cycle_start,
            "reset_day": reset_day,
            "reset_source": "expiry_only",
            "next_reset_date": "",
        }
    return {
        "traffic_cycle_start": effective_cycle_start,
        "reset_day": reset_day,
        "reset_source": "expires_at",
        "next_reset_date": nxt,
    }


def rollover_monthly_usage(conn: sqlite3.Connection) -> tuple[bool, bool]:
    """Reset server and per-user usage when their respective UTC+8 billing cycles advance.

    - Admins and non-admin users without expires_at follow the server billing_reset_day.
    - Non-admin users with expires_at use expires_at.day (short-month clamped) as their
      monthly reset day, and skip reset in their final expiry month (target_cycle >= expires_at).
    - Server monthly counters reset only when the server billing cycle advances.

    Returns (rolled_over, users_state_changed).
    """
    server_cycle = rt.current_billing_cycle(conn)
    row = conn.execute("SELECT value FROM meta WHERE key=?", (rt.TRAFFIC_MONTH_META_KEY,)).fetchone()
    prev_server_cycle = row["value"] if row is not None else server_cycle
    # Use forward comparison so a backward clock jump never wipes monthly totals.
    server_rolled_over = prev_server_cycle < server_cycle

    stamp = rt.now_iso()
    today = rt.today_cn_str()
    today_date = dt.date.fromisoformat(today) if rt.DATE_RE.fullmatch(today) else rt.now_cn().date()
    users = rt.all_users(conn)

    # Pre-check whether ANY user (server-cycle or per-user expires_at cycle) will reset.
    any_user_will_reset = False
    planned_targets: list[tuple[sqlite3.Row, bool, str, str, str, bool]] = []
    for u in users:
        is_admin = bool(u["is_admin"])
        expires_at = "" if is_admin else (u["expires_at"] or "")
        if expires_at:
            target_cycle = rt.user_cycle_start_for_expiry(
                conn, expires_at, is_admin=False, today=today_date
            )
        else:
            target_cycle = server_cycle
        prev_user_cycle = (
            (u["traffic_cycle_start"] if "traffic_cycle_start" in u.keys() else "") or ""
        )
        if not expires_at:
            if not prev_user_cycle:
                prev_user_cycle = prev_server_cycle
            should_reset = server_rolled_over or (prev_user_cycle < target_cycle)
        elif not prev_user_cycle:
            should_reset = False
        else:
            should_reset = rt.should_reset_user_cycle(
                is_admin, expires_at, target_cycle, prev_user_cycle
            )
        if should_reset:
            any_user_will_reset = True
        planned_targets.append((u, is_admin, expires_at, target_cycle, prev_user_cycle, should_reset))

    # Flush pending firewall deltas before ANY rollover reset so tail traffic stays in
    # the previous cycle rather than leaking into the newly reset cycle or being dropped.
    if server_rolled_over or any_user_will_reset:
        rt.flush_counter_deltas(conn)

    user_rolled_over = False
    reenabled = False
    db_changed = False

    for u, is_admin, expires_at, target_cycle, prev_user_cycle, should_reset in planned_targets:
        if expires_at and not prev_user_cycle:
            # Legacy row without cycle marker: backfill without zeroing usage.
            conn.execute(
                "UPDATE users SET traffic_cycle_start=?, updated_at=? WHERE id=?",
                (target_cycle, stamp, u["id"]),
            )
            db_changed = True
            continue

        if should_reset:
            conn.execute(
                """UPDATE users SET upload_bytes=0, download_bytes=0,
                   traffic_cycle_start=?, updated_at=? WHERE id=?""",
                (target_cycle, stamp, u["id"]),
            )
            user_rolled_over = True
            db_changed = True
            if (
                not is_admin
                and not u["enabled"]
                and u["disabled_reason"] == "quota"
                and (not expires_at or expires_at >= today)
            ):
                conn.execute(
                    "UPDATE users SET enabled=1, disabled_reason='', updated_at=? WHERE id=?",
                    (stamp, u["id"]),
                )
                reenabled = True
        elif not expires_at and prev_user_cycle != target_cycle:
            conn.execute(
                "UPDATE users SET traffic_cycle_start=?, updated_at=? WHERE id=?",
                (target_cycle, stamp, u["id"]),
            )
            db_changed = True

    if server_rolled_over:
        rt.set_server_cycle_usage(conn, 0, 0)
        conn.execute(
            "INSERT INTO meta(key,value) VALUES (?,?) "
            "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
            (rt.TRAFFIC_MONTH_META_KEY, server_cycle),
        )
        db_changed = True

    if db_changed:
        conn.commit()
    if server_rolled_over:
        rt.sync_counter_rules(conn, flush=False)
    return (server_rolled_over or user_rolled_over), reenabled


def enforce_user_policies(conn: sqlite3.Connection) -> tuple[bool, list[int]]:
    """Enforce expiry and over-quota auto-disable policies on non-admin users."""
    today = rt.today_cn_str()
    auto_disable = rt.auto_disable_over_quota(conn)
    stamp = rt.now_iso()
    changed = False
    removed_ports: list[int] = []
    for row in rt.all_users(conn):
        if row["is_admin"] or not row["enabled"]:
            continue
        if rt.is_user_expired(row, today):
            conn.execute(
                "UPDATE users SET enabled=0, disabled_reason='expired', updated_at=? WHERE id=?",
                (stamp, row["id"]),
            )
            changed = True
            removed_ports.extend(rt.user_ports(row, include_stale_tuic=True))
            continue
        used = row["upload_bytes"] + row["download_bytes"]
        if auto_disable and row["quota_bytes"] > 0 and used >= row["quota_bytes"]:
            conn.execute(
                "UPDATE users SET enabled=0, disabled_reason='quota', updated_at=? WHERE id=?",
                (stamp, row["id"]),
            )
            changed = True
            removed_ports.extend(rt.user_ports(row, include_stale_tuic=True))
    if changed:
        conn.commit()
    return changed, removed_ports


def maybe_recover_user(conn: sqlite3.Connection, row: sqlite3.Row) -> bool:
    """Auto-reenable a user disabled by quota/expiry once the blocking condition is resolved."""
    if row["is_admin"] or row["enabled"]:
        return False
    reason = row["disabled_reason"]
    if reason not in {"quota", "expired"}:
        return False
    if rt.is_user_expired(row):
        return False
    used = row["upload_bytes"] + row["download_bytes"]
    over_quota = row["quota_bytes"] > 0 and used >= row["quota_bytes"]
    if reason == "quota" and over_quota:
        return False
    if reason == "expired" and rt.auto_disable_over_quota(conn) and over_quota:
        conn.execute(
            "UPDATE users SET disabled_reason='quota', updated_at=? WHERE id=?",
            (rt.now_iso(), row["id"]),
        )
        conn.commit()
        return False
    conn.execute(
        "UPDATE users SET enabled=1, disabled_reason='', updated_at=? WHERE id=?",
        (rt.now_iso(), row["id"]),
    )
    conn.commit()
    return True

__all__ = ['DEFAULT_SERVER_MONTHLY_QUOTA', 'SERVER_QUOTA_META_KEY', 'TRAFFIC_MONTH_META_KEY', 'SERVER_CYCLE_UPLOAD_META_KEY', 'SERVER_CYCLE_DOWNLOAD_META_KEY', 'BILLING_RESET_DAY_META_KEY', 'AUTO_DISABLE_META_KEY', 'QOS_ENABLED_META_KEY', 'QOS_TOTAL_MBPS_META_KEY', 'QOS_PROFILE_META_KEY', 'NIGHT_FREE_ENABLED_META_KEY', 'NIGHT_FREE_START_META_KEY', 'NIGHT_FREE_END_META_KEY', 'NIGHT_FREE_START_DELAY_META_KEY', 'NIGHT_FREE_END_LEAD_META_KEY', 'IPV4_LEAK_ALERT_MB_META_KEY', 'DEFAULT_NIGHT_FREE_START', 'DEFAULT_NIGHT_FREE_END', 'NIGHT_FREE_START_DELAY_MIN', 'NIGHT_FREE_END_LEAD_MIN', 'MIN_NIGHT_FREE_BUFFER_MIN', 'MAX_NIGHT_FREE_BUFFER_MIN', 'DEFAULT_IPV4_LEAK_ALERT_MB', 'MAX_IPV4_LEAK_ALERT_MB', 'MIN_NIGHT_FREE_DURATION_MIN', 'TIME_HHMM_RE', 'DEFAULT_BILLING_RESET_DAY', 'DEFAULT_QOS_TOTAL_MBPS', 'MIN_QOS_TOTAL_MBPS', 'MAX_QOS_TOTAL_MBPS', 'DEFAULT_QOS_PROFILE', 'QOS_PROFILES', 'QOS_WEIGHTS', 'VALID_PRIORITIES', 'VALID_NON_ADMIN_PRIORITIES', 'MAX_NOTE_LENGTH', 'MAX_SPEED_MBPS', 'VALID_SUB_MODES', '_available_ips_cache', 'parse_quota_gb', 'parse_server_quota_tb', 'fmt_gb', 'fmt_traffic', 'now_cn', 'today_cn_str', 'parse_billing_reset_day', 'parse_note', 'parse_expires_at', 'parse_sub_mode', 'parse_allowed_modes', 'format_allowed_modes', 'user_allowed_modes', 'parse_priority', 'parse_qos_total_mbps', 'parse_speed_mbps', 'extract_proxy_server_ip', 'available_server_ips', 'parse_assigned_ips', 'parse_user_assigned_ips', 'is_user_expired', 'expires_at_unix_ts', 'billing_cycle_start', 'current_traffic_month', 'billing_reset_day', 'current_billing_cycle', 'set_billing_reset_day', 'auto_disable_over_quota', 'set_auto_disable_over_quota', 'qos_enabled', 'set_qos_enabled', 'qos_total_mbps', 'set_qos_total_mbps', 'parse_qos_profile', 'qos_weights_for', 'qos_profile', 'set_qos_profile', 'parse_night_free_time', '_hhmm_to_minutes', '_minutes_to_hhmm', 'validate_night_free_window', 'night_free_enabled', 'set_night_free_enabled', 'night_free_window', 'set_night_free_window', 'parse_night_free_buffer_minutes', 'night_free_buffers', 'set_night_free_buffers', 'parse_ipv4_leak_alert_mb', 'ipv4_leak_alert_mb', 'set_ipv4_leak_alert_mb', 'night_free_status', 'is_night_free_active_now', 'server_monthly_quota', 'set_server_monthly_quota', 'server_cycle_usage', 'set_server_cycle_usage', 'add_server_cycle_usage', 'init_server_cycle_usage_if_missing', 'user_cycle_start_for_expiry', 'should_reset_user_cycle', 'next_billing_date', 'user_cycle_info', 'rollover_monthly_usage', 'enforce_user_policies', 'maybe_recover_user']

_runtime.register_module('policy', sys.modules[__name__], __all__)
