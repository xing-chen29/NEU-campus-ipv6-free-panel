#!/usr/bin/env python3
"""panel.services — transactional application use-cases shared by web, cli, and menu."""

from __future__ import annotations

import json
import secrets
import sqlite3
import sys
from typing import Dict, List, Optional

from . import _runtime, telemetry
from ._runtime import rt
from .db import ManagerError, WebRequestError


def create_user(
    conn: sqlite3.Connection,
    *,
    username: str,
    quota_gb: str,
    note: str = "",
    expires_at: str = "",
    sub_mode: Optional[str] = None,
    allowed_modes: Optional[List[str]] = None,
    priority: str = "standard",
    assigned_ips: Optional[List[str]] = None,
    down_mbps: int = 0,
    up_mbps: int = 0,
    validate_assigned_ips: bool = False,
) -> sqlite3.Row:
    if not isinstance(username, str) or not rt.USERNAME_RE.fullmatch(username):
        raise ManagerError("用户名只能包含字母、数字、下划线和连字符，长度 1-32。")
    rt.collect_usage(conn, render=False)
    is_admin = 1 if conn.execute("SELECT COUNT(*) FROM users").fetchone()[0] == 0 else 0
    clean_note = rt.parse_note(note)
    if is_admin and not clean_note:
        clean_note = "管理员"
    clean_expires = "" if is_admin else rt.parse_expires_at(expires_at)
    if allowed_modes is not None:
        parsed_modes = rt.parse_allowed_modes(allowed_modes)
        clean_sub_mode = sub_mode if sub_mode in parsed_modes else parsed_modes[0]
    else:
        clean_sub_mode = rt.parse_sub_mode(sub_mode or "campus")
        parsed_modes = [clean_sub_mode]
    allowed_modes_str = rt.format_allowed_modes(parsed_modes)
    if is_admin:
        clean_priority = "admin"
        clean_ips: List[str] = []
        clean_down = 0
        clean_up = 0
        quota_bytes = 0
    else:
        clean_priority = rt.parse_priority(priority, is_admin=False)
        clean_ips = rt.parse_assigned_ips(assigned_ips or [], validate_available=validate_assigned_ips)
        clean_down = rt.parse_speed_mbps(down_mbps, "下载上限")
        clean_up = rt.parse_speed_mbps(up_mbps, "上传上限")
        quota_bytes = rt.parse_quota_gb(quota_gb)
    enabled = 0 if (not is_admin and clean_expires and rt.today_cn_str() > clean_expires) else 1
    disabled_reason = "expired" if enabled == 0 else ""
    traffic_cycle_start = rt.user_cycle_start_for_expiry(conn, clean_expires, is_admin=bool(is_admin))
    stamp = rt.now_iso()
    try:
        conn.execute(
            """INSERT INTO users
               (username,is_admin,token,password,port,quota_bytes,enabled,disabled_reason,
                note,expires_at,traffic_cycle_start,sub_mode,allowed_modes,assigned_ips,down_mbps,up_mbps,priority,created_at,updated_at)
               VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
            (
                username,
                is_admin,
                secrets.token_hex(32),
                secrets.token_hex(32),
                rt.allocate_port(conn),
                quota_bytes,
                enabled,
                disabled_reason,
                clean_note,
                clean_expires,
                traffic_cycle_start,
                clean_sub_mode,
                allowed_modes_str,
                json.dumps(clean_ips, separators=(",", ":")),
                clean_down,
                clean_up,
                clean_priority,
                stamp,
                stamp,
            ),
        )
        conn.commit()
    except sqlite3.IntegrityError as exc:
        raise ManagerError(f"用户已存在或随机凭据发生冲突：{username}") from exc
    telemetry.state.bump_config_version()
    rt.apply_runtime(conn)
    return rt.get_user(conn, username)


def set_user_quota(conn: sqlite3.Connection, username: str, quota_gb: str) -> sqlite3.Row:
    rt.collect_usage(conn, render=False)
    row = rt.get_user(conn, username)
    quota = 0 if row["is_admin"] else rt.parse_quota_gb(quota_gb)
    conn.execute("UPDATE users SET quota_bytes=?,updated_at=? WHERE id=?", (quota, rt.now_iso(), row["id"]))
    conn.commit()
    updated = rt.get_user(conn, username)
    telemetry.state.bump_config_version()
    if rt.maybe_recover_user(conn, updated):
        rt.apply_runtime(conn)
    else:
        policy_changed, removed_ports = rt.enforce_user_policies(conn)
        if policy_changed:
            rt.apply_runtime(conn, removed_ports=removed_ports or None)
        else:
            rt.render_subscriptions(conn)
    return rt.get_user(conn, username)


def set_user_enabled(conn: sqlite3.Connection, username: str, enabled: bool) -> sqlite3.Row:
    rt.collect_usage(conn, render=False)
    row = rt.get_user(conn, username)
    reason = "" if enabled else "manual"
    conn.execute(
        "UPDATE users SET enabled=?,disabled_reason=?,updated_at=? WHERE id=?",
        (1 if enabled else 0, reason, rt.now_iso(), row["id"]),
    )
    conn.commit()
    telemetry.state.bump_config_version()
    rt.apply_runtime(conn, removed_ports=None if enabled else rt.user_ports(row, include_stale_tuic=True))
    return rt.get_user(conn, username)


def reset_user_usage(conn: sqlite3.Connection, username: str) -> sqlite3.Row:
    rt.collect_usage(conn, render=False)
    row = rt.get_user(conn, username)
    conn.execute(
        """UPDATE users SET upload_bytes=0,download_bytes=0,
           last_upload_counter=0,last_download_counter=0,
           last_ipv4_counter=0,last_ipv6_counter=0,updated_at=? WHERE id=?""",
        (rt.now_iso(), row["id"]),
    )
    conn.commit()
    updated = rt.get_user(conn, username)
    telemetry.state.bump_config_version()
    if rt.maybe_recover_user(conn, updated):
        rt.apply_runtime(conn)
    else:
        rt.sync_counter_rules(conn, flush=False)
        rt.render_subscriptions(conn)
    return rt.get_user(conn, username)


def delete_user(conn: sqlite3.Connection, username: str) -> None:
    rt.collect_usage(conn, render=False)
    row = rt.get_user(conn, username)
    if row["is_admin"]:
        successor = conn.execute("SELECT id FROM users WHERE id<>? ORDER BY id LIMIT 1", (row["id"],)).fetchone()
        if successor is not None:
            conn.execute(
                "UPDATE users SET is_admin=1,priority='admin',expires_at='',traffic_cycle_start=?,down_mbps=0,up_mbps=0,assigned_ips='[]',updated_at=? WHERE id=?",
                (rt.current_billing_cycle(conn), rt.now_iso(), successor["id"]),
            )
    conn.execute("DELETE FROM users WHERE id=?", (row["id"],))
    conn.commit()
    telemetry.state.bump_config_version()
    rt.apply_runtime(conn, removed_ports=rt.user_ports(row, include_stale_tuic=True))


def reset_user_credentials(conn: sqlite3.Connection, username: str) -> sqlite3.Row:
    row = rt.get_user(conn, username)
    if row["is_admin"]:
        raise WebRequestError(403, "不能在网页中重置管理员凭据。")
    rt.collect_usage(conn, render=False, enforce_policy=False)
    conn.execute(
        "UPDATE users SET token=?, password=?, updated_at=? WHERE id=?",
        (secrets.token_hex(32), secrets.token_hex(32), rt.now_iso(), row["id"]),
    )
    conn.commit()
    telemetry.state.bump_config_version()
    rt.apply_runtime(conn)
    return rt.get_user(conn, username)


def rotate_user_secret(conn: sqlite3.Connection, username: str, field: str) -> sqlite3.Row:
    rt.collect_usage(conn, render=False)
    row = rt.get_user(conn, username)
    value = secrets.token_hex(32)
    if field == "password":
        conn.execute("UPDATE users SET password=?,updated_at=? WHERE id=?", (value, rt.now_iso(), row["id"]))
    elif field == "token":
        conn.execute("UPDATE users SET token=?,updated_at=? WHERE id=?", (value, rt.now_iso(), row["id"]))
    else:
        raise ManagerError(f"不支持的轮换字段：{field}")
    conn.commit()
    telemetry.state.bump_config_version()
    if field == "password":
        rt.apply_runtime(conn)
    else:
        rt.render_subscriptions(conn)
    return rt.get_user(conn, username)


def set_user_direct_groups(conn: sqlite3.Connection, username: str, raw_groups: object) -> List[str]:
    groups = rt.validate_direct_rule_groups_input(raw_groups)
    row = rt.get_user(conn, username)
    conn.execute(
        "UPDATE users SET direct_rule_groups=?, updated_at=? WHERE id=?",
        (json.dumps(groups, separators=(",", ":")), rt.now_iso(), row["id"]),
    )
    conn.commit()
    telemetry.state.bump_config_version()
    rt.render_subscriptions(conn)
    return groups


def update_user_profile(conn: sqlite3.Connection, username: str, data: Dict[str, object]) -> None:
    row = rt.get_user(conn, username)
    updates: Dict[str, object] = {}
    ignored_admin_defaults = False
    admin_guard_msg = "管理员享有最高优先级，不受限速、IP 分配、分级或到期限制。"

    if row["is_admin"]:
        if "note" in data:
            updates["note"] = rt.parse_note(data.get("note"))
        if "allowed_modes" in data:
            parsed_modes = rt.parse_allowed_modes(data.get("allowed_modes"))
            updates["allowed_modes"] = rt.format_allowed_modes(parsed_modes)
            req_mode = data.get("sub_mode")
            updates["sub_mode"] = (
                rt.parse_sub_mode(req_mode)
                if isinstance(req_mode, str) and req_mode in parsed_modes
                else parsed_modes[0]
            )
        elif "sub_mode" in data:
            parsed_mode = rt.parse_sub_mode(data.get("sub_mode"))
            updates["sub_mode"] = parsed_mode
            updates["allowed_modes"] = parsed_mode
        if "quota_gb" in data:
            quota_gb = data.get("quota_gb")
            if isinstance(quota_gb, bool) or not isinstance(quota_gb, (str, int, float)):
                raise WebRequestError(400, "流量额度必须是数字，单位为 GB。")
            if rt.parse_quota_gb(str(quota_gb)) != 0:
                raise WebRequestError(400, admin_guard_msg)
            ignored_admin_defaults = True
        if "down_mbps" in data:
            if rt.parse_speed_mbps(data.get("down_mbps"), "下载上限") != 0:
                raise WebRequestError(400, admin_guard_msg)
            ignored_admin_defaults = True
        if "up_mbps" in data:
            if rt.parse_speed_mbps(data.get("up_mbps"), "上传上限") != 0:
                raise WebRequestError(400, admin_guard_msg)
            ignored_admin_defaults = True
        if "assigned_ips" in data:
            if rt.parse_assigned_ips(data.get("assigned_ips"), validate_available=False):
                raise WebRequestError(400, admin_guard_msg)
            ignored_admin_defaults = True
        if "expires_at" in data:
            if rt.parse_expires_at(data.get("expires_at")) != "":
                raise WebRequestError(400, admin_guard_msg)
            ignored_admin_defaults = True
        if "priority" in data:
            if data.get("priority") not in (None, "", "admin"):
                raise WebRequestError(400, admin_guard_msg)
            ignored_admin_defaults = True
        if not updates:
            if ignored_admin_defaults:
                return
            raise WebRequestError(400, "请至少提供一个要修改的用户属性。")
    else:
        if "quota_gb" in data:
            quota_gb = data.get("quota_gb")
            if isinstance(quota_gb, bool) or not isinstance(quota_gb, (str, int, float)):
                raise WebRequestError(400, "流量额度必须是数字，单位为 GB。")
            updates["quota_bytes"] = rt.parse_quota_gb(str(quota_gb))
        if "note" in data:
            updates["note"] = rt.parse_note(data.get("note"))
        if "expires_at" in data:
            new_expires_at = rt.parse_expires_at(data.get("expires_at"))
            old_expires_at = row["expires_at"] or ""
            updates["expires_at"] = new_expires_at
            if new_expires_at != old_expires_at:
                today_cn = rt.today_cn_str()
                was_expired = (
                    (row["disabled_reason"] or "") == "expired"
                    or (bool(old_expires_at) and old_expires_at < today_cn)
                )
                renewing_to_active = not new_expires_at or new_expires_at >= today_cn
                updates["traffic_cycle_start"] = rt.user_cycle_start_for_expiry(
                    conn, new_expires_at, is_admin=False
                )
                if was_expired and renewing_to_active:
                    updates["upload_bytes"] = 0
                    updates["download_bytes"] = 0
        if "allowed_modes" in data:
            parsed_modes = rt.parse_allowed_modes(data.get("allowed_modes"))
            updates["allowed_modes"] = rt.format_allowed_modes(parsed_modes)
            req_mode = data.get("sub_mode")
            updates["sub_mode"] = (
                rt.parse_sub_mode(req_mode)
                if isinstance(req_mode, str) and req_mode in parsed_modes
                else parsed_modes[0]
            )
        elif "sub_mode" in data:
            parsed_mode = rt.parse_sub_mode(data.get("sub_mode"))
            updates["sub_mode"] = parsed_mode
            updates["allowed_modes"] = parsed_mode
        if "priority" in data:
            updates["priority"] = rt.parse_priority(data.get("priority"), is_admin=False)
        if "assigned_ips" in data:
            parsed_ips = rt.parse_assigned_ips(data.get("assigned_ips"), validate_available=True)
            updates["assigned_ips"] = json.dumps(parsed_ips, separators=(",", ":"))
        if "down_mbps" in data:
            updates["down_mbps"] = rt.parse_speed_mbps(data.get("down_mbps"), "下载上限")
        if "up_mbps" in data:
            updates["up_mbps"] = rt.parse_speed_mbps(data.get("up_mbps"), "上传上限")
        if not updates:
            raise WebRequestError(400, "请至少提供一个要修改的用户属性。")

    rt.collect_usage(conn, render=False, enforce_policy=False)
    updates["updated_at"] = rt.now_iso()
    # Column names strictly come from static literals above.
    assignments = ", ".join(f"{col}=?" for col in updates)
    conn.execute(f"UPDATE users SET {assignments} WHERE id=?", (*updates.values(), row["id"]))
    conn.commit()
    telemetry.state.bump_config_version()
    updated = rt.get_user(conn, username)
    recovered = rt.maybe_recover_user(conn, updated)
    policy_changed, removed_ports = (False, []) if recovered else rt.enforce_user_policies(conn)
    needs_runtime = any(k in updates for k in ("assigned_ips", "down_mbps", "up_mbps", "priority"))
    if recovered or policy_changed or needs_runtime:
        rt.apply_runtime(conn, removed_ports=removed_ports or None)
    elif any(k in updates for k in ("quota_bytes", "expires_at", "sub_mode", "allowed_modes")):
        rt.render_subscriptions(conn)


def update_server_settings(conn: sqlite3.Connection, data: Dict[str, object]) -> None:
    """Validate all server setting fields before writing any key (single atomic commit)."""
    has_quota = "quota_tb" in data
    has_reset_day = "billing_reset_day" in data
    has_auto_disable = "auto_disable_over_quota" in data
    has_qos_enabled = "qos_enabled" in data
    has_qos_total = "qos_total_mbps" in data
    has_qos_profile = "qos_profile" in data
    has_night_enabled = "night_free_enabled" in data
    has_night_start = "night_free_start" in data
    has_night_end = "night_free_end" in data
    has_night_delay = "night_free_start_delay_min" in data
    has_night_lead = "night_free_end_lead_min" in data
    has_leak_alert = "ipv4_leak_alert_mb" in data

    if not any((
        has_quota, has_reset_day, has_auto_disable,
        has_qos_enabled, has_qos_total, has_qos_profile,
        has_night_enabled, has_night_start, has_night_end,
        has_night_delay, has_night_lead, has_leak_alert,
    )):
        raise WebRequestError(400, "请至少提供一个有效的服务器配额、账单、QoS、夜间免费时段或IPv4告警设置字段。")

    kv_updates: Dict[str, str] = {}
    quota_bytes: Optional[int] = None
    auto_disable: Optional[bool] = None
    new_qos_enabled: Optional[bool] = None
    new_qos_total: Optional[int] = None
    new_qos_profile: Optional[str] = None
    new_night_enabled: Optional[bool] = None

    if has_quota:
        quota_tb = data.get("quota_tb")
        if isinstance(quota_tb, bool) or not isinstance(quota_tb, (str, int, float)):
            raise WebRequestError(400, "服务器月流量必须是数字，单位为 TB。")
        quota_bytes = rt.parse_server_quota_tb(str(quota_tb))
        kv_updates[rt.SERVER_QUOTA_META_KEY] = str(quota_bytes)
    if has_reset_day:
        reset_day = rt.parse_billing_reset_day(data.get("billing_reset_day"))
        kv_updates[rt.BILLING_RESET_DAY_META_KEY] = str(reset_day)
        # Preserve current cycle usage when shifting reset day.
        kv_updates[rt.TRAFFIC_MONTH_META_KEY] = rt.billing_cycle_start(reset_day, rt.now_cn().date())
    if has_auto_disable:
        raw_auto = data.get("auto_disable_over_quota")
        if not isinstance(raw_auto, bool):
            raise WebRequestError(400, "auto_disable_over_quota 必须是布尔值。")
        auto_disable = raw_auto
        kv_updates[rt.AUTO_DISABLE_META_KEY] = "1" if auto_disable else "0"
    if has_qos_enabled:
        raw_qos = data.get("qos_enabled")
        if not isinstance(raw_qos, bool):
            raise WebRequestError(400, "qos_enabled 必须是布尔值。")
        new_qos_enabled = raw_qos
        kv_updates[rt.QOS_ENABLED_META_KEY] = "1" if new_qos_enabled else "0"
    if has_qos_total:
        new_qos_total = rt.parse_qos_total_mbps(data.get("qos_total_mbps"))
        kv_updates[rt.QOS_TOTAL_MBPS_META_KEY] = str(new_qos_total)
    if has_qos_profile:
        new_qos_profile = rt.parse_qos_profile(data.get("qos_profile"))
        kv_updates[rt.QOS_PROFILE_META_KEY] = new_qos_profile
    if has_night_start or has_night_end:
        cur_start, cur_end = rt.night_free_window(conn)
        req_start = data.get("night_free_start") if has_night_start else cur_start
        req_end = data.get("night_free_end") if has_night_end else cur_end
        req_start, req_end = rt.validate_night_free_window(req_start, req_end)
        kv_updates[rt.NIGHT_FREE_START_META_KEY] = req_start
        kv_updates[rt.NIGHT_FREE_END_META_KEY] = req_end
    if has_night_delay or has_night_lead:
        cur_delay, cur_lead = rt.night_free_buffers(conn)
        req_delay = data.get("night_free_start_delay_min") if has_night_delay else cur_delay
        req_lead = data.get("night_free_end_lead_min") if has_night_lead else cur_lead
        kv_updates[rt.NIGHT_FREE_START_DELAY_META_KEY] = str(
            rt.parse_night_free_buffer_minutes(req_delay, "开启延后缓冲")
        )
        kv_updates[rt.NIGHT_FREE_END_LEAD_META_KEY] = str(
            rt.parse_night_free_buffer_minutes(req_lead, "结束提前缓冲")
        )
    if has_night_enabled:
        raw_night = data.get("night_free_enabled")
        if not isinstance(raw_night, bool):
            raise WebRequestError(400, "night_free_enabled 必须是布尔值。")
        new_night_enabled = raw_night
        kv_updates[rt.NIGHT_FREE_ENABLED_META_KEY] = "1" if new_night_enabled else "0"
    if has_leak_alert:
        parsed_leak_mb = rt.parse_ipv4_leak_alert_mb(data.get("ipv4_leak_alert_mb"))
        kv_updates[rt.IPV4_LEAK_ALERT_MB_META_KEY] = str(parsed_leak_mb)

    conn.executemany(
        "INSERT INTO meta(key,value) VALUES (?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        list(kv_updates.items()),
    )
    conn.commit()
    telemetry.state.bump_config_version()

    ran_runtime = False
    needs_sub_render = (
        quota_bytes is not None
        or new_night_enabled is not None
        or has_night_start
        or has_night_end
    )
    if auto_disable is True:
        policy_changed, removed_ports = rt.enforce_user_policies(conn)
        if policy_changed:
            rt.apply_runtime(conn, removed_ports=removed_ports or None)
            ran_runtime = True
        elif needs_sub_render and rt.all_users(conn):
            rt.render_subscriptions(conn)
    elif needs_sub_render and rt.all_users(conn):
        rt.render_subscriptions(conn)
    if (new_qos_enabled is not None or new_qos_total is not None or new_qos_profile is not None) and not ran_runtime:
        rt.sync_qos_and_tc_limits(conn)


__all__ = [
    "create_user",
    "set_user_quota",
    "set_user_enabled",
    "reset_user_usage",
    "delete_user",
    "reset_user_credentials",
    "rotate_user_secret",
    "set_user_direct_groups",
    "update_user_profile",
    "update_server_settings",
]

_runtime.register_module("services", sys.modules[__name__], __all__)
