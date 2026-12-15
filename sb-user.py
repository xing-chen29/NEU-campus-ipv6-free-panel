#!/usr/bin/env python3
"""Small multi-user manager for sing-box Hysteria2/TUIC deployments.

Each managed user receives a dedicated UDP port for each installed protocol.
Linux firewall counters on those ports provide persistent per-user accounting without
depending on the optional sing-box v2ray_api build tag.

Based on SkYFly2233/NEU-campus-free (GNU GPL v3.0).
Modified by xing-chen29 (2026-12-06) to add UTC+8 billing cycles, expiry/auto-disable
policies, campus/normal subscription modes, server health monitoring, access-stack
detection, self-hosted direct rules, and 30-day traffic history.
Licensed under GNU GPL v3.0.
"""

from __future__ import annotations

import argparse
import calendar
import concurrent.futures
import contextlib
import copy
import datetime as dt
import decimal
import html
import http.server
import io
import ipaddress
import json
import os
import re
import secrets
import shutil
import socket
import sqlite3
import ssl
import subprocess
import sys
import threading
import time
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

try:
    import fcntl
except ImportError:  # Windows unit tests; deployed targets are Linux.
    fcntl = None


WORK_DIR = Path(os.environ.get("SB_WORK_DIR", "/etc/sing-box"))
CONF_DIR = WORK_DIR / "conf"
SUBSCRIBE_DIR = WORK_DIR / "subscribe"
USERS_DIR = WORK_DIR / "users"
DB_PATH = WORK_DIR / "users.db"
SING_BOX = WORK_DIR / "sing-box"
ADMIN_PAGE_PATH = WORK_DIR / "admin-page.html"
WEB_HOST = "127.0.0.1"
WEB_PORT = int(os.environ.get("SB_USER_WEB_PORT", "18081"))
DRY_RUN = os.environ.get("SB_USER_DRY_RUN") == "1"
GIB = 1024 ** 3
TIB = 1024 ** 4
DEFAULT_SERVER_MONTHLY_QUOTA = 4 * TIB
SERVER_QUOTA_META_KEY = "server_monthly_quota_bytes"
TRAFFIC_MONTH_META_KEY = "traffic_cycle_month"
BILLING_RESET_DAY_META_KEY = "billing_reset_day"
AUTO_DISABLE_META_KEY = "auto_disable_over_quota"
QOS_ENABLED_META_KEY = "qos_enabled"
QOS_TOTAL_MBPS_META_KEY = "qos_total_mbps"
QOS_PROFILE_META_KEY = "qos_profile"
NIGHT_FREE_ENABLED_META_KEY = "night_free_enabled"
NIGHT_FREE_START_META_KEY = "night_free_start"
NIGHT_FREE_END_META_KEY = "night_free_end"
DEFAULT_NIGHT_FREE_START = "00:00"
DEFAULT_NIGHT_FREE_END = "05:00"
NIGHT_FREE_START_DELAY_MIN = 1
NIGHT_FREE_END_LEAD_MIN = 3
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
TZ_CN = dt.timezone(dt.timedelta(hours=8))
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
LEGACY_MONTH_RE = re.compile(r"^\d{4}-\d{2}$")
MAX_NOTE_LENGTH = 64
MAX_SPEED_MBPS = 100000
VALID_SUB_MODES = ("campus", "normal")
PORT_MIN = 30000
PORT_MAX = 39999
TUIC_PORT_MIN = 40000
TUIC_PORT_MAX = 49999
COUNTER_IN = "SBU_IN"
COUNTER_OUT = "SBU_OUT"
COUNTER_PREFIX = "SBU"
TC_MANGLE_CHAIN = "SBU_TC"
TC_MARK_BASE = 10000
OUTBOUND_ROUTES_CONF_NAME = "35_sbuser_outbound_routes.json"
MANAGED_CONF_GLOBS = (
    "30_sbuser_*_hysteria2_inbounds.json",
    "31_sbuser_*_tuic_inbounds.json",
    OUTBOUND_ROUTES_CONF_NAME,
)
USERNAME_RE = re.compile(r"^[A-Za-z0-9_-]{1,32}$")
TOKEN_RE = re.compile(r"^[a-f0-9]{64}$")
IFACE_RE = re.compile(r"^[A-Za-z0-9_.:-]{1,32}$")
ANSI_RE = re.compile(r"\x1b\[[0-9;]*m")
DIRECT_RULES_META_KEY = "direct_rules_json"
DIRECT_IP_GROUP_ID = "direct_ips"
DIRECT_CN_IPV6_GROUP_ID = "cn_ipv6"
DIRECT_RULE_GROUP_IDS = (
    "cn_papers",
    "en_papers",
    "campus_common",
    "custom",
    DIRECT_IP_GROUP_ID,
    DIRECT_CN_IPV6_GROUP_ID,
)
DEFAULT_USER_DIRECT_RULE_GROUPS_JSON = json.dumps(
    list(DIRECT_RULE_GROUP_IDS), separators=(",", ":")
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
        "domains": [
            {"domain": "edu.cn", "label": "全国高校及科研院所域名"},
        ],
    },
    "custom": {
        "id": "custom",
        "name": "自定义直连网站",
        "domains": [],
    },
    "direct_ips": {
        "id": "direct_ips",
        "name": "IP直连",
        "domains": [],
    },
    "cn_ipv6": {
        "id": "cn_ipv6",
        "name": "国内IPv6直连",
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
STACK_WINDOW_SECONDS = 60.0
DAILY_USAGE_RETENTION_DAYS = 35
# user id -> combined upload+download bytes at the previous admin poll
_speed_sample: tuple[float, dict[int, int]] | None = None
# (idle_ticks, total_ticks) from /proc/stat
_cpu_sample: tuple[int, int] | None = None
# Per-family byte totals captured during the latest read_counters() call
_last_family_counters: dict[int, dict[str, int]] = {}
# 60-second sliding window state for real-time access_stack tracking
_stack_prev_counters: dict[int, dict[str, int]] = {}
_stack_window: dict[int, list[tuple[float, int, int]]] = {}
_last_access_stack: dict[int, str] = {}


class ManagerError(RuntimeError):
    pass


class WebRequestError(ManagerError):
    def __init__(self, status: int, message: str):
        super().__init__(message)
        self.status = status


def now_iso() -> str:
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat()


def run(cmd: list[str], *, check: bool = True, capture: bool = False) -> subprocess.CompletedProcess[str]:
    if DRY_RUN:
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


def connect() -> sqlite3.Connection:
    WORK_DIR.mkdir(parents=True, exist_ok=True)
    os.chmod(WORK_DIR, 0o755)
    conn = sqlite3.connect(DB_PATH, timeout=30)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL")
    conn.execute("PRAGMA foreign_keys=ON")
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
            enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1)),
            disabled_reason TEXT NOT NULL DEFAULT '',
            note TEXT NOT NULL DEFAULT '',
            expires_at TEXT NOT NULL DEFAULT '',
            sub_mode TEXT NOT NULL DEFAULT 'campus' CHECK (sub_mode IN ('campus', 'normal')),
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
    if "tuic_port" not in columns:
        conn.execute(
            "ALTER TABLE users ADD COLUMN tuic_port INTEGER NOT NULL DEFAULT 0 CHECK (tuic_port >= 0)"
        )
    if "disabled_reason" not in columns:
        conn.execute(
            "ALTER TABLE users ADD COLUMN disabled_reason TEXT NOT NULL DEFAULT ''"
        )
    if "note" not in columns:
        conn.execute(
            "ALTER TABLE users ADD COLUMN note TEXT NOT NULL DEFAULT ''"
        )
    if "expires_at" not in columns:
        conn.execute(
            "ALTER TABLE users ADD COLUMN expires_at TEXT NOT NULL DEFAULT ''"
        )
    if "sub_mode" not in columns:
        conn.execute(
            "ALTER TABLE users ADD COLUMN sub_mode TEXT NOT NULL DEFAULT 'campus' "
            "CHECK (sub_mode IN ('campus', 'normal'))"
        )
    if "direct_rule_groups" not in columns:
        conn.execute(
            "ALTER TABLE users ADD COLUMN direct_rule_groups TEXT NOT NULL "
            f"DEFAULT '{DEFAULT_USER_DIRECT_RULE_GROUPS_JSON}'"
        )
        if "direct_rules_enabled" in columns:
            conn.execute(
                "UPDATE users SET direct_rule_groups='[]' WHERE direct_rules_enabled=0"
            )
    if "assigned_ips" not in columns:
        conn.execute(
            "ALTER TABLE users ADD COLUMN assigned_ips TEXT NOT NULL DEFAULT '[]'"
        )
    if "down_mbps" not in columns:
        conn.execute(
            "ALTER TABLE users ADD COLUMN down_mbps INTEGER NOT NULL DEFAULT 0 CHECK (down_mbps >= 0)"
        )
    if "up_mbps" not in columns:
        conn.execute(
            "ALTER TABLE users ADD COLUMN up_mbps INTEGER NOT NULL DEFAULT 0 CHECK (up_mbps >= 0)"
        )
    if "priority" not in columns:
        conn.execute(
            "ALTER TABLE users ADD COLUMN priority TEXT NOT NULL DEFAULT 'standard' "
            "CHECK (priority IN ('admin', 'vip', 'standard'))"
        )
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
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (SERVER_QUOTA_META_KEY, str(DEFAULT_SERVER_MONTHLY_QUOTA)),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (BILLING_RESET_DAY_META_KEY, str(DEFAULT_BILLING_RESET_DAY)),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (AUTO_DISABLE_META_KEY, "0"),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (QOS_ENABLED_META_KEY, "1"),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (QOS_TOTAL_MBPS_META_KEY, str(DEFAULT_QOS_TOTAL_MBPS)),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (QOS_PROFILE_META_KEY, DEFAULT_QOS_PROFILE),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (NIGHT_FREE_ENABLED_META_KEY, "0"),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (NIGHT_FREE_START_META_KEY, DEFAULT_NIGHT_FREE_START),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (NIGHT_FREE_END_META_KEY, DEFAULT_NIGHT_FREE_END),
    )
    conn.execute(
        "INSERT OR IGNORE INTO meta(key,value) VALUES (?,?)",
        (
            DIRECT_RULES_META_KEY,
            json.dumps(DEFAULT_GLOBAL_DIRECT_RULES, ensure_ascii=False, separators=(",", ":")),
        ),
    )
    if conn.execute("SELECT 1 FROM meta WHERE key='direct_ips_group_migrated'").fetchone() is None:
        legacy_all = {"cn_papers", "en_papers", "campus_common", "custom"}
        for urow in conn.execute("SELECT id, direct_rule_groups FROM users").fetchall():
            cur_groups = parse_user_direct_rule_groups(urow["direct_rule_groups"])
            if legacy_all.issubset(set(cur_groups)) and DIRECT_IP_GROUP_ID not in cur_groups:
                cur_groups.append(DIRECT_IP_GROUP_ID)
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
            cur_groups = parse_user_direct_rule_groups(urow["direct_rule_groups"])
            if legacy_base.issubset(set(cur_groups)) and DIRECT_CN_IPV6_GROUP_ID not in cur_groups:
                cur_groups.append(DIRECT_CN_IPV6_GROUP_ID)
                conn.execute(
                    "UPDATE users SET direct_rule_groups=? WHERE id=?",
                    (json.dumps(cur_groups, separators=(",", ":")), urow["id"]),
                )
        conn.execute(
            "INSERT OR REPLACE INTO meta(key,value) VALUES ('cn_ipv6_group_migrated','1')"
        )
    cycle_id = current_billing_cycle(conn)
    existing_cycle = conn.execute(
        "SELECT value FROM meta WHERE key=?", (TRAFFIC_MONTH_META_KEY,)
    ).fetchone()
    if existing_cycle is None:
        conn.execute(
            "INSERT INTO meta(key,value) VALUES (?,?)",
            (TRAFFIC_MONTH_META_KEY, cycle_id),
        )
    elif LEGACY_MONTH_RE.fullmatch(existing_cycle["value"]):
        # Smooth migration from legacy YYYY-MM to YYYY-MM-DD without zeroing usage.
        if existing_cycle["value"] in {now_cn().strftime("%Y-%m"), cycle_id[:7]}:
            conn.execute(
                "UPDATE meta SET value=? WHERE key=?",
                (cycle_id, TRAFFIC_MONTH_META_KEY),
            )
    conn.commit()
    try:
        os.chmod(DB_PATH, 0o600)
    except FileNotFoundError:
        pass
    return conn


def connect_readonly() -> sqlite3.Connection:
    """Open SQLite in read-only mode (WAL-safe, never acquires a write lock)."""
    if not DB_PATH.exists():
        raise WebRequestError(503, "数据库尚未初始化。")
    conn = sqlite3.connect(f"{DB_PATH.resolve().as_uri()}?mode=ro", uri=True, timeout=10)
    conn.row_factory = sqlite3.Row
    return conn


@contextlib.contextmanager
def process_lock():
    WORK_DIR.mkdir(parents=True, exist_ok=True)
    lock_path = WORK_DIR / "sb-user.lock"
    with lock_path.open("a+", encoding="utf-8") as lock_file:
        os.chmod(lock_path, 0o600)
        if fcntl is not None:
            fcntl.flock(lock_file.fileno(), fcntl.LOCK_EX)
        yield


def parse_quota_gb(value: str) -> int:
    try:
        amount = decimal.Decimal(value)
    except decimal.InvalidOperation as exc:
        raise ManagerError("流量额度必须是数字，单位为 GB；0 表示不限量。") from exc
    if not amount.is_finite():
        raise ManagerError("流量额度必须是有限数字，单位为 GB；0 表示不限量。")
    if amount < 0:
        raise ManagerError("流量额度不能小于 0。")
    quota_bytes = int(amount * GIB)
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
    quota_bytes = int(amount * TIB)
    if quota_bytes > 2 ** 63 - 1:
        raise ManagerError("服务器月流量上限过大。")
    return quota_bytes


def fmt_gb(value: int) -> str:
    return f"{value / GIB:.2f} GB"


def fmt_traffic(value: int) -> str:
    if value >= TIB:
        return f"{value / TIB:.2f} TB"
    return fmt_gb(value)


def now_cn() -> dt.datetime:
    return dt.datetime.now(TZ_CN)


def today_cn_str() -> str:
    return now_cn().strftime("%Y-%m-%d")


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
    if len(cleaned) > MAX_NOTE_LENGTH:
        raise ManagerError(f"备注长度不能超过 {MAX_NOTE_LENGTH} 个字符。")
    return cleaned


def parse_expires_at(value: object) -> str:
    if value is None:
        return ""
    if not isinstance(value, str):
        raise ManagerError("到期日期格式无效，应为 YYYY-MM-DD 或留空。")
    cleaned = value.strip()
    if not cleaned:
        return ""
    if not DATE_RE.fullmatch(cleaned):
        raise ManagerError("到期日期格式无效，应为 YYYY-MM-DD 或留空。")
    try:
        dt.date.fromisoformat(cleaned)
    except ValueError as exc:
        raise ManagerError("到期日期不是有效的公历日期。") from exc
    return cleaned


def parse_sub_mode(value: object) -> str:
    if not isinstance(value, str) or value not in VALID_SUB_MODES:
        raise ManagerError("订阅模式只能是 campus 或 normal。")
    return value


def parse_priority(value: object, *, is_admin: bool = False) -> str:
    if is_admin:
        if value is None or value == "" or value == "admin":
            return "admin"
        raise ManagerError("管理员享有最高优先级，不受限速、IP 分配、分级或到期限制。")
    if value is None or value == "":
        return "standard"
    if not isinstance(value, str) or value not in VALID_NON_ADMIN_PRIORITIES:
        raise ManagerError("普通用户优先级只能是 vip 或 standard。")
    return value


def parse_qos_total_mbps(value: object) -> int:
    if isinstance(value, bool):
        raise ManagerError(f"服务器出站总带宽基准必须是 {MIN_QOS_TOTAL_MBPS} 到 {MAX_QOS_TOTAL_MBPS} 之间的整数（Mbps）。")
    if isinstance(value, int):
        mbps = value
    elif isinstance(value, float):
        if not value.is_integer():
            raise ManagerError(f"服务器出站总带宽基准必须是 {MIN_QOS_TOTAL_MBPS} 到 {MAX_QOS_TOTAL_MBPS} 之间的整数（Mbps）。")
        mbps = int(value)
    elif isinstance(value, str) and re.fullmatch(r"\d+", value.strip()):
        mbps = int(value.strip())
    else:
        raise ManagerError(f"服务器出站总带宽基准必须是 {MIN_QOS_TOTAL_MBPS} 到 {MAX_QOS_TOTAL_MBPS} 之间的整数（Mbps）。")
    if not MIN_QOS_TOTAL_MBPS <= mbps <= MAX_QOS_TOTAL_MBPS:
        raise ManagerError(f"服务器出站总带宽基准必须是 {MIN_QOS_TOTAL_MBPS} 到 {MAX_QOS_TOTAL_MBPS} 之间的整数（Mbps）。")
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
    if mbps < 0 or mbps > MAX_SPEED_MBPS:
        raise ManagerError(f"{label}范围必须在 0 到 {MAX_SPEED_MBPS} Mbps 之间。")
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
    global _available_ips_cache
    now_mono = time.monotonic()
    cache_key = str(SUBSCRIBE_DIR)
    if (
        not DRY_RUN
        and _available_ips_cache is not None
        and _available_ips_cache[1] == cache_key
        and (now_mono - _available_ips_cache[0]) < 10.0
    ):
        return copy.deepcopy(_available_ips_cache[2])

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
        for line in base_proxy_lines():
            ip_val = extract_proxy_server_ip(line)
            if ip_val:
                _add(ip_val)
    except ManagerError:
        pass

    if not DRY_RUN and command_exists("ip"):
        res = run(["ip", "-o", "addr", "show", "scope", "global"], check=False, capture=True)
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

    if not DRY_RUN:
        _available_ips_cache = (now_mono, cache_key, copy.deepcopy(items))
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
        avail = {entry["ip"] for entry in available_server_ips()}
        if avail:
            unknown = [ip for ip in normalized if ip not in avail]
            if unknown:
                raise ManagerError(f"所选 IP 不在当前服务器可用地址列表中：{', '.join(unknown)}")
    return normalized


