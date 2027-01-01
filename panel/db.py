#!/usr/bin/env python3
"""panel.db — modular component extracted from sb-user.py."""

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
try:
    import fcntl
except ImportError:
    fcntl = None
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

WORK_DIR = Path(os.environ.get("SB_WORK_DIR", "/etc/sing-box"))


CONF_DIR = WORK_DIR / "conf"


SUBSCRIBE_DIR = WORK_DIR / "subscribe"


USERS_DIR = WORK_DIR / "users"


DB_PATH = WORK_DIR / "users.db"


SING_BOX = WORK_DIR / "sing-box"


ADMIN_PAGE_PATH = WORK_DIR / "admin-page.html"

WEB_DIR = WORK_DIR / "web"


WEB_HOST = "127.0.0.1"


WEB_PORT = int(os.environ.get("SB_USER_WEB_PORT", "18081"))


DRY_RUN = os.environ.get("SB_USER_DRY_RUN") == "1"


GIB = 1024 ** 3


TIB = 1024 ** 4


TZ_CN = dt.timezone(dt.timedelta(hours=8))


DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


LEGACY_MONTH_RE = re.compile(r"^\d{4}-\d{2}$")


USERNAME_RE = re.compile(r"^[A-Za-z0-9_-]{1,32}$")


TOKEN_RE = re.compile(r"^[a-f0-9]{64}$")


IFACE_RE = re.compile(r"^[A-Za-z0-9_.:-]{1,32}$")


ANSI_RE = re.compile(r"\x1b\[[0-9;]*m")


DAILY_USAGE_RETENTION_DAYS = 35


class ManagerError(RuntimeError):
    pass


class WebRequestError(ManagerError):
    def __init__(self, status: int, message: str):
        super().__init__(message)
        self.status = status


def now_iso() -> str:
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat()


def run(cmd: list[str], *, check: bool = True, capture: bool = False) -> subprocess.CompletedProcess[str]:
    if rt.DRY_RUN:
        return subprocess.CompletedProcess(cmd, 0, "", "")
    return subprocess.run(
        cmd,
        check=check,
        text=True,
        stdout=subprocess.PIPE if capture else subprocess.DEVNULL,
        stderr=subprocess.PIPE if capture else subprocess.DEVNULL,
    )


def command_exists(name: str) -> bool:
    return shutil.which(name) is not None


_INIT_LOCK = threading.Lock()
_INITIALIZED_DBS: set[tuple[str, int, int, int, int]] = set()


def _db_init_key(path: Path) -> tuple[str, int, int, int, int] | None:
    try:
        st = path.stat()
    except OSError:
        return None
    if st.st_size <= 0:
        return None
    return (str(path.resolve()), int(st.st_ino), int(st.st_dev), int(st.st_ctime_ns), 1)


