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

_reload_local = threading.local()


_reload_timer_lock = threading.Lock()


_reload_timer: threading.Timer | None = None


def reload_sing_box() -> None:
    if rt.DRY_RUN:
        return
    if rt.command_exists("systemctl"):
        result = rt.run(["systemctl", "reload", "sing-box"], check=False)
        if result.returncode != 0:
            rt.run(["systemctl", "restart", "sing-box"])
    else:
        result = rt.run(["rc-service", "sing-box", "reload"], check=False)
        if result.returncode != 0:
            rt.run(["rc-service", "sing-box", "restart"])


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
        except Exception:
            pass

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
    for port in removed_ports or []:
        rt.firewall_close(port)
    for row in rt.active_users(conn):
        for port in rt.user_ports(row):
            rt.firewall_open(port)
    rt.sync_counter_rules(conn)
    rt.sync_qos_and_tc_limits(conn)

__all__ = ['_reload_local', '_reload_timer_lock', '_reload_timer', 'reload_sing_box', 'schedule_deferred_sing_box_reload', 'validate_and_reload', 'apply_runtime']

_runtime.register_module('sysops', sys.modules[__name__], __all__)