def parse_user_assigned_ips(raw: object) -> list[str]:
    try:
        return parse_assigned_ips(raw, validate_available=False)
    except ManagerError:
        return []


def is_user_expired(row: sqlite3.Row, today: str | None = None) -> bool:
    if row["is_admin"]:
        return False
    expires_at = row["expires_at"]
    if not expires_at:
        return False
    ref = today_cn_str() if today is None else today
    return ref > expires_at


def expires_at_unix_ts(expires_at: str) -> int | None:
    if not expires_at:
        return None
    date_obj = dt.date.fromisoformat(expires_at)
    end_of_day = dt.datetime(
        date_obj.year, date_obj.month, date_obj.day, 23, 59, 59, tzinfo=TZ_CN
    )
    return int(end_of_day.timestamp())


def billing_cycle_start(reset_day: int, today: dt.date | None = None) -> str:
    ref = now_cn().date() if today is None else today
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
    day = DEFAULT_BILLING_RESET_DAY if reset_day is None else reset_day
    return billing_cycle_start(day)


def billing_reset_day(conn: sqlite3.Connection) -> int:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (BILLING_RESET_DAY_META_KEY,)
    ).fetchone()
    try:
        value = int(row["value"]) if row is not None else DEFAULT_BILLING_RESET_DAY
    except (TypeError, ValueError):
        value = DEFAULT_BILLING_RESET_DAY
    if not 1 <= value <= 31:
        value = DEFAULT_BILLING_RESET_DAY
    return value


def current_billing_cycle(conn: sqlite3.Connection) -> str:
    day = billing_reset_day(conn)
    if day == DEFAULT_BILLING_RESET_DAY:
        return current_traffic_month()
    try:
        return current_traffic_month(day)
    except TypeError:
        return current_traffic_month()


def set_billing_reset_day(conn: sqlite3.Connection, day: int) -> None:
    valid_day = parse_billing_reset_day(day)
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (BILLING_RESET_DAY_META_KEY, str(valid_day)),
    )
    # Protect current month usage from accidental reset when changing billing day.
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (TRAFFIC_MONTH_META_KEY, billing_cycle_start(valid_day)),
    )
    conn.commit()


def auto_disable_over_quota(conn: sqlite3.Connection) -> bool:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (AUTO_DISABLE_META_KEY,)
    ).fetchone()
    return row is not None and row["value"] == "1"


def set_auto_disable_over_quota(conn: sqlite3.Connection, enabled: bool) -> None:
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (AUTO_DISABLE_META_KEY, "1" if enabled else "0"),
    )
    conn.commit()


def qos_enabled(conn: sqlite3.Connection) -> bool:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (QOS_ENABLED_META_KEY,)
    ).fetchone()
    if row is None:
        return True
    return row["value"] == "1"


def set_qos_enabled(conn: sqlite3.Connection, enabled: bool) -> None:
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (QOS_ENABLED_META_KEY, "1" if enabled else "0"),
    )
    conn.commit()


def qos_total_mbps(conn: sqlite3.Connection) -> int:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (QOS_TOTAL_MBPS_META_KEY,)
    ).fetchone()
    try:
        value = int(row["value"]) if row is not None else DEFAULT_QOS_TOTAL_MBPS
    except (TypeError, ValueError):
        value = DEFAULT_QOS_TOTAL_MBPS
    if not MIN_QOS_TOTAL_MBPS <= value <= MAX_QOS_TOTAL_MBPS:
        value = DEFAULT_QOS_TOTAL_MBPS
    return value


def set_qos_total_mbps(conn: sqlite3.Connection, mbps: int) -> None:
    valid = parse_qos_total_mbps(mbps)
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (QOS_TOTAL_MBPS_META_KEY, str(valid)),
    )
    conn.commit()


def parse_qos_profile(value: object) -> str:
    if not isinstance(value, str) or value not in QOS_PROFILES:
        raise ManagerError("qos_profile 必须是 balanced、admin_first、dual_high 或 fair。")
    return value


def qos_weights_for(profile: str) -> dict[str, int]:
    spec = QOS_PROFILES.get(profile, QOS_PROFILES[DEFAULT_QOS_PROFILE])
    return {
        "admin": int(spec["admin"]),
        "vip": int(spec["vip"]),
        "standard": int(spec["standard"]),
    }


def qos_profile(conn: sqlite3.Connection) -> str:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (QOS_PROFILE_META_KEY,)
    ).fetchone()
    if row is not None and row["value"] in QOS_PROFILES:
        return row["value"]
    return DEFAULT_QOS_PROFILE


def set_qos_profile(conn: sqlite3.Connection, profile: str) -> None:
    valid = parse_qos_profile(profile)
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (QOS_PROFILE_META_KEY, valid),
    )
    conn.commit()


def parse_night_free_time(value: object, label: str = "时间") -> str:
    if not isinstance(value, str):
        raise ManagerError(f"{label}格式无效，请使用HH:MM（如00:00）。")
    cleaned = value.strip()
    if not TIME_HHMM_RE.fullmatch(cleaned):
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
    start_hhmm = parse_night_free_time(start_raw, "免费时段开始时间")
    end_hhmm = parse_night_free_time(end_raw, "免费时段结束时间")
    start_min = _hhmm_to_minutes(start_hhmm)
    end_min = _hhmm_to_minutes(end_hhmm)
    if start_min == end_min:
        raise ManagerError("免费时段开始时间与结束时间不能相同。")
    duration = (end_min - start_min) % 1440
    if duration < MIN_NIGHT_FREE_DURATION_MIN or duration > 1440 - MIN_NIGHT_FREE_DURATION_MIN:
        raise ManagerError("免费时段总时长需在10分钟至23小时50分钟之间。")
    return start_hhmm, end_hhmm


def night_free_enabled(conn: sqlite3.Connection) -> bool:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (NIGHT_FREE_ENABLED_META_KEY,)
    ).fetchone()
    return row is not None and row["value"] == "1"


def set_night_free_enabled(conn: sqlite3.Connection, enabled: bool) -> None:
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (NIGHT_FREE_ENABLED_META_KEY, "1" if enabled else "0"),
    )
    conn.commit()


def night_free_window(conn: sqlite3.Connection) -> tuple[str, str]:
    s_row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (NIGHT_FREE_START_META_KEY,)
    ).fetchone()
    e_row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (NIGHT_FREE_END_META_KEY,)
    ).fetchone()
    raw_start = s_row["value"] if s_row is not None else DEFAULT_NIGHT_FREE_START
    raw_end = e_row["value"] if e_row is not None else DEFAULT_NIGHT_FREE_END
    try:
        return validate_night_free_window(raw_start, raw_end)
    except ManagerError:
        return DEFAULT_NIGHT_FREE_START, DEFAULT_NIGHT_FREE_END


def set_night_free_window(conn: sqlite3.Connection, start_raw: object, end_raw: object) -> tuple[str, str]:
    start_hhmm, end_hhmm = validate_night_free_window(start_raw, end_raw)
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (NIGHT_FREE_START_META_KEY, start_hhmm),
    )
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (NIGHT_FREE_END_META_KEY, end_hhmm),
    )
    conn.commit()
    return start_hhmm, end_hhmm


def night_free_status(
    conn: sqlite3.Connection, *, now: dt.datetime | None = None
) -> dict[str, object]:
    enabled = night_free_enabled(conn)
    start_hhmm, end_hhmm = night_free_window(conn)
    start_min = _hhmm_to_minutes(start_hhmm)
    end_min = _hhmm_to_minutes(end_hhmm)
    eff_start_min = (start_min + NIGHT_FREE_START_DELAY_MIN) % 1440
    eff_end_min = (end_min - NIGHT_FREE_END_LEAD_MIN) % 1440
    eff_duration = (eff_end_min - eff_start_min) % 1440
    current = now.astimezone(TZ_CN) if now is not None else now_cn()
    cur_min = current.hour * 60 + current.minute
    in_window = ((cur_min - eff_start_min) % 1440) < eff_duration
    return {
        "enabled": enabled,
        "start_time": start_hhmm,
        "end_time": end_hhmm,
        "effective_start": _minutes_to_hhmm(eff_start_min),
        "effective_end": _minutes_to_hhmm(eff_end_min),
        "start_delay_minutes": NIGHT_FREE_START_DELAY_MIN,
        "end_lead_minutes": NIGHT_FREE_END_LEAD_MIN,
        "in_window_now": in_window,
        "active_now": bool(enabled and in_window),
    }


def is_night_free_active_now(
    conn: sqlite3.Connection, *, now: dt.datetime | None = None
) -> bool:
    return bool(night_free_status(conn, now=now)["active_now"])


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
    if any(not DOMAIN_LABEL_RE.fullmatch(label) for label in labels):
        raise ManagerError(f"无效的域名或网址：{raw}")
    if labels[-1].isdigit():
        raise ManagerError(f"仅支持域名，不支持 IP 地址：{raw}")
    if host in MULTI_PART_PUBLIC_SUFFIXES:
        return host
    if len(labels) >= 3 and ".".join(labels[-2:]) in MULTI_PART_PUBLIC_SUFFIXES:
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


def normalize_direct_rule_value(group: str, raw: object) -> str:
    if group == DIRECT_IP_GROUP_ID:
        return normalize_direct_ip(raw)
    return normalize_direct_domain(raw)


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
            return list(DIRECT_RULE_GROUP_IDS)
        if not isinstance(parsed, list):
            return list(DIRECT_RULE_GROUP_IDS)
        items = parsed
    else:
        return list(DIRECT_RULE_GROUP_IDS)
    allowed = {item for item in items if isinstance(item, str) and item in DIRECT_RULE_GROUP_IDS}
    return [gid for gid in DIRECT_RULE_GROUP_IDS if gid in allowed]


def validate_direct_rule_groups_input(groups: object) -> list[str]:
    if not isinstance(groups, list):
        raise ManagerError("groups 必须是分组 ID 数组。")
    seen: set[str] = set()
    for item in groups:
        if not isinstance(item, str) or item not in DIRECT_RULE_GROUP_IDS:
            raise ManagerError(f"无效的直连规则分组：{item}")
        seen.add(item)
    return [gid for gid in DIRECT_RULE_GROUP_IDS if gid in seen]


def load_direct_rules_config(conn: sqlite3.Connection) -> dict[str, object]:
    row = conn.execute(
        "SELECT value FROM meta WHERE key=?", (DIRECT_RULES_META_KEY,)
    ).fetchone()
    raw: dict[str, object] = {}
    if row is not None:
        try:
            parsed = json.loads(row["value"])
            if isinstance(parsed, dict):
                raw = parsed
        except json.JSONDecodeError:
            raw = {}
    raw_enabled = raw.get("enabled_groups", DEFAULT_GLOBAL_DIRECT_RULES["enabled_groups"])
    if isinstance(raw_enabled, list):
        enabled_set = {g for g in raw_enabled if isinstance(g, str) and g in DIRECT_RULE_GROUP_IDS}
        enabled_groups = [gid for gid in DIRECT_RULE_GROUP_IDS if gid in enabled_set]
    else:
        enabled_groups = ["custom"]
    raw_disabled = raw.get("disabled_domains", [])
    disabled_domains: list[str] = []
    if isinstance(raw_disabled, list):
        seen_disabled: set[str] = set()
        for item in raw_disabled:
            if isinstance(item, str):
                try:
                    dom = normalize_direct_domain(item)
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
            if not isinstance(group, str) or group not in DIRECT_RULE_GROUP_IDS:
                continue
            try:
                domain = normalize_direct_rule_value(group, entry.get("domain"))
            except ManagerError:
                continue
            pair = (group, domain)
            if pair in seen_pairs:
                continue
            seen_pairs.add(pair)
            label = entry.get("label", "")
            label_str = label.strip()[:MAX_NOTE_LENGTH] if isinstance(label, str) else ""
            enabled_val = entry.get("enabled", True)
            custom_entries.append({
                "group": group,
                "domain": domain,
                "label": label_str,
                "enabled": bool(enabled_val),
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
        if _is_public_ip(ip_str):
            targets.append((family, ip_str))

    if not targets:
        return False, None, "无公网IPv6地址" if ipv6_only else "已拦截非公网 IP"

    ssl_ctx = ssl.create_default_context()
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
                return True, elapsed_ms, ""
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
        f"&type=28&edns_client_subnet={urllib.parse.quote(CN_IPV6_DOH_ECS)}"
    )
    t0 = time.monotonic()
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "sb-user/1.1"})
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        elapsed_ms = max(1, int((time.monotonic() - t0) * 1000))
        answers = data.get("Answer") if isinstance(data, dict) else None
        v6_ips = [
            str(a.get("data", "")).strip()
            for a in (answers or [])
            if isinstance(a, dict)
            and a.get("type") == 28
            and _is_public_ip(str(a.get("data", "")).strip())
        ]
        if v6_ips:
            return True, elapsed_ms, f"教育网IPv6可用 ({v6_ips[0]})"
        return False, None, "教育网无IPv6(AAAA)记录"
    except Exception:
        return _probe_host_tcp_tls(host, timeout=timeout, ipv6_only=True)


def check_direct_domain(
    domain: str, timeout: float = 2.5, *, ipv6_only: bool = False
) -> dict[str, object]:
    normalized = normalize_direct_domain(domain)
    if normalized in MULTI_PART_PUBLIC_SUFFIXES:
        return {
            "domain": normalized,
            "ok": True,
            "latency_ms": None,
            "status": "suffix",
            "message": "公共后缀规则",
        }
    if ipv6_only:
        probe_host = CN_IPV6_PROBE_HOSTS.get(normalized)
        candidates = [probe_host] if probe_host else [normalized]
        if not probe_host and not normalized.startswith("www."):
            candidates.append(f"www.{normalized}")
        last_err = "教育网无IPv6(AAAA)记录"
        for cand in candidates:
            ok_v6, lat_v6, msg_v6 = _probe_cn_ipv6_doh(cand, timeout=max(timeout, 3.0))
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
    ok, latency_ms, err = _probe_host_tcp_tls(normalized, timeout=timeout)
    if ok:
        return {
            "domain": normalized,
            "ok": True,
            "latency_ms": latency_ms,
            "status": "ok",
            "message": "",
        }
    if not normalized.startswith("www."):
        ok2, latency2, err2 = _probe_host_tcp_tls(f"www.{normalized}", timeout=timeout)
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
            d = normalize_direct_domain(raw)
        except ManagerError:
            continue
        if d not in seen:
            seen.add(d)
            unique_domains.append(d)
    if not unique_domains:
        raise WebRequestError(400, "请至少提供一个合法域名。")
    if len(unique_domains) > DIRECT_CHECK_MAX_DOMAINS:
        raise WebRequestError(400, f"单次最多检测 {DIRECT_CHECK_MAX_DOMAINS} 个域名。")

    results_map: dict[str, dict[str, object]] = {}
    workers = min(10, len(unique_domains))
    with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as pool:
        futures = {
            pool.submit(check_direct_domain, d, timeout, ipv6_only=ipv6_only): d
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
    cfg = load_direct_rules_config(conn)
    return {
        "presets": copy.deepcopy(DIRECT_RULE_PRESETS),
        "enabled_groups": cfg["enabled_groups"],
        "disabled_domains": cfg["disabled_domains"],
        "custom_entries": cfg["custom_entries"],
        "all_groups": list(DIRECT_RULE_GROUP_IDS),
    }


def save_direct_rules_config(
    conn: sqlite3.Connection, data: dict[str, object]
) -> dict[str, object]:
    enabled_groups = validate_direct_rule_groups_input(data.get("enabled_groups", []))
    raw_disabled = data.get("disabled_domains", [])
    if not isinstance(raw_disabled, list):
        raise ManagerError("disabled_domains 必须是域名数组。")
    disabled_set: set[str] = set()
    for item in raw_disabled:
        disabled_set.add(normalize_direct_domain(item))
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
        if not isinstance(group, str) or group not in DIRECT_RULE_GROUP_IDS:
            raise ManagerError(f"无效的直连规则分组：{group}")
        domain = normalize_direct_rule_value(group, entry.get("domain"))
        label = parse_note(entry.get("label", ""))
        enabled_val = entry.get("enabled", True)
        if not isinstance(enabled_val, bool):
            raise ManagerError("custom_entries[].enabled 必须是布尔值。")
        pair = (group, domain)
        if pair in seen_pairs:
            continue
        seen_pairs.add(pair)
        custom_entries.append({
            "group": group,
            "domain": domain,
            "label": label,
            "enabled": enabled_val,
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
            DIRECT_RULES_META_KEY,
            json.dumps(normalized, ensure_ascii=False, separators=(",", ":")),
        ),
    )
    conn.commit()
    return direct_rules_api_payload(conn)


def user_effective_direct_domains(
    conn: sqlite3.Connection,
    row: sqlite3.Row,
    cfg: dict[str, object] | None = None,
) -> list[str]:
    config = load_direct_rules_config(conn) if cfg is None else cfg
    global_enabled = set(config["enabled_groups"])
    user_groups_raw = (
        row["direct_rule_groups"]
        if "direct_rule_groups" in row.keys()
        else DEFAULT_USER_DIRECT_RULE_GROUPS_JSON
    )
    user_enabled = set(parse_user_direct_rule_groups(user_groups_raw))
    active_groups = global_enabled & user_enabled
    disabled_domains = set(config["disabled_domains"])
    domains: set[str] = set()
    for gid in active_groups:
        if gid in (DIRECT_IP_GROUP_ID, DIRECT_CN_IPV6_GROUP_ID):
            continue
        preset = DIRECT_RULE_PRESETS.get(gid)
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
            and entry["group"] not in (DIRECT_IP_GROUP_ID, DIRECT_CN_IPV6_GROUP_ID)
        ):
            domains.add(entry["domain"])
    return sorted(domains)


