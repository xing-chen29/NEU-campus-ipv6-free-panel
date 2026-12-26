#!/usr/bin/env python3
"""Unit tests for per-user billing cycles tied to expires_at and decoupled server totals."""

from __future__ import annotations

import argparse
import contextlib
import datetime as dt
import io
import json
from pathlib import Path
import sqlite3
import tempfile
import unittest
from unittest import mock

from panel import _runtime, clash, cli, db, monitor, netops, policy, web


class TestPerUserTrafficReset(unittest.TestCase):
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

    def tearDown(self) -> None:
        for key, value in self.orig.items():
            setattr(db, key, value)
        _runtime._COMPAT_GLOBALS = self._orig_compat_globals
        _runtime._COMPAT_ORIGINALS.clear()
        _runtime._COMPAT_ORIGINALS.update(self._orig_compat_originals)
        self._tmp.cleanup()

    def _now_at(self, y: int, m: int, d: int) -> dt.datetime:
        return dt.datetime(y, m, d, 0, 5, 0, tzinfo=db.TZ_CN)

    def _add_user(self, conn: sqlite3.Connection, username: str, quota_gb: str = "100", expires_at: str = "") -> None:
        with contextlib.redirect_stdout(io.StringIO()):
            cli.cmd_add(
                conn,
                argparse.Namespace(username=username, quota_gb=quota_gb, expires_at=expires_at),
            )

    def test_server_rollover_preserves_user_with_expires_at(self) -> None:
        with mock.patch.object(policy, "now_cn", return_value=self._now_at(2026, 12, 26)):
            with contextlib.closing(db.connect()) as conn:
                self._add_user(conn, "admin", "0")
                self._add_user(conn, "server_u", "50", expires_at="")
                self._add_user(conn, "day7_u", "50", expires_at="2027-06-07")

                conn.execute(
                    "UPDATE users SET upload_bytes=?, download_bytes=? WHERE username='admin'",
                    (1 * db.GIB, 2 * db.GIB),
                )
                conn.execute(
                    "UPDATE users SET upload_bytes=?, download_bytes=? WHERE username='server_u'",
                    (3 * db.GIB, 4 * db.GIB),
                )
                conn.execute(
                    "UPDATE users SET upload_bytes=?, download_bytes=?, last_upload_counter=?, last_download_counter=? WHERE username='day7_u'",
                    (5 * db.GIB, 6 * db.GIB, 500, 600),
                )
                policy.set_server_cycle_usage(conn, 9 * db.GIB, 12 * db.GIB)
                conn.commit()

                # Advance to 2027-01-01 (server billing day)
                with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 1)):
                    rolled, reenabled = policy.rollover_monthly_usage(conn)
                    self.assertTrue(rolled)
                    self.assertFalse(reenabled)

                admin = db.get_user(conn, "admin")
                server_u = db.get_user(conn, "server_u")
                day7_u = db.get_user(conn, "day7_u")
                self.assertEqual((admin["upload_bytes"], admin["download_bytes"]), (0, 0))
                self.assertEqual((server_u["upload_bytes"], server_u["download_bytes"]), (0, 0))
                # day7_u must NOT reset on server billing day
                self.assertEqual((day7_u["upload_bytes"], day7_u["download_bytes"]), (5 * db.GIB, 6 * db.GIB))
                self.assertEqual(day7_u["traffic_cycle_start"], "2026-12-07")
                # Server cycle usage resets on server billing day
                self.assertEqual(policy.server_cycle_usage(conn), (0, 0))
                self.assertEqual(admin["traffic_cycle_start"], "2027-01-01")
                self.assertEqual(server_u["traffic_cycle_start"], "2027-01-01")

    def test_user_personal_reset_day_does_not_touch_others_or_server_totals(self) -> None:
        with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 5)):
            with contextlib.closing(db.connect()) as conn:
                self._add_user(conn, "admin", "0")
                self._add_user(conn, "server_u", "50", expires_at="")
                self._add_user(conn, "day7_u", "50", expires_at="2027-06-07")

                conn.execute(
                    "UPDATE users SET upload_bytes=?, download_bytes=?, last_upload_counter=111, last_download_counter=222 WHERE username='server_u'",
                    (2 * db.GIB, 3 * db.GIB),
                )
                conn.execute(
                    "UPDATE users SET upload_bytes=?, download_bytes=?, last_upload_counter=333, last_download_counter=444 WHERE username='day7_u'",
                    (5 * db.GIB, 6 * db.GIB),
                )
                policy.set_server_cycle_usage(conn, 7 * db.GIB, 9 * db.GIB)
                conn.commit()

                # Advance to 2027-01-07 (day7_u's personal reset day)
                with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 7)):
                    with mock.patch.object(netops, "sync_counter_rules") as mock_sync:
                        rolled, reenabled = policy.rollover_monthly_usage(conn)
                        self.assertTrue(rolled)
                        self.assertFalse(reenabled)
                        # Personal reset must NOT flush/rebuild iptables chains
                        mock_sync.assert_not_called()

                day7_u = db.get_user(conn, "day7_u")
                server_u = db.get_user(conn, "server_u")
                self.assertEqual((day7_u["upload_bytes"], day7_u["download_bytes"]), (0, 0))
                self.assertEqual(day7_u["traffic_cycle_start"], "2027-01-07")
                # Counter baselines preserved for personal reset
                self.assertEqual((day7_u["last_upload_counter"], day7_u["last_download_counter"]), (333, 444))
                # Other user and server totals are untouched
                self.assertEqual((server_u["upload_bytes"], server_u["download_bytes"]), (2 * db.GIB, 3 * db.GIB))
                self.assertEqual(policy.server_cycle_usage(conn), (7 * db.GIB, 9 * db.GIB))

    def test_final_expiry_month_skips_reset(self) -> None:
        with mock.patch.object(policy, "now_cn", return_value=self._now_at(2026, 12, 26)):
            with contextlib.closing(db.connect()) as conn:
                self._add_user(conn, "admin", "0")
                self._add_user(conn, "monthly_u", "100", expires_at="2027-01-07")
                conn.execute(
                    "UPDATE users SET upload_bytes=?, download_bytes=? WHERE username='monthly_u'",
                    (40 * db.GIB, 50 * db.GIB),
                )
                conn.commit()

                # On exact expiry day 2027-01-07: must NOT reset quota
                with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 7)):
                    rolled, _ = policy.rollover_monthly_usage(conn)
                    self.assertTrue(rolled)  # admin rolled on 2027-01-01
                    u = db.get_user(conn, "monthly_u")
                    self.assertEqual((u["upload_bytes"], u["download_bytes"]), (40 * db.GIB, 50 * db.GIB))
                    self.assertEqual(u["enabled"], 1)

                # On 2027-01-08: still does not reset, and policy disables as expired
                with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 8)):
                    policy.rollover_monthly_usage(conn)
                    changed, _ = policy.enforce_user_policies(conn)
                    self.assertTrue(changed)
                    u = db.get_user(conn, "monthly_u")
                    self.assertEqual((u["upload_bytes"], u["download_bytes"]), (40 * db.GIB, 50 * db.GIB))
                    self.assertEqual(u["enabled"], 0)
                    self.assertEqual(u["disabled_reason"], "expired")

    def test_quota_disabled_user_recovers_on_personal_reset_day(self) -> None:
        with mock.patch.object(policy, "now_cn", return_value=self._now_at(2026, 12, 26)):
            with contextlib.closing(db.connect()) as conn:
                self._add_user(conn, "admin", "0")
                self._add_user(conn, "day7_u", "10", expires_at="2027-06-07")
                policy.set_auto_disable_over_quota(conn, True)
                conn.execute(
                    "UPDATE users SET upload_bytes=?, enabled=0, disabled_reason='quota' WHERE username='day7_u'",
                    (12 * db.GIB,),
                )
                conn.commit()

                # Server reset on 2027-01-01 must NOT re-enable day7_u
                with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 1)):
                    _, reenabled = policy.rollover_monthly_usage(conn)
                    self.assertFalse(reenabled)
                    self.assertEqual(db.get_user(conn, "day7_u")["enabled"], 0)

                # Personal reset on 2027-01-07 clears usage and re-enables day7_u
                with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 7)):
                    rolled, reenabled = policy.rollover_monthly_usage(conn)
                    self.assertTrue(rolled)
                    self.assertTrue(reenabled)
                    u = db.get_user(conn, "day7_u")
                    self.assertEqual(u["enabled"], 1)
                    self.assertEqual(u["disabled_reason"], "")
                    self.assertEqual(u["upload_bytes"], 0)

    def test_changing_expires_at_preserves_usage_and_updates_cycle_marker(self) -> None:
        with mock.patch.object(policy, "now_cn", return_value=self._now_at(2026, 12, 26)):
            with contextlib.closing(db.connect()) as conn:
                self._add_user(conn, "admin", "0")
                self._add_user(conn, "alice", "50", expires_at="")
                conn.execute(
                    "UPDATE users SET upload_bytes=?, download_bytes=? WHERE username='alice'",
                    (5 * db.GIB, 6 * db.GIB),
                )
                conn.commit()

                # Simulate admin PATCH updating expires_at -> 2027-06-07
                row = db.get_user(conn, "alice")
                new_exp = "2027-06-07"
                new_cycle = policy.user_cycle_start_for_expiry(conn, new_exp, is_admin=False)
                conn.execute(
                    "UPDATE users SET expires_at=?, traffic_cycle_start=? WHERE id=?",
                    (new_exp, new_cycle, row["id"]),
                )
                conn.commit()

                alice = db.get_user(conn, "alice")
                self.assertEqual(alice["traffic_cycle_start"], "2026-12-07")
                self.assertEqual((alice["upload_bytes"], alice["download_bytes"]), (5 * db.GIB, 6 * db.GIB))

                # Changing to 2027-06-20 keeps usage intact and sets cycle marker to 2026-12-20
                new_cycle_20 = policy.user_cycle_start_for_expiry(conn, "2027-06-20", is_admin=False)
                conn.execute(
                    "UPDATE users SET expires_at=?, traffic_cycle_start=? WHERE id=?",
                    ("2027-06-20", new_cycle_20, row["id"]),
                )
                conn.commit()
                self.assertEqual(db.get_user(conn, "alice")["traffic_cycle_start"], "2026-12-20")

                # On 2027-01-07 (old day), must NOT reset because day is now 20
                with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 7)):
                    policy.rollover_monthly_usage(conn)
                    self.assertEqual(db.get_user(conn, "alice")["upload_bytes"], 5 * db.GIB)

                # On 2027-01-20 (new day), resets cleanly
                with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 20)):
                    policy.rollover_monthly_usage(conn)
                    self.assertEqual(db.get_user(conn, "alice")["upload_bytes"], 0)
                    self.assertEqual(db.get_user(conn, "alice")["traffic_cycle_start"], "2027-01-20")

    def test_set_billing_reset_day_aligns_server_following_users(self) -> None:
        with mock.patch.object(policy, "now_cn", return_value=self._now_at(2026, 12, 26)):
            with contextlib.closing(db.connect()) as conn:
                self._add_user(conn, "admin", "0")
                self._add_user(conn, "server_u", "50", expires_at="")
                self._add_user(conn, "day7_u", "50", expires_at="2027-06-07")
                conn.execute("UPDATE users SET upload_bytes=?", (10 * db.GIB,))
                conn.commit()

                policy.set_billing_reset_day(conn, 20)
                rolled, _ = policy.rollover_monthly_usage(conn)
                self.assertFalse(rolled)
                self.assertEqual(db.get_user(conn, "admin")["traffic_cycle_start"], "2026-12-20")
                self.assertEqual(db.get_user(conn, "server_u")["traffic_cycle_start"], "2026-12-20")
                self.assertEqual(db.get_user(conn, "day7_u")["traffic_cycle_start"], "2026-12-07")
                self.assertEqual(db.get_user(conn, "server_u")["upload_bytes"], 10 * db.GIB)
                self.assertEqual(db.get_user(conn, "day7_u")["upload_bytes"], 10 * db.GIB)

    def test_short_month_clamping_for_user_reset_day(self) -> None:
        with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 31)):
            with contextlib.closing(db.connect()) as conn:
                self._add_user(conn, "admin", "0")
                self._add_user(conn, "eom_u", "50", expires_at="2027-05-31")
                conn.execute(
                    "UPDATE users SET upload_bytes=? WHERE username='eom_u'",
                    (8 * db.GIB,),
                )
                conn.commit()
                self.assertEqual(db.get_user(conn, "eom_u")["traffic_cycle_start"], "2027-01-31")

                # Non-leap Feb 2027 clamps 31 -> 28
                with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 2, 28)):
                    policy.rollover_monthly_usage(conn)
                    u = db.get_user(conn, "eom_u")
                    self.assertEqual(u["upload_bytes"], 0)
                    self.assertEqual(u["traffic_cycle_start"], "2027-02-28")

                # Final expiry day 2027-05-31 does NOT reset
                conn.execute(
                    "UPDATE users SET upload_bytes=?, traffic_cycle_start='2027-04-30' WHERE username='eom_u'",
                    (9 * db.GIB,),
                )
                conn.commit()
                with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 5, 31)):
                    policy.rollover_monthly_usage(conn)
                    self.assertEqual(db.get_user(conn, "eom_u")["upload_bytes"], 9 * db.GIB)

    def test_collect_usage_accumulates_independent_server_totals_and_userinfo(self) -> None:
        with mock.patch.object(policy, "now_cn", return_value=self._now_at(2026, 12, 26)):
            with contextlib.closing(db.connect()) as conn:
                self._add_user(conn, "admin", "0")
                self._add_user(conn, "day7_u", "50", expires_at="2027-06-07")
                u = db.get_user(conn, "day7_u")
                fake_counters = {u["id"]: {"up": 1000, "down": 2000}}
                with mock.patch.object(netops, "read_counters", return_value=(fake_counters, set())):
                    monitor.collect_usage(conn, render=False, enforce_policy=False)

                self.assertEqual(policy.server_cycle_usage(conn), (1000, 2000))

                # Advance to 2027-01-07 and roll over day7_u only
                conn.execute(
                    "UPDATE meta SET value='2027-01-01' WHERE key=?",
                    (policy.TRAFFIC_MONTH_META_KEY,),
                )
                conn.commit()
                with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 7)):
                    policy.rollover_monthly_usage(conn)

                self.assertEqual(db.get_user(conn, "day7_u")["upload_bytes"], 0)
                # Server totals and admin Subscription-Userinfo remain (1000, 2000)
                self.assertEqual(policy.server_cycle_usage(conn), (1000, 2000))
                admin = db.get_user(conn, "admin")
                everyone = db.all_users(conn)
                header = clash.subscription_userinfo_header(
                    admin, everyone, policy.server_monthly_quota(conn), server_usage=policy.server_cycle_usage(conn)
                )
                self.assertIn("upload=1000; download=2000;", header)

                payload = monitor.web_users_payload(conn, admin)
                self.assertEqual(payload["totals"]["upload_bytes"], 1000)
                self.assertEqual(payload["totals"]["download_bytes"], 2000)
                self.assertEqual(payload["totals"]["used_bytes"], 3000)

    def test_migration_backfills_server_cycle_usage_from_daily_usage_or_users(self) -> None:
        with mock.patch.object(policy, "now_cn", return_value=self._now_at(2026, 12, 26)):
            with contextlib.closing(db.connect()) as conn:
                self._add_user(conn, "admin", "0")
                self._add_user(conn, "day7_u", "50", expires_at="2027-06-07")
                u = db.get_user(conn, "day7_u")
                conn.execute(
                    "UPDATE users SET upload_bytes=500, download_bytes=600, traffic_cycle_start='' WHERE id=?",
                    (u["id"],),
                )
                conn.execute(
                    "INSERT INTO daily_usage(day, user_id, upload_bytes, download_bytes) VALUES ('2026-12-10', ?, 200, 300)",
                    (u["id"],),
                )
                conn.execute(
                    "DELETE FROM meta WHERE key IN (?, ?)",
                    (policy.SERVER_CYCLE_UPLOAD_META_KEY, policy.SERVER_CYCLE_DOWNLOAD_META_KEY),
                )
                conn.commit()

            # Re-open DB to trigger migration
            with contextlib.closing(db.connect()) as conn:
                self.assertEqual(policy.server_cycle_usage(conn), (200, 300))
                self.assertEqual(db.get_user(conn, "day7_u")["traffic_cycle_start"], "2026-12-07")
                # Usage must NOT be zeroed during migration
                self.assertEqual(db.get_user(conn, "day7_u")["upload_bytes"], 500)

            # Fallback to users sum when daily_usage has no rows in current cycle
            with contextlib.closing(db.connect()) as conn:
                conn.execute("DELETE FROM daily_usage")
                conn.execute(
                    "DELETE FROM meta WHERE key IN (?, ?)",
                    (policy.SERVER_CYCLE_UPLOAD_META_KEY, policy.SERVER_CYCLE_DOWNLOAD_META_KEY),
                )
                conn.commit()

            with contextlib.closing(db.connect()) as conn:
                self.assertEqual(policy.server_cycle_usage(conn), (500, 600))

    def test_user_cycle_info_variants(self) -> None:
        with mock.patch.object(policy, "now_cn", return_value=self._now_at(2026, 12, 26)):
            with contextlib.closing(db.connect()) as conn:
                self._add_user(conn, "admin", "0")
                self._add_user(conn, "srv_u", "50", expires_at="")
                self._add_user(conn, "multi_u", "50", expires_at="2027-06-07")
                self._add_user(conn, "final_u", "50", expires_at="2027-01-07")

                admin_info = policy.user_cycle_info(conn, db.get_user(conn, "admin"))
                srv_info = policy.user_cycle_info(conn, db.get_user(conn, "srv_u"))
                multi_info = policy.user_cycle_info(conn, db.get_user(conn, "multi_u"))
                final_info = policy.user_cycle_info(conn, db.get_user(conn, "final_u"))

                self.assertEqual(admin_info["reset_source"], "server")
                self.assertEqual(admin_info["next_reset_date"], "2027-01-01")
                self.assertEqual(srv_info["reset_source"], "server")
                self.assertEqual(srv_info["next_reset_date"], "2027-01-01")
                self.assertEqual(multi_info["reset_source"], "expires_at")
                self.assertEqual(multi_info["next_reset_date"], "2027-01-07")
                self.assertEqual(final_info["reset_source"], "expiry_only")
                self.assertEqual(final_info["next_reset_date"], "")

                payload = monitor.web_users_payload(conn, db.get_user(conn, "admin"))
                by_name = {u["username"]: u for u in payload["users"]}
                self.assertEqual(by_name["multi_u"]["reset_source"], "expires_at")
                self.assertEqual(by_name["multi_u"]["next_reset_date"], "2027-01-07")
                self.assertEqual(by_name["final_u"]["reset_source"], "expiry_only")
                self.assertEqual(by_name["final_u"]["next_reset_date"], "")

    def test_sync_counter_rules_flushes_pending_deltas_before_reset(self) -> None:
        with mock.patch.object(policy, "now_cn", return_value=self._now_at(2026, 12, 26)):
            with contextlib.closing(db.connect()) as conn:
                self._add_user(conn, "admin", "0")
                self._add_user(conn, "alice", "50", expires_at="2027-06-07")
                alice = db.get_user(conn, "alice")
                conn.execute(
                    "UPDATE users SET upload_bytes=100, download_bytes=200, "
                    "last_upload_counter=10, last_download_counter=20 WHERE id=?",
                    (alice["id"],),
                )
                policy.set_server_cycle_usage(conn, 100, 200)
                conn.commit()

                fake_counters = {alice["id"]: {"up": 510, "down": 1020}}
                with mock.patch.object(netops, "read_counters", return_value=(fake_counters, set())):
                    netops.sync_counter_rules(conn)

                refreshed = db.get_user(conn, "alice")
                # Pending deltas (500 up, 1000 down) persisted before counter baselines zeroed
                self.assertEqual(refreshed["upload_bytes"], 600)
                self.assertEqual(refreshed["download_bytes"], 1200)
                self.assertEqual((refreshed["last_upload_counter"], refreshed["last_download_counter"]), (0, 0))
                self.assertEqual(policy.server_cycle_usage(conn), (600, 1200))

    def test_expired_user_renewal_resets_usage_via_web_patch(self) -> None:
        import threading
        import urllib.request

        server = web.create_web_server(port=0, host="127.0.0.1")
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            with mock.patch.object(policy, "now_cn", return_value=self._now_at(2027, 1, 8)):
                with contextlib.closing(db.connect()) as conn:
                    self._add_user(conn, "admin", "0")
                    self._add_user(conn, "active_u", "100", expires_at="2027-06-07")
                    self._add_user(conn, "expired_u", "100", expires_at="2027-01-07")
                    conn.execute(
                        "UPDATE users SET upload_bytes=?, download_bytes=? WHERE username IN ('active_u', 'expired_u')",
                        (10 * db.GIB, 20 * db.GIB),
                    )
                    conn.commit()

                def _patch(username: str, body: dict) -> dict:
                    req = urllib.request.Request(
                        f"http://127.0.0.1:{port}/admin/api/users/{username}/profile",
                        data=json.dumps(body).encode("utf-8"),
                        headers={"Content-Type": "application/json", "X-SB-Admin": "1"},
                        method="PATCH",
                    )
                    with urllib.request.urlopen(req, timeout=5) as resp:
                        return json.loads(resp.read().decode("utf-8"))

                # Non-expired user changing expiry keeps usage
                res1 = _patch("active_u", {"expires_at": "2027-06-20"})
                self.assertTrue(res1["ok"])
                # Expired user renewing to future date resets usage and re-enables
                res2 = _patch("expired_u", {"expires_at": "2027-02-07"})
                self.assertTrue(res2["ok"])

                with contextlib.closing(db.connect()) as conn:
                    active_u = db.get_user(conn, "active_u")
                    expired_u = db.get_user(conn, "expired_u")
                    self.assertEqual((active_u["upload_bytes"], active_u["download_bytes"]), (10 * db.GIB, 20 * db.GIB))
                    self.assertEqual(active_u["traffic_cycle_start"], "2026-12-20")
                    self.assertEqual((expired_u["upload_bytes"], expired_u["download_bytes"]), (0, 0))
                    self.assertEqual(expired_u["traffic_cycle_start"], "2027-01-07")
                    self.assertEqual(expired_u["enabled"], 1)
                    self.assertEqual(expired_u["disabled_reason"], "")
        finally:
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    unittest.main()
