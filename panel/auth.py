#!/usr/bin/env python3
"""panel.auth — modular component extracted from sb-user.py."""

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

def user_link(row: sqlite3.Row, mode: str | None = None) -> str:
    if mode in {"campus", "normal"}:
        sub_mode = mode
    else:
        allowed = rt.user_allowed_modes(row)
        current = row["sub_mode"] if "sub_mode" in row.keys() else ""
        sub_mode = current if current in allowed else allowed[0]
    return f"{rt.subscription_base_url()}/user/{row['token']}/{sub_mode}"


def user_links(row: sqlite3.Row) -> dict[str, str]:
    base = f"{rt.subscription_base_url()}/user/{row['token']}"
    return {
        "campus": f"{base}/campus",
        "normal": f"{base}/normal",
    }


def _hash_secret(value: str) -> str:
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


ADMIN_LOGIN_TTL_SECONDS = 300


ADMIN_SESSION_TTL_SECONDS = 30 * 86400


ADMIN_SESSION_COOKIE = "sb_admin_session"


def admin_page_link(_row: sqlite3.Row | None = None) -> str:
    return f"{rt.subscription_base_url()}/admin"


def create_admin_login_token(conn: sqlite3.Connection, ttl_seconds: int = ADMIN_LOGIN_TTL_SECONDS) -> str:
    now_ts = int(time.time())
    conn.execute("DELETE FROM admin_login_tokens WHERE expires_at <= ?", (now_ts,))
    token = secrets.token_hex(32)
    conn.execute(
        "INSERT INTO admin_login_tokens(token, expires_at, created_at) VALUES (?, ?, ?)",
        (_hash_secret(token), now_ts + ttl_seconds, rt.now_iso()),
    )
    conn.commit()
    return token


def consume_admin_login_token(conn: sqlite3.Connection, token: str) -> str | None:
    if not rt.TOKEN_RE.fullmatch(token):
        return None
    now_ts = int(time.time())
    token_hash = _hash_secret(token)
    conn.execute("DELETE FROM admin_login_tokens WHERE expires_at <= ?", (now_ts,))
    conn.execute("DELETE FROM admin_sessions WHERE expires_at <= ?", (now_ts,))
    row = conn.execute(
        "SELECT token FROM admin_login_tokens WHERE (token=? OR token=?) AND expires_at > ?",
        (token_hash, token, now_ts),
    ).fetchone()
    if row is None:
        conn.commit()
        return None
    conn.execute("DELETE FROM admin_login_tokens WHERE token=? OR token=?", (token_hash, token))
    session_id = secrets.token_hex(32)
    conn.execute(
        "INSERT INTO admin_sessions(session_id, expires_at, created_at) VALUES (?, ?, ?)",
        (_hash_secret(session_id), now_ts + rt.ADMIN_SESSION_TTL_SECONDS, rt.now_iso()),
    )
    conn.commit()
    return session_id


def is_valid_admin_session(conn: sqlite3.Connection, session_id: str) -> bool:
    if not session_id or not rt.TOKEN_RE.fullmatch(session_id):
        return False
    now_ts = int(time.time())
    session_hash = _hash_secret(session_id)
    row = conn.execute(
        "SELECT 1 FROM admin_sessions WHERE session_id=? AND expires_at > ?",
        (session_hash, now_ts),
    ).fetchone()
    if row is not None:
        return True
    # One-time seamless compatibility for pre-upgrade plaintext sessions.
    legacy = conn.execute(
        "SELECT 1 FROM admin_sessions WHERE session_id=? AND expires_at > ?",
        (session_id, now_ts),
    ).fetchone()
    if legacy is not None:
        try:
            conn.execute(
                "UPDATE admin_sessions SET session_id=? WHERE session_id=?",
                (session_hash, session_id),
            )
            conn.commit()
        except sqlite3.OperationalError:
            # Read-only connection cannot migrate in place; still honor until next write.
            pass
        return True
    return False


def revoke_admin_session(conn: sqlite3.Connection, session_id: str) -> None:
    if session_id and rt.TOKEN_RE.fullmatch(session_id):
        session_hash = _hash_secret(session_id)
        conn.execute(
            "DELETE FROM admin_sessions WHERE session_id=? OR session_id=?",
            (session_hash, session_id),
        )
        conn.commit()


def admin_login_link(conn: sqlite3.Connection) -> str:
    token = rt.create_admin_login_token(conn)
    return f"{rt.subscription_base_url()}/admin/login/{token}"

__all__ = ['ADMIN_LOGIN_TTL_SECONDS', 'ADMIN_SESSION_TTL_SECONDS', 'ADMIN_SESSION_COOKIE', 'user_link', 'user_links', 'admin_page_link', 'create_admin_login_token', 'consume_admin_login_token', 'is_valid_admin_session', 'revoke_admin_session', 'admin_login_link']

_runtime.register_module('auth', sys.modules[__name__], __all__)