def user_effective_cn_ipv6_domains(
    conn: sqlite3.Connection,
    row: sqlite3.Row,
    cfg: dict[str, object] | None = None,
) -> list[str]:
    config = load_direct_rules_config(conn) if cfg is None else cfg
    global_enabled = set(config["enabled_groups"])
    if DIRECT_CN_IPV6_GROUP_ID not in global_enabled:
        return []
    user_groups_raw = (
        row["direct_rule_groups"]
        if "direct_rule_groups" in row.keys()
        else DEFAULT_USER_DIRECT_RULE_GROUPS_JSON
    )
    user_enabled = set(parse_user_direct_rule_groups(user_groups_raw))
    if DIRECT_CN_IPV6_GROUP_ID not in user_enabled:
        return []
    disabled_domains = set(config["disabled_domains"])
    domains: set[str] = set()
    preset = DIRECT_RULE_PRESETS.get(DIRECT_CN_IPV6_GROUP_ID)
    if preset:
        for item in preset["domains"]:
            dom = item["domain"]
            if dom not in disabled_domains:
                domains.add(dom)
    for entry in config["custom_entries"]:
        if entry["enabled"] and entry["group"] == DIRECT_CN_IPV6_GROUP_ID:
            domains.add(entry["domain"])
    return sorted(domains)


def user_effective_direct_ips(
    conn: sqlite3.Connection,
    row: sqlite3.Row,
    cfg: dict[str, object] | None = None,
) -> list[str]:
    config = load_direct_rules_config(conn) if cfg is None else cfg
    global_enabled = set(config["enabled_groups"])
    if DIRECT_IP_GROUP_ID not in global_enabled:
        return []
    user_groups_raw = (
        row["direct_rule_groups"]
        if "direct_rule_groups" in row.keys()
        else DEFAULT_USER_DIRECT_RULE_GROUPS_JSON
    )
    user_enabled = set(parse_user_direct_rule_groups(user_groups_raw))
    if DIRECT_IP_GROUP_ID not in user_enabled:
        return []
    ips: set[str] = set()
    for entry in config["custom_entries"]:
        if entry["enabled"] and entry["group"] == DIRECT_IP_GROUP_ID:
            ips.add(entry["domain"])
    return sorted(ips)


def render_user_direct_rules_yaml(conn: sqlite3.Connection, row: sqlite3.Row) -> str:
    cfg = load_direct_rules_config(conn)
    domains = user_effective_direct_domains(conn, row, cfg)
    ips = user_effective_direct_ips(conn, row, cfg)
    lines = [f"  - DOMAIN-SUFFIX,{d}" for d in domains]
    lines.extend(f"  - {format_direct_ip_rule(cidr, with_target=False)}" for cidr in ips)
    if not lines:
        return "payload: []\n"
    return "payload:\n" + "\n".join(lines) + "\n"


def render_user_night_cn_rules_yaml(
    conn: sqlite3.Connection, row: sqlite3.Row, *, now: dt.datetime | None = None
) -> str:
    sub_mode = row["sub_mode"] if "sub_mode" in row.keys() else "campus"
    if sub_mode == "campus" and is_night_free_active_now(conn, now=now):
        return "payload:\n  - GEOSITE,cn\n  - GEOIP,CN\n"
    return "payload: []\n"


def render_user_auto_pool_proxies_yaml(
    conn: sqlite3.Connection, row: sqlite3.Row, *, now: dt.datetime | None = None
) -> str:
    proxies_file = USERS_DIR / row["token"] / "proxies"
    if proxies_file.is_file():
        raw_lines = [
            line
            for line in proxies_file.read_text(encoding="utf-8").splitlines()
            if line.lstrip().startswith("- ")
        ]
    else:
        raw_lines = user_proxy_lines(row, all_users(conn))
    if not raw_lines:
        return "proxies: []\n"
    sub_mode = row["sub_mode"] if "sub_mode" in row.keys() else "campus"
    if sub_mode == "campus" and is_night_free_active_now(conn, now=now):
        chosen = raw_lines
    else:
        v6_lines = [
            line for line in raw_lines if ":" in (extract_proxy_server_ip(line) or "")
        ]
        chosen = v6_lines if v6_lines else raw_lines
    return "proxies:\n" + "\n".join(chosen) + "\n"


def server_monthly_quota(conn: sqlite3.Connection) -> int:
    row = conn.execute("SELECT value FROM meta WHERE key=?", (SERVER_QUOTA_META_KEY,)).fetchone()
    try:
        value = int(row["value"]) if row is not None else DEFAULT_SERVER_MONTHLY_QUOTA
    except (TypeError, ValueError):
        value = DEFAULT_SERVER_MONTHLY_QUOTA
    if value <= 0 or value > 2 ** 63 - 1:
        value = DEFAULT_SERVER_MONTHLY_QUOTA
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (SERVER_QUOTA_META_KEY, str(value)),
    )
    conn.commit()
    return value


def set_server_monthly_quota(conn: sqlite3.Connection, quota_bytes: int) -> None:
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (SERVER_QUOTA_META_KEY, str(quota_bytes)),
    )
    conn.commit()


def subscription_usage(row: sqlite3.Row, everyone: list[sqlite3.Row], server_quota: int) -> dict[str, object]:
    is_admin = bool(row["is_admin"])
    shared = is_admin or row["quota_bytes"] == 0
    if is_admin:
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


def subscription_userinfo_header(row: sqlite3.Row, everyone: list[sqlite3.Row], server_quota: int) -> str:
    usage = subscription_usage(row, everyone, server_quota)
    header = (
        f"upload={usage['upload_bytes']}; download={usage['download_bytes']}; "
        f"total={usage['total_bytes']}"
    )
    expire_ts = expires_at_unix_ts(row["expires_at"]) if not row["is_admin"] else None
    if expire_ts is not None:
        header += f"; expire={expire_ts}"
    return header


def subscription_content_disposition(row: sqlite3.Row) -> str:
    """Return RFC 5987 Content-Disposition filename so Clash clients show clean mode-specific names."""
    sub_mode = row["sub_mode"] if "sub_mode" in row.keys() else "campus"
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
        return f"{row['username']} 已停用 已用{fmt_gb(used)}"
    quota = row["quota_bytes"]
    if quota == 0:
        return f"{row['username']} 已用{fmt_gb(used)} 可用不限量"
    remaining = max(quota - used, 0)
    prefix = "⚠️超额 " if used >= quota else ""
    if compact:
        return f"{prefix}{row['username']} 已用{fmt_gb(used)} 可用{fmt_gb(remaining)} 限额{fmt_gb(quota)}"
    return f"{prefix}{row['username']} 已用{fmt_gb(used)} 剩余{fmt_gb(remaining)} 限额{fmt_gb(quota)}"


def active_users(conn: sqlite3.Connection) -> list[sqlite3.Row]:
    return conn.execute("SELECT * FROM users WHERE enabled=1 ORDER BY id").fetchall()


def all_users(conn: sqlite3.Connection) -> list[sqlite3.Row]:
    return conn.execute("SELECT * FROM users ORDER BY id").fetchall()


def find_base_hy2_config() -> tuple[Path, dict]:
    preferred = CONF_DIR / "12_hysteria2_inbounds.json"
    candidates = [preferred] if preferred.exists() else []
    candidates.extend(
        p for p in sorted(CONF_DIR.glob("*hysteria2_inbounds.json"))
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
    preferred = CONF_DIR / "13_tuic_inbounds.json"
    candidates = [preferred] if preferred.exists() else []
    candidates.extend(
        p for p in sorted(CONF_DIR.glob("*tuic_inbounds.json"))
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


def base_proxy_lines() -> list[str]:
    path = SUBSCRIBE_DIR / "proxies"
    if not path.exists():
        raise ManagerError("未找到 subscribe/proxies，请先启用订阅并生成节点信息。")
    result = [
        line for line in path.read_text(encoding="utf-8").splitlines()
        if ("type: hysteria2" in line or "type: tuic" in line)
        and line.lstrip().startswith("-")
    ]
    if not any("type: hysteria2" in line for line in result):
        raise ManagerError("基础订阅中没有 Hysteria2 节点。")
    if find_base_tuic_config() is not None and not any("type: tuic" in line for line in result):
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
    return [line for line in base_proxy_lines() if "type: hysteria2" in line]


def subscription_base_url_state_path() -> Path:
    """Return the root-only state file written by the installer.

    Strict multi-user installations intentionally have no public subscription
    URL, so the manager must not try to reconstruct its own address from an
    externally reachable subscription path.
    """
    return USERS_DIR / "subscription-base-url"


def subscription_base_url() -> str:
    state_path = subscription_base_url_state_path()
    if state_path.exists():
        value = state_path.read_text(encoding="utf-8", errors="strict").strip().rstrip("/")
        if re.fullmatch(r"https?://(?:\[[^]/\s]+\]|[A-Za-z0-9.-]+)(?::[0-9]{1,5})?", value):
            return value
        raise ManagerError(f"订阅服务器地址状态文件无效：{state_path}")

    # Compatibility with installations created before strict multi-user mode.
    sources = [WORK_DIR / "list", SUBSCRIBE_DIR / "clash-campus-free", SUBSCRIBE_DIR / "clash"]
    patterns = [
        re.compile(r"(https?://(?:\[[^]]+\]|[^/\s]+?)(?::\d+)?)/[^/\s]+/clash-campus-free"),
        re.compile(r"url:\s*(https?://(?:\[[^]]+\]|[^/\s]+?)(?::\d+)?)/[^/\s]+/proxies"),
    ]
    for path in sources:
        if not path.exists():
            continue
        text = ANSI_RE.sub("", path.read_text(encoding="utf-8", errors="ignore"))
        for pattern in patterns:
            match = pattern.search(text)
            if match:
                return match.group(1).rstrip("/")
    raise ManagerError("无法从现有订阅文件确定订阅服务器地址。请先运行主脚本查看节点信息。")


def atomic_write(path: Path, content: str, mode: int = 0o600) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_name(f".{path.name}.{os.getpid()}.tmp")
    temp.write_text(content, encoding="utf-8")
    os.chmod(temp, mode)
    os.replace(temp, path)


def yaml_quote(value: str) -> str:
    return json.dumps(value, ensure_ascii=False)


def tuic_uuid(row: sqlite3.Row) -> str:
    """Derive a stable non-secret TUIC UUID from the rotatable user password."""
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f"sb-user-tuic:{row['password']}"))


def customize_proxy_line(line: str, row: sqlite3.Row, name: str) -> str:
    updated = re.sub(r'name:\s*"[^"]*"', f"name: {yaml_quote(name)}", line, count=1)
    if "type: tuic" in line:
        if not row["tuic_port"]:
            raise ManagerError(f"用户 {row['username']} 尚未分配 TUIC 端口。")
        updated = re.sub(r"port:\s*[0-9]+", f"port: {row['tuic_port']}", updated, count=1)
        updated = re.sub(r"uuid:\s*[^,}]+", f"uuid: {yaml_quote(tuic_uuid(row))}", updated, count=1)
    else:
        updated = re.sub(r"port:\s*[0-9]+", f"port: {row['port']}", updated, count=1)
        if not row["is_admin"]:
            user_up = int(row["up_mbps"]) if "up_mbps" in row.keys() else 0
            user_down = int(row["down_mbps"]) if "down_mbps" in row.keys() else 0
            if user_up > 0:
                updated, up_n = re.subn(
                    r'up:\s*(?:"[^"]*"|\'[^\']*\'|[^,}]+)',
                    f'up: "{user_up} Mbps"',
                    updated,
                    count=1,
                )
                if up_n == 0 and updated.rstrip().endswith("}"):
                    updated = re.sub(r"\}\s*$", f', up: "{user_up} Mbps"}}', updated, count=1)
            if user_down > 0:
                updated, down_n = re.subn(
                    r'down:\s*(?:"[^"]*"|\'[^\']*\'|[^,}]+)',
                    f'down: "{user_down} Mbps"',
                    updated,
                    count=1,
                )
                if down_n == 0 and updated.rstrip().endswith("}"):
                    updated = re.sub(r"\}\s*$", f', down: "{user_down} Mbps"}}', updated, count=1)
    updated = re.sub(r"password:\s*[^,}]+", f"password: {yaml_quote(row['password'])}", updated, count=1)
    updated = re.sub(r",?\s*ports:\s*[^,]+,\s*hop-interval:\s*[^,]+", "", updated, count=1)
    updated = re.sub(r",\s*realm-opts:\s*\{.*\}(?=\})", "", updated, count=1)
    return updated


def _synthesize_proxy_line_for_ip(template_line: str, ip_str: str) -> str:
    """Clone a base proxy line for an assigned NIC IP that isn't listed in subscribe/proxies."""
    updated = re.sub(
        r"(server:\s*)(?:\"[^\"]*\"|'[^']*'|[^,}\s]+)",
        lambda m: f"{m.group(1)}{ip_str}",
        template_line,
        count=1,
    )
    name_match = re.search(r'name:\s*"([^"]*)"', updated)
    if name_match:
        old_name = name_match.group(1)
        if re.search(r"\[[^\]]+\]", old_name):
            new_name = re.sub(r"\[[^\]]+\]", f"[{ip_str}]", old_name, count=1)
        else:
            new_name = f"{old_name} [{ip_str}]"
        updated = re.sub(r'name:\s*"[^"]*"', f"name: {yaml_quote(new_name)}", updated, count=1)
    return updated


def user_proxy_lines(row: sqlite3.Row, everyone: list[sqlite3.Row]) -> list[str]:
    base_lines = base_proxy_lines()
    assigned_raw = "[]" if row["is_admin"] else (row["assigned_ips"] if "assigned_ips" in row.keys() else "[]")
    assigned_list = parse_user_assigned_ips(assigned_raw)
    if assigned_list:
        assigned_set = set(assigned_list)
        filtered = [line for line in base_lines if extract_proxy_server_ip(line) in assigned_set]
        covered_ips = {
            ip for line in filtered for ip in (extract_proxy_server_ip(line),) if ip is not None
        }
        missing_ips = [ip for ip in assigned_list if ip not in covered_ips]
        if missing_ips:
            hy2_tpl = next((line for line in base_lines if "type: hysteria2" in line), None)
            tuic_tpl = next((line for line in base_lines if "type: tuic" in line), None)
            for ip_str in missing_ips:
                if hy2_tpl is not None:
                    filtered.append(_synthesize_proxy_line_for_ip(hy2_tpl, ip_str))
                if tuic_tpl is not None:
                    filtered.append(_synthesize_proxy_line_for_ip(tuic_tpl, ip_str))
        if filtered:
            v6_lines = [
                line for line in filtered
                if (extract_proxy_server_ip(line) or "").find(":") != -1
            ]
            v4_lines = [
                line for line in filtered
                if (extract_proxy_server_ip(line) or "").find(":") == -1
            ]
            base_lines = v6_lines + v4_lines
    result = []
    for index, line in enumerate(base_lines, 1):
        match = re.search(r'name:\s*"([^"]*)"', line)
        protocol = "TUIC" if "type: tuic" in line else "Hysteria2"
        original_name = match.group(1) if match else f"{protocol} #{index}"
        # 真实节点只保留正常名称。流量信息单独放入一个不参与测速或分流的代理组。
        result.append(customize_proxy_line(line, row, original_name))
    return result


def usage_proxy_name(row: sqlite3.Row, server_quota: int, server_remaining: int) -> str:
    """Return one display-only proxy name for one visible user's usage."""
    role = "管理员" if row["is_admin"] else "用户"
    if row["quota_bytes"] == 0:
        used = row["upload_bytes"] + row["download_bytes"]
        state = "已停用 " if not row["enabled"] else ""
        return (
            f"📊 {role} {row['username']} {state}已用{fmt_traffic(used)} "
            f"共享可用{fmt_traffic(server_remaining)} 月上限{fmt_traffic(server_quota)}"
        )
    return f"📊 {role} {usage_status(row, compact=True)}"


def subscription_summary_proxy_name(
    row: sqlite3.Row, everyone: list[sqlite3.Row], server_quota: int
) -> str:
    server_used = sum(item["upload_bytes"] + item["download_bytes"] for item in everyone)
    server_remaining = max(server_quota - server_used, 0)
    if row["is_admin"]:
        return (
            f"📊 月流量总计 已用{fmt_traffic(server_used)} "
            f"可用{fmt_traffic(server_remaining)} 上限{fmt_traffic(server_quota)}"
        )
    return usage_proxy_name(row, server_quota, server_remaining)


