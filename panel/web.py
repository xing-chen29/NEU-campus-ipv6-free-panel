#!/usr/bin/env python3
"""panel.web — modular component extracted from sb-user.py."""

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

from . import _runtime, clash, services, telemetry
from ._runtime import rt

clash_mod_get_cached = clash.get_cached_subscription_yaml
from .db import ManagerError, WebRequestError
from .db import WEB_HOST, WEB_PORT

class SbUserWebServer(http.server.ThreadingHTTPServer):
    allow_reuse_address = True
    daemon_threads = True
    request_queue_size = 128


class AdminWebHandler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "sb-user-admin"
    sys_version = ""
    timeout = 30
    max_body_bytes = 65536
    sub_route_re = re.compile(
        r"^/user/([a-f0-9]{64})/(campus|normal|proxies|direct-rules)$"
    )
    admin_login_re = re.compile(
        r"^/admin/login/([a-f0-9]{64})/?$"
    )
    admin_static_re = re.compile(
        r"^/admin/static/([A-Za-z0-9_./-]+)$"
    )
    admin_route_re = re.compile(
        r"^/admin(?:/(api(?:/.*)?))?/?$"
    )
    static_mime_types = {
        ".css": "text/css; charset=utf-8",
        ".js": "application/javascript; charset=utf-8",
        ".svg": "image/svg+xml",
        ".png": "image/png",
        ".json": "application/json; charset=utf-8",
    }
    proxy_headers = ("X-Forwarded-For", "X-Real-IP", "Forwarded")

    def log_message(self, _format: str, *_args: object) -> None:
        # URL paths contain administrator credentials. Never copy them to logs.
        return

    def _security_headers(self, *, skip_cache_control: bool = False) -> None:
        if not skip_cache_control:
            self.send_header("Cache-Control", "no-store, max-age=0")
            self.send_header("Pragma", "no-cache")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header(
            "Content-Security-Policy",
            "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; "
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
        hdrs = dict(headers or {})
        self._security_headers(skip_cache_control="Cache-Control" in hdrs)
        self.send_header("Content-Type", content_type)
        for name, value in hdrs.items():
            self.send_header(name, value)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if body and self.command != "HEAD":
            try:
                self.wfile.write(body)
            except (BrokenPipeError, ConnectionResetError):
                return

    @staticmethod
    def _etag_matches(inm_header: str, etag: str) -> bool:
        if not inm_header:
            return False
        target = etag.strip()
        if target.startswith("W/"):
            target = target[2:].strip()
        for part in inm_header.split(","):
            cand = part.strip()
            if cand == "*":
                return True
            if cand.startswith("W/"):
                cand = cand[2:].strip()
            if cand == target:
                return True
        return False

    def _send_yaml_with_etag(
        self,
        body: bytes,
        extra_headers: dict[str, str] | None = None,
        *,
        precomputed_etag: str | None = None,
    ) -> None:
        etag = precomputed_etag or f'"{hashlib.sha256(body).hexdigest()[:24]}"'
        headers = {"ETag": etag}
        if extra_headers:
            headers.update(extra_headers)
        inm = (self.headers.get("If-None-Match") or "").strip()
        if self._etag_matches(inm, etag):
            self._send_bytes(304, b"", "text/yaml; charset=utf-8", headers)
            return
        self._send_bytes(200, body, "text/yaml; charset=utf-8", headers)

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
        static_match = self.admin_static_re.fullmatch(path)
        if static_match is not None:
            return static_match.group(1), "admin_static"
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
            if sep and name == rt.ADMIN_SESSION_COOKIE:
                return value.strip()
        return ""

    def _authorize_admin(self, conn: sqlite3.Connection) -> sqlite3.Row:
        if not self._is_direct_local_tunnel():
            if not rt.is_valid_admin_session(conn, self._session_cookie()):
                raise WebRequestError(403, "登录已失效或未授权，请在服务器运行 sb-user login-url 获取登录链接。")
        row = conn.execute("SELECT * FROM users WHERE is_admin=1 ORDER BY id LIMIT 1").fetchone()
        if row is None:
            raise WebRequestError(503, "尚未创建管理员账号，请先在服务器运行 sb-user add admin 0。")
        return row

    def _send_login_required_page(self, message: str) -> None:
        page_html = (
            "<!doctype html><html lang='zh-CN'><head><meta charset='utf-8'>"
            "<meta name='viewport' content='width=device-width,initial-scale=1'>"
            "<meta name='color-scheme' content='light dark'>"
            "<title>需要管理员授权</title><style>"
            "body{margin:0;min-height:100vh;display:grid;place-items:center;background:#f5f5f7;color:#1d1d1f;"
            "font-family:-apple-system,BlinkMacSystemFont,'SF Pro Text','PingFang SC','Microsoft YaHei',system-ui,sans-serif;padding:24px;box-sizing:border-box;}"
            ".card{max-width:440px;width:100%;background:#fff;border:1px solid rgba(0,0,0,.065);border-radius:20px;"
            "padding:28px;box-shadow:0 4px 10px rgba(0,0,0,.045),0 14px 36px rgba(0,0,0,.065);box-sizing:border-box;}"
            "h1{margin:0 0 10px;font-size:20px;letter-spacing:-.02em;}"
            "p{margin:0 0 14px;color:#5a5a63;font-size:14px;line-height:1.65;}"
            "code{padding:1px 6px;border-radius:6px;background:#f0f0f4;color:#0c6b63;"
            "font-family:ui-monospace,SFMono-Regular,Consolas,monospace;font-size:13px;}"
            "pre{margin:0;padding:11px 14px;border-radius:12px;background:#f0f0f4;color:#0c6b63;"
            "font-family:ui-monospace,SFMono-Regular,Consolas,monospace;font-size:13px;overflow-x:auto;}"
            "@media (prefers-color-scheme:dark){"
            "body{background:#111113;color:#f5f5f7;}"
            ".card{background:#1c1c1f;border-color:rgba(255,255,255,.075);box-shadow:0 18px 42px rgba(0,0,0,.38);}"
            "p{color:#a6a6b0;}code,pre{background:#26262a;color:#2dd4bf;}}"
            "</style></head><body><div class='card'>"
            "<h1>管理控制台未登录</h1>"
            f"<p>{html.escape(message)}</p>"
            "<p>请在VPS终端执行以下命令获取一次性登录链接（打开后本浏览器保持30天免密访问<code>/admin</code>）：</p>"
            "<pre>sb-user login-url</pre>"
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
        with rt.process_lock():
            with contextlib.closing(rt.connect(fast=True)) as conn:
                yield conn, self._authorize_admin(conn)

    @contextlib.contextmanager
    def _admin_readonly_connection(self):
        with contextlib.closing(rt.connect_readonly()) as conn:
            yield conn, self._authorize_admin(conn)

    @staticmethod
    def _web_user(conn: sqlite3.Connection, username: str) -> sqlite3.Row:
        if not rt.USERNAME_RE.fullmatch(username):
            raise WebRequestError(400, "用户名格式无效。")
        row = conn.execute("SELECT * FROM users WHERE username=?", (username,)).fetchone()
        if row is None:
            raise WebRequestError(404, "用户不存在。")
        return row

    def _dispatch(self) -> None:
        token, resource = self._route()
        is_read = self.command in ("GET", "HEAD")
        query_params = urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query)
        if (
            is_read
            and resource == "proxies"
            and (query_params.get("pool") or [""])[0] == "auto"
        ):
            with contextlib.closing(rt.connect_readonly()) as conn:
                row = self._authenticate_subscription(conn, token)
                if "campus" not in rt.user_allowed_modes(row):
                    raise WebRequestError(403, "该账号未启用「校园免流」模式。")
                yaml_body = rt.render_user_auto_pool_proxies_yaml(conn, row).encode("utf-8")
            self._send_yaml_with_etag(yaml_body)
            return

        if is_read and resource in {"campus", "normal", "proxies"}:
            with contextlib.closing(rt.connect_readonly()) as conn:
                row = self._authenticate_subscription(conn, token)
                if resource in {"campus", "normal"}:
                    allowed = rt.user_allowed_modes(row)
                    if resource not in allowed:
                        mode_label = "校园免流" if resource == "campus" else "科学上网"
                        raise WebRequestError(403, f"该账号未启用「{mode_label}」链接，请在控制台勾选启用。")
                everyone = rt.all_users(conn)
                monthly_quota = rt.server_monthly_quota(conn)
                headers = {
                    "Subscription-Userinfo": rt.subscription_userinfo_header(
                        row, everyone, monthly_quota, server_usage=rt.server_cycle_usage(conn)
                    ),
                    "Profile-Update-Interval": "1",
                }
                if resource in {"campus", "normal"}:
                    headers["Content-Disposition"] = rt.subscription_content_disposition(
                        row, sub_mode_override=resource
                    )
            cached = clash_mod_get_cached(token, resource)
            if cached is None:
                raise WebRequestError(404, "订阅文件不存在，请运行 sb-user render。")
            body_bytes, etag = cached
            self._send_yaml_with_etag(body_bytes, headers, precomputed_etag=etag)
            return

        if is_read and resource == "direct-rules":
            mode_param = (query_params.get("mode") or [""])[0]
            with contextlib.closing(rt.connect_readonly()) as conn:
                row = self._authenticate_subscription(conn, token)
                if mode_param == "night-cn":
                    if "campus" not in rt.user_allowed_modes(row):
                        raise WebRequestError(403, "该账号未启用「校园免流」模式。")
                    yaml_body = rt.render_user_night_cn_rules_yaml(conn, row).encode("utf-8")
                else:
                    yaml_body = rt.render_user_direct_rules_yaml(conn, row).encode("utf-8")
            self._send_yaml_with_etag(yaml_body)
            return

        if self.command == "GET" and resource == "admin_login":
            assert token is not None
            with rt.process_lock():
                with contextlib.closing(rt.connect()) as conn:
                    session_id = rt.consume_admin_login_token(conn, token)
            if not session_id:
                self._send_login_required_page("该一次性登录链接已过期或已被使用，请重新生成。")
                return
            secure_attr = "; Secure" if self._is_https_request() else ""
            cookie_val = (
                f"{rt.ADMIN_SESSION_COOKIE}={session_id}; Path=/admin; "
                f"HttpOnly; SameSite=Lax{secure_attr}; Max-Age={rt.ADMIN_SESSION_TTL_SECONDS}"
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
            with rt.process_lock():
                with contextlib.closing(rt.connect()) as conn:
                    rt.revoke_admin_session(conn, sid)
            secure_attr = "; Secure" if self._is_https_request() else ""
            clear_cookie = f"{rt.ADMIN_SESSION_COOKIE}=; Path=/admin; HttpOnly; SameSite=Lax{secure_attr}; Max-Age=0"
            body = json.dumps({"ok": True}, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
            self._send_bytes(200, body, "application/json; charset=utf-8", {"Set-Cookie": clear_cookie})
            return

        if is_read and resource == "redirect_admin":
            self._send_bytes(302, b"", "text/plain; charset=utf-8", {"Location": "/admin"})
            return

        if is_read and resource == "admin_static":
            assert token is not None
            if (
                not token
                or token.startswith("/")
                or token.endswith("/")
                or "\\" in token
                or any(not seg or seg.startswith(".") or seg == ".." for seg in token.split("/"))
            ):
                raise WebRequestError(404, "静态资源不存在。")
            web_root = rt.WEB_DIR.resolve()
            asset_path = (web_root / token).resolve()
            try:
                asset_path.relative_to(web_root)
            except ValueError as exc:
                raise WebRequestError(404, "静态资源不存在。") from exc
            if asset_path == web_root or not asset_path.is_file():
                raise WebRequestError(404, "静态资源不存在。")
            mime = self.static_mime_types.get(asset_path.suffix.lower())
            if not mime:
                raise WebRequestError(404, "不支持的资源类型。")
            body = asset_path.read_bytes()
            etag = f'"{hashlib.sha256(body).hexdigest()[:20]}"'
            headers = {
                "ETag": etag,
                "Cache-Control": "private, max-age=0, must-revalidate",
            }
            inm = (self.headers.get("If-None-Match") or "").strip()
            if self._etag_matches(inm, etag):
                self._send_bytes(304, b"", mime, headers)
                return
            self._send_bytes(200, body, mime, headers)
            return

        if is_read and resource == "page":
            try:
                with self._admin_readonly_connection():
                    pass
                index_path = rt.WEB_DIR / "index.html"
                page_path = index_path if index_path.is_file() else rt.ADMIN_PAGE_PATH
                if not page_path.is_file():
                    raise WebRequestError(503, "管理员页面尚未安装。")
                self._send_bytes(200, page_path.read_bytes(), "text/html; charset=utf-8")
            except WebRequestError as exc:
                if exc.status == 403:
                    self._send_login_required_page(str(exc))
                    return
                raise
            return

        if resource == "api/system" and self.command == "GET":
            with self._admin_readonly_connection():
                pass
            payload = rt.web_system_payload()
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
                    400, f"days 必须是 1 到 {rt.DAILY_USAGE_RETENTION_DAYS} 之间的整数。"
                )
            username = params.get("username", [""])[0]
            with self._admin_readonly_connection() as (conn, _admin):
                payload = rt.web_history_payload(conn, days=days, username=username)
            self._send_json(200, payload)
            return

        if resource == "api/direct-rules/check" and self.command == "POST":
            data = self._json_body()
            domains = data.get("domains")
            if not isinstance(domains, list):
                raise WebRequestError(400, "domains 必须是字符串列表。")
            raw_v6 = data.get("ipv6_only", False)
            if not isinstance(raw_v6, bool):
                raise WebRequestError(400, "ipv6_only 必须是布尔值。")
            ipv6_only = raw_v6
            with self._admin_readonly_connection():
                pass
            payload = rt.check_direct_domains(domains, ipv6_only=ipv6_only)
            self._send_json(200, payload)
            return

        if resource == "api/direct-rules" and self.command == "GET":
            with self._admin_readonly_connection() as (conn, _admin):
                payload = rt.direct_rules_api_payload(conn)
            self._send_json(200, payload)
            return

        if resource == "api/direct-rules" and self.command == "PUT":
            data = self._json_body()
            with self._admin_connection() as (conn, _admin):
                payload = rt.save_direct_rules_config(conn, data)
                telemetry.state.bump_config_version()
                rt.render_subscriptions(conn)
            self._send_json(200, payload)
            return

        if resource == "api/users" and self.command == "GET":
            telemetry.state.mark_viewer_poll()
            force_fresh = (query_params.get("fresh") or [""])[0] == "1"
            collector = rt._active_collector
            _c, _s, _f, _ok, last_snap_at = telemetry.state.get_counter_snapshot()
            use_snapshot = (
                not force_fresh
                and collector is not None
                and collector.is_alive()
                and last_snap_at > 0.0
                and (time.monotonic() - last_snap_at) <= 5.0
            )
            if use_snapshot:
                with self._admin_readonly_connection() as (conn, admin):
                    self._send_json(200, rt.web_users_payload(conn, admin, live_read=False))
            else:
                with self._admin_connection() as (conn, admin):
                    self._send_json(200, rt.web_users_payload(conn, admin))
            return

        if resource == "api/users" and self.command == "POST":
            data = self._json_body()
            username = data.get("username")
            quota_gb = data.get("quota_gb")
            if not isinstance(username, str) or not rt.USERNAME_RE.fullmatch(username):
                raise WebRequestError(400, "用户名只能包含字母、数字、下划线和连字符，长度 1-32。")
            if isinstance(quota_gb, bool) or not isinstance(quota_gb, (str, int, float)):
                raise WebRequestError(400, "流量额度必须是数字，单位为 GB。")
            note = rt.parse_note(data.get("note", "")) if "note" in data else ""
            expires_at = rt.parse_expires_at(data.get("expires_at", "")) if "expires_at" in data else ""
            if "allowed_modes" in data:
                allowed_modes = rt.parse_allowed_modes(data.get("allowed_modes"))
                raw_sub_mode = data.get("sub_mode")
                sub_mode = (
                    rt.parse_sub_mode(raw_sub_mode)
                    if isinstance(raw_sub_mode, str) and raw_sub_mode in allowed_modes
                    else allowed_modes[0]
                )
            else:
                sub_mode = rt.parse_sub_mode(data.get("sub_mode", "campus")) if "sub_mode" in data else "campus"
                allowed_modes = [sub_mode]
            priority = rt.parse_priority(data.get("priority", "standard"), is_admin=False) if "priority" in data else "standard"
            assigned_ips = (
                rt.parse_assigned_ips(data.get("assigned_ips", []), validate_available=True)
                if "assigned_ips" in data
                else []
            )
            down_mbps = rt.parse_speed_mbps(data.get("down_mbps", 0), "下载上限") if "down_mbps" in data else 0
            up_mbps = rt.parse_speed_mbps(data.get("up_mbps", 0), "上传上限") if "up_mbps" in data else 0
            with self._admin_connection() as (conn, _admin):
                if conn.execute("SELECT 1 FROM users WHERE username=?", (username,)).fetchone():
                    raise WebRequestError(409, "用户已存在。")
                created = services.create_user(
                    conn,
                    username=username,
                    quota_gb=str(quota_gb),
                    note=note,
                    expires_at=expires_at,
                    sub_mode=sub_mode,
                    allowed_modes=allowed_modes,
                    priority=priority,
                    assigned_ips=assigned_ips,
                    down_mbps=down_mbps,
                    up_mbps=up_mbps,
                )
                links = rt.user_links(created)
                created_payload = {
                    "ok": True,
                    "username": username,
                    "sub_mode": created["sub_mode"],
                    "allowed_modes": rt.user_allowed_modes(created),
                    "subscription": rt.user_link(created),
                    "subscription_campus": links["campus"],
                    "subscription_normal": links["normal"],
                }
            self._send_json(201, created_payload)
            return

        if resource == "api/server-quota" and self.command == "PATCH":
            data = self._json_body()
            with self._admin_connection() as (conn, _admin):
                services.update_server_settings(conn, data)
            self._send_json(200, {"ok": True})
            return

        match = re.fullmatch(r"api/users/([^/]+)/reset-credentials", resource)
        if match and self.command == "POST":
            self._require_write_headers()
            username = urllib.parse.unquote(match.group(1))
            with self._admin_connection() as (conn, _admin):
                self._web_user(conn, username)
                updated_row = services.reset_user_credentials(conn, username)
                links = rt.user_links(updated_row)
                reset_payload = {
                    "ok": True,
                    "username": username,
                    "sub_mode": updated_row["sub_mode"],
                    "allowed_modes": rt.user_allowed_modes(updated_row),
                    "subscription": rt.user_link(updated_row),
                    "subscription_campus": links["campus"],
                    "subscription_normal": links["normal"],
                }
            self._send_json(200, reset_payload)
            return

        match = re.fullmatch(r"api/users/([^/]+)/direct-rules", resource)
        if match and self.command == "PATCH":
            username = urllib.parse.unquote(match.group(1))
            data = self._json_body()
            with self._admin_connection() as (conn, _admin):
                self._web_user(conn, username)
                groups = services.set_user_direct_groups(conn, username, data.get("groups"))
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
                    services.set_user_quota(conn, username, str(quota_gb))
                elif operation == "status":
                    enabled = data.get("enabled")
                    if not isinstance(enabled, bool):
                        raise WebRequestError(400, "enabled 必须是布尔值。")
                    if row["is_admin"]:
                        raise WebRequestError(403, "不能在网页中停用管理员。")
                    services.set_user_enabled(conn, username, enabled)
                else:
                    services.update_user_profile(conn, username, data)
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
                services.delete_user(conn, username)
            self._send_json(200, {"ok": True})
            return

        raise WebRequestError(404, "页面或接口不存在。")

    def _handle(self) -> None:
        rt._reload_local.defer = True
        rt._reload_local.pending = False
        succeeded = False
        try:
            self._dispatch()
            succeeded = True
        except WebRequestError as exc:
            self._error(exc.status, str(exc))
        except ManagerError as exc:
            self._error(400, str(exc))
        except (OSError, sqlite3.Error, subprocess.SubprocessError):
            self._error(500, "服务器处理请求失败。请查看 sb-user-web 服务日志。")
        except Exception as exc:
            sys.stderr.write(f"[sb-user-web] unhandled {type(exc).__name__}: {exc}\n")
            self._error(500, "服务器处理请求失败。请查看 sb-user-web 服务日志。")
        finally:
            pending = succeeded and bool(getattr(rt._reload_local, "pending", False))
            rt._reload_local.defer = False
            rt._reload_local.pending = False
            if pending:
                rt.schedule_deferred_sing_box_reload()

    do_GET = _handle
    do_HEAD = _handle
    do_POST = _handle
    do_PUT = _handle
    do_PATCH = _handle
    do_DELETE = _handle


COLLECTOR_SAMPLE_INTERVAL_SECONDS = 30.0
COLLECTOR_FLUSH_INTERVAL_SECONDS = 180.0
_active_collector: "CollectorThread | None" = None


class CollectorThread(threading.Thread):
    """Resident background collector replacing the 30s systemd timer cold-start.

    Samples firewall counters every ``sample_interval`` seconds into memory
    (keeping the 60s access-stack sliding window live without touching SQLite
    on every tick) and flushes accumulated usage + policies to SQLite every
    ``flush_interval`` seconds and once more on graceful shutdown.
    """

    def __init__(
        self,
        *,
        sample_interval: float = COLLECTOR_SAMPLE_INTERVAL_SECONDS,
        flush_interval: float = COLLECTOR_FLUSH_INTERVAL_SECONDS,
    ) -> None:
        super().__init__(name="sb-user-collector", daemon=True)
        self.sample_interval = max(0.05, float(sample_interval))
        self.flush_interval = max(self.sample_interval, float(flush_interval))
        self._stop_event = threading.Event()
        self._lock = threading.Lock()
        self._last_flush_mono = time.monotonic()
        self._sample_count = 0
        self._flush_count = 0
        self._last_error = ""
        self._pending_counters: dict[int, dict[str, int]] = {}

    def health_snapshot(self) -> dict[str, object]:
        with self._lock:
            alive = self.is_alive()
            ago = round(max(0.0, time.monotonic() - self._last_flush_mono), 1)
            return {
                "state": "running" if alive else ("error" if self._last_error else "stopped"),
                "alive": alive,
                "sample_count": self._sample_count,
                "flush_count": self._flush_count,
                "last_flush_ago_seconds": ago,
                "last_error": self._last_error,
            }

    @property
    def sample_count(self) -> int:
        with self._lock:
            return self._sample_count

    @property
    def flush_count(self) -> int:
        with self._lock:
            return self._flush_count

    @property
    def pending_counters(self) -> dict[int, dict[str, int]]:
        with self._lock:
            return copy.deepcopy(self._pending_counters)

    def sample_once(self) -> dict[int, dict[str, int]]:
        """Read firewall counters and update in-memory access-stack window."""
        counters, _seen = rt.read_counters()
        ok_families = getattr(rt, "_last_family_ok", None)
        partial_read = (
            ok_families is not None
            and len(ok_families) < 2
            and (
                (rt.command_exists("iptables-save") and "v4" not in ok_families)
                or (rt.command_exists("ip6tables-save") and "v6" not in ok_families)
            )
        )
        if not partial_read:
            user_ids: list[int] = []
            try:
                with contextlib.closing(rt.connect_readonly()) as conn:
                    user_ids = [int(r["id"]) for r in conn.execute("SELECT id FROM users WHERE enabled=1 ORDER BY id").fetchall()]
            except (OSError, sqlite3.Error):
                user_ids = sorted(counters.keys())
            fam_totals, _fam_ok = telemetry.state.get_family_state()
            rt.update_access_stacks(fam_totals or rt._last_family_counters, user_ids)
        with self._lock:
            self._pending_counters = counters
            self._sample_count += 1
        return counters

    def flush_now(self) -> bool:
        """Persist accumulated firewall deltas and run policies under process_lock."""
        with rt.process_lock():
            with contextlib.closing(rt.connect(fast=True)) as conn:
                # Avoid rewriting 4N YAML files every 180s when no policy changed.
                rt.collect_usage(conn, render=False, enforce_policy=True)
        with self._lock:
            self._last_flush_mono = time.monotonic()
            self._flush_count += 1
        return True

    def run(self) -> None:
        last_sample_mono = 0.0
        while not self._stop_event.is_set():
            now_mono = time.monotonic()
            effective_interval = (
                min(self.sample_interval, 1.0)
                if telemetry.state.has_active_viewer()
                else self.sample_interval
            )
            if now_mono - last_sample_mono >= effective_interval:
                last_sample_mono = now_mono
                try:
                    self.sample_once()
                except Exception as exc:
                    with self._lock:
                        self._last_error = f"{type(exc).__name__}: {exc}"[:160]
            if time.monotonic() - self._last_flush_mono >= self.flush_interval:
                try:
                    self.flush_now()
                    with self._lock:
                        self._last_error = ""
                except Exception as exc:
                    with self._lock:
                        self._last_error = f"{type(exc).__name__}: {exc}"[:160]
            now_after = time.monotonic()
            next_sample = max(0.05, effective_interval - (now_after - last_sample_mono))
            next_flush = max(0.05, self.flush_interval - (now_after - self._last_flush_mono))
            wait_s = min(next_sample, next_flush, 1.0)
            if self._stop_event.wait(wait_s):
                break

    def stop(self, *, flush: bool = True, timeout: float = 5.0) -> None:
        self._stop_event.set()
        exited = True
        if self.is_alive():
            self.join(timeout=timeout)
            exited = not self.is_alive()
        if flush and exited:
            try:
                self.flush_now()
            except Exception as exc:
                sys.stderr.write(f"[sb-user-web] collector shutdown flush failed: {type(exc).__name__}: {exc}\n")


def create_web_server(port: int = WEB_PORT, host: str = WEB_HOST) -> SbUserWebServer:
    return SbUserWebServer((host, port), AdminWebHandler)


def cmd_web(args: argparse.Namespace) -> None:
    global _active_collector
    if not 1 <= args.port <= 65535:
        raise ManagerError("网页服务端口必须在 1-65535 之间。")
    index_path = rt.WEB_DIR / "index.html"
    if not index_path.is_file() and not rt.ADMIN_PAGE_PATH.is_file():
        raise ManagerError(f"管理员页面文件不存在：{index_path}")
    with contextlib.closing(rt.connect()):
        pass
    server = rt.create_web_server(args.port)
    collector: CollectorThread | None = None
    if not rt.DRY_RUN and getattr(args, "collector", True):
        collector = CollectorThread()
        _active_collector = collector
        collector.start()

    prev_sigterm = None
    if threading.current_thread() is threading.main_thread() and hasattr(signal, "SIGTERM"):
        def _handle_sigterm(_signum: int, _frame: object) -> None:
            threading.Thread(target=server.shutdown, daemon=True).start()

        prev_sigterm = signal.signal(signal.SIGTERM, _handle_sigterm)

    print(f"管理员网页服务正在监听 {rt.WEB_HOST}:{args.port}", flush=True)
    try:
        server.serve_forever(poll_interval=0.5)
    except KeyboardInterrupt:
        pass
    finally:
        if prev_sigterm is not None:
            try:
                signal.signal(signal.SIGTERM, prev_sigterm)
            except Exception:
                pass
        if collector is not None:
            collector.stop(flush=True)
            if _active_collector is collector:
                _active_collector = None
        server.server_close()
        pending_timer: threading.Timer | None = None
        with rt._reload_timer_lock:
            if rt._reload_timer is not None:
                pending_timer = rt._reload_timer
                rt._reload_timer = None
                pending_timer.cancel()
        if pending_timer is not None and not rt.DRY_RUN:
            try:
                with rt.process_lock():
                    rt.reload_sing_box()
            except Exception as exc:
                sys.stderr.write(f"[sb-user-web] shutdown reload failed: {type(exc).__name__}: {exc}\n")

__all__ = [
    'COLLECTOR_SAMPLE_INTERVAL_SECONDS',
    'COLLECTOR_FLUSH_INTERVAL_SECONDS',
    '_active_collector',
    'CollectorThread',
    'SbUserWebServer',
    'AdminWebHandler',
    'create_web_server',
    'cmd_web',
]

_runtime.register_module('web', sys.modules[__name__], __all__)
