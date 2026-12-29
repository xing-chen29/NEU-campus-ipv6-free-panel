#!/usr/bin/env python3
"""Unit tests for anti-leak hardening, IPv6 provider isolation, ETag, counter safety, and v4/v6 persistence."""

from __future__ import annotations

import argparse
import contextlib
import datetime as dt
import io
import json
from pathlib import Path
import tempfile
import threading
import unittest
from unittest import mock
import urllib.error
import urllib.request

from panel import _runtime, clash, cli, db, monitor, netops, policy, rules, web

PROJECT_ROOT = Path(__file__).resolve().parent.parent


class TestAntiLeakHardening(unittest.TestCase):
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

        netops._last_family_counters = {}
        netops._last_family_ok = None
        netops._stack_prev_counters = {}
        netops._stack_window = {}
        netops._last_access_stack = {}

        db.CONF_DIR.mkdir(parents=True, exist_ok=True)
        db.SUBSCRIBE_DIR.mkdir(parents=True, exist_ok=True)
        db.USERS_DIR.mkdir(parents=True, exist_ok=True)
        (db.CONF_DIR / "12_hysteria2_inbounds.json").write_text(
            json.dumps({
                "inbounds": [{
                    "type": "hysteria2",
                    "tag": "hy2-base",
                    "listen": "::",
                    "listen_port": 44300,
                    "users": [{"password": "p"}],
                }]
            }),
            encoding="utf-8",
        )
        (db.CONF_DIR / "13_tuic_inbounds.json").write_text(
            json.dumps({
                "inbounds": [{
                    "type": "tuic",
                    "tag": "tuic-base",
                    "listen": "::",
                    "listen_port": 44301,
                    "users": [{"uuid": "00000000-0000-0000-0000-000000000001", "password": "p"}],
                }]
            }),
            encoding="utf-8",
        )
        (db.SUBSCRIBE_DIR / "proxies").write_text(
            "\n".join([
                '  - {name: "hy2-v6", type: hysteria2, server: 2001:db8::1, port: 44300, password: "p"}',
                '  - {name: "hy2-v4", type: hysteria2, server: 198.51.100.1, port: 44300, password: "p"}',
                '  - {name: "tuic-v6", type: tuic, server: 2001:db8::1, port: 44301, uuid: "u", password: "p"}',
                '  - {name: "tuic-v4", type: tuic, server: 198.51.100.1, port: 44301, uuid: "u", password: "p"}',
            ]) + "\n",
            encoding="utf-8",
        )
        (db.USERS_DIR / "subscription-base-url").write_text(
            "http://198.51.100.1:8080\n", encoding="utf-8"
        )
        (db.SUBSCRIBE_DIR / "clash-campus-free").write_text(
            """mixed-port: 7890
dns:
  enable: true
  ipv6: true
  enhanced-mode: fake-ip
  fake-ip-range: 198.18.0.1/16
  default-nameserver: [223.5.5.5, 119.29.29.29]
  nameserver: [223.5.5.5, 119.29.29.29]
proxy-providers:
  所有节点:
    type: http
    url: http://198.51.100.1:8080/base/proxies
    interval: 3600
    override: {additional-suffix: " |v4v6"}
  仅IPv6节点:
    type: http
    url: http://198.51.100.1:8080/base/proxies
    interval: 3600
    filter: ".*:.*"
    override:
      additional-suffix: " |v6"
rule-providers:
  reject:
    type: http
    behavior: domain
    url: "https://example.com/reject.txt"
    path: ./ruleset/reject.yaml
    interval: 86400
proxies:
proxy-groups:
  - name: 🚀 节点选择
    type: select
    use: ['所有节点']
  - name: ♻️ 自动选择
    type: url-test
    url: http://www.gstatic.com/generate_204
    interval: 300
    tolerance: 50
    use: ['仅IPv6节点']
  - name: 🆓 免流节点
    type: select
    proxies: ['♻️ 自动选择', '🚀 节点选择']
    use: ['所有节点']
  - name: 🛑 全球拦截
    type: select
    proxies: [REJECT, DIRECT]
rules:
  - PROCESS-NAME,GameViewer.exe,DIRECT
  - PROCESS-NAME,ToDesk.exe,DIRECT
  - RULE-SET,reject,🛑 全球拦截
  - IP-CIDR,172.16.0.0/12,DIRECT,no-resolve
  - MATCH,🆓 免流节点
""",
            encoding="utf-8",
        )

    def tearDown(self) -> None:
        for key, value in self.orig.items():
            setattr(db, key, value)
        _runtime._COMPAT_GLOBALS = self._orig_compat_globals
        _runtime._COMPAT_ORIGINALS.clear()
        _runtime._COMPAT_ORIGINALS.update(self._orig_compat_originals)
        self._tmp.cleanup()

    def _add_users(self, conn) -> tuple:
        with contextlib.redirect_stdout(io.StringIO()):
            cli.cmd_init(conn, argparse.Namespace())
            cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            cli.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="50", allowed_modes="both", sub_mode="normal"))
        return db.get_user(conn, "admin"), db.get_user(conn, "alice")

    def test_campus_strict_ipv6_isolation_dns_and_remote_apps_opt_in(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            _admin, alice = self._add_users(conn)
            clash.render_subscriptions(conn)
            campus_cfg = (db.USERS_DIR / alice["token"] / "campus").read_text(encoding="utf-8")
            normal_cfg = (db.USERS_DIR / alice["token"] / "normal").read_text(encoding="utf-8")

            # Campus: no 所有节点, no hardcoded remote processes, IPv6-first DNS, IPv6 provider URLs.
            self.assertNotIn("所有节点", campus_cfg)
            self.assertNotIn("PROCESS-NAME,GameViewer.exe,DIRECT", campus_cfg)
            self.assertNotIn("PROCESS-NAME,ToDesk.exe,DIRECT", campus_cfg)
            self.assertIn("2400:3200::1", campus_cfg)
            self.assertIn("http://[2001:db8::1]:8080/user/", campus_cfg)
            self.assertIn("use: ['仅IPv6节点']", campus_cfg)

            # Normal: retains dual-stack provider on IPv4 base URL.
            self.assertIn("所有节点", normal_cfg)
            self.assertIn(f"http://198.51.100.1:8080/user/{alice['token']}/proxies", normal_cfg)

            # Opt-in remote_apps + custom pure_ipv6 entry.
            rules.save_direct_rules_config(conn, {
                "enabled_groups": ["custom", "remote_apps"],
                "disabled_domains": [],
                "custom_entries": [
                    {"group": "custom", "domain": "csdn.net", "label": "CSDN", "enabled": True, "mode": "pure_ipv6"},
                    {"group": "custom", "domain": "example.org", "label": "EX", "enabled": True, "mode": "dual_stack"},
                ],
            })
            conn.execute(
                "UPDATE users SET direct_rule_groups=? WHERE id=?",
                (json.dumps(["custom", "remote_apps"]), alice["id"]),
            )
            conn.commit()
            clash.render_subscriptions(conn)
            campus_cfg2 = (db.USERS_DIR / alice["token"] / "campus").read_text(encoding="utf-8")
            self.assertIn("PROCESS-NAME,GameViewer.exe,DIRECT", campus_cfg2)
            self.assertIn("PROCESS-NAME,ToDesk.exe,DIRECT", campus_cfg2)
            self.assertIn("DOMAIN-SUFFIX,csdn.net,6️⃣ 国内IPv6直连", campus_cfg2)
            self.assertNotIn("DOMAIN-SUFFIX,csdn.net,DIRECT", campus_cfg2)
            self.assertIn("DOMAIN-SUFFIX,example.org,DIRECT", campus_cfg2)

    def test_night_free_uses_allowed_modes_not_sub_mode(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            _admin, alice = self._add_users(conn)
            # Alice has allowed_modes=campus,normal and sub_mode=normal!
            policy.set_night_free_enabled(conn, True)
            night_ts = dt.datetime(2026, 12, 13, 2, 0, tzinfo=db.TZ_CN)
            day_ts = dt.datetime(2026, 12, 13, 12, 0, tzinfo=db.TZ_CN)

            self.assertIn("GEOSITE,cn", rules.render_user_night_cn_rules_yaml(conn, alice, now=night_ts))
            self.assertEqual(rules.render_user_night_cn_rules_yaml(conn, alice, now=day_ts), "payload: []\n")
            pool_night = rules.render_user_auto_pool_proxies_yaml(conn, alice, now=night_ts)
            pool_day = rules.render_user_auto_pool_proxies_yaml(conn, alice, now=day_ts)
            self.assertIn("198.51.100.1", pool_night)
            self.assertNotIn("198.51.100.1", pool_day)

    def test_partial_counter_failure_skips_update_and_restart_baseline_no_false_alert(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            _admin, alice = self._add_users(conn)
            uid = int(alice["id"])
            conn.execute(
                "UPDATE users SET upload_bytes=100, download_bytes=200, "
                "last_upload_counter=100, last_download_counter=200, "
                "last_ipv4_counter=50, last_ipv6_counter=250 WHERE id=?",
                (uid,),
            )
            conn.commit()

            # Simulate ip6tables-save failing (only v4 succeeded) -> must NOT reset counters.
            def fake_partial_read():
                netops._last_family_counters = {uid: {"v4": 100, "v6": 0}}
                netops._last_family_ok = {"v4"}
                return ({uid: {"up": 100, "down": 0}}, {(uid, "up")})

            with mock.patch.object(netops, "read_counters", side_effect=fake_partial_read), \
                 mock.patch.object(db, "command_exists", return_value=True):
                monitor._flush_counters_inner(conn)
            after = db.get_user(conn, "alice")
            self.assertEqual(after["last_download_counter"], 200)
            self.assertEqual(after["last_ipv6_counter"], 250)

            # Restart baseline check: first call must remain idle (no historical burst alert).
            netops._stack_prev_counters.clear()
            netops._stack_window.clear()
            netops._last_access_stack.clear()
            netops.update_access_stacks({uid: {"v4": 999999, "v6": 888888}}, [uid], now=100.0)
            self.assertEqual(netops.get_user_access_stack(uid, now=101.0), ("idle", ""))

    def test_daily_usage_family_counters_and_daytime_leak_alert(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            admin, alice = self._add_users(conn)
            uid = int(alice["id"])
            policy.set_ipv4_leak_alert_mb(conn, 1)  # 1 MB threshold
            policy.set_night_free_enabled(conn, False)

            def fake_full_read():
                netops._last_family_counters = {uid: {"v4": 2 * 1024 * 1024, "v6": 8 * 1024 * 1024}}
                netops._last_family_ok = {"v4", "v6"}
                return ({uid: {"up": 1024 * 1024, "down": 9 * 1024 * 1024}}, {(uid, "up"), (uid, "down")})

            with mock.patch.object(netops, "read_counters", side_effect=fake_full_read):
                monitor._flush_counters_inner(conn)

            hist = monitor.web_history_payload(conn, days=7, username="alice")
            self.assertEqual(hist["total_ipv4_bytes"], 2 * 1024 * 1024)
            self.assertEqual(hist["total_ipv6_bytes"], 8 * 1024 * 1024)
            self.assertEqual(hist["total_daytime_ipv4_bytes"], 2 * 1024 * 1024)

            with mock.patch.object(netops, "read_counters", side_effect=fake_full_read):
                payload = monitor.web_users_payload(conn, admin)
            alice_payload = next(u for u in payload["users"] if u["username"] == "alice")
            self.assertTrue(alice_payload["ipv4_leak_alert"])
            self.assertEqual(alice_payload["ipv4_ratio_percent"], 20.0)
            self.assertTrue(alice_payload["last_ipv4_leak_at"])

    def test_etag_304_and_settings_buffer_alert_endpoints(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            _admin, alice = self._add_users(conn)
            token = alice["token"]

        server = web.create_web_server(0)
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, kwargs={"poll_interval": 0.05}, daemon=True)
        thread.start()
        base = f"http://127.0.0.1:{port}"
        try:
            url = f"{base}/user/{token}/direct-rules?mode=night-cn"
            with urllib.request.urlopen(url, timeout=5) as resp:
                self.assertEqual(resp.status, 200)
                etag = resp.headers.get("ETag")
                self.assertTrue(etag)
                self.assertIn("no-store", resp.headers.get("Cache-Control", ""))
            req304 = urllib.request.Request(url, headers={"If-None-Match": etag})
            with self.assertRaises(urllib.error.HTTPError) as ctx:
                urllib.request.urlopen(req304, timeout=5)
            self.assertEqual(ctx.exception.code, 304)

            patch_req = urllib.request.Request(
                f"{base}/admin/api/server-quota",
                data=json.dumps({
                    "night_free_start_delay_min": 3,
                    "night_free_end_lead_min": 7,
                    "ipv4_leak_alert_mb": 25,
                }).encode("utf-8"),
                headers={"X-SB-Admin": "1", "Content-Type": "application/json"},
                method="PATCH",
            )
            with urllib.request.urlopen(patch_req, timeout=5) as resp:
                self.assertEqual(resp.status, 200)
            with contextlib.closing(db.connect()) as conn:
                self.assertEqual(policy.night_free_buffers(conn), (3, 7))
                self.assertEqual(policy.ipv4_leak_alert_mb(conn), 25)
        finally:
            server.shutdown()
            server.server_close()

    def test_apply_campus_dns_handles_block_and_flow_yaml(self) -> None:
        block_tpl = (
            "dns:\n"
            "  enable: true\n"
            "  default-nameserver:\n"
            "    - 223.5.5.5\n"
            "    - 119.29.29.29\n"
            "  nameserver:\n"
            "    - 223.5.5.5\n"
            "    - 119.29.29.29\n"
        )
        flow_tpl = (
            "dns:\n"
            "  enable: true\n"
            "  default-nameserver: [223.5.5.5, 119.29.29.29]\n"
            "  nameserver: [223.5.5.5, 119.29.29.29]\n"
        )
        expected = ["2400:3200::1", "2402:4e00::", "223.5.5.5", "119.29.29.29"]
        for tpl in (block_tpl, flow_tpl):
            out = clash.apply_campus_dns(tpl)
            self.assertIn('  default-nameserver:\n    - "2400:3200::1"\n', out)
            self.assertIn('  nameserver:\n    - "2400:3200::1"\n', out)
            self.assertNotIn("default-nameserver:[", out)
            self.assertNotIn("nameserver:[", out)
            self.assertNotIn("    - 223.5.5.5\n", out)
            try:
                import yaml
            except ImportError:
                yaml = None
            if yaml is not None:
                parsed = yaml.safe_load(out)
                self.assertEqual(parsed["dns"]["default-nameserver"], expected)
                self.assertEqual(parsed["dns"]["nameserver"], expected)

    def test_nginx_keepalive_and_retry_config(self) -> None:
        core_sh = (PROJECT_ROOT / "install" / "02_core.sh").read_text(encoding="utf-8")
        self.assertIn("upstream sb_user_web", core_sh)
        self.assertIn("keepalive 16;", core_sh)
        self.assertIn('proxy_set_header Connection "";', core_sh)
        self.assertIn("proxy_next_upstream error timeout http_502 http_503;", core_sh)


if __name__ == "__main__":
    unittest.main()