def add_usage_proxy_group(
    config: str, row: sqlite3.Row, everyone: list[sqlite3.Row], server_quota: int
) -> str:
    """Insert one fixed usage group backed only by local direct display items."""
    server_used = sum(item["upload_bytes"] + item["download_bytes"] for item in everyone)
    server_remaining = max(server_quota - server_used, 0)
    if row["is_admin"]:
        names = [subscription_summary_proxy_name(row, everyone, server_quota)]
        names.extend(
            usage_proxy_name(item, server_quota, server_remaining)
            for item in everyone
        )
    else:
        names = [usage_proxy_name(row, server_quota, server_remaining)]
    display_proxies = "".join(
        f"  - name: {yaml_quote(name)}\n"
        "    type: direct\n"
        "    udp: true\n"
        for name in names
    )
    group = (
        f"  - name: {yaml_quote('📊 整体流量检测')}\n"
        "    type: select\n"
        "    proxies:\n"
        + "".join(f"      - {yaml_quote(name)}\n" for name in names)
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
            f"    url: {yaml_quote(direct_rules_url + '?mode=night-cn')}\n"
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
        f"  - {rule}" for rule in NEU_CAMPUS_BUILTIN_RULES if rule not in config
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
    config: str, domains: list[str], ip_cidrs: list[str] | None = None
) -> str:
    """Strip legacy remote direct-whitelist/custom-direct rules and inline DOMAIN-SUFFIX & IP-CIDR(6) direct rules."""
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
    to_insert = [
        f"  - DOMAIN-SUFFIX,{dom},DIRECT"
        for dom in domains
        if f"DOMAIN-SUFFIX,{dom},DIRECT" not in config
    ]
    for cidr in (ip_cidrs or []):
        rule_line = format_direct_ip_rule(cidr, with_target=True)
        if rule_line not in config:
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
        f"  - name: {yaml_quote(proxy_name)}\n"
        "    type: direct\n"
        "    ip-version: ipv6\n"
        "    udp: true\n"
    )
    config, _ = re.subn(
        r"(?m)^proxies:[ \t]*$",
        f"proxies:\n{v6_proxy_block.rstrip()}",
        config,
        count=1,
    )
    v6_group_block = (
        f"  - name: {yaml_quote(group_name)}\n"
        "    type: select\n"
        f"    proxies: [{yaml_quote(proxy_name)}, '🆓 免流节点']\n"
    )
    config, _ = re.subn(
        r"(?m)^proxy-groups:[ \t]*$",
        f"proxy-groups:\n{v6_group_block.rstrip()}",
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


def render_subscriptions(conn: sqlite3.Connection) -> None:
    template_path = SUBSCRIBE_DIR / "clash-campus-free"
    if not template_path.exists():
        raise ManagerError("未找到 clash-campus-free 模板，请先启用订阅。")
    ensure_tuic_ports(conn)
    template = template_path.read_text(encoding="utf-8")
    base_url = subscription_base_url()
    everyone = all_users(conn)
    monthly_quota = server_monthly_quota(conn)
    direct_rules_cfg = load_direct_rules_config(conn)
    USERS_DIR.mkdir(parents=True, exist_ok=True)
    os.chmod(USERS_DIR, 0o700)
    valid_tokens = {row["token"] for row in everyone}

    for entry in USERS_DIR.iterdir():
        if entry.is_dir() and TOKEN_RE.fullmatch(entry.name) and entry.name not in valid_tokens:
            shutil.rmtree(entry)

    for row in everyone:
        user_dir = USERS_DIR / row["token"]
        user_dir.mkdir(parents=True, exist_ok=True)
        os.chmod(user_dir, 0o700)
        provider_url = f"{base_url}/user/{row['token']}/proxies"
        direct_rules_url = f"{base_url}/user/{row['token']}/direct-rules"
        config = re.sub(
            r"(?m)^(\s*url:\s*)\S+/proxies(?:\?pool=auto)?\s*$",
            lambda match: f"{match.group(1)}{provider_url}",
            template,
        )
        config = re.sub(r"(?m)^(\s*interval:)\s*3600\s*$", r"\1 300", config)
        sub_mode = row["sub_mode"] if "sub_mode" in row.keys() else "campus"
        if sub_mode == "normal":
            config = apply_normal_mode(config)
        else:
            config = apply_campus_mode(
                config,
                provider_url=provider_url,
                direct_rules_url=direct_rules_url,
            )
        direct_domains = user_effective_direct_domains(conn, row, direct_rules_cfg)
        direct_ips = user_effective_direct_ips(conn, row, direct_rules_cfg)
        config = inline_direct_rules(config, direct_domains, direct_ips)
        cn_ipv6_domains = (
            []
            if sub_mode == "normal"
            else user_effective_cn_ipv6_domains(conn, row, direct_rules_cfg)
        )
        config = inline_cn_ipv6_rules(config, cn_ipv6_domains)
        config = add_usage_proxy_group(config, row, everyone, monthly_quota)
        proxies = "proxies:\n" + "\n".join(user_proxy_lines(row, everyone)) + "\n"
        atomic_write(user_dir / "clash-campus-free", config)
        atomic_write(user_dir / "proxies", proxies)


def render_inbounds(conn: sqlite3.Connection) -> None:
    _, base = find_base_hy2_config()
    tuic_base_result = find_base_tuic_config()
    tuic_base = tuic_base_result[1] if tuic_base_result is not None else None
    expected: set[Path] = set()
    custom_outbounds: list[dict[str, object]] = []
    custom_route_rules: list[dict[str, object]] = []
    for row in active_users(conn):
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
        target = CONF_DIR / f"30_sbuser_{row['id']}_hysteria2_inbounds.json"
        expected.add(target)
        atomic_write(target, json.dumps({"inbounds": [inbound]}, ensure_ascii=False, indent=2) + "\n")
        inbound_tags = [hy2_tag]
        if tuic_base is not None:
            tuic_tag = f"sb-user-tuic-{row['id']}-{row['username']}"
            tuic_inbound = copy.deepcopy(tuic_base)
            tuic_inbound["tag"] = tuic_tag
            tuic_inbound["listen"] = "::"
            tuic_inbound["listen_port"] = row["tuic_port"]
            tuic_inbound["users"] = [{
                "name": row["username"],
                "uuid": tuic_uuid(row),
                "password": row["password"],
            }]
            tuic_target = CONF_DIR / f"31_sbuser_{row['id']}_tuic_inbounds.json"
            expected.add(tuic_target)
            atomic_write(
                tuic_target,
                json.dumps({"inbounds": [tuic_inbound]}, ensure_ascii=False, indent=2) + "\n",
            )
            inbound_tags.append(tuic_tag)
        assigned_ips = (
            []
            if row["is_admin"]
            else parse_user_assigned_ips(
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
    out_routes_path = CONF_DIR / OUTBOUND_ROUTES_CONF_NAME
    if custom_outbounds:
        expected.add(out_routes_path)
        atomic_write(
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
    for pattern in MANAGED_CONF_GLOBS:
        for path in CONF_DIR.glob(pattern):
            if path not in expected:
                path.unlink(missing_ok=True)


def lock_base_inbound(protocol: str) -> None:
    """Make an original protocol inbound an internal-only template.

    This invalidates cached legacy public nodes: user-specific inbounds are
    the only managed protocol endpoints reachable from the Internet.
    """
    if protocol == "hysteria2":
        path, inbound = find_base_hy2_config()
    else:
        result = find_base_tuic_config()
        if result is None:
            return
        path, inbound = result
    if inbound.get("listen") == "127.0.0.1":
        return
    data = json.loads(path.read_text(encoding="utf-8"))
    for candidate in data.get("inbounds", []):
        if candidate.get("type") == protocol and candidate.get("tag") == inbound.get("tag"):
            candidate["listen"] = "127.0.0.1"
            atomic_write(path, json.dumps(data, ensure_ascii=False, indent=2) + "\n")
            return
    raise ManagerError(f"无法锁定基础 {protocol} 入站：{path}")


def lock_base_hy2_inbound() -> None:
    lock_base_inbound("hysteria2")


def lock_base_tuic_inbound() -> None:
    lock_base_inbound("tuic")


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
    for port in range(PORT_MIN, PORT_MAX + 1):
        if port not in used and is_port_available(port):
            return port
    raise ManagerError(f"{PORT_MIN}-{PORT_MAX} 范围内没有可用 UDP 端口。")


def allocate_tuic_port(conn: sqlite3.Connection) -> int:
    used = {
        value
        for row in conn.execute("SELECT port,tuic_port FROM users")
        for value in row
        if value
    }
    for port in range(TUIC_PORT_MIN, TUIC_PORT_MAX + 1):
        if port not in used and is_port_available(port):
            return port
    raise ManagerError(f"{TUIC_PORT_MIN}-{TUIC_PORT_MAX} 范围内没有可用 TUIC UDP 端口。")


def ensure_tuic_ports(conn: sqlite3.Connection) -> bool:
    """Allocate TUIC ports lazily so existing Hysteria2-only databases migrate safely."""
    if find_base_tuic_config() is None:
        return False
    changed = False
    for row in conn.execute("SELECT * FROM users WHERE tuic_port=0 ORDER BY id").fetchall():
        conn.execute(
            "UPDATE users SET tuic_port=?,updated_at=? WHERE id=?",
            (allocate_tuic_port(conn), now_iso(), row["id"]),
        )
        changed = True
    if changed:
        conn.commit()
    return True


def user_ports(row: sqlite3.Row, *, include_stale_tuic: bool = False) -> list[int]:
    ports = [row["port"]]
    if row["tuic_port"] and (include_stale_tuic or find_base_tuic_config() is not None):
        ports.append(row["tuic_port"])
    return ports


def firewall_backend() -> str:
    if command_exists("ufw"):
        result = run(["ufw", "status"], check=False, capture=True)
        if re.search(r"^Status:\s+active", result.stdout, re.MULTILINE | re.IGNORECASE):
            return "ufw"
    if command_exists("firewall-cmd"):
        result = run(["firewall-cmd", "--state"], check=False, capture=True)
        if result.returncode == 0:
            return "firewalld"
    return "iptables"


def firewall_open(port: int) -> None:
    if DRY_RUN:
        return
    backend = firewall_backend()
    if backend == "ufw":
        run(["ufw", "allow", f"{port}/udp", "comment", f"Sing-box multi-user {port}"], check=False)
    elif backend == "firewalld":
        run(["firewall-cmd", "--zone=public", f"--add-port={port}/udp", "--permanent"], check=False)
        run(["firewall-cmd", "--reload"], check=False)
    else:
        for tool in ("iptables", "ip6tables"):
            if not command_exists(tool):
                continue
            comment = f"Sing-box multi-user {port}"
            rule = ["INPUT", "-p", "udp", "--dport", str(port), "-m", "comment", "--comment", comment, "-j", "ACCEPT"]
            if run([tool, "-C", *rule], check=False).returncode != 0:
                run([tool, "-A", *rule], check=False)


def firewall_close(port: int) -> None:
    if DRY_RUN:
        return
    backend = firewall_backend()
    if backend == "ufw":
        run(["ufw", "--force", "delete", "allow", f"{port}/udp"], check=False)
    elif backend == "firewalld":
        run(["firewall-cmd", "--zone=public", f"--remove-port={port}/udp", "--permanent"], check=False)
        run(["firewall-cmd", "--reload"], check=False)
    else:
        for tool in ("iptables", "ip6tables"):
            if not command_exists(tool):
                continue
            comment = f"Sing-box multi-user {port}"
            rule = ["INPUT", "-p", "udp", "--dport", str(port), "-m", "comment", "--comment", comment, "-j", "ACCEPT"]
            for _ in range(64):
                if run([tool, "-C", *rule], check=False).returncode != 0:
                    break
                run([tool, "-D", *rule], check=False)


def ensure_chain(tool: str, chain: str, hook: str) -> None:
    if not command_exists(tool):
        return
    if run([tool, "-nL", chain], check=False).returncode != 0:
        run([tool, "-N", chain])
    if run([tool, "-C", hook, "-j", chain], check=False).returncode != 0:
        run([tool, "-I", hook, "1", "-j", chain])
    run([tool, "-F", chain])


def sync_counter_rules(conn: sqlite3.Connection) -> None:
    users = active_users(conn)
    for tool in ("iptables", "ip6tables"):
        if not command_exists(tool):
            continue
        ensure_chain(tool, COUNTER_IN, "INPUT")
        ensure_chain(tool, COUNTER_OUT, "OUTPUT")
        for row in users:
            for port in user_ports(row):
                run([
                    tool, "-A", COUNTER_IN, "-p", "udp", "--dport", str(port),
                    "-m", "comment", "--comment", f"{COUNTER_PREFIX}:{row['id']}:up", "-j", "RETURN",
                ])
                run([
                    tool, "-A", COUNTER_OUT, "-p", "udp", "--sport", str(port),
                    "-m", "comment", "--comment", f"{COUNTER_PREFIX}:{row['id']}:down", "-j", "RETURN",
                ])
    conn.execute("UPDATE users SET last_upload_counter=0, last_download_counter=0 WHERE enabled=1")
    conn.commit()


def remove_counter_rules() -> None:
    for tool in ("iptables", "ip6tables"):
        if not command_exists(tool):
            continue
        for hook, chain in (("INPUT", COUNTER_IN), ("OUTPUT", COUNTER_OUT)):
            for _ in range(64):
                if run([tool, "-C", hook, "-j", chain], check=False).returncode != 0:
                    break
                run([tool, "-D", hook, "-j", chain], check=False)
            run([tool, "-F", chain], check=False)
            run([tool, "-X", chain], check=False)


def default_network_interface() -> str | None:
    if DRY_RUN or not command_exists("ip"):
        return None
    for cmd in (["ip", "route", "show", "default"], ["ip", "-6", "route", "show", "default"]):
        res = run(cmd, check=False, capture=True)
        match = re.search(r"\bdev\s+([^\s]+)", res.stdout)
        if match and IFACE_RE.fullmatch(match.group(1)):
            return match.group(1)
    return None


def tc_supported() -> bool:
    if DRY_RUN:
        return False
    return command_exists("tc") and command_exists("ip") and default_network_interface() is not None


def remove_tuic_tc_limits() -> None:
    if DRY_RUN:
        return
    for tool in ("iptables", "ip6tables"):
        if not command_exists(tool):
            continue
        for _ in range(64):
            if run([tool, "-t", "mangle", "-C", "OUTPUT", "-j", TC_MANGLE_CHAIN], check=False).returncode != 0:
                break
            run([tool, "-t", "mangle", "-D", "OUTPUT", "-j", TC_MANGLE_CHAIN], check=False)
        run([tool, "-t", "mangle", "-F", TC_MANGLE_CHAIN], check=False)
        run([tool, "-t", "mangle", "-X", TC_MANGLE_CHAIN], check=False)
    iface = default_network_interface()
    if iface and command_exists("tc"):
        cur = run(["tc", "qdisc", "show", "dev", iface], check=False, capture=True)
        if "qdisc htb 1:" in cur.stdout:
            run(["tc", "qdisc", "del", "dev", iface, "root"], check=False)


def sync_qos_and_tc_limits(conn: sqlite3.Connection) -> None:
    """Apply 3-tier HTB + prio 0/1/2 + fq_codel QoS across Hy2/TUIC ports (or TUIC-only caps when QoS is off)."""
    if DRY_RUN:
        return
    users = active_users(conn)
    if qos_enabled(conn):
        iface = default_network_interface()
        if not iface or not command_exists("tc"):
            return
        total = qos_total_mbps(conn)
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
        weights = qos_weights_for(qos_profile(conn))
        sys_rate = max(10, total // 10)
        admin_rate = max(1, (total * weights["admin"]) // 100)
        vip_rate = max(1, (total * weights["vip"]) // 100)
        std_rate = max(1, total - admin_rate - vip_rate)

        mark_rules: list[tuple[list[int], str]] = []
        admin_ports: list[int] = []
        for row in admin_users:
            admin_ports.extend(user_ports(row))
        if admin_ports:
            mark_rules.append((admin_ports, "0x2000"))
        for idx, row in enumerate(vip_users):
            mark_rules.append((user_ports(row), f"0x{0x2100 + idx:x}"))
        for idx, row in enumerate(std_users):
            mark_rules.append((user_ports(row), f"0x{0x2200 + idx:x}"))

        for tool in ("iptables", "ip6tables"):
            if not command_exists(tool):
                continue
            if run([tool, "-t", "mangle", "-N", TC_MANGLE_CHAIN], check=False).returncode != 0:
                run([tool, "-t", "mangle", "-F", TC_MANGLE_CHAIN], check=False)
            if run([tool, "-t", "mangle", "-C", "OUTPUT", "-j", TC_MANGLE_CHAIN], check=False).returncode != 0:
                run([tool, "-t", "mangle", "-I", "OUTPUT", "1", "-j", TC_MANGLE_CHAIN], check=False)
            for ports, mark_hex in mark_rules:
                for port in ports:
                    run(
                        [
                            tool, "-t", "mangle", "-A", TC_MANGLE_CHAIN,
                            "-p", "udp", "--sport", str(port),
                            "-j", "MARK", "--set-mark", mark_hex,
                        ],
                        check=False,
                    )

        run(["tc", "qdisc", "del", "dev", iface, "root"], check=False)
        if run(["tc", "qdisc", "add", "dev", iface, "root", "handle", "1:", "htb", "default", "99"], check=False).returncode != 0:
            remove_tuic_tc_limits()
            return
        run(
            ["tc", "class", "add", "dev", iface, "parent", "1:", "classid", "1:1", "htb", "rate", f"{total}mbit", "ceil", f"{total}mbit"],
            check=False,
        )
        run(
            ["tc", "class", "add", "dev", iface, "parent", "1:1", "classid", "1:99", "htb", "prio", "0", "rate", f"{sys_rate}mbit", "ceil", f"{total}mbit"],
            check=False,
        )
        # Tier 0: Admin (prio 0)
        run(
            ["tc", "class", "add", "dev", iface, "parent", "1:1", "classid", "1:10", "htb", "prio", "0", "rate", f"{admin_rate}mbit", "ceil", f"{total}mbit"],
            check=False,
        )
        run(["tc", "qdisc", "add", "dev", iface, "parent", "1:10", "handle", "10:", "fq_codel"], check=False)
        run(
            ["tc", "filter", "add", "dev", iface, "parent", "1:", "protocol", "all", "prio", "1", "handle", "0x2000", "fw", "flowid", "1:10"],
            check=False,
        )
        # Tier 1: VIP pool (prio 1)
        run(
            ["tc", "class", "add", "dev", iface, "parent", "1:1", "classid", "1:20", "htb", "prio", "1", "rate", f"{vip_rate}mbit", "ceil", f"{total}mbit"],
            check=False,
        )
        if vip_users:
            per_vip_rate = max(1, vip_rate // len(vip_users))
            for idx, row in enumerate(vip_users):
                minor = 0x100 + idx
                class_id = f"1:{minor:x}"
                mark_hex = f"0x{0x2100 + idx:x}"
                down_mbps = int(row["down_mbps"]) if "down_mbps" in row.keys() else 0
                ceil_mbps = min(down_mbps, total) if down_mbps > 0 else total
                user_rate = min(per_vip_rate, ceil_mbps)
                run(
                    ["tc", "class", "add", "dev", iface, "parent", "1:20", "classid", class_id, "htb", "prio", "1", "rate", f"{user_rate}mbit", "ceil", f"{ceil_mbps}mbit"],
                    check=False,
                )
                run(["tc", "qdisc", "add", "dev", iface, "parent", class_id, "handle", f"{minor:x}:", "fq_codel"], check=False)
                run(
                    ["tc", "filter", "add", "dev", iface, "parent", "1:", "protocol", "all", "prio", "1", "handle", mark_hex, "fw", "flowid", class_id],
                    check=False,
                )
        # Tier 2: Standard pool (prio 2)
        run(
            ["tc", "class", "add", "dev", iface, "parent", "1:1", "classid", "1:30", "htb", "prio", "2", "rate", f"{std_rate}mbit", "ceil", f"{total}mbit"],
            check=False,
        )
        if std_users:
            per_std_rate = max(1, std_rate // len(std_users))
            for idx, row in enumerate(std_users):
                minor = 0x200 + idx
                class_id = f"1:{minor:x}"
                mark_hex = f"0x{0x2200 + idx:x}"
                down_mbps = int(row["down_mbps"]) if "down_mbps" in row.keys() else 0
                ceil_mbps = min(down_mbps, total) if down_mbps > 0 else total
                user_rate = min(per_std_rate, ceil_mbps)
                run(
                    ["tc", "class", "add", "dev", iface, "parent", "1:30", "classid", class_id, "htb", "prio", "2", "rate", f"{user_rate}mbit", "ceil", f"{ceil_mbps}mbit"],
                    check=False,
                )
                run(["tc", "qdisc", "add", "dev", iface, "parent", class_id, "handle", f"{minor:x}:", "fq_codel"], check=False)
                run(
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
        remove_tuic_tc_limits()
        return
    iface = default_network_interface()
    if not iface or not command_exists("tc"):
        return
    for tool in ("iptables", "ip6tables"):
        if not command_exists(tool):
            continue
        if run([tool, "-t", "mangle", "-N", TC_MANGLE_CHAIN], check=False).returncode != 0:
            run([tool, "-t", "mangle", "-F", TC_MANGLE_CHAIN], check=False)
        if run([tool, "-t", "mangle", "-C", "OUTPUT", "-j", TC_MANGLE_CHAIN], check=False).returncode != 0:
            run([tool, "-t", "mangle", "-I", "OUTPUT", "1", "-j", TC_MANGLE_CHAIN], check=False)
        for idx, row in enumerate(limited):
            mark_hex = f"0x{TC_MARK_BASE + idx:x}"
            run(
                [
                    tool, "-t", "mangle", "-A", TC_MANGLE_CHAIN,
                    "-p", "udp", "--sport", str(row["tuic_port"]),
                    "-j", "MARK", "--set-mark", mark_hex,
                ],
                check=False,
            )
    run(["tc", "qdisc", "del", "dev", iface, "root"], check=False)
    if run(["tc", "qdisc", "add", "dev", iface, "root", "handle", "1:", "htb", "default", "1"], check=False).returncode != 0:
        remove_tuic_tc_limits()
        return
    run(["tc", "class", "add", "dev", iface, "parent", "1:", "classid", "1:1", "htb", "rate", "10gbit", "ceil", "10gbit"], check=False)
    for idx, row in enumerate(limited):
        down_mbps = int(row["down_mbps"])
        class_id = f"1:{0x10 + idx:x}"
        mark_hex = f"0x{TC_MARK_BASE + idx:x}"
        rate = f"{down_mbps}mbit"
        run(
            [
                "tc", "class", "add", "dev", iface, "parent", "1:",
                "classid", class_id, "htb", "rate", rate, "ceil", rate,
            ],
            check=False,
        )
        run(
            [
                "tc", "filter", "add", "dev", iface, "parent", "1:",
                "protocol", "all", "prio", "1", "handle", mark_hex,
                "fw", "flowid", class_id,
            ],
            check=False,
        )


sync_tuic_tc_limits = sync_qos_and_tc_limits


def read_counters() -> tuple[dict[int, dict[str, int]], set[tuple[int, str]]]:
    global _last_family_counters
    totals: dict[int, dict[str, int]] = {}
    family_totals: dict[int, dict[str, int]] = {}
    seen: set[tuple[int, str]] = set()
    pattern = re.compile(r"^\[[0-9]+:([0-9]+)\].*--comment\s+\"?SBU:([0-9]+):(up|down)\"?")
    for tool in ("iptables-save", "ip6tables-save"):
        if not command_exists(tool):
            continue
        family = "v4" if tool == "iptables-save" else "v6"
        result = run([tool, "-c", "-t", "filter"], check=False, capture=True)
        for line in result.stdout.splitlines():
            match = pattern.search(line)
            if not match:
                continue
            count, user_id, direction = int(match.group(1)), int(match.group(2)), match.group(3)
            totals.setdefault(user_id, {"up": 0, "down": 0})[direction] += count
            family_totals.setdefault(user_id, {"v4": 0, "v6": 0})[family] += count
            seen.add((user_id, direction))
    _last_family_counters = family_totals
    return totals, seen


def update_access_stacks(
    family_counters: dict[int, dict[str, int]],
    user_ids: list[int],
    now: float | None = None,
) -> None:
    moment = time.monotonic() if now is None else now
    cutoff = moment - STACK_WINDOW_SECONDS
    for uid in user_ids:
        cur = family_counters.get(uid, {"v4": 0, "v6": 0})
        cur_v4 = int(cur.get("v4", 0))
        cur_v6 = int(cur.get("v6", 0))
        prev = _stack_prev_counters.get(uid)
        if prev is not None:
            dv4 = cur_v4 - prev["v4"] if cur_v4 >= prev["v4"] else cur_v4
            dv6 = cur_v6 - prev["v6"] if cur_v6 >= prev["v6"] else cur_v6
        else:
            dv4 = cur_v4
            dv6 = cur_v6
        _stack_prev_counters[uid] = {"v4": cur_v4, "v6": cur_v6}
        entries = [item for item in _stack_window.get(uid, []) if item[0] >= cutoff]
        if dv4 > 0 or dv6 > 0:
            entries.append((moment, dv4, dv6))
        _stack_window[uid] = entries
        sum_v4 = sum(item[1] for item in entries)
        sum_v6 = sum(item[2] for item in entries)
        if sum_v4 > 0 and sum_v6 > 0:
            _last_access_stack[uid] = "dual"
        elif sum_v6 > 0:
            _last_access_stack[uid] = "ipv6"
        elif sum_v4 > 0:
            _last_access_stack[uid] = "ipv4"


def get_user_access_stack(user_id: int, now: float | None = None) -> tuple[str, str]:
    moment = time.monotonic() if now is None else now
    cutoff = moment - STACK_WINDOW_SECONDS
    entries = [item for item in _stack_window.get(user_id, []) if item[0] >= cutoff]
    if user_id in _stack_window:
        _stack_window[user_id] = entries
    sum_v4 = sum(item[1] for item in entries)
    sum_v6 = sum(item[2] for item in entries)
    if sum_v4 > 0 and sum_v6 > 0:
        stack = "dual"
    elif sum_v6 > 0:
        stack = "ipv6"
    elif sum_v4 > 0:
        stack = "ipv4"
    else:
        stack = "idle"
    return stack, _last_access_stack.get(user_id, "")


def rollover_monthly_usage(conn: sqlite3.Connection) -> tuple[bool, bool]:
    """Reset monthly usage once when the UTC+8 billing cycle changes.

    Returns (rolled_over, users_state_changed).
    """
    current = current_billing_cycle(conn)
    row = conn.execute("SELECT value FROM meta WHERE key=?", (TRAFFIC_MONTH_META_KEY,)).fetchone()
    previous = row["value"] if row is not None else current
    if previous == current:
        return False, False
    stamp = now_iso()
    today = today_cn_str()
    conn.execute(
        """UPDATE users SET upload_bytes=0,download_bytes=0,
           last_upload_counter=0,last_download_counter=0,updated_at=?""",
        (stamp,),
    )
    # Auto-reenable ONLY non-admin users disabled due to quota who are not expired.
    cursor = conn.execute(
        """UPDATE users SET enabled=1, disabled_reason='', updated_at=?
           WHERE is_admin=0 AND enabled=0 AND disabled_reason='quota'
             AND (expires_at='' OR expires_at>=?)""",
        (stamp, today),
    )
    reenabled = cursor.rowcount > 0
    conn.execute(
        "INSERT INTO meta(key,value) VALUES (?,?) "
        "ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        (TRAFFIC_MONTH_META_KEY, current),
    )
    conn.commit()
    sync_counter_rules(conn)
    return True, reenabled


def enforce_user_policies(conn: sqlite3.Connection) -> tuple[bool, list[int]]:
    """Enforce expiry and over-quota auto-disable policies on non-admin users."""
    today = today_cn_str()
    auto_disable = auto_disable_over_quota(conn)
    stamp = now_iso()
    changed = False
    removed_ports: list[int] = []
    for row in all_users(conn):
        if row["is_admin"] or not row["enabled"]:
            continue
        if is_user_expired(row, today):
            conn.execute(
                "UPDATE users SET enabled=0, disabled_reason='expired', updated_at=? WHERE id=?",
                (stamp, row["id"]),
            )
            changed = True
            removed_ports.extend(user_ports(row, include_stale_tuic=True))
            continue
        used = row["upload_bytes"] + row["download_bytes"]
        if auto_disable and row["quota_bytes"] > 0 and used >= row["quota_bytes"]:
            conn.execute(
                "UPDATE users SET enabled=0, disabled_reason='quota', updated_at=? WHERE id=?",
                (stamp, row["id"]),
            )
            changed = True
            removed_ports.extend(user_ports(row, include_stale_tuic=True))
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
    if is_user_expired(row):
        return False
    used = row["upload_bytes"] + row["download_bytes"]
    over_quota = row["quota_bytes"] > 0 and used >= row["quota_bytes"]
    if reason == "quota" and over_quota:
        return False
    if reason == "expired" and auto_disable_over_quota(conn) and over_quota:
        conn.execute(
            "UPDATE users SET disabled_reason='quota', updated_at=? WHERE id=?",
            (now_iso(), row["id"]),
        )
        conn.commit()
        return False
    conn.execute(
        "UPDATE users SET enabled=1, disabled_reason='', updated_at=? WHERE id=?",
        (now_iso(), row["id"]),
    )
    conn.commit()
    return True


def collect_usage(
    conn: sqlite3.Connection, *, render: bool = True, enforce_policy: bool = True
) -> None:
    state_changed = False
    removed_ports: list[int] = []
    if enforce_policy:
        _rolled_over, reenabled = rollover_monthly_usage(conn)
        if reenabled:
            state_changed = True
    counters, seen = read_counters()
    users = active_users(conn)
    update_access_stacks(_last_family_counters, [int(row["id"]) for row in users])
    wrote_usage = False
    today_cn = today_cn_str()
    for row in users:
        current = counters.get(row["id"], {"up": 0, "down": 0})
        old_up = row["last_upload_counter"]
        old_down = row["last_download_counter"]
        delta_up = current["up"] - old_up if current["up"] >= old_up else current["up"]
        delta_down = current["down"] - old_down if current["down"] >= old_down else current["down"]
        if delta_up == 0 and delta_down == 0 and current["up"] == old_up and current["down"] == old_down:
            continue
        conn.execute(
            """UPDATE users SET upload_bytes=upload_bytes+?, download_bytes=download_bytes+?,
               last_upload_counter=?, last_download_counter=?, updated_at=? WHERE id=?""",
            (delta_up, delta_down, current["up"], current["down"], now_iso(), row["id"]),
        )
        if delta_up > 0 or delta_down > 0:
            conn.execute(
                """INSERT INTO daily_usage(day, user_id, upload_bytes, download_bytes)
                   VALUES (?, ?, ?, ?)
                   ON CONFLICT(day, user_id) DO UPDATE SET
                       upload_bytes = upload_bytes + excluded.upload_bytes,
                       download_bytes = download_bytes + excluded.download_bytes""",
                (today_cn, row["id"], delta_up, delta_down),
            )
        wrote_usage = True
    if wrote_usage:
        conn.commit()
    if enforce_policy:
        cutoff_day = (
            dt.date.fromisoformat(today_cn) - dt.timedelta(days=DAILY_USAGE_RETENTION_DAYS)
        ).isoformat()
        pruned = conn.execute("DELETE FROM daily_usage WHERE day < ?", (cutoff_day,))
        if pruned.rowcount > 0:
            conn.commit()
        expected = {(row["id"], direction) for row in users for direction in ("up", "down")}
        if not expected.issubset(seen):
            for row in users:
                for port in user_ports(row):
                    firewall_open(port)
            sync_counter_rules(conn)
            sync_qos_and_tc_limits(conn)
        policy_changed, policy_removed_ports = enforce_user_policies(conn)
        if policy_changed:
            state_changed = True
            removed_ports.extend(policy_removed_ports)
    if state_changed:
        apply_runtime(conn, removed_ports=removed_ports or None)
    elif render and all_users(conn):
        render_subscriptions(conn)


_reload_local = threading.local()
_reload_timer_lock = threading.Lock()
_reload_timer: threading.Timer | None = None


def reload_sing_box() -> None:
    if DRY_RUN:
        return
    if command_exists("systemctl"):
        result = run(["systemctl", "reload", "sing-box"], check=False)
        if result.returncode != 0:
            run(["systemctl", "restart", "sing-box"])
    else:
        result = run(["rc-service", "sing-box", "reload"], check=False)
        if result.returncode != 0:
            run(["rc-service", "sing-box", "restart"])


def schedule_deferred_sing_box_reload(delay_seconds: float = 0.35) -> None:
    """Reload sing-box shortly after HTTP response finishes flushing.

    When an administrator accesses the web console through the VPS's own proxy,
    reloading sing-box synchronously inside a write handler drops the in-flight
    HTTP response and causes the browser/proxy to transparently replay POST/DELETE
    requests (manifesting as spurious 409/404 errors).
    """
    global _reload_timer
    if DRY_RUN:
        return

    def _run_reload() -> None:
        global _reload_timer
        with _reload_timer_lock:
            _reload_timer = None
        try:
            with process_lock():
                reload_sing_box()
        except Exception:
            pass

    with _reload_timer_lock:
        if _reload_timer is not None:
            _reload_timer.cancel()
        timer = threading.Timer(delay_seconds, _run_reload)
        timer.daemon = True
        _reload_timer = timer
        timer.start()


def validate_and_reload() -> None:
    if DRY_RUN:
        return
    result = run([str(SING_BOX), "check", "-C", str(CONF_DIR)], check=False, capture=True)
    if result.returncode != 0:
        raise ManagerError(f"sing-box 配置检查失败：\n{result.stderr.strip()}")
    if getattr(_reload_local, "defer", False):
        _reload_local.pending = True
        return
    reload_sing_box()


def apply_runtime(conn: sqlite3.Connection, removed_ports: list[int] | None = None) -> None:
    ensure_tuic_ports(conn)
    render_inbounds(conn)
    render_subscriptions(conn)
    validate_and_reload()
    for port in removed_ports or []:
        firewall_close(port)
    for row in active_users(conn):
        for port in user_ports(row):
            firewall_open(port)
    sync_counter_rules(conn)
    sync_qos_and_tc_limits(conn)


def get_user(conn: sqlite3.Connection, username: str) -> sqlite3.Row:
    row = conn.execute("SELECT * FROM users WHERE username=?", (username,)).fetchone()
    if row is None:
        raise ManagerError(f"用户不存在：{username}")
    return row


def user_link(row: sqlite3.Row) -> str:
    return f"{subscription_base_url()}/user/{row['token']}/clash-campus-free"


ADMIN_LOGIN_TTL_SECONDS = 300
ADMIN_SESSION_TTL_SECONDS = 30 * 86400
ADMIN_SESSION_COOKIE = "sb_admin_session"


def admin_page_link(_row: sqlite3.Row | None = None) -> str:
    return f"{subscription_base_url()}/admin"


def create_admin_login_token(conn: sqlite3.Connection, ttl_seconds: int = ADMIN_LOGIN_TTL_SECONDS) -> str:
    now_ts = int(time.time())
    conn.execute("DELETE FROM admin_login_tokens WHERE expires_at <= ?", (now_ts,))
    token = secrets.token_hex(32)
    conn.execute(
        "INSERT INTO admin_login_tokens(token, expires_at, created_at) VALUES (?, ?, ?)",
        (token, now_ts + ttl_seconds, now_iso()),
    )
    conn.commit()
    return token


def consume_admin_login_token(conn: sqlite3.Connection, token: str) -> str | None:
    if not TOKEN_RE.fullmatch(token):
        return None
    now_ts = int(time.time())
    conn.execute("DELETE FROM admin_login_tokens WHERE expires_at <= ?", (now_ts,))
    conn.execute("DELETE FROM admin_sessions WHERE expires_at <= ?", (now_ts,))
    row = conn.execute(
        "SELECT token FROM admin_login_tokens WHERE token=? AND expires_at > ?",
        (token, now_ts),
    ).fetchone()
    if row is None:
        conn.commit()
        return None
    conn.execute("DELETE FROM admin_login_tokens WHERE token=?", (token,))
    session_id = secrets.token_hex(32)
    conn.execute(
        "INSERT INTO admin_sessions(session_id, expires_at, created_at) VALUES (?, ?, ?)",
        (session_id, now_ts + ADMIN_SESSION_TTL_SECONDS, now_iso()),
    )
    conn.commit()
    return session_id


def is_valid_admin_session(conn: sqlite3.Connection, session_id: str) -> bool:
    if not session_id or not TOKEN_RE.fullmatch(session_id):
        return False
    now_ts = int(time.time())
    row = conn.execute(
        "SELECT 1 FROM admin_sessions WHERE session_id=? AND expires_at > ?",
        (session_id, now_ts),
    ).fetchone()
    return row is not None


def revoke_admin_session(conn: sqlite3.Connection, session_id: str) -> None:
    if session_id and TOKEN_RE.fullmatch(session_id):
        conn.execute("DELETE FROM admin_sessions WHERE session_id=?", (session_id,))
        conn.commit()


def admin_login_link(conn: sqlite3.Connection) -> str:
    token = create_admin_login_token(conn)
    return f"{subscription_base_url()}/admin/login/{token}"


def cmd_login_url(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    row = conn.execute("SELECT username FROM users WHERE is_admin=1 ORDER BY id LIMIT 1").fetchone()
    if row is None:
        raise ManagerError("尚未创建管理员账号，请先运行 sb-user add admin 0。")
    login_url = admin_login_link(conn)
    print(f"一次性登录链接（5 分钟内有效，点击一次即作废）：{login_url}")
    print(f"登录成功后固定访问地址（30 天免密）：{admin_page_link()}")


def cmd_init(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    find_base_hy2_config()
    base_proxy_lines()
    subscription_base_url()
    ensure_tuic_ports(conn)
    lock_base_hy2_inbound()
    lock_base_tuic_inbound()
    if not DRY_RUN and not command_exists("iptables-save"):
        raise ManagerError("未找到 iptables-save，无法进行按用户流量统计。")
    USERS_DIR.mkdir(parents=True, exist_ok=True)
    os.chmod(USERS_DIR, 0o700)
    if all_users(conn):
        render_inbounds(conn)
        render_subscriptions(conn)
    for row in active_users(conn):
        for port in user_ports(row):
            firewall_open(port)
    sync_counter_rules(conn)
    sync_qos_and_tc_limits(conn)
    validate_and_reload()
    print(f"多用户数据库已就绪：{DB_PATH}")


def cmd_add(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    if not USERNAME_RE.fullmatch(args.username):
        raise ManagerError("用户名只能包含字母、数字、下划线和连字符，长度 1-32。")
    collect_usage(conn)
    is_admin = 1 if conn.execute("SELECT COUNT(*) FROM users").fetchone()[0] == 0 else 0
    note = parse_note(getattr(args, "note", ""))
    if is_admin and not note:
        note = "管理员"
    expires_at = "" if is_admin else parse_expires_at(getattr(args, "expires_at", ""))
    sub_mode = parse_sub_mode(getattr(args, "sub_mode", "campus"))
    if is_admin:
        priority = "admin"
        assigned_ips: list[str] = []
        down_mbps = 0
        up_mbps = 0
    else:
        priority = parse_priority(getattr(args, "priority", "standard"), is_admin=False)
        assigned_ips = parse_assigned_ips(
            getattr(args, "assigned_ips", []),
            validate_available=bool(getattr(args, "validate_assigned_ips", False)),
        )
        down_mbps = parse_speed_mbps(getattr(args, "down_mbps", 0), "下载上限")
        up_mbps = parse_speed_mbps(getattr(args, "up_mbps", 0), "上传上限")
    enabled = 0 if (not is_admin and expires_at and today_cn_str() > expires_at) else 1
    disabled_reason = "expired" if enabled == 0 else ""
    stamp = now_iso()
    try:
        conn.execute(
            """INSERT INTO users
               (username,is_admin,token,password,port,quota_bytes,enabled,disabled_reason,
                note,expires_at,sub_mode,assigned_ips,down_mbps,up_mbps,priority,created_at,updated_at)
               VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
            (
                args.username,
                is_admin,
                secrets.token_hex(32),
                secrets.token_hex(32),
                allocate_port(conn),
                0 if is_admin else parse_quota_gb(args.quota_gb),
                enabled,
                disabled_reason,
                note,
                expires_at,
                sub_mode,
                json.dumps(assigned_ips, separators=(",", ":")),
                down_mbps,
                up_mbps,
                priority,
                stamp,
                stamp,
            ),
        )
        conn.commit()
    except sqlite3.IntegrityError as exc:
        raise ManagerError(f"用户已存在或随机凭据发生冲突：{args.username}") from exc
    apply_runtime(conn)
    row = get_user(conn, args.username)
    print(f"用户：{row['username']} ({'管理员' if row['is_admin'] else '普通用户'})")
    print(f"Hysteria2 端口：{row['port']}/udp")
    if row["tuic_port"]:
        print(f"TUIC 端口：{row['tuic_port']}/udp")
        print(f"TUIC UUID：{tuic_uuid(row)}")
    print(f"协议密码：{row['password']}")
    print(f"额度：{'不限量' if row['quota_bytes'] == 0 else fmt_gb(row['quota_bytes'])}")
    print(f"订阅：{user_link(row)}")
    if row["is_admin"]:
        print(f"管理网页（30天免密固定地址）：{admin_page_link(row)}")
        print(f"首次一次性登录链接（5分钟有效）：{admin_login_link(conn)}")


def print_user(row: sqlite3.Row, *, include_secret: bool = False) -> None:
    used = row["upload_bytes"] + row["download_bytes"]
    quota = "不限量" if row["quota_bytes"] == 0 else fmt_gb(row["quota_bytes"])
    remaining = "不限量" if row["quota_bytes"] == 0 else fmt_gb(max(row["quota_bytes"] - used, 0))
    state = "启用"
    if not row["enabled"]:
        state = "停用"
    elif row["quota_bytes"] and used >= row["quota_bytes"]:
        state = "已超额（仅提示）"
    protocol_ports = f"Hysteria2 {row['port']}"
    if row["tuic_port"] and find_base_tuic_config() is not None:
        protocol_ports += f" / TUIC {row['tuic_port']}"
    print(
        f"{row['id']:>3}  {row['username']:<16}  {'管理员' if row['is_admin'] else '用户':<4}  "
        f"{state:<12}  端口 {protocol_ports}  上传 {fmt_gb(row['upload_bytes'])}  "
        f"下载 {fmt_gb(row['download_bytes'])}  已用 {fmt_gb(used)}  可用 {remaining}  限额 {quota}"
    )
    if include_secret:
        print(f"     协议密码：{row['password']}")
        if row["tuic_port"] and find_base_tuic_config() is not None:
            print(f"     TUIC UUID：{tuic_uuid(row)}")
        print(f"     订阅：{user_link(row)}")
        if row["is_admin"]:
            print(f"     管理网页（30天免密固定地址）：{admin_page_link(row)}")
            print("     获取一次性登录链接：sb-user login-url")


def cmd_list(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    collect_usage(conn)
    rows = all_users(conn)
    if not rows:
        print("还没有用户。第一个创建的用户将成为管理员。")
        return
    for row in rows:
        print_user(row)
    total_up = sum(row["upload_bytes"] for row in rows)
    total_down = sum(row["download_bytes"] for row in rows)
    print(f"总计：用户 {len(rows)}，上传 {fmt_gb(total_up)}，下载 {fmt_gb(total_down)}，已用 {fmt_gb(total_up + total_down)}")


def cmd_show(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    collect_usage(conn)
    print_user(get_user(conn, args.username), include_secret=True)


def cmd_quota(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    collect_usage(conn, render=False)
    row = get_user(conn, args.username)
    quota_bytes = parse_quota_gb(args.quota_gb)
    conn.execute("UPDATE users SET quota_bytes=?,updated_at=? WHERE id=?", (quota_bytes, now_iso(), row["id"]))
    conn.commit()
    updated = get_user(conn, args.username)
    if maybe_recover_user(conn, updated):
        apply_runtime(conn)
    else:
        policy_changed, removed_ports = enforce_user_policies(conn)
        if policy_changed:
            apply_runtime(conn, removed_ports=removed_ports or None)
        else:
            render_subscriptions(conn)
    print_user(get_user(conn, args.username))


def cmd_reset(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    collect_usage(conn, render=False)
    row = get_user(conn, args.username)
    conn.execute(
        """UPDATE users SET upload_bytes=0,download_bytes=0,
           last_upload_counter=0,last_download_counter=0,updated_at=? WHERE id=?""",
        (now_iso(), row["id"]),
    )
    conn.commit()
    updated = get_user(conn, args.username)
    if maybe_recover_user(conn, updated):
        apply_runtime(conn)
    else:
        sync_counter_rules(conn)
        render_subscriptions(conn)
    print(f"已清零用户 {args.username} 的上传和下载累计流量。")


def cmd_toggle(conn: sqlite3.Connection, args: argparse.Namespace, enabled: bool) -> None:
    collect_usage(conn, render=False)
    row = get_user(conn, args.username)
    reason = "" if enabled else "manual"
    conn.execute(
        "UPDATE users SET enabled=?,disabled_reason=?,updated_at=? WHERE id=?",
        (1 if enabled else 0, reason, now_iso(), row["id"]),
    )
    conn.commit()
    apply_runtime(conn, removed_ports=None if enabled else user_ports(row, include_stale_tuic=True))
    print(f"用户 {args.username} 已{'启用' if enabled else '停用'}。")


def cmd_delete(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    if not args.yes:
        raise ManagerError("删除用户会使其凭据和订阅失效；请追加 --yes 确认。")
    collect_usage(conn, render=False)
    row = get_user(conn, args.username)
    if row["is_admin"]:
        successor = conn.execute("SELECT id FROM users WHERE id<>? ORDER BY id LIMIT 1", (row["id"],)).fetchone()
        if successor is not None:
            conn.execute(
                "UPDATE users SET is_admin=1,priority='admin',expires_at='',down_mbps=0,up_mbps=0,assigned_ips='[]',updated_at=? WHERE id=?",
                (now_iso(), successor["id"]),
            )
    conn.execute("DELETE FROM users WHERE id=?", (row["id"],))
    conn.commit()
    apply_runtime(conn, removed_ports=user_ports(row, include_stale_tuic=True))
    print(f"用户 {args.username} 已删除。")


def cmd_rotate(conn: sqlite3.Connection, args: argparse.Namespace, field: str) -> None:
    collect_usage(conn, render=False)
    row = get_user(conn, args.username)
    value = secrets.token_hex(32)
    conn.execute(f"UPDATE users SET {field}=?,updated_at=? WHERE id=?", (value, now_iso(), row["id"]))
    conn.commit()
    if field == "password":
        apply_runtime(conn)
        print(f"用户 {args.username} 的 Hysteria2/TUIC 密码已轮换，旧节点立即失效。")
    else:
        render_subscriptions(conn)
        print(f"用户 {args.username} 的订阅令牌已轮换，旧订阅 URL 立即失效。")
    print_user(get_user(conn, args.username), include_secret=True)


def cmd_collect(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    collect_usage(conn)


def cmd_render(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    collect_usage(conn, render=False)
    apply_runtime(conn)
    print("用户配置、订阅、端口和计数规则已重新生成。")


def cmd_cleanup(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    collect_usage(conn, render=False)
    for row in all_users(conn):
        for port in user_ports(row, include_stale_tuic=True):
            firewall_close(port)
    remove_counter_rules()
    remove_tuic_tc_limits()


def measure_speeds(
    rows: list[sqlite3.Row], now: float | None = None
) -> tuple[int | None, dict[int, int | None]]:
    """Bytes per second of upload plus download since the previous sample."""
    global _speed_sample
    moment = time.monotonic() if now is None else now
    current = {
        int(row["id"]): int(row["upload_bytes"]) + int(row["download_bytes"]) for row in rows
    }
    per_user: dict[int, int | None] = {user_id: None for user_id in current}
    total: int | None = None
    if _speed_sample is not None:
        previous_at, previous = _speed_sample
        elapsed = moment - previous_at
        common = [user_id for user_id in current if user_id in previous]
        if elapsed >= 0.2 and common:
            deltas = [max(0, current[user_id] - previous[user_id]) for user_id in common]
            total = int(sum(deltas) / elapsed)
            for user_id, delta in zip(common, deltas):
                per_user[user_id] = int(delta / elapsed)
    _speed_sample = (moment, current)
    return total, per_user


def read_sing_box_status() -> dict[str, object]:
    if DRY_RUN:
        return {"active_state": "dry-run", "uptime_seconds": None, "available": False}
    if not command_exists("systemctl"):
        return {"active_state": "unknown", "uptime_seconds": None, "available": False}
    result = run(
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
    return {
        "active_state": active_state,
        "uptime_seconds": uptime_seconds,
        "available": True,
    }


def read_cpu_percent() -> float | None:
    global _cpu_sample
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
    if _cpu_sample is None:
        _cpu_sample = (idle, total)
        return None
    prev_idle, prev_total = _cpu_sample
    _cpu_sample = (idle, total)
    total_delta = total - prev_total
    idle_delta = idle - prev_idle
    if total_delta <= 0:
        return None
    pct = max(0.0, min(100.0, (1.0 - idle_delta / total_delta) * 100.0))
    return round(pct, 1)


def read_memory_info() -> dict[str, object] | None:
    try:
        text = Path("/proc/meminfo").read_text(encoding="utf-8")
    except OSError:
        return None
    values: dict[str, int] = {}
    for line in text.splitlines():
        if ":" not in line:
            continue
        key, rest = line.split(":", 1)
        tokens = rest.split()
        if not tokens:
            continue
        try:
            values[key.strip()] = int(tokens[0]) * 1024
        except ValueError:
            continue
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


def web_system_payload() -> dict[str, object]:
    return {
        "sing_box": read_sing_box_status(),
        "cpu_percent": read_cpu_percent(),
        "memory": read_memory_info(),
        "disk": read_disk_info(),
        "refreshed_at": now_iso(),
    }


def web_history_payload(
    conn: sqlite3.Connection, *, days: int = 30, username: str = ""
) -> dict[str, object]:
    if not 1 <= days <= DAILY_USAGE_RETENTION_DAYS:
        raise WebRequestError(400, f"days 必须是 1 到 {DAILY_USAGE_RETENTION_DAYS} 之间的整数。")
    today_cn = today_cn_str()
    end_date = dt.date.fromisoformat(today_cn)
    start_date = end_date - dt.timedelta(days=days - 1)
    start_str = start_date.isoformat()
    cleaned_user = username.strip()
    by_day: dict[str, tuple[int, int]] = {}
    if cleaned_user:
        if not USERNAME_RE.fullmatch(cleaned_user):
            raise WebRequestError(400, "用户名格式无效。")
        user_row = conn.execute(
            "SELECT id FROM users WHERE username=?", (cleaned_user,)
        ).fetchone()
        if user_row is None:
            raise WebRequestError(404, "用户不存在。")
        rows = conn.execute(
            """SELECT day, upload_bytes, download_bytes FROM daily_usage
               WHERE user_id=? AND day>=? AND day<=?""",
            (user_row["id"], start_str, today_cn),
        ).fetchall()
    else:
        rows = conn.execute(
            """SELECT day, COALESCE(SUM(upload_bytes), 0) AS upload_bytes,
                      COALESCE(SUM(download_bytes), 0) AS download_bytes
               FROM daily_usage
               WHERE day>=? AND day<=?
               GROUP BY day""",
            (start_str, today_cn),
        ).fetchall()
    for row in rows:
        by_day[row["day"]] = (int(row["upload_bytes"]), int(row["download_bytes"]))
    series: list[dict[str, object]] = []
    total_up = 0
    total_down = 0
    for offset in range(days):
        day_str = (start_date + dt.timedelta(days=offset)).isoformat()
        up, down = by_day.get(day_str, (0, 0))
        total_up += up
        total_down += down
        series.append({
            "day": day_str,
            "upload_bytes": up,
            "download_bytes": down,
            "used_bytes": up + down,
        })
    return {
        "days": days,
        "username": cleaned_user,
        "today_cn": today_cn,
        "total_upload_bytes": total_up,
        "total_download_bytes": total_down,
        "total_used_bytes": total_up + total_down,
        "series": series,
    }


def web_user_payload(
    row: sqlite3.Row,
    everyone: list[sqlite3.Row],
    monthly_quota: int,
    speed_bps: int | None = None,
) -> dict[str, object]:
    used = row["upload_bytes"] + row["download_bytes"]
    quota = row["quota_bytes"]
    display = subscription_usage(row, everyone, monthly_quota)
    access_stack, last_access_stack = get_user_access_stack(int(row["id"]))
    direct_groups_raw = (
        row["direct_rule_groups"]
        if "direct_rule_groups" in row.keys()
        else DEFAULT_USER_DIRECT_RULE_GROUPS_JSON
    )
    return {
        "username": row["username"],
        "is_admin": bool(row["is_admin"]),
        "enabled": bool(row["enabled"]),
        "disabled_reason": row["disabled_reason"],
        "note": row["note"],
        "expires_at": "" if row["is_admin"] else row["expires_at"],
        "sub_mode": row["sub_mode"],
        "priority": "admin" if row["is_admin"] else (row["priority"] if "priority" in row.keys() else "standard"),
        "direct_rule_groups": parse_user_direct_rule_groups(direct_groups_raw),
        "assigned_ips": [] if row["is_admin"] else parse_user_assigned_ips(
            row["assigned_ips"] if "assigned_ips" in row.keys() else "[]"
        ),
        "down_mbps": 0 if row["is_admin"] else (int(row["down_mbps"]) if "down_mbps" in row.keys() else 0),
        "up_mbps": 0 if row["is_admin"] else (int(row["up_mbps"]) if "up_mbps" in row.keys() else 0),
        "access_stack": access_stack,
        "last_access_stack": last_access_stack,
        "hysteria2_port": row["port"],
        "tuic_port": row["tuic_port"],
        "upload_bytes": row["upload_bytes"],
        "download_bytes": row["download_bytes"],
        "used_bytes": used,
        "quota_bytes": quota,
        "remaining_bytes": max(quota - used, 0) if quota else 0,
        "quota_gb": round(quota / GIB, 6),
        "display_used_bytes": display["used_bytes"],
        "display_total_bytes": display["total_bytes"],
        "display_remaining_bytes": display["remaining_bytes"],
        "uses_server_quota": display["uses_server_quota"],
        "speed_bps": speed_bps,
        "subscription": user_link(row),
    }


def web_users_payload(conn: sqlite3.Connection, admin: sqlite3.Row) -> dict[str, object]:
    # The page polls once a second. Keep counters current without rewriting
    # every subscription file or running policy reloads.
    collect_usage(conn, render=False, enforce_policy=False)
    rows = all_users(conn)
    total_speed, speeds = measure_speeds(rows)
    monthly_quota = server_monthly_quota(conn)
    total_up = sum(row["upload_bytes"] for row in rows)
    total_down = sum(row["download_bytes"] for row in rows)
    total_used = total_up + total_down
    return {
        "admin": admin["username"],
        "refreshed_at": now_iso(),
        "today_cn": today_cn_str(),
        "traffic_month": current_billing_cycle(conn),
        "billing_reset_day": billing_reset_day(conn),
        "auto_disable_over_quota": auto_disable_over_quota(conn),
        "server_monthly_quota_bytes": monthly_quota,
        "server_monthly_quota_tb": round(monthly_quota / TIB, 6),
        "server_monthly_remaining_bytes": max(monthly_quota - total_used, 0),
        "available_ips": available_server_ips(),
        "tc_supported": tc_supported(),
        "qos_enabled": qos_enabled(conn),
        "qos_total_mbps": qos_total_mbps(conn),
        "qos_profile": qos_profile(conn),
        "qos_weights": qos_weights_for(qos_profile(conn)),
        "night_free": night_free_status(conn),
        "totals": {
            "user_count": len(rows),
            "upload_bytes": total_up,
            "download_bytes": total_down,
            "used_bytes": total_used,
            "speed_bps": total_speed,
        },
        "users": [
            web_user_payload(row, rows, monthly_quota, speeds.get(int(row["id"])))
            for row in rows
        ],
    }


class SbUserWebServer(http.server.ThreadingHTTPServer):
    allow_reuse_address = True
    daemon_threads = True


class AdminWebHandler(http.server.BaseHTTPRequestHandler):
    server_version = "sb-user-admin"
    sys_version = ""
    max_body_bytes = 65536
    sub_route_re = re.compile(
        r"^/user/([a-f0-9]{64})/(clash-campus-free|proxies|direct-rules)$"
    )
    admin_login_re = re.compile(
        r"^/admin/login/([a-f0-9]{64})/?$"
    )
    admin_route_re = re.compile(
        r"^/admin(?:/(api(?:/.*)?))?/?$"
    )
    proxy_headers = ("X-Forwarded-For", "X-Real-IP", "Forwarded")

    def log_message(self, _format: str, *_args: object) -> None:
        # URL paths contain administrator credentials. Never copy them to logs.
        return

    def _security_headers(self) -> None:
        self.send_header("Cache-Control", "no-store, max-age=0")
        self.send_header("Pragma", "no-cache")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header(
            "Content-Security-Policy",
            "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; "
            "connect-src 'self'; img-src 'self' data:; base-uri 'none'; form-action 'self'; "
            "frame-ancestors 'none'",
        )

    def _send_bytes(
        self,
        status: int,
        body: bytes,
        content_type: str,
        headers: dict[str, str] | None = None,
    ) -> None:
        self.send_response(status)
        self._security_headers()
        self.send_header("Content-Type", content_type)
        for name, value in (headers or {}).items():
            self.send_header(name, value)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _send_json(self, status: int, payload: dict[str, object]) -> None:
        body = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        self._send_bytes(status, body, "application/json; charset=utf-8")

    def _error(self, status: int, message: str) -> None:
        self._send_json(status, {"error": message})

    def _route(self) -> tuple[str | None, str]:
        path = urllib.parse.urlsplit(self.path).path
        sub_match = self.sub_route_re.fullmatch(path)
        if sub_match is not None:
            return sub_match.group(1), sub_match.group(2)
        login_match = self.admin_login_re.fullmatch(path)
        if login_match is not None:
            return login_match.group(1), "admin_login"
        if path == "/":
            return None, "redirect_admin"
        admin_match = self.admin_route_re.fullmatch(path)
        if admin_match is not None:
            return None, admin_match.group(1) or "page"
        raise WebRequestError(404, "页面或接口不存在。")

    def _is_direct_local_tunnel(self) -> bool:
        client_ip = (self.client_address[0] or "") if self.client_address else ""
        if client_ip not in {"127.0.0.1", "::1", "::ffff:127.0.0.1"}:
            return False
        return not any(self.headers.get(header) for header in self.proxy_headers)

    def _is_https_request(self) -> bool:
        return (self.headers.get("X-Forwarded-Proto") or "").strip().lower() == "https"

    def _session_cookie(self) -> str:
        raw_cookie = self.headers.get("Cookie") or ""
        for part in raw_cookie.split(";"):
            name, sep, value = part.strip().partition("=")
            if sep and name == ADMIN_SESSION_COOKIE:
                return value.strip()
        return ""

    def _authorize_admin(self, conn: sqlite3.Connection) -> sqlite3.Row:
        if not self._is_direct_local_tunnel():
            if not is_valid_admin_session(conn, self._session_cookie()):
                raise WebRequestError(403, "登录已失效或未授权，请在服务器运行 sb-user login-url 获取登录链接。")
        row = conn.execute("SELECT * FROM users WHERE is_admin=1 ORDER BY id LIMIT 1").fetchone()
        if row is None:
            raise WebRequestError(503, "尚未创建管理员账号，请先在服务器运行 sb-user add admin 0。")
        return row

    def _send_login_required_page(self, message: str) -> None:
        page_html = (
            "<!doctype html><html lang='zh-CN'><head><meta charset='utf-8'>"
            "<meta name='viewport' content='width=device-width,initial-scale=1'>"
            "<title>需要管理员授权</title><style>"
            "body{margin:0;min-height:100vh;display:grid;place-items:center;background:#F6F6F3;color:#18181B;"
            "font-family:Inter,'PingFang SC','Microsoft YaHei',system-ui,sans-serif;padding:20px;}"
            ".card{max-width:460px;width:100%;background:#fff;border:1px solid #E4E4E0;border-radius:16px;"
            "padding:28px;box-shadow:0 8px 24px rgba(24,24,27,.06);}"
            "h1{margin:0 0 10px;font-size:20px;}p{margin:0 0 14px;color:#52525B;font-size:14px;line-height:1.6;}"
            "code{display:block;padding:10px 12px;border-radius:10px;background:#F4F4F0;color:#0F766E;"
            "font-family:ui-monospace,SFMono-Regular,Consolas,monospace;font-size:13px;}"
            "</style></head><body><div class='card'>"
            "<h1>管理控制台未登录</h1>"
            f"<p>{html.escape(message)}</p>"
            "<p>请在 VPS 终端执行以下命令获取一次性登录链接（点击后本浏览器将保持 30 天免密访问 <code>/admin</code>）：</p>"
            "<code>sb-user login-url</code>"
            "</div></body></html>"
        ).encode("utf-8")
        self._send_bytes(403, page_html, "text/html; charset=utf-8")

    def _authenticate_subscription(self, conn: sqlite3.Connection, token: str) -> sqlite3.Row:
        row = conn.execute("SELECT * FROM users WHERE token=?", (token,)).fetchone()
        if row is None or not row["enabled"]:
            raise WebRequestError(403, "订阅令牌无效或用户已停用。")
        return row

    def _json_body(self) -> dict[str, object]:
        self._require_write_headers()
        raw_length = self.headers.get("Content-Length")
        try:
            length = int(raw_length or "")
        except ValueError as exc:
            raise WebRequestError(400, "请求长度无效。") from exc
        if length < 0 or length > self.max_body_bytes:
            raise WebRequestError(413, "请求内容过大。")
        try:
            data = json.loads(self.rfile.read(length))
        except (json.JSONDecodeError, UnicodeDecodeError) as exc:
            raise WebRequestError(400, "JSON 内容无效。") from exc
        if not isinstance(data, dict):
            raise WebRequestError(400, "JSON 顶层必须是对象。")
        return data

    def _require_write_headers(self) -> None:
        if self.headers.get("X-SB-Admin") != "1":
            raise WebRequestError(403, "缺少管理操作确认标头。")
        if not self.headers.get("Content-Type", "").lower().startswith("application/json"):
            raise WebRequestError(415, "请求内容必须是 JSON。")

    @contextlib.contextmanager
    def _admin_connection(self):
        with process_lock():
            with contextlib.closing(connect()) as conn:
                yield conn, self._authorize_admin(conn)

    @contextlib.contextmanager
    def _admin_readonly_connection(self):
        with contextlib.closing(connect_readonly()) as conn:
            yield conn, self._authorize_admin(conn)

    @staticmethod
    def _quiet_call(function, conn: sqlite3.Connection, args: argparse.Namespace, *extra: object) -> None:
        with contextlib.redirect_stdout(io.StringIO()):
            function(conn, args, *extra)

    @staticmethod
    def _web_user(conn: sqlite3.Connection, username: str) -> sqlite3.Row:
        if not USERNAME_RE.fullmatch(username):
            raise WebRequestError(400, "用户名格式无效。")
        row = conn.execute("SELECT * FROM users WHERE username=?", (username,)).fetchone()
        if row is None:
            raise WebRequestError(404, "用户不存在。")
        return row

    def _dispatch(self) -> None:
        token, resource = self._route()
        query_params = urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query)
        if (
            self.command == "GET"
            and resource == "proxies"
            and (query_params.get("pool") or [""])[0] == "auto"
        ):
            with contextlib.closing(connect_readonly()) as conn:
                row = self._authenticate_subscription(conn, token)
                yaml_body = render_user_auto_pool_proxies_yaml(conn, row).encode("utf-8")
            self._send_bytes(200, yaml_body, "text/yaml; charset=utf-8")
            return

        if self.command == "GET" and resource in {"clash-campus-free", "proxies"}:
            with process_lock():
                with contextlib.closing(connect()) as conn:
                    row = self._authenticate_subscription(conn, token)
                    collect_usage(conn, render=True, enforce_policy=False)
                    row = conn.execute("SELECT * FROM users WHERE id=?", (row["id"],)).fetchone()
                    everyone = all_users(conn)
                    monthly_quota = server_monthly_quota(conn)
                    target = USERS_DIR / token / resource
                    if not target.is_file():
                        raise WebRequestError(404, "订阅文件不存在，请运行 sb-user render。")
                    headers = {
                        "Subscription-Userinfo": subscription_userinfo_header(
                            row, everyone, monthly_quota
                        ),
                        "Profile-Update-Interval": "1",
                    }
                    if resource == "clash-campus-free":
                        headers["Content-Disposition"] = subscription_content_disposition(row)
                    self._send_bytes(
                        200,
                        target.read_bytes(),
                        "text/yaml; charset=utf-8",
                        headers,
                    )
            return

        if self.command == "GET" and resource == "direct-rules":
            mode_param = (query_params.get("mode") or [""])[0]
            with contextlib.closing(connect_readonly()) as conn:
                row = self._authenticate_subscription(conn, token)
                if mode_param == "night-cn":
                    yaml_body = render_user_night_cn_rules_yaml(conn, row).encode("utf-8")
                else:
                    yaml_body = render_user_direct_rules_yaml(conn, row).encode("utf-8")
            self._send_bytes(200, yaml_body, "text/yaml; charset=utf-8")
            return

        if self.command == "GET" and resource == "admin_login":
            assert token is not None
            with process_lock():
                with contextlib.closing(connect()) as conn:
                    session_id = consume_admin_login_token(conn, token)
            if not session_id:
                self._send_login_required_page("该一次性登录链接已过期或已被使用，请重新生成。")
                return
            secure_attr = "; Secure" if self._is_https_request() else ""
            cookie_val = (
                f"{ADMIN_SESSION_COOKIE}={session_id}; Path=/admin; "
                f"HttpOnly; SameSite=Lax{secure_attr}; Max-Age={ADMIN_SESSION_TTL_SECONDS}"
            )
            self._send_bytes(
                302,
                b"",
                "text/plain; charset=utf-8",
                {"Location": "/admin", "Set-Cookie": cookie_val},
            )
            return

        if resource == "api/logout" and self.command == "POST":
            self._require_write_headers()
            sid = self._session_cookie()
            with process_lock():
                with contextlib.closing(connect()) as conn:
                    revoke_admin_session(conn, sid)
            secure_attr = "; Secure" if self._is_https_request() else ""
            clear_cookie = f"{ADMIN_SESSION_COOKIE}=; Path=/admin; HttpOnly; SameSite=Lax{secure_attr}; Max-Age=0"
            body = json.dumps({"ok": True}, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
            self._send_bytes(200, body, "application/json; charset=utf-8", {"Set-Cookie": clear_cookie})
            return

        if self.command == "GET" and resource == "redirect_admin":
            self._send_bytes(302, b"", "text/plain; charset=utf-8", {"Location": "/admin"})
            return

        if self.command == "GET" and resource == "page":
            try:
                with self._admin_readonly_connection():
                    pass
                if not ADMIN_PAGE_PATH.is_file():
                    raise WebRequestError(503, "管理员页面尚未安装。")
                self._send_bytes(200, ADMIN_PAGE_PATH.read_bytes(), "text/html; charset=utf-8")
            except WebRequestError as exc:
                if exc.status == 403:
                    self._send_login_required_page(str(exc))
                    return
                raise
            return

        if resource == "api/system" and self.command == "GET":
            with self._admin_readonly_connection():
                pass
            payload = web_system_payload()
            self._send_json(200, payload)
            return

        if resource == "api/history" and self.command == "GET":
            params = urllib.parse.parse_qs(
                urllib.parse.urlsplit(self.path).query, keep_blank_values=True
            )
            raw_days = params.get("days", ["30"])[0].strip()
            if not raw_days:
                days = 30
            elif raw_days.isdigit():
                days = int(raw_days)
            else:
                raise WebRequestError(
                    400, f"days 必须是 1 到 {DAILY_USAGE_RETENTION_DAYS} 之间的整数。"
                )
            username = params.get("username", [""])[0]
            with self._admin_readonly_connection() as (conn, _admin):
                payload = web_history_payload(conn, days=days, username=username)
            self._send_json(200, payload)
            return

        if resource == "api/direct-rules/check" and self.command == "POST":
            data = self._json_body()
            domains = data.get("domains")
            if not isinstance(domains, list):
                raise WebRequestError(400, "domains 必须是字符串列表。")
            ipv6_only = bool(data.get("ipv6_only", False))
            with self._admin_readonly_connection():
                pass
            payload = check_direct_domains(domains, ipv6_only=ipv6_only)
            self._send_json(200, payload)
            return

        if resource == "api/direct-rules" and self.command == "GET":
            with self._admin_readonly_connection() as (conn, _admin):
                payload = direct_rules_api_payload(conn)
            self._send_json(200, payload)
            return

        if resource == "api/direct-rules" and self.command == "PUT":
            data = self._json_body()
            with self._admin_connection() as (conn, _admin):
                payload = save_direct_rules_config(conn, data)
                render_subscriptions(conn)
            self._send_json(200, payload)
            return

        if resource == "api/users" and self.command == "GET":
            with self._admin_connection() as (conn, admin):
                self._send_json(200, web_users_payload(conn, admin))
            return

        if resource == "api/users" and self.command == "POST":
            data = self._json_body()
            username = data.get("username")
            quota_gb = data.get("quota_gb")
            if not isinstance(username, str) or not USERNAME_RE.fullmatch(username):
                raise WebRequestError(400, "用户名只能包含字母、数字、下划线和连字符，长度 1-32。")
            if isinstance(quota_gb, bool) or not isinstance(quota_gb, (str, int, float)):
                raise WebRequestError(400, "流量额度必须是数字，单位为 GB。")
            note = parse_note(data.get("note", "")) if "note" in data else ""
            expires_at = parse_expires_at(data.get("expires_at", "")) if "expires_at" in data else ""
            sub_mode = parse_sub_mode(data.get("sub_mode", "campus")) if "sub_mode" in data else "campus"
            priority = parse_priority(data.get("priority", "standard"), is_admin=False) if "priority" in data else "standard"
            assigned_ips = (
                parse_assigned_ips(data.get("assigned_ips", []), validate_available=True)
                if "assigned_ips" in data
                else []
            )
            down_mbps = parse_speed_mbps(data.get("down_mbps", 0), "下载上限") if "down_mbps" in data else 0
            up_mbps = parse_speed_mbps(data.get("up_mbps", 0), "上传上限") if "up_mbps" in data else 0
            with self._admin_connection() as (conn, _admin):
                if conn.execute("SELECT 1 FROM users WHERE username=?", (username,)).fetchone():
                    raise WebRequestError(409, "用户已存在。")
                self._quiet_call(
                    cmd_add,
                    conn,
                    argparse.Namespace(
                        username=username,
                        quota_gb=str(quota_gb),
                        note=note,
                        expires_at=expires_at,
                        sub_mode=sub_mode,
                        priority=priority,
                        assigned_ips=assigned_ips,
                        down_mbps=down_mbps,
                        up_mbps=up_mbps,
                    ),
                )
            self._send_json(201, {"ok": True})
            return

        if resource == "api/server-quota" and self.command == "PATCH":
            data = self._json_body()
            has_quota = "quota_tb" in data
            has_reset_day = "billing_reset_day" in data
            has_auto_disable = "auto_disable_over_quota" in data
            has_qos_enabled = "qos_enabled" in data
            has_qos_total = "qos_total_mbps" in data
            has_qos_profile = "qos_profile" in data
            has_night_enabled = "night_free_enabled" in data
            has_night_start = "night_free_start" in data
            has_night_end = "night_free_end" in data
            if not (
                has_quota
                or has_reset_day
                or has_auto_disable
                or has_qos_enabled
                or has_qos_total
                or has_qos_profile
                or has_night_enabled
                or has_night_start
                or has_night_end
            ):
                raise WebRequestError(400, "请至少提供一个有效的服务器配额、账单、QoS或夜间免费时段设置字段。")
            quota_bytes: int | None = None
            if has_quota:
                quota_tb = data.get("quota_tb")
                if isinstance(quota_tb, bool) or not isinstance(quota_tb, (str, int, float)):
                    raise WebRequestError(400, "服务器月流量必须是数字，单位为 TB。")
                quota_bytes = parse_server_quota_tb(str(quota_tb))
            reset_day: int | None = None
            if has_reset_day:
                reset_day = parse_billing_reset_day(data.get("billing_reset_day"))
            auto_disable: bool | None = None
            if has_auto_disable:
                raw_auto = data.get("auto_disable_over_quota")
                if not isinstance(raw_auto, bool):
                    raise WebRequestError(400, "auto_disable_over_quota 必须是布尔值。")
                auto_disable = raw_auto
            new_qos_enabled: bool | None = None
            if has_qos_enabled:
                raw_qos = data.get("qos_enabled")
                if not isinstance(raw_qos, bool):
                    raise WebRequestError(400, "qos_enabled 必须是布尔值。")
                new_qos_enabled = raw_qos
            new_qos_total: int | None = None
            if has_qos_total:
                new_qos_total = parse_qos_total_mbps(data.get("qos_total_mbps"))
            new_qos_profile: str | None = None
            if has_qos_profile:
                new_qos_profile = parse_qos_profile(data.get("qos_profile"))
            new_night_enabled: bool | None = None
            if has_night_enabled:
                raw_night = data.get("night_free_enabled")
                if not isinstance(raw_night, bool):
                    raise WebRequestError(400, "night_free_enabled 必须是布尔值。")
                new_night_enabled = raw_night
            with self._admin_connection() as (conn, _admin):
                if has_night_start or has_night_end:
                    cur_start, cur_end = night_free_window(conn)
                    req_start = data.get("night_free_start") if has_night_start else cur_start
                    req_end = data.get("night_free_end") if has_night_end else cur_end
                    validate_night_free_window(req_start, req_end)
                if quota_bytes is not None:
                    set_server_monthly_quota(conn, quota_bytes)
                if reset_day is not None:
                    set_billing_reset_day(conn, reset_day)
                if auto_disable is not None:
                    set_auto_disable_over_quota(conn, auto_disable)
                if new_qos_enabled is not None:
                    set_qos_enabled(conn, new_qos_enabled)
                if new_qos_total is not None:
                    set_qos_total_mbps(conn, new_qos_total)
                if new_qos_profile is not None:
                    set_qos_profile(conn, new_qos_profile)
                if has_night_start or has_night_end:
                    set_night_free_window(conn, req_start, req_end)
                if new_night_enabled is not None:
                    set_night_free_enabled(conn, new_night_enabled)
                ran_runtime = False
                needs_sub_render = (
                    quota_bytes is not None
                    or new_night_enabled is not None
                    or has_night_start
                    or has_night_end
                )
                if auto_disable is True:
                    policy_changed, removed_ports = enforce_user_policies(conn)
                    if policy_changed:
                        apply_runtime(conn, removed_ports=removed_ports or None)
                        ran_runtime = True
                    elif needs_sub_render and all_users(conn):
                        render_subscriptions(conn)
                elif needs_sub_render and all_users(conn):
                    render_subscriptions(conn)
                if (new_qos_enabled is not None or new_qos_total is not None or new_qos_profile is not None) and not ran_runtime:
                    sync_qos_and_tc_limits(conn)
            self._send_json(200, {"ok": True})
            return

        match = re.fullmatch(r"api/users/([^/]+)/reset-credentials", resource)
        if match and self.command == "POST":
            self._require_write_headers()
            username = urllib.parse.unquote(match.group(1))
            with self._admin_connection() as (conn, _admin):
                row = self._web_user(conn, username)
                if row["is_admin"]:
                    raise WebRequestError(403, "不能在网页中重置管理员凭据。")
                collect_usage(conn, render=False, enforce_policy=False)
                new_token = secrets.token_hex(32)
                new_password = secrets.token_hex(32)
                conn.execute(
                    "UPDATE users SET token=?, password=?, updated_at=? WHERE id=?",
                    (new_token, new_password, now_iso(), row["id"]),
                )
                conn.commit()
                apply_runtime(conn)
                updated_row = get_user(conn, username)
                subscription = user_link(updated_row)
            self._send_json(200, {"ok": True, "username": username, "subscription": subscription})
            return

        match = re.fullmatch(r"api/users/([^/]+)/direct-rules", resource)
        if match and self.command == "PATCH":
            username = urllib.parse.unquote(match.group(1))
            data = self._json_body()
            groups = validate_direct_rule_groups_input(data.get("groups"))
            with self._admin_connection() as (conn, _admin):
                row = self._web_user(conn, username)
                conn.execute(
                    "UPDATE users SET direct_rule_groups=?, updated_at=? WHERE id=?",
                    (json.dumps(groups, separators=(",", ":")), now_iso(), row["id"]),
                )
                conn.commit()
                render_subscriptions(conn)
            self._send_json(200, {"ok": True, "username": username, "direct_rule_groups": groups})
            return

        match = re.fullmatch(r"api/users/([^/]+)/(quota|status|profile)", resource)
        if match and self.command == "PATCH":
            username = urllib.parse.unquote(match.group(1))
            operation = match.group(2)
            data = self._json_body()
            with self._admin_connection() as (conn, _admin):
                row = self._web_user(conn, username)
                if operation == "quota":
                    quota_gb = data.get("quota_gb")
                    if isinstance(quota_gb, bool) or not isinstance(quota_gb, (str, int, float)):
                        raise WebRequestError(400, "流量额度必须是数字，单位为 GB。")
                    self._quiet_call(cmd_quota, conn, argparse.Namespace(username=username, quota_gb=str(quota_gb)))
                elif operation == "status":
                    enabled = data.get("enabled")
                    if not isinstance(enabled, bool):
                        raise WebRequestError(400, "enabled 必须是布尔值。")
                    if row["is_admin"]:
                        raise WebRequestError(403, "不能在网页中停用管理员。")
                    self._quiet_call(cmd_toggle, conn, argparse.Namespace(username=username), enabled)
                else:
                    updates: dict[str, object] = {}
                    ignored_admin_defaults = False
                    admin_guard_msg = "管理员享有最高优先级，不受限速、IP 分配、分级或到期限制。"
                    if row["is_admin"]:
                        if "note" in data:
                            updates["note"] = parse_note(data.get("note"))
                        if "sub_mode" in data:
                            updates["sub_mode"] = parse_sub_mode(data.get("sub_mode"))
                        if "quota_gb" in data:
                            quota_gb = data.get("quota_gb")
                            if isinstance(quota_gb, bool) or not isinstance(quota_gb, (str, int, float)):
                                raise WebRequestError(400, "流量额度必须是数字，单位为 GB。")
                            if parse_quota_gb(str(quota_gb)) != 0:
                                raise WebRequestError(400, admin_guard_msg)
                            ignored_admin_defaults = True
                        if "down_mbps" in data:
                            if parse_speed_mbps(data.get("down_mbps"), "下载上限") != 0:
                                raise WebRequestError(400, admin_guard_msg)
                            ignored_admin_defaults = True
                        if "up_mbps" in data:
                            if parse_speed_mbps(data.get("up_mbps"), "上传上限") != 0:
                                raise WebRequestError(400, admin_guard_msg)
                            ignored_admin_defaults = True
                        if "assigned_ips" in data:
                            if parse_assigned_ips(data.get("assigned_ips"), validate_available=False):
                                raise WebRequestError(400, admin_guard_msg)
                            ignored_admin_defaults = True
                        if "expires_at" in data:
                            if parse_expires_at(data.get("expires_at")) != "":
                                raise WebRequestError(400, admin_guard_msg)
                            ignored_admin_defaults = True
                        if "priority" in data:
                            raw_prio = data.get("priority")
                            if raw_prio not in (None, "", "admin"):
                                raise WebRequestError(400, admin_guard_msg)
                            ignored_admin_defaults = True
                        if not updates:
                            if ignored_admin_defaults:
                                self._send_json(200, {"ok": True})
                                return
                            raise WebRequestError(400, "请至少提供一个要修改的用户属性。")
                    else:
                        if "quota_gb" in data:
                            quota_gb = data.get("quota_gb")
                            if isinstance(quota_gb, bool) or not isinstance(quota_gb, (str, int, float)):
                                raise WebRequestError(400, "流量额度必须是数字，单位为 GB。")
                            updates["quota_bytes"] = parse_quota_gb(str(quota_gb))
                        if "note" in data:
                            updates["note"] = parse_note(data.get("note"))
                        if "expires_at" in data:
                            updates["expires_at"] = parse_expires_at(data.get("expires_at"))
                        if "sub_mode" in data:
                            updates["sub_mode"] = parse_sub_mode(data.get("sub_mode"))
                        if "priority" in data:
                            updates["priority"] = parse_priority(data.get("priority"), is_admin=False)
                        if "assigned_ips" in data:
                            parsed_ips = parse_assigned_ips(data.get("assigned_ips"), validate_available=True)
                            updates["assigned_ips"] = json.dumps(parsed_ips, separators=(",", ":"))
                        if "down_mbps" in data:
                            updates["down_mbps"] = parse_speed_mbps(data.get("down_mbps"), "下载上限")
                        if "up_mbps" in data:
                            updates["up_mbps"] = parse_speed_mbps(data.get("up_mbps"), "上传上限")
                        if not updates:
                            raise WebRequestError(400, "请至少提供一个要修改的用户属性。")
                    collect_usage(conn, render=False, enforce_policy=False)
                    updates["updated_at"] = now_iso()
                    assignments = ", ".join(f"{col}=?" for col in updates)
                    conn.execute(
                        f"UPDATE users SET {assignments} WHERE id=?",
                        (*updates.values(), row["id"]),
                    )
                    conn.commit()
                    updated = get_user(conn, username)
                    recovered = maybe_recover_user(conn, updated)
                    policy_changed, removed_ports = (
                        (False, []) if recovered else enforce_user_policies(conn)
                    )
                    needs_runtime = any(k in updates for k in ("assigned_ips", "down_mbps", "up_mbps", "priority"))
                    if recovered or policy_changed or needs_runtime:
                        apply_runtime(conn, removed_ports=removed_ports or None)
                    elif any(k in updates for k in ("quota_bytes", "expires_at", "sub_mode")):
                        render_subscriptions(conn)
            self._send_json(200, {"ok": True})
            return

        match = re.fullmatch(r"api/users/([^/]+)", resource)
        if match and self.command == "DELETE":
            self._require_write_headers()
            username = urllib.parse.unquote(match.group(1))
            with self._admin_connection() as (conn, _admin):
                row = self._web_user(conn, username)
                if row["is_admin"]:
                    raise WebRequestError(403, "不能删除当前管理员。")
                self._quiet_call(cmd_delete, conn, argparse.Namespace(username=username, yes=True))
            self._send_json(200, {"ok": True})
            return

        raise WebRequestError(404, "页面或接口不存在。")

    def _handle(self) -> None:
        _reload_local.defer = True
        _reload_local.pending = False
        try:
            self._dispatch()
        except WebRequestError as exc:
            self._error(exc.status, str(exc))
        except ManagerError as exc:
            self._error(400, str(exc))
        except (OSError, sqlite3.Error, subprocess.SubprocessError):
            self._error(500, "服务器处理请求失败。请查看 sb-user-web 服务日志。")
        finally:
            pending = bool(getattr(_reload_local, "pending", False))
            _reload_local.defer = False
            _reload_local.pending = False
            if pending:
                schedule_deferred_sing_box_reload()

    do_GET = _handle
    do_POST = _handle
    do_PUT = _handle
    do_PATCH = _handle
    do_DELETE = _handle


def create_web_server(port: int = WEB_PORT, host: str = WEB_HOST) -> SbUserWebServer:
    return SbUserWebServer((host, port), AdminWebHandler)


def cmd_web(args: argparse.Namespace) -> None:
    if not 1 <= args.port <= 65535:
        raise ManagerError("网页服务端口必须在 1-65535 之间。")
    if not ADMIN_PAGE_PATH.is_file():
        raise ManagerError(f"管理员页面文件不存在：{ADMIN_PAGE_PATH}")
    with contextlib.closing(connect()):
        pass
    server = create_web_server(args.port)
    print(f"管理员网页服务正在监听 {WEB_HOST}:{args.port}", flush=True)
    try:
        server.serve_forever(poll_interval=0.5)
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
        pending_timer: threading.Timer | None = None
        with _reload_timer_lock:
            if _reload_timer is not None:
                pending_timer = _reload_timer
                _reload_timer = None
                pending_timer.cancel()
        if pending_timer is not None and not DRY_RUN:
            try:
                with process_lock():
                    reload_sing_box()
            except Exception:
                pass


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="sb-user", description="sing-box Hysteria2/TUIC 多用户与流量管理")
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("init", help="初始化数据库与计数规则")
    add = sub.add_parser("add", help="创建用户；第一个用户自动成为管理员")
    add.add_argument("username")
    add.add_argument("quota_gb", help="流量额度，单位 GB；0 表示不限量")
    sub.add_parser("list", help="列出全部用户和总流量")
    show = sub.add_parser("show", help="查看用户、密码和订阅 URL")
    show.add_argument("username")
    quota = sub.add_parser("quota", help="修改用户流量额度")
    quota.add_argument("username")
    quota.add_argument("quota_gb")
    reset = sub.add_parser("reset", help="清零用户累计流量")
    reset.add_argument("username")
    enable = sub.add_parser("enable", help="启用用户")
    enable.add_argument("username")
    disable = sub.add_parser("disable", help="停用用户")
    disable.add_argument("username")
    delete = sub.add_parser("delete", help="删除用户")
    delete.add_argument("username")
    delete.add_argument("--yes", action="store_true")
    rotate_token = sub.add_parser("rotate-token", help="轮换订阅 URL")
    rotate_token.add_argument("username")
    rotate_password = sub.add_parser("rotate-password", help="轮换 Hysteria2/TUIC 密码")
    rotate_password.add_argument("username")
    sub.add_parser("collect", help=argparse.SUPPRESS)
    sub.add_parser("cleanup", help=argparse.SUPPRESS)
    sub.add_parser("render", help="重建全部用户配置")
    sub.add_parser("login-url", help="生成 5 分钟有效的一次性管理员网页登录链接")
    web = sub.add_parser("web", help="运行仅限本机访问的管理员网页后端")
    web.add_argument("--port", type=int, default=WEB_PORT)
    return parser


def main() -> int:
    os.umask(0o077)
    parser = build_parser()
    args = parser.parse_args()
    try:
        if args.command == "web":
            cmd_web(args)
            return 0
        with process_lock():
            with connect() as conn:
                handlers = {
                    "init": cmd_init,
                    "add": cmd_add,
                    "list": cmd_list,
                    "show": cmd_show,
                    "quota": cmd_quota,
                    "reset": cmd_reset,
                    "enable": lambda c, a: cmd_toggle(c, a, True),
                    "disable": lambda c, a: cmd_toggle(c, a, False),
                    "delete": cmd_delete,
                    "rotate-token": lambda c, a: cmd_rotate(c, a, "token"),
                    "rotate-password": lambda c, a: cmd_rotate(c, a, "password"),
                    "collect": cmd_collect,
                    "cleanup": cmd_cleanup,
                    "render": cmd_render,
                    "login-url": cmd_login_url,
                }
                handlers[args.command](conn, args)
        return 0
    except (ManagerError, OSError, sqlite3.Error, subprocess.SubprocessError) as exc:
        print(f"错误：{exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
