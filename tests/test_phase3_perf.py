#!/usr/bin/env python3
"""Performance & batching verification tests for Phase 3."""

from __future__ import annotations

import contextlib
import json
from pathlib import Path
import subprocess
import tempfile
import threading
import time
import unittest
from unittest import mock
import urllib.error
import urllib.request

from panel import _runtime, clash, db, monitor, netops, policy, services, telemetry, web

PROJECT_ROOT = Path(__file__).resolve().parent.parent


class TestPhase3Performance(unittest.TestCase):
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
            "WEB_DIR": db.WEB_DIR,
            "DRY_RUN": db.DRY_RUN,
        }
        db.WORK_DIR = self.root
        db.CONF_DIR = self.root / "conf"
        db.SUBSCRIBE_DIR = self.root / "subscribe"
        db.USERS_DIR = self.root / "users"
        db.DB_PATH = self.root / "users.db"
        db.SING_BOX = self.root / "sing-box"
        db.WEB_DIR = PROJECT_ROOT / "web"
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
            '  - {name: "IPv6-Hy2", server: 2001:db8::1, port: 44300, type: hysteria2, password: base, sni: bing.com}\n',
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

    def test_batch_firewall_and_tc_50_users_uses_3_calls(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            services.create_user(conn, username="admin", quota_gb="0")
            for i in range(1, 50):
                conn.execute(
                    """INSERT INTO users
                       (username,is_admin,token,password,port,tuic_port,quota_bytes,enabled,disabled_reason,
                        note,expires_at,traffic_cycle_start,sub_mode,allowed_modes,assigned_ips,down_mbps,up_mbps,priority,created_at,updated_at)
                       VALUES (?,0,?,?,?,?,0,1,'','','','2027-01-01','campus','campus','[]',0,0,?,'2027-01-01','2027-01-01')""",
                    (
                        f"u{i}",
                        f"{i:064x}",
                        f"{i + 1000:064x}",
                        31000 + i,
                        41000 + i,
                        "vip" if i <= 20 else "standard",
                    ),
                )
            conn.commit()
            calls: list[tuple[list[str], str]] = []

            def fake_runner(cmd: list[str], script: str) -> subprocess.CompletedProcess[str]:
                calls.append((cmd, script))
                return subprocess.CompletedProcess(cmd, 0, "", "")

            udp_ports = [30000] + [31000 + i for i in range(1, 50)] + [41000 + i for i in range(1, 50)]
            ok = netops.apply_firewall_batch(conn, udp_ports, flush_counters=False, runner=fake_runner)
            self.assertTrue(ok)
            self.assertEqual(len(calls), 3)
            self.assertEqual(calls[0][0], ["iptables-restore", "--noflush"])
            self.assertEqual(calls[1][0], ["ip6tables-restore", "--noflush"])
            self.assertEqual(calls[2][0], ["tc", "-batch", "-"])
            self.assertIn("*filter", calls[0][1])
            self.assertIn("*mangle", calls[0][1])
            self.assertIn("0x10000", calls[0][1])
            self.assertIn("0x20013", calls[0][1])
            self.assertIn("0x3001c", calls[0][1])
            # Verify HTB total rate <= parent 1:1 (500mbit default)
            self.assertIn("class add dev eth0 parent 1:1 classid 1:99 htb prio 0 rate 50mbit", calls[2][1])
            self.assertIn("class add dev eth0 parent 1:1 classid 1:10 htb prio 0 rate 202mbit", calls[2][1])
            self.assertIn("class add dev eth0 parent 1:1 classid 1:20 htb prio 1 rate 157mbit", calls[2][1])
            self.assertIn("class add dev eth0 parent 1:1 classid 1:30 htb prio 2 rate 91mbit", calls[2][1])

    def test_subscription_get_skips_render_and_supports_etag_304(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            admin = services.create_user(conn, username="admin", quota_gb="0")
            token = admin["token"]

        server = web.create_web_server(0, "127.0.0.1")
        port = server.server_address[1]
        t = threading.Thread(target=server.serve_forever, daemon=True)
        t.start()
        try:
            self.assertEqual(web.AdminWebHandler.protocol_version, "HTTP/1.1")
            with mock.patch.object(clash, "render_subscriptions", side_effect=AssertionError("must not render on GET")), \
                 mock.patch.object(monitor, "collect_usage", side_effect=AssertionError("must not collect on GET")):
                with urllib.request.urlopen(f"http://127.0.0.1:{port}/user/{token}/campus", timeout=5) as resp:
                    self.assertEqual(resp.status, 200)
                    etag = resp.headers.get("ETag")
                    self.assertTrue(etag)
                    self.assertIn("upload=", resp.headers.get("Subscription-Userinfo", ""))
                    resp.read()

                req304 = urllib.request.Request(
                    f"http://127.0.0.1:{port}/user/{token}/campus",
                    headers={"If-None-Match": etag},
                )
                with self.assertRaises(urllib.error.HTTPError) as ctx:
                    urllib.request.urlopen(req304, timeout=5)
                self.assertEqual(ctx.exception.code, 304)
                ctx.exception.close()
        finally:
            server.shutdown()
            server.server_close()
            t.join(timeout=3)

    def test_admin_users_snapshot_path_zero_forks_and_indexes_exist(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            admin = services.create_user(conn, username="admin", quota_gb="0")
            indexes = {r[1] for r in conn.execute("SELECT type, name FROM sqlite_master WHERE type='index'")}
            self.assertIn("idx_daily_usage_user_day", indexes)
            self.assertIn("idx_admin_login_expires", indexes)
            self.assertIn("idx_admin_sessions_expires", indexes)

            telemetry.state.record_counter_read(
                {int(admin["id"]): {"up": 5000, "down": 15000}},
                {(int(admin["id"]), "up"), (int(admin["id"]), "down")},
                {int(admin["id"]): {"v4": 0, "v6": 20000}},
                {"v4", "v6"},
            )
            with mock.patch.object(netops, "read_counters", side_effect=AssertionError("snapshot must skip read_counters")):
                payload = monitor.web_users_payload(conn, admin, live_read=False)
            self.assertEqual(payload["totals"]["upload_bytes"], 5000)
            self.assertEqual(payload["totals"]["download_bytes"], 15000)
            self.assertEqual(payload["users"][0]["used_bytes"], 20000)

    def test_nginx_config_has_gzip_and_static_direct_alias(self) -> None:
        txt = (PROJECT_ROOT / "install" / "02_core.sh").read_text(encoding="utf-8")
        self.assertIn("gzip on;", txt)
        self.assertIn("location ^~ /admin/static/", txt)
        self.assertIn("alias ${work_dir}/web/;", txt)

    def test_weak_etag_matching_and_head_support(self) -> None:
        self.assertTrue(web.AdminWebHandler._etag_matches('W/"abc123"', '"abc123"'))
        self.assertTrue(web.AdminWebHandler._etag_matches('"other", W/"abc123"', '"abc123"'))
        self.assertTrue(web.AdminWebHandler._etag_matches("*", '"abc123"'))
        self.assertFalse(web.AdminWebHandler._etag_matches('"different"', '"abc123"'))
        self.assertFalse(web.AdminWebHandler._etag_matches("", '"abc123"'))

        server = web.SbUserWebServer(("127.0.0.1", 0), web.AdminWebHandler)
        port = server.server_address[1]
        t = threading.Thread(target=server.serve_forever, daemon=True)
        t.start()
        try:
            req = urllib.request.Request(f"http://127.0.0.1:{port}/admin/static/css/theme.css", method="HEAD")
            with urllib.request.urlopen(req, timeout=5) as resp:
                self.assertEqual(resp.status, 200)
                etag = resp.headers.get("ETag")
                self.assertTrue(etag)
                self.assertEqual(resp.read(), b"")
            req304 = urllib.request.Request(
                f"http://127.0.0.1:{port}/admin/static/css/theme.css",
                method="HEAD",
                headers={"If-None-Match": f"W/{etag}"},
            )
            with self.assertRaises(urllib.error.HTTPError) as ctx:
                urllib.request.urlopen(req304, timeout=5)
            self.assertEqual(ctx.exception.code, 304)
            ctx.exception.close()
        finally:
            server.shutdown()
            server.server_close()
            t.join(timeout=3)

    def test_snapshot_speed_uses_snap_at_and_holds_between_samples(self) -> None:
        ts = telemetry.TelemetryState()
        t0, _ = ts.measure_speeds({1: 1000}, now=10.0, hold_on_short=True)
        self.assertIsNone(t0)
        t1, per1 = ts.measure_speeds({1: 2000}, now=11.0, hold_on_short=True)
        self.assertEqual(t1, 1000)
        self.assertEqual(per1[1], 1000)
        # Polling again with the same snapshot timestamp must hold speed, not drop to None/0.
        t_hold, per_hold = ts.measure_speeds({1: 2000}, now=11.0, hold_on_short=True)
        self.assertEqual(t_hold, 1000)
        self.assertEqual(per_hold[1], 1000)
        # Next real sample 1s later calculates exact delta / 1.0s (not double-counted).
        t2, per2 = ts.measure_speeds({1: 3500}, now=12.0, hold_on_short=True)
        self.assertEqual(t2, 1500)
        self.assertEqual(per2[1], 1500)


if __name__ == "__main__":
    unittest.main()