def connect(*, fast: bool = False) -> sqlite3.Connection:
    if fast:
        existing_key = _db_init_key(rt.DB_PATH)
        if existing_key is not None:
            with _INIT_LOCK:
                if existing_key in _INITIALIZED_DBS:
                    conn = sqlite3.connect(rt.DB_PATH, timeout=30)
                    conn.row_factory = sqlite3.Row
                    conn.execute("PRAGMA foreign_keys=ON")
                    conn.execute("PRAGMA busy_timeout=30000")
                    return conn
    rt.WORK_DIR.mkdir(parents=True, exist_ok=True)
    os.chmod(rt.WORK_DIR, 0o755)
    conn = sqlite3.connect(rt.DB_PATH, timeout=30)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL")
    conn.execute("PRAGMA synchronous=NORMAL")
    conn.execute("PRAGMA foreign_keys=ON")
    conn.execute("PRAGMA busy_timeout=30000")
    conn.executescript(
        """
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL UNIQUE,
            is_admin INTEGER NOT NULL DEFAULT 0 CHECK (is_admin IN (0, 1)),
            token TEXT NOT NULL UNIQUE,
            password TEXT NOT NULL,
            port INTEGER NOT NULL UNIQUE,
            quota_bytes INTEGER NOT NULL DEFAULT 0 CHECK (quota_bytes >= 0),
            upload_bytes INTEGER NOT NULL DEFAULT 0 CHECK (upload_bytes >= 0),
            download_bytes INTEGER NOT NULL DEFAULT 0 CHECK (download_bytes >= 0),
            last_upload_counter INTEGER NOT NULL DEFAULT 0,
            last_download_counter INTEGER NOT NULL DEFAULT 0,
            last_ipv4_counter INTEGER NOT NULL DEFAULT 0,
            last_ipv6_counter INTEGER NOT NULL DEFAULT 0,
            last_ipv4_leak_at TEXT NOT NULL DEFAULT '',
            enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1)),
            disabled_reason TEXT NOT NULL DEFAULT '',
            note TEXT NOT NULL DEFAULT '',
            expires_at TEXT NOT NULL DEFAULT '',
            traffic_cycle_start TEXT NOT NULL DEFAULT '',
            sub_mode TEXT NOT NULL DEFAULT 'campus' CHECK (sub_mode IN ('campus', 'normal')),
            allowed_modes TEXT NOT NULL DEFAULT 'campus',
            direct_rule_groups TEXT NOT NULL DEFAULT '["cn_papers","en_papers","campus_common","custom","direct_ips","cn_ipv6"]',
            assigned_ips TEXT NOT NULL DEFAULT '[]',
            down_mbps INTEGER NOT NULL DEFAULT 0 CHECK (down_mbps >= 0),
            up_mbps INTEGER NOT NULL DEFAULT 0 CHECK (up_mbps >= 0),
            priority TEXT NOT NULL DEFAULT 'standard' CHECK (priority IN ('admin', 'vip', 'standard')),
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS meta (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS daily_usage (
            day TEXT NOT NULL,
            user_id INTEGER NOT NULL,
            upload_bytes INTEGER NOT NULL DEFAULT 0 CHECK (upload_bytes >= 0),
            download_bytes INTEGER NOT NULL DEFAULT 0 CHECK (download_bytes >= 0),
            ipv4_bytes INTEGER NOT NULL DEFAULT 0 CHECK (ipv4_bytes >= 0),
            ipv6_bytes INTEGER NOT NULL DEFAULT 0 CHECK (ipv6_bytes >= 0),
            daytime_ipv4_bytes INTEGER NOT NULL DEFAULT 0 CHECK (daytime_ipv4_bytes >= 0),
            PRIMARY KEY (day, user_id)
        );
        CREATE TABLE IF NOT EXISTS admin_login_tokens (
            token TEXT PRIMARY KEY,
            expires_at INTEGER NOT NULL,
            created_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS admin_sessions (
            session_id TEXT PRIMARY KEY,
            expires_at INTEGER NOT NULL,
            created_at TEXT NOT NULL
        );
        """
    )
    columns = {row[1] for row in conn.execute("PRAGMA table_info(users)")}

    def _add_column_if_missing(col_name: str, ddl: str) -> bool:
        if col_name in columns:
            return False
        try:
            conn.execute(ddl)
            columns.add(col_name)
            return True
        except sqlite3.OperationalError as exc:
            if "duplicate column name" in str(exc).lower():
                columns.add(col_name)
                return False
            raise

    _add_column_if_missing(
        "tuic_port",
        "ALTER TABLE users ADD COLUMN tuic_port INTEGER NOT NULL DEFAULT 0 CHECK (tuic_port >= 0)",
    )
    _add_column_if_missing(
        "last_ipv4_counter",
        "ALTER TABLE users ADD COLUMN last_ipv4_counter INTEGER NOT NULL DEFAULT 0",
    )
    _add_column_if_missing(
        "last_ipv6_counter",
        "ALTER TABLE users ADD COLUMN last_ipv6_counter INTEGER NOT NULL DEFAULT 0",
    )
    _add_column_if_missing(
        "last_ipv4_leak_at",
        "ALTER TABLE users ADD COLUMN last_ipv4_leak_at TEXT NOT NULL DEFAULT ''",
    )
    daily_columns = {row[1] for row in conn.execute("PRAGMA table_info(daily_usage)")}
    for col_name, ddl in (
        ("ipv4_bytes", "ALTER TABLE daily_usage ADD COLUMN ipv4_bytes INTEGER NOT NULL DEFAULT 0 CHECK (ipv4_bytes >= 0)"),
        ("ipv6_bytes", "ALTER TABLE daily_usage ADD COLUMN ipv6_bytes INTEGER NOT NULL DEFAULT 0 CHECK (ipv6_bytes >= 0)"),
        ("daytime_ipv4_bytes", "ALTER TABLE daily_usage ADD COLUMN daytime_ipv4_bytes INTEGER NOT NULL DEFAULT 0 CHECK (daytime_ipv4_bytes >= 0)"),
    ):
        if col_name not in daily_columns:
            try:
                conn.execute(ddl)
                daily_columns.add(col_name)
            except sqlite3.OperationalError as exc:
                if "duplicate column name" not in str(exc).lower():
                    raise
    _add_column_if_missing(
        "disabled_reason",
        "ALTER TABLE users ADD COLUMN disabled_reason TEXT NOT NULL DEFAULT ''",
    )
    _add_column_if_missing(
        "note",
        "ALTER TABLE users ADD COLUMN note TEXT NOT NULL DEFAULT ''",
    )
    _add_column_if_missing(
        "expires_at",
        "ALTER TABLE users ADD COLUMN expires_at TEXT NOT NULL DEFAULT ''",
    )
    _add_column_if_missing(
        "traffic_cycle_start",
        "ALTER TABLE users ADD COLUMN traffic_cycle_start TEXT NOT NULL DEFAULT ''",
    )
    _add_column_if_missing(
        "sub_mode",
        "ALTER TABLE users ADD COLUMN sub_mode TEXT NOT NULL DEFAULT 'campus' "
        "CHECK (sub_mode IN ('campus', 'normal'))",
    )
    if _add_column_if_missing(
        "allowed_modes",
        "ALTER TABLE users ADD COLUMN allowed_modes TEXT NOT NULL DEFAULT 'campus'",
    ):
        conn.execute(
            "UPDATE users SET allowed_modes = CASE "
            "WHEN sub_mode IN ('campus', 'normal') THEN sub_mode ELSE 'campus' END"
        )
    if _add_column_if_missing(
        "direct_rule_groups",
        "ALTER TABLE users ADD COLUMN direct_rule_groups TEXT NOT NULL "
        f"DEFAULT '{rt.DEFAULT_USER_DIRECT_RULE_GROUPS_JSON}'",
    ):
        if "direct_rules_enabled" in columns:
            conn.execute(
                "UPDATE users SET direct_rule_groups='[]' WHERE direct_rules_enabled=0"
            )
    _add_column_if_missing(
        "assigned_ips",
        "ALTER TABLE users ADD COLUMN assigned_ips TEXT NOT NULL DEFAULT '[]'",
    )
    _add_column_if_missing(
        "down_mbps",
        "ALTER TABLE users ADD COLUMN down_mbps INTEGER NOT NULL DEFAULT 0 CHECK (down_mbps >= 0)",
    )
    _add_column_if_missing(
        "up_mbps",
        "ALTER TABLE users ADD COLUMN up_mbps INTEGER NOT NULL DEFAULT 0 CHECK (up_mbps >= 0)",
    )
    if _add_column_if_missing(
        "priority",
        "ALTER TABLE users ADD COLUMN priority TEXT NOT NULL DEFAULT 'standard' "
        "CHECK (priority IN ('admin', 'vip', 'standard'))",
    ):
        conn.execute(
            "UPDATE users SET priority='admin', down_mbps=0, up_mbps=0, assigned_ips='[]' WHERE is_admin=1"
        )
        conn.execute(
            "UPDATE users SET priority='standard' WHERE is_admin=0"
        )
    conn.execute(
        "CREATE UNIQUE INDEX IF NOT EXISTS idx_users_tuic_port "
        "ON users(tuic_port) WHERE tuic_port > 0"
    )
    conn.execute(
        "CREATE INDEX IF NOT EXISTS idx_daily_usage_user_day "
        "ON daily_usage(user_id, day)"
    )
    conn.execute(
        "CREATE INDEX IF NOT EXISTS idx_admin_login_expires "
        "ON admin_login_tokens(expires_at)"
    )
    conn.execute(
        "CREATE INDEX IF NOT EXISTS idx_admin_sessions_expires "
        "ON admin_sessions(expires_at)"
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.SERVER_QUOTA_META_KEY, str(rt.DEFAULT_SERVER_MONTHLY_QUOTA)),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.BILLING_RESET_DAY_META_KEY, str(rt.DEFAULT_BILLING_RESET_DAY)),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.AUTO_DISABLE_META_KEY, "0"),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.QOS_ENABLED_META_KEY, "1"),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.QOS_TOTAL_MBPS_META_KEY, str(rt.DEFAULT_QOS_TOTAL_MBPS)),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.QOS_PROFILE_META_KEY, rt.DEFAULT_QOS_PROFILE),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.NIGHT_FREE_ENABLED_META_KEY, "0"),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.NIGHT_FREE_START_META_KEY, rt.DEFAULT_NIGHT_FREE_START),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.NIGHT_FREE_END_META_KEY, rt.DEFAULT_NIGHT_FREE_END),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.NIGHT_FREE_START_DELAY_META_KEY, str(rt.NIGHT_FREE_START_DELAY_MIN)),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.NIGHT_FREE_END_LEAD_META_KEY, str(rt.NIGHT_FREE_END_LEAD_MIN)),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (rt.IPV4_LEAK_ALERT_MB_META_KEY, str(rt.DEFAULT_IPV4_LEAK_ALERT_MB)),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (
            rt.DIRECT_RULES_META_KEY,
            json.dumps(rt.DEFAULT_GLOBAL_DIRECT_RULES, ensure_ascii=False, separators=(",", ":")),
        ),
    )
    if conn.execute("SELECT 1 FROM meta WHERE key='direct_ips_group_migrated'").fetchone() is None:
        legacy_all = {"cn_papers", "en_papers", "campus_common", "custom"}
        for urow in conn.execute("SELECT id, direct_rule_groups FROM users").fetchall():
            cur_groups = rt.parse_user_direct_rule_groups(urow["direct_rule_groups"])
            if legacy_all.issubset(set(cur_groups)) and rt.DIRECT_IP_GROUP_ID not in cur_groups:
                cur_groups.append(rt.DIRECT_IP_GROUP_ID)
                conn.execute(
                    "UPDATE users SET direct_rule_groups=? WHERE id=?",
                    (json.dumps(cur_groups, separators=(",", ":")), urow["id"]),
                )
        conn.execute(
            "INSERT OR REPLACE INTO meta(key,value) VALUES ('direct_ips_group_migrated','1')"
        )
    if conn.execute("SELECT 1 FROM meta WHERE key='cn_ipv6_group_migrated'").fetchone() is None:
        legacy_base = {"cn_papers", "en_papers", "campus_common", "custom"}
        for urow in conn.execute("SELECT id, direct_rule_groups FROM users").fetchall():
            cur_groups = rt.parse_user_direct_rule_groups(urow["direct_rule_groups"])
            if legacy_base.issubset(set(cur_groups)) and rt.DIRECT_CN_IPV6_GROUP_ID not in cur_groups:
                cur_groups.append(rt.DIRECT_CN_IPV6_GROUP_ID)
                conn.execute(
                    "UPDATE users SET direct_rule_groups=? WHERE id=?",
                    (json.dumps(cur_groups, separators=(",", ":")), urow["id"]),
                )
        conn.execute(
            "INSERT OR REPLACE INTO meta(key,value) VALUES ('cn_ipv6_group_migrated','1')"
        )
    cycle_id = rt.current_billing_cycle(conn)
    existing_cycle = conn.execute(
        "SELECT value FROM meta WHERE key=?", (rt.TRAFFIC_MONTH_META_KEY,)
    ).fetchone()
    if existing_cycle is None:
        conn.execute(
            "INSERT INTO meta(key,value) VALUES (?,?)",
            (rt.TRAFFIC_MONTH_META_KEY, cycle_id),
        )
    elif rt.LEGACY_MONTH_RE.fullmatch(existing_cycle["value"]):
        # Smooth migration from legacy YYYY-MM to YYYY-MM-DD without zeroing usage.
        if existing_cycle["value"] in {rt.now_cn().strftime("%Y-%m"), cycle_id[:7]}:
            conn.execute(
                "UPDATE meta SET value=? WHERE key=?",
                (cycle_id, rt.TRAFFIC_MONTH_META_KEY),
            )
    # Backfill per-user cycle start markers for legacy rows without zeroing usage.
    for urow in conn.execute(
        "SELECT id, is_admin, expires_at FROM users WHERE traffic_cycle_start=''"
    ).fetchall():
        user_cycle = rt.user_cycle_start_for_expiry(
            conn, urow["expires_at"] or "", is_admin=bool(urow["is_admin"])
        )
        conn.execute(
            "UPDATE users SET traffic_cycle_start=? WHERE id=?",
            (user_cycle, urow["id"]),
        )
    rt.init_server_cycle_usage_if_missing(conn)
    conn.commit()
    try:
        os.chmod(rt.DB_PATH, 0o600)
    except FileNotFoundError:
        pass
    new_key = _db_init_key(rt.DB_PATH)
    if new_key is not None:
        with _INIT_LOCK:
            _INITIALIZED_DBS.add(new_key)
    return conn


