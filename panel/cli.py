#!/usr/bin/env python3
"""panel.cli — modular component extracted from sb-user.py."""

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
from .db import WEB_PORT

def cmd_login_url(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    row = conn.execute("SELECT username FROM users WHERE is_admin=1 ORDER BY id LIMIT 1").fetchone()
    if row is None:
        raise ManagerError("尚未创建管理员账号，请先运行 sb-user add admin 0。")
    login_url = rt.admin_login_link(conn)
    print(f"一次性登录链接（5 分钟内有效，点击一次即作废）：{login_url}")
    print(f"登录成功后固定访问地址（30 天免密）：{rt.admin_page_link()}")


def cmd_init(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    rt.find_base_hy2_config()
    rt.base_proxy_lines()
    rt.subscription_base_url()
    rt.ensure_tuic_ports(conn)
    rt.lock_base_hy2_inbound()
    rt.lock_base_tuic_inbound()
    if not rt.DRY_RUN and not rt.command_exists("iptables-save"):
        raise ManagerError("未找到 iptables-save，无法进行按用户流量统计。")
    rt.USERS_DIR.mkdir(parents=True, exist_ok=True)
    os.chmod(rt.USERS_DIR, 0o700)
    if rt.all_users(conn):
        rt.render_inbounds(conn)
        rt.render_subscriptions(conn)
    udp_ports, tcp_ports = rt.active_firewall_ports(conn)
    rt.sync_firewall_allow_rules(udp_ports, tcp_ports=tcp_ports)
    rt.sync_counter_rules(conn)
    rt.sync_qos_and_tc_limits(conn)
    rt.validate_and_reload()
    print(f"多用户数据库已就绪：{rt.DB_PATH}")


def cmd_add(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    if not rt.USERNAME_RE.fullmatch(args.username):
        raise ManagerError("用户名只能包含字母、数字、下划线和连字符，长度 1-32。")
    rt.collect_usage(conn)
    is_admin = 1 if conn.execute("SELECT COUNT(*) FROM users").fetchone()[0] == 0 else 0
    note = rt.parse_note(getattr(args, "note", ""))
    if is_admin and not note:
        note = "管理员"
    expires_at = "" if is_admin else rt.parse_expires_at(getattr(args, "expires_at", ""))
    raw_allowed = getattr(args, "allowed_modes", None)
    if raw_allowed is not None:
        allowed_modes = rt.parse_allowed_modes(raw_allowed)
        req_sub = getattr(args, "sub_mode", None)
        sub_mode = req_sub if req_sub in allowed_modes else allowed_modes[0]
    else:
        sub_mode = rt.parse_sub_mode(getattr(args, "sub_mode", "campus"))
        allowed_modes = [sub_mode]
    allowed_modes_str = rt.format_allowed_modes(allowed_modes)
    if is_admin:
        priority = "admin"
        assigned_ips: list[str] = []
        down_mbps = 0
        up_mbps = 0
    else:
        priority = rt.parse_priority(getattr(args, "priority", "standard"), is_admin=False)
        assigned_ips = rt.parse_assigned_ips(
            getattr(args, "assigned_ips", []),
            validate_available=bool(getattr(args, "validate_assigned_ips", False)),
        )
        down_mbps = rt.parse_speed_mbps(getattr(args, "down_mbps", 0), "下载上限")
        up_mbps = rt.parse_speed_mbps(getattr(args, "up_mbps", 0), "上传上限")
    enabled = 0 if (not is_admin and expires_at and rt.today_cn_str() > expires_at) else 1
    disabled_reason = "expired" if enabled == 0 else ""
    traffic_cycle_start = rt.user_cycle_start_for_expiry(conn, expires_at, is_admin=bool(is_admin))
    stamp = rt.now_iso()
    try:
        conn.execute(
            """INSERT INTO users
               (username,is_admin,token,password,port,quota_bytes,enabled,disabled_reason,
                note,expires_at,traffic_cycle_start,sub_mode,allowed_modes,assigned_ips,down_mbps,up_mbps,priority,created_at,updated_at)
               VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
            (
                args.username,
                is_admin,
                secrets.token_hex(32),
                secrets.token_hex(32),
                rt.allocate_port(conn),
                0 if is_admin else rt.parse_quota_gb(args.quota_gb),
                enabled,
                disabled_reason,
                note,
                expires_at,
                traffic_cycle_start,
                sub_mode,
                allowed_modes_str,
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
    rt.apply_runtime(conn)
    row = rt.get_user(conn, args.username)
    print(f"用户：{row['username']} ({'管理员' if row['is_admin'] else '普通用户'})")
    print(f"Hysteria2 端口：{row['port']}/udp")
    if row["tuic_port"]:
        print(f"TUIC 端口：{row['tuic_port']}/udp")
        print(f"TUIC UUID：{rt.tuic_uuid(row)}")
    print(f"协议密码：{row['password']}")
    print(f"额度：{'不限量' if row['quota_bytes'] == 0 else rt.fmt_gb(row['quota_bytes'])}")
    allowed = rt.user_allowed_modes(row)
    links = rt.user_links(row)
    print(f"启用模式：{' + '.join('校园免流' if m == 'campus' else '科学上网' for m in allowed)}")
    print(f"校园免流订阅（{'已启用' if 'campus' in allowed else '未启用'}）：{links['campus']}")
    print(f"科学上网订阅（{'已启用' if 'normal' in allowed else '未启用'}）：{links['normal']}")
    print(f"旧版免流链接（{'桥接校园免流' if 'campus' in allowed else '未启用·需开校园免流'}）：{links['legacy']}")
    if row["is_admin"]:
        print(f"管理网页（30天免密固定地址）：{rt.admin_page_link(row)}")
        print(f"首次一次性登录链接（5分钟有效）：{rt.admin_login_link(conn)}")


def print_user(row: sqlite3.Row, *, include_secret: bool = False) -> None:
    used = row["upload_bytes"] + row["download_bytes"]
    quota = "不限量" if row["quota_bytes"] == 0 else rt.fmt_gb(row["quota_bytes"])
    remaining = "不限量" if row["quota_bytes"] == 0 else rt.fmt_gb(max(row["quota_bytes"] - used, 0))
    state = "启用"
    if not row["enabled"]:
        state = "停用"
    elif row["quota_bytes"] and used >= row["quota_bytes"]:
        state = "已超额（仅提示）"
    protocol_ports = f"Hysteria2 {row['port']}"
    if row["tuic_port"] and rt.find_base_tuic_config() is not None:
        protocol_ports += f" / TUIC {row['tuic_port']}"
    print(
        f"{row['id']:>3}  {row['username']:<16}  {'管理员' if row['is_admin'] else '用户':<4}  "
        f"{state:<12}  端口 {protocol_ports}  上传 {rt.fmt_gb(row['upload_bytes'])}  "
        f"下载 {rt.fmt_gb(row['download_bytes'])}  已用 {rt.fmt_gb(used)}  可用 {remaining}  限额 {quota}"
    )
    if include_secret:
        print(f"     协议密码：{row['password']}")
        if row["tuic_port"] and rt.find_base_tuic_config() is not None:
            print(f"     TUIC UUID：{rt.tuic_uuid(row)}")
        allowed = rt.user_allowed_modes(row)
        links = rt.user_links(row)
        print(f"     启用模式：{' + '.join('校园免流' if m == 'campus' else '科学上网' for m in allowed)}")
        print(f"     订阅：{rt.user_link(row)}")
        print(f"     校园免流订阅（{'已启用' if 'campus' in allowed else '未启用'}）：{links['campus']}")
        print(f"     科学上网订阅（{'已启用' if 'normal' in allowed else '未启用'}）：{links['normal']}")
        print(f"     旧版免流链接（{'桥接校园免流' if 'campus' in allowed else '未启用·需开校园免流'}）：{links['legacy']}")
        if row["is_admin"]:
            print(f"     管理网页（30天免密固定地址）：{rt.admin_page_link(row)}")
            print("     获取一次性登录链接：sb-user login-url")


def cmd_list(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    rt.collect_usage(conn)
    rows = rt.all_users(conn)
    if getattr(args, "json", False):
        monthly_quota = rt.server_monthly_quota(conn)
        server_usage = rt.server_cycle_usage(conn)
        payload = {
            "traffic_month": rt.current_billing_cycle(conn),
            "server_monthly_quota_bytes": monthly_quota,
            "totals": {
                "user_count": len(rows),
                "upload_bytes": server_usage[0],
                "download_bytes": server_usage[1],
                "used_bytes": server_usage[0] + server_usage[1],
            },
            "users": [rt.web_user_payload(r, rows, monthly_quota, server_usage=server_usage) for r in rows],
        }
        print(json.dumps(payload, ensure_ascii=False, indent=2))
        return
    if not rows:
        print("还没有用户。第一个创建的用户将成为管理员。")
        return
    for row in rows:
        rt.print_user(row)
    total_up = sum(row["upload_bytes"] for row in rows)
    total_down = sum(row["download_bytes"] for row in rows)
    print(f"总计：用户 {len(rows)}，上传 {rt.fmt_gb(total_up)}，下载 {rt.fmt_gb(total_down)}，已用 {rt.fmt_gb(total_up + total_down)}")


def cmd_show(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    rt.collect_usage(conn)
    row = rt.get_user(conn, args.username)
    if getattr(args, "json", False):
        rows = rt.all_users(conn)
        monthly_quota = rt.server_monthly_quota(conn)
        server_usage = rt.server_cycle_usage(conn)
        payload = rt.web_user_payload(row, rows, monthly_quota, server_usage=server_usage)
        payload["password"] = row["password"]
        if row["tuic_port"] and rt.find_base_tuic_config() is not None:
            payload["tuic_uuid"] = rt.tuic_uuid(row)
        print(json.dumps(payload, ensure_ascii=False, indent=2))
        return
    rt.print_user(row, include_secret=True)


def cmd_mode(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    row = rt.get_user(conn, args.username)
    allowed = rt.parse_allowed_modes(args.modes)
    primary = allowed[0]
    conn.execute(
        "UPDATE users SET allowed_modes=?, sub_mode=?, updated_at=? WHERE id=?",
        (rt.format_allowed_modes(allowed), primary, rt.now_iso(), row["id"]),
    )
    conn.commit()
    rt.render_subscriptions(conn)
    updated = rt.get_user(conn, args.username)
    rt.print_user(updated, include_secret=True)


def cmd_quota(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    rt.collect_usage(conn, render=False)
    row = rt.get_user(conn, args.username)
    quota_bytes = rt.parse_quota_gb(args.quota_gb)
    conn.execute("UPDATE users SET quota_bytes=?,updated_at=? WHERE id=?", (quota_bytes, rt.now_iso(), row["id"]))
    conn.commit()
    updated = rt.get_user(conn, args.username)
    if rt.maybe_recover_user(conn, updated):
        rt.apply_runtime(conn)
    else:
        policy_changed, removed_ports = rt.enforce_user_policies(conn)
        if policy_changed:
            rt.apply_runtime(conn, removed_ports=removed_ports or None)
        else:
            rt.render_subscriptions(conn)
    rt.print_user(rt.get_user(conn, args.username))


def cmd_reset(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    rt.collect_usage(conn, render=False)
    row = rt.get_user(conn, args.username)
    conn.execute(
        """UPDATE users SET upload_bytes=0,download_bytes=0,
           last_upload_counter=0,last_download_counter=0,updated_at=? WHERE id=?""",
        (rt.now_iso(), row["id"]),
    )
    conn.commit()
    updated = rt.get_user(conn, args.username)
    if rt.maybe_recover_user(conn, updated):
        rt.apply_runtime(conn)
    else:
        rt.sync_counter_rules(conn, flush=False)
        rt.render_subscriptions(conn)
    print(f"已清零用户 {args.username} 的上传和下载累计流量。")


def cmd_toggle(conn: sqlite3.Connection, args: argparse.Namespace, enabled: bool) -> None:
    rt.collect_usage(conn, render=False)
    row = rt.get_user(conn, args.username)
    reason = "" if enabled else "manual"
    conn.execute(
        "UPDATE users SET enabled=?,disabled_reason=?,updated_at=? WHERE id=?",
        (1 if enabled else 0, reason, rt.now_iso(), row["id"]),
    )
    conn.commit()
    rt.apply_runtime(conn, removed_ports=None if enabled else rt.user_ports(row, include_stale_tuic=True))
    print(f"用户 {args.username} 已{'启用' if enabled else '停用'}。")


def cmd_delete(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    if not args.yes:
        raise ManagerError("删除用户会使其凭据和订阅失效；请追加 --yes 确认。")
    rt.collect_usage(conn, render=False)
    row = rt.get_user(conn, args.username)
    if row["is_admin"]:
        successor = conn.execute("SELECT id FROM users WHERE id<>? ORDER BY id LIMIT 1", (row["id"],)).fetchone()
        if successor is not None:
            conn.execute(
                "UPDATE users SET is_admin=1,priority='admin',expires_at='',traffic_cycle_start=?,down_mbps=0,up_mbps=0,assigned_ips='[]',updated_at=? WHERE id=?",
                (rt.current_billing_cycle(conn), rt.now_iso(), successor["id"]),
            )
    conn.execute("DELETE FROM users WHERE id=?", (row["id"],))
    conn.commit()
    rt.apply_runtime(conn, removed_ports=rt.user_ports(row, include_stale_tuic=True))
    print(f"用户 {args.username} 已删除。")


def cmd_rotate(conn: sqlite3.Connection, args: argparse.Namespace, field: str) -> None:
    rt.collect_usage(conn, render=False)
    row = rt.get_user(conn, args.username)
    value = secrets.token_hex(32)
    conn.execute(f"UPDATE users SET {field}=?,updated_at=? WHERE id=?", (value, rt.now_iso(), row["id"]))
    conn.commit()
    if field == "password":
        rt.apply_runtime(conn)
        print(f"用户 {args.username} 的 Hysteria2/TUIC 密码已轮换，旧节点立即失效。")
    else:
        rt.render_subscriptions(conn)
        print(f"用户 {args.username} 的订阅令牌已轮换，旧订阅 URL 立即失效。")
    rt.print_user(rt.get_user(conn, args.username), include_secret=True)


def cmd_collect(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    rt.collect_usage(conn)


def cmd_render(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    rt.collect_usage(conn, render=False)
    rt.apply_runtime(conn)
    print("用户配置、订阅、端口和计数规则已重新生成。")


def cmd_cleanup(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    rt.collect_usage(conn, render=False, enforce_policy=False)
    rt.remove_firewall_allow_rules()
    rt.remove_counter_rules()
    rt.remove_tuic_tc_limits()


def cmd_health(conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    report = rt.run_health_check(conn)
    if getattr(args, "json", False):
        print(json.dumps(report, ensure_ascii=False, indent=2))
        return
    for item in report["checks"]:
        mark = "OK" if item["ok"] else "WARN"
        print(f"[{mark:<4}] {item['name']}：{item['detail']}")
    print(f"汇总：{report['passed']}/{report['total']} 项通过")


def cmd_backup(_conn: sqlite3.Connection, args: argparse.Namespace) -> None:
    result = rt.export_backup_archive(getattr(args, "out", None))
    if getattr(args, "json", False):
        print(json.dumps(result, ensure_ascii=False, indent=2))
        return
    print(f"备份已生成：{result['path']}（{rt.fmt_traffic(int(result['size_bytes']))}）")


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="sb-user", description="sing-box Hysteria2/TUIC 多用户与流量管理")
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("init", help="初始化数据库与计数规则")
    add = sub.add_parser("add", help="创建用户；第一个用户自动成为管理员")
    add.add_argument("username")
    add.add_argument("quota_gb", help="流量额度，单位 GB；0 表示不限量")
    add.add_argument("--modes", default="campus", help="启用的订阅模式：campus、normal 或 both（默认 campus）")
    list_p = sub.add_parser("list", help="列出全部用户和总流量")
    list_p.add_argument("--json", action="store_true", help="输出JSON格式")
    show = sub.add_parser("show", help="查看用户、密码和订阅 URL")
    show.add_argument("username")
    show.add_argument("--json", action="store_true", help="输出JSON格式")
    mode_p = sub.add_parser("mode", help="设置用户启用的订阅模式/链接（campus、normal 或 both）")
    mode_p.add_argument("username")
    mode_p.add_argument("modes", help="campus、normal、both 或 campus,normal")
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
    sub.add_parser("menu", help="进入交互式管理员终端控制台")
    health = sub.add_parser("health", help="执行系统健康体检")
    health.add_argument("--json", action="store_true", help="输出JSON格式")
    backup = sub.add_parser("backup", help="导出一致性备份包")
    backup.add_argument("--out", default="", help="自定义输出 tar.gz 路径")
    backup.add_argument("--json", action="store_true", help="输出JSON格式")
    web = sub.add_parser("web", help="运行仅限本机访问的管理员网页后端")
    web.add_argument("--port", type=int, default=rt.WEB_PORT)
    return parser


def main() -> int:
    os.umask(0o077)
    parser = rt.build_parser()
    args = parser.parse_args()
    try:
        if args.command == "web":
            rt.cmd_web(args)
            return 0
        with rt.process_lock():
            with rt.connect() as conn:
                handlers = {
                    "init": rt.cmd_init,
                    "add": lambda c, a: rt.cmd_add(c, argparse.Namespace(username=a.username, quota_gb=a.quota_gb, allowed_modes=a.modes)),
                    "list": rt.cmd_list,
                    "show": rt.cmd_show,
                    "mode": rt.cmd_mode,
                    "quota": rt.cmd_quota,
                    "reset": rt.cmd_reset,
                    "enable": lambda c, a: rt.cmd_toggle(c, a, True),
                    "disable": lambda c, a: rt.cmd_toggle(c, a, False),
                    "delete": rt.cmd_delete,
                    "rotate-token": lambda c, a: rt.cmd_rotate(c, a, "token"),
                    "rotate-password": lambda c, a: rt.cmd_rotate(c, a, "password"),
                    "collect": rt.cmd_collect,
                    "cleanup": rt.cmd_cleanup,
                    "render": rt.cmd_render,
                    "login-url": rt.cmd_login_url,
                    "menu": rt.cmd_menu,
                    "health": rt.cmd_health,
                    "backup": rt.cmd_backup,
                }
                handlers[args.command](conn, args)
        return 0
    except (ManagerError, OSError, sqlite3.Error, subprocess.SubprocessError) as exc:
        print(f"错误：{exc}", file=sys.stderr)
        return 1

__all__ = ['cmd_login_url', 'cmd_init', 'cmd_add', 'cmd_mode', 'print_user', 'cmd_list', 'cmd_show', 'cmd_quota', 'cmd_reset', 'cmd_toggle', 'cmd_delete', 'cmd_rotate', 'cmd_collect', 'cmd_render', 'cmd_cleanup', 'cmd_health', 'cmd_backup', 'build_parser', 'main']

_runtime.register_module('cli', sys.modules[__name__], __all__)
