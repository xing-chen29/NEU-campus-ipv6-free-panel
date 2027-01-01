#!/usr/bin/env python3
"""Regression tests for Phase 1 critical bugs, security hardening, and template rename."""

from __future__ import annotations

import argparse
import contextlib
import io
import json
from pathlib import Path
import sqlite3
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from unittest import mock

from panel import _runtime, auth, clash, cli, db, menu, monitor, netops, policy, rules, web


class TestPhase1Fixes(unittest.TestCase):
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
            '  - {name: "IPv4-Hy2", server: 198.51.100.1, port: 44300, type: hysteria2, password: base, sni: bing.com}\n',
            encoding="utf-8",
        )
        (db.SUBSCRIBE_DIR / "base-template.yaml").write_text(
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
            '    filter: ".*:.*"\n'
            "proxies: []\n"
            "proxy-groups:\n"
            "  - name: 🆓 免流节点\n"
            "    type: select\n"
            "    proxies: ['♻️ 自动选择']\n"
            "  - name: ♻️ 自动选择\n"
            "    type: url-test\n"
            "    url: http://www.gstatic.com/generate_204\n"
            "    interval: 300\n"
            "    use: ['仅IPv6节点']\n"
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

    def test_counter_reset_clears_family_cursors(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            with contextlib.redirect_stdout(io.StringIO()):
                cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            conn.execute("UPDATE users SET last_ipv4_counter=900, last_ipv6_counter=1200 WHERE username='admin'")
            conn.commit()
            netops.sync_counter_rules(conn, flush=False)
            u = db.get_user(conn, "admin")
            self.assertEqual((u["last_ipv4_counter"], u["last_ipv6_counter"]), (0, 0))

            conn.execute("UPDATE users SET last_ipv4_counter=500, last_ipv6_counter=700 WHERE username='admin'")
            conn.commit()
            with contextlib.redirect_stdout(io.StringIO()):
                cli.cmd_reset(conn, argparse.Namespace(username="admin"))
            u2 = db.get_user(conn, "admin")
            self.assertEqual((u2["last_ipv4_counter"], u2["last_ipv6_counter"]), (0, 0))

    def test_fail_closed_auto_pool_and_direct_rule_groups(self) -> None:
        self.assertEqual(rules.parse_user_direct_rule_groups("{broken"), [])
        self.assertEqual(rules.parse_user_direct_rule_groups(123), [])
        with contextlib.closing(db.connect()) as conn:
            with contextlib.redirect_stdout(io.StringIO()):
                cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            admin = db.get_user(conn, "admin")
            # Only IPv4 proxy exists and night-free is off -> must fail closed to empty proxies: []
            yaml_out = rules.render_user_auto_pool_proxies_yaml(conn, admin)
            self.assertEqual(yaml_out, "proxies: []\n")

    def test_server_monthly_quota_is_pure_read_and_base_template_works(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            with contextlib.redirect_stdout(io.StringIO()):
                cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            ro_conn = db.connect_readonly()
            try:
                self.assertEqual(policy.server_monthly_quota(ro_conn), policy.DEFAULT_SERVER_MONTHLY_QUOTA)
            finally:
                ro_conn.close()
            self.assertTrue((db.USERS_DIR / db.get_user(conn, "admin")["token"] / "campus").is_file())
            self.assertFalse((db.USERS_DIR / db.get_user(conn, "admin")["token"] / "clash-campus-free").exists())

    def test_auth_hashes_tokens_and_migrates_legacy_session(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            raw_login = auth.create_admin_login_token(conn)
            stored = conn.execute("SELECT token FROM admin_login_tokens").fetchone()["token"]
            self.assertNotEqual(stored, raw_login)
            sid = auth.consume_admin_login_token(conn, raw_login)
            assert sid is not None
            stored_sid = conn.execute("SELECT session_id FROM admin_sessions").fetchone()["session_id"]
            self.assertNotEqual(stored_sid, sid)
            self.assertTrue(auth.is_valid_admin_session(conn, sid))

            # Simulate legacy plaintext session row -> auto-upgrades to hash on read
            legacy_sid = "a" * 64
            conn.execute(
                "INSERT INTO admin_sessions(session_id, expires_at, created_at) VALUES (?, 9999999999, '2026-01-01')",
                (legacy_sid,),
            )
            conn.commit()
            self.assertTrue(auth.is_valid_admin_session(conn, legacy_sid))
            upgraded = conn.execute(
                "SELECT session_id FROM admin_sessions WHERE session_id=?",
                (auth._hash_secret(legacy_sid),),
            ).fetchone()
            self.assertIsNotNone(upgraded)

    def test_menu_keys_and_night_free_status_line(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            policy.set_night_free_enabled(conn, True)
            policy.set_night_free_window(conn, "00:00", "05:00")
            buf = io.StringIO()
            with mock.patch("panel.tui.pause", return_value=None):
                with contextlib.redirect_stdout(buf):
                    menu._menu_direct_rules(conn)
                    menu._menu_policy_overview(conn)
            out = buf.getvalue()
            self.assertIn("7组自托管", out)
            self.assertIn("cn_papers", out)
            self.assertIn("配置 00:00–05:00", out)
            with mock.patch.object(policy, "night_free_status", return_value={
                "enabled": True, "active_now": True,
                "start_time": "00:00", "end_time": "05:00",
                "effective_start": "00:02", "effective_end": "04:55",
            }):
                self.assertIn("生效中", clash._night_free_status_line(conn))

    def test_measure_speeds_does_not_starve_on_fast_polling(self) -> None:
        monitor._speed_sample = None
        row1 = {"id": 1, "upload_bytes": 100, "download_bytes": 100}
        row2 = {"id": 1, "upload_bytes": 1100, "download_bytes": 1100}
        t0, _ = monitor.measure_speeds([row1], now=10.0)
        self.assertIsNone(t0)
        # Sub-200ms poll returns None without advancing anchor
        t1, _ = monitor.measure_speeds([row2], now=10.1)
        self.assertIsNone(t1)
        t2, per = monitor.measure_speeds([row2], now=11.0)
        self.assertEqual(t2, 2000)
        self.assertEqual(per[1], 2000)

    def test_dynamic_endpoints_enforce_allowed_modes_and_strict_bool(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            with contextlib.redirect_stdout(io.StringIO()):
                cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
                cli.cmd_add(conn, argparse.Namespace(username="bob", quota_gb="10"))
                cli.cmd_mode(conn, argparse.Namespace(username="bob", modes="normal"))
            bob_token = db.get_user(conn, "bob")["token"]

        server = web.create_web_server(0, "127.0.0.1")
        port = server.server_address[1]
        t = threading.Thread(target=server.serve_forever, daemon=True)
        t.start()
        try:
            for path in (f"/user/{bob_token}/proxies?pool=auto", f"/user/{bob_token}/direct-rules?mode=night-cn"):
                with self.assertRaises(urllib.error.HTTPError) as ctx:
                    urllib.request.urlopen(f"http://127.0.0.1:{port}{path}", timeout=5)
                self.assertEqual(ctx.exception.code, 403)
                ctx.exception.close()

            req = urllib.request.Request(
                f"http://127.0.0.1:{port}/admin/api/direct-rules/check",
                data=json.dumps({"domains": ["example.com"], "ipv6_only": "false"}).encode("utf-8"),
                headers={"Content-Type": "application/json", "X-SB-Admin": "1"},
                method="POST",
            )
            with self.assertRaises(urllib.error.HTTPError) as ctx:
                urllib.request.urlopen(req, timeout=5)
            self.assertEqual(ctx.exception.code, 400)
            ctx.exception.close()
        finally:
            server.shutdown()
            server.server_close()
            t.join(timeout=3)


if __name__ == "__main__":
    unittest.main()