def connect_readonly() -> sqlite3.Connection:
    """Open SQLite in read-only mode (WAL-safe, never acquires a write lock)."""
    if not rt.DB_PATH.exists():
        raise WebRequestError(503, "数据库尚未初始化。")
    conn = sqlite3.connect(f"{rt.DB_PATH.resolve().as_uri()}?mode=ro", uri=True, timeout=10)
    conn.row_factory = sqlite3.Row
    return conn


_LOCAL_PROCESS_LOCK = threading.RLock()


@contextlib.contextmanager
def process_lock():
    with _LOCAL_PROCESS_LOCK:
        rt.WORK_DIR.mkdir(parents=True, exist_ok=True)
        lock_path = rt.WORK_DIR / "sb-user.lock"
        with lock_path.open("a+", encoding="utf-8") as lock_file:
            os.chmod(lock_path, 0o600)
            if fcntl is not None:
                fcntl.flock(lock_file.fileno(), fcntl.LOCK_EX)
            yield


def active_users(conn: sqlite3.Connection) -> list[sqlite3.Row]:
    return conn.execute("SELECT * FROM users WHERE enabled=1 ORDER BY id").fetchall()


def all_users(conn: sqlite3.Connection) -> list[sqlite3.Row]:
    return conn.execute("SELECT * FROM users ORDER BY id").fetchall()


