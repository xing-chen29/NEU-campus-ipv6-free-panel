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

    def test_dual_links_serve_fixed_mode_and_legacy_follows_db(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            with contextlib.redirect_stdout(io.StringIO()):
                cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
                cli.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="50"))
            # Switch alice to normal mode in DB
            conn.execute("UPDATE users SET sub_mode='normal' WHERE username='alice'")
            conn.commit()
            clash.render_subscriptions(conn)

            alice = db.get_user(conn, "alice")
            token = alice["token"]
            self.assertTrue(auth.user_link(alice).endswith(f"/user/{token}/normal"))
            links = auth.user_links(alice)
            self.assertTrue(links["campus"].endswith(f"/user/{token}/campus"))
            self.assertTrue(links["normal"].endswith(f"/user/{token}/normal"))
            self.assertTrue(links["legacy"].endswith(f"/user/{token}/clash-campus-free"))

            payload = monitor.web_user_payload(alice, db.all_users(conn), policy.server_monthly_quota(conn))
            self.assertEqual(payload["subscription"], links["normal"])
            self.assertEqual(payload["subscription_campus"], links["campus"])
            self.assertEqual(payload["subscription_normal"], links["normal"])

            server = web.create_web_server(0, "127.0.0.1")
            port = server.server_address[1]
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                # /campus ALWAYS serves campus rules even when DB sub_mode='normal'
                with urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/campus") as resp:
                    self.assertEqual(resp.status, 200)
                    self.assertIn("campus-free", resp.headers.get("Content-Disposition", ""))
                    body = resp.read().decode("utf-8")
                    self.assertIn("🆓 免流节点", body)
                    self.assertIn("纯IPv6免流", body)

                # /normal ALWAYS serves normal rules
                with urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/normal") as resp:
                    self.assertEqual(resp.status, 200)
                    self.assertIn("normal-proxy", resp.headers.get("Content-Disposition", ""))
                    body = resp.read().decode("utf-8")
                    self.assertIn("🌐 订阅模式: 科学上网", body)
                    self.assertNotIn("🆓 免流节点", body)

                # legacy /clash-campus-free follows DB sub_mode='normal'
                with urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/clash-campus-free") as resp:
                    self.assertEqual(resp.status, 200)
                    self.assertIn("normal-proxy", resp.headers.get("Content-Disposition", ""))
                    body = resp.read().decode("utf-8")
                    self.assertIn("🌐 订阅模式: 科学上网", body)
            finally:
                server.shutdown()
                server.server_close()
                thread.join(timeout=3)

    def test_nginx_route_allows_dual_links_and_legacy(self) -> None:
        core_sh = (PROJECT_ROOT / "install" / "02_core.sh").read_text(encoding="utf-8")
        self.assertIn(
            'location ~ "^/user/[a-f0-9]{64}/(campus|normal|clash-campus-free|proxies|direct-rules)$"',
            core_sh,
        )


if __name__ == "__main__":
    unittest.main()
