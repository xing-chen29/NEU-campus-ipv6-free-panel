#!/usr/bin/env python3
"""Unit tests for mode-locked dual subscription links (/campus, /normal, legacy compat)."""

from __future__ import annotations

import argparse
import contextlib
import io
import json
import os
from pathlib import Path
import tempfile
import threading
import unittest
import urllib.request

from panel import _runtime, auth, clash, cli, db, monitor, policy, web

PROJECT_ROOT = Path(__file__).resolve().parent.parent


class TestDualSubscriptionLinks(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        self._orig_compat_globals = _runtime._COMPAT_GLOBALS
        self._orig_compat_originals = dict(_runtime._COMPAT_ORIGINALS)
        _runtime._COMPAT_GLOBALS = None
        _runtime._COMPAT_ORIGINALS.clear()
        self.orig = {
            "WORK_DIR": db.WORK_DIR,
            "CONF_DIR": db.CONF_DIR,
            "SUBSCRIBE_DIR": db.SUBSCRIBE_DIR,
            "USERS_DIR": db.USERS_DIR,
            "DB_PATH": db.DB_PATH,
            "SING_BOX": db.SING_BOX,
            "DRY_RUN": db.DRY_RUN,
        }
        db.WORK_DIR = self.root
        db.CONF_DIR = self.root / "conf"
        db.SUBSCRIBE_DIR = self.root / "subscribe"
        db.USERS_DIR = self.root / "users"
        db.DB_PATH = self.root / "users.db"
        db.SING_BOX = self.root / "sing-box"
        db.DRY_RUN = True
        db.CONF_DIR.mkdir(parents=True, exist_ok=True)
        db.SUBSCRIBE_DIR.mkdir(parents=True, exist_ok=True)
        db.USERS_DIR.mkdir(parents=True, exist_ok=True)
        (db.CONF_DIR / "12_hysteria2_inbounds.json").write_text(
            json.dumps({
                "inbounds": [{
                    "type": "hysteria2",
                    "tag": "hy2-base-in",
                    "listen": "::",
                    "listen_port": 44300,
                    "users": [{"password": "base"}],
                    "tls": {"enabled": True, "certificate_path": "a", "key_path": "b"},
                }]
            }),
            encoding="utf-8",
        )
        (db.SUBSCRIBE_DIR / "proxies").write_text(
            "proxies:\n"
            "  - {name: \"IPv6-Hy2\", server: 2001:db8::1, port: 44300, type: hysteria2, password: base, sni: bing.com}\n",
            encoding="utf-8",
        )
        (db.SUBSCRIBE_DIR / "clash-campus-free").write_text(
            "mixed-port: 7890\n"
            "proxy-providers:\n"
            "  所有节点:\n"
            "    type: http\n"
            "    url: http://127.0.0.1:8080/base/proxies\n"
            "    interval: 3600\n"
            "  仅IPv6节点:\n"
            "    type: http\n"
            "    url: http://127.0.0.1:8080/base/proxies\n"
            "    interval: 3600\n"
            "    filter: \".*:.*\"\n"
            "proxies:\n"
            "proxy-groups:\n"
            "  - name: 🚀 节点选择\n"
            "    type: select\n"
            "    use: ['所有节点']\n"
            "  - name: ♻️ 自动选择\n"
            "    type: url-test\n"
            "    url: http://www.gstatic.com/generate_204\n"
            "    interval: 300\n"
            "    use: ['仅IPv6节点']\n"
            "  - name: 🆓 免流节点\n"
            "    type: select\n"
            "    proxies: ['♻️ 自动选择', '🚀 节点选择']\n"
            "  - name: 🛑 全球拦截\n"
            "    type: select\n"
            "    proxies: [REJECT, DIRECT]\n"
            "rules:\n"
            "  - MATCH,🆓 免流节点\n",
            encoding="utf-8",
        )
        (db.USERS_DIR / "subscription-base-url").write_text("http://127.0.0.1:18080\n", encoding="utf-8")

    def tearDown(self) -> None:
        for k, v in self.orig.items():
            setattr(db, k, v)
        _runtime._COMPAT_GLOBALS = self._orig_compat_globals
        _runtime._COMPAT_ORIGINALS.clear()
        _runtime._COMPAT_ORIGINALS.update(self._orig_compat_originals)
        self._tmp.cleanup()

    def test_dual_links_enforce_allowed_modes_and_legacy_bridges_campus(self) -> None:
        import urllib.error

        with contextlib.closing(db.connect()) as conn:
            with contextlib.redirect_stdout(io.StringIO()):
                cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
                cli.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="50"))
                cli.cmd_mode(conn, argparse.Namespace(username="alice", modes="normal"))

            alice = db.get_user(conn, "alice")
            token = alice["token"]
            self.assertEqual(policy.user_allowed_modes(alice), ["normal"])
            self.assertTrue(auth.user_link(alice).endswith(f"/user/{token}/normal"))
            links = auth.user_links(alice)
            self.assertEqual(links["campus"].endswith(f"/user/{token}/campus"), True)
            self.assertTrue(links["normal"].endswith(f"/user/{token}/normal"))
            self.assertNotIn("legacy", links)

            payload = monitor.web_user_payload(alice, db.all_users(conn), policy.server_monthly_quota(conn))
            self.assertEqual(payload["subscription"], links["normal"])
            self.assertEqual(payload["subscription_campus"], links["campus"])
            self.assertEqual(payload["subscription_normal"], links["normal"])
            self.assertNotIn("subscription_legacy", payload)
            self.assertEqual(payload["allowed_modes"], ["normal"])

            server = web.create_web_server(0, "127.0.0.1")
            port = server.server_address[1]
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                # Only normal enabled -> /normal 200, /campus 403, legacy /clash-campus-free 404 (removed)
                with urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/normal") as resp:
                    self.assertEqual(resp.status, 200)
                    self.assertIn("normal-proxy", resp.headers.get("Content-Disposition", ""))
                    self.assertIn("upload=", resp.headers.get("Subscription-Userinfo", ""))
                    body = resp.read().decode("utf-8")
                    self.assertIn("MATCH,🚀 节点选择", body)
                    self.assertNotIn("🆓 免流节点", body)
                    self.assertNotIn("📊 本人状态", body)
                    self.assertNotIn("    type: direct", body)

                with self.assertRaises(urllib.error.HTTPError) as ctx:
                    urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/campus")
                self.assertEqual(ctx.exception.code, 403)
                ctx.exception.close()

                with self.assertRaises(urllib.error.HTTPError) as ctx:
                    urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/clash-campus-free")
                self.assertEqual(ctx.exception.code, 404)
                ctx.exception.close()

                # Enable BOTH modes via CLI -> /campus 200, /normal 200, legacy 404
                with contextlib.redirect_stdout(io.StringIO()):
                    cli.cmd_mode(conn, argparse.Namespace(username="alice", modes="both"))
                alice = db.get_user(conn, "alice")
                self.assertEqual(policy.user_allowed_modes(alice), ["campus", "normal"])

                with urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/campus") as resp:
                    self.assertEqual(resp.status, 200)
                    self.assertIn("campus-free", resp.headers.get("Content-Disposition", ""))
                    body = resp.read().decode("utf-8")
                    self.assertIn("🆓 免流节点", body)
                    self.assertNotIn("📊 本人状态", body)
                    self.assertNotIn("    type: direct", body)

                with urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/normal") as resp:
                    self.assertEqual(resp.status, 200)
                    self.assertIn("normal-proxy", resp.headers.get("Content-Disposition", ""))

                with self.assertRaises(urllib.error.HTTPError) as ctx:
                    urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/clash-campus-free")
                self.assertEqual(ctx.exception.code, 404)
                ctx.exception.close()

                # Only campus enabled -> /campus 200, /normal 403, legacy 404
                with contextlib.redirect_stdout(io.StringIO()):
                    cli.cmd_mode(conn, argparse.Namespace(username="alice", modes="campus"))
                with self.assertRaises(urllib.error.HTTPError) as ctx:
                    urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/normal")
                self.assertEqual(ctx.exception.code, 403)
                ctx.exception.close()
                with urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/campus") as resp:
                    self.assertEqual(resp.status, 200)
            finally:
                server.shutdown()
                server.server_close()
                thread.join(timeout=3)

    def test_allowed_modes_validation_and_db_migration(self) -> None:
        self.assertEqual(policy.parse_allowed_modes("both"), ["campus", "normal"])
        self.assertEqual(policy.parse_allowed_modes("normal,campus"), ["campus", "normal"])
        self.assertEqual(policy.parse_allowed_modes(["normal"]), ["normal"])
        with self.assertRaises(db.ManagerError):
            policy.parse_allowed_modes([])
        with self.assertRaises(db.ManagerError):
            policy.parse_allowed_modes("invalid")

        # Simulate legacy DB without allowed_modes column
        import sqlite3
        legacy_db = self.root / "legacy.db"
        raw = sqlite3.connect(str(legacy_db))
        raw.execute(
            """CREATE TABLE users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                username TEXT NOT NULL UNIQUE,
                is_admin INTEGER NOT NULL DEFAULT 0,
                token TEXT NOT NULL UNIQUE,
                password TEXT NOT NULL,
                port INTEGER NOT NULL UNIQUE,
                quota_bytes INTEGER NOT NULL DEFAULT 0,
                upload_bytes INTEGER NOT NULL DEFAULT 0,
                download_bytes INTEGER NOT NULL DEFAULT 0,
                last_upload_counter INTEGER NOT NULL DEFAULT 0,
                last_download_counter INTEGER NOT NULL DEFAULT 0,
                enabled INTEGER NOT NULL DEFAULT 1,
                sub_mode TEXT NOT NULL DEFAULT 'campus',
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
            )"""
        )
        raw.execute(
            """INSERT INTO users(username,is_admin,token,password,port,sub_mode,created_at,updated_at)
               VALUES ('u_campus',0,'a','p1',30001,'campus','2026-01-01','2026-01-01'),
                      ('u_normal',0,'b','p2',30002,'normal','2026-01-01','2026-01-01')"""
        )
        raw.commit()
        raw.close()

        db.DB_PATH = legacy_db
        with contextlib.closing(db.connect()) as conn:
            u_c = db.get_user(conn, "u_campus")
            u_n = db.get_user(conn, "u_normal")
            self.assertEqual(policy.user_allowed_modes(u_c), ["campus"])
            self.assertEqual(policy.user_allowed_modes(u_n), ["normal"])

    def test_nginx_route_allows_dual_links_only(self) -> None:
        core_sh = (PROJECT_ROOT / "install" / "02_core.sh").read_text(encoding="utf-8")
        self.assertIn(
            'location ~ "^/user/[a-f0-9]{64}/(campus|normal|proxies|direct-rules)$"',
            core_sh,
        )
        self.assertNotIn("clash-campus-free", core_sh)

    def test_deprecated_sing_box_stub_and_migration_doc(self) -> None:
        import shutil
        import subprocess

        stub = PROJECT_ROOT / "sing-box.sh"
        doc = PROJECT_ROOT / "docs" / "MIGRATION_FROM_V1.md"
        self.assertTrue(stub.is_file())
        self.assertTrue(doc.is_file())
        raw = stub.read_bytes()
        self.assertNotIn(b"\r\n", raw, "sing-box.sh must use LF line endings")
        bash = r"D:\Git\bin\bash.exe" if Path(r"D:\Git\bin\bash.exe").is_file() else shutil.which("bash")
        if bash:
            chk = subprocess.run([bash, "-n", str(stub)], capture_output=True, text=True, check=False)
            self.assertEqual(chk.returncode, 0, chk.stderr)
            run = subprocess.run([bash, str(stub)], capture_output=True, text=True, encoding="utf-8", check=False)
            self.assertEqual(run.returncode, 1)
            self.assertIn("docs/MIGRATION_FROM_V1.md", run.stdout)
            self.assertIn("install.sh", run.stdout)

    def test_db_init_tolerates_duplicate_column_race(self) -> None:
        import sqlite3
        from unittest import mock

        race_db = self.root / "race.db"
        raw = sqlite3.connect(str(race_db))
        raw.execute(
            """CREATE TABLE users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                username TEXT NOT NULL UNIQUE,
                is_admin INTEGER NOT NULL DEFAULT 0,
                token TEXT NOT NULL UNIQUE,
                password TEXT NOT NULL,
                port INTEGER NOT NULL UNIQUE,
                quota_bytes INTEGER NOT NULL DEFAULT 0,
                upload_bytes INTEGER NOT NULL DEFAULT 0,
                download_bytes INTEGER NOT NULL DEFAULT 0,
                last_upload_counter INTEGER NOT NULL DEFAULT 0,
                last_download_counter INTEGER NOT NULL DEFAULT 0,
                enabled INTEGER NOT NULL DEFAULT 1,
                sub_mode TEXT NOT NULL DEFAULT 'campus',
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
            )"""
        )
        raw.commit()
        raw.close()

        real_connect = sqlite3.connect
        raised = {"flag": False}

        class _RacyConn:
            def __init__(self, inner: sqlite3.Connection) -> None:
                self._inner = inner

            def __getattr__(self, name: str):
                return getattr(self._inner, name)

            def __setattr__(self, name: str, value):
                if name == "_inner":
                    super().__setattr__(name, value)
                else:
                    setattr(self._inner, name, value)

            def execute(self, sql: str, params=()):
                if not raised["flag"] and "ALTER TABLE users ADD COLUMN allowed_modes" in sql:
                    raised["flag"] = True
                    # Simulate another process having added allowed_modes concurrently
                    self._inner.execute("ALTER TABLE users ADD COLUMN allowed_modes TEXT NOT NULL DEFAULT 'campus'")
                    raise sqlite3.OperationalError("duplicate column name: allowed_modes")
                return self._inner.execute(sql, params)

        old_db = db.DB_PATH
        db.DB_PATH = race_db
        try:
            with mock.patch("panel.db.sqlite3.connect", side_effect=lambda *a, **kw: _RacyConn(real_connect(*a, **kw))):
                conn = db.connect()
                conn.close()
            self.assertTrue(raised["flag"])
        finally:
            db.DB_PATH = old_db


if __name__ == "__main__":
    unittest.main()