def atomic_write(path: Path, content: str, mode: int = 0o600) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=str(path.parent))
    temp = Path(tmp_name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            if hasattr(os, "fchmod"):
                os.fchmod(handle.fileno(), mode)
            handle.write(content)
            handle.flush()
            try:
                os.fsync(handle.fileno())
            except OSError:
                pass
        if not hasattr(os, "fchmod"):
            os.chmod(temp, mode)
        os.replace(temp, path)
    except Exception:
        try:
            temp.unlink(missing_ok=True)
        except OSError:
            pass
        raise


def get_user(conn: sqlite3.Connection, username: str) -> sqlite3.Row:
    row = conn.execute("SELECT * FROM users WHERE username=?", (username,)).fetchone()
    if row is None:
        raise ManagerError(f"用户不存在：{username}")
    return row

__all__ = ['WORK_DIR', 'CONF_DIR', 'SUBSCRIBE_DIR', 'USERS_DIR', 'DB_PATH', 'SING_BOX', 'ADMIN_PAGE_PATH', 'WEB_DIR', 'WEB_HOST', 'WEB_PORT', 'DRY_RUN', 'GIB', 'TIB', 'TZ_CN', 'DATE_RE', 'LEGACY_MONTH_RE', 'USERNAME_RE', 'TOKEN_RE', 'IFACE_RE', 'ANSI_RE', 'DAILY_USAGE_RETENTION_DAYS', 'ManagerError', 'WebRequestError', 'now_iso', 'run', 'command_exists', 'atomic_write', 'connect', 'connect_readonly', 'process_lock', 'active_users', 'all_users', 'get_user']

_runtime.register_module('db', sys.modules[__name__], __all__)
