#!/usr/bin/env python3
"""Batch 1 unit tests for modular panel/ package and new Phase 1 capabilities."""

from __future__ import annotations

import argparse
import ast
import contextlib
import io
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import panel
from panel import _runtime, auth, clash, cli, db, monitor, netops, policy, rules, sysops, web

PROJECT_ROOT = Path(__file__).resolve().parent.parent
PANEL_DIR = PROJECT_ROOT / "panel"


class TestBatch1ModularArchitecture(unittest.TestCase):
    def test_python38_ast_compatibility_all_modules(self) -> None:
        files = [PROJECT_ROOT / "sb-user.py"] + sorted(PANEL_DIR.glob("*.py"))
        self.assertGreaterEqual(len(files), 12)
        for path in files:
            src = path.read_text(encoding="utf-8")
            ast.parse(src, filename=str(path), feature_version=(3, 8))

    def test_library_modules_have_no_print_or_input_calls(self) -> None:
        pure_modules = ("db", "policy", "rules", "clash", "netops", "monitor", "auth")
        for mod_name in pure_modules:
            path = PANEL_DIR / f"{mod_name}.py"
            tree = ast.parse(path.read_text(encoding="utf-8"))
            for node in ast.walk(tree):
                if isinstance(node, ast.Call) and isinstance(node.func, ast.Name):
                    self.assertNotIn(
                        node.func.id,
                        ("print", "input"),
                        f"panel/{mod_name}.py must not call {node.func.id}()",
                    )

    def test_direct_panel_imports(self) -> None:
        for mod in (db, policy, rules, clash, netops, monitor, sysops, auth, web, cli):
            self.assertIsNotNone(mod)
        self.assertTrue(hasattr(panel, "web"))
        self.assertTrue(hasattr(web, "CollectorThread"))


class TestBatch1Features(unittest.TestCase):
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
            "ADMIN_PAGE_PATH": db.ADMIN_PAGE_PATH,
            "DRY_RUN": db.DRY_RUN,
        }
        db.WORK_DIR = self.root
        db.CONF_DIR = self.root / "conf"
        db.SUBSCRIBE_DIR = self.root / "subscribe"
        db.USERS_DIR = self.root / "users"
        db.DB_PATH = self.root / "users.db"
        db.SING_BOX = self.root / "sing-box"
        db.WEB_DIR = self.root / "web"
        db.ADMIN_PAGE_PATH = self.root / "admin-page.html"
        db.DRY_RUN = True
        db.CONF_DIR.mkdir(parents=True, exist_ok=True)
        db.SUBSCRIBE_DIR.mkdir(parents=True, exist_ok=True)
        db.USERS_DIR.mkdir(parents=True, exist_ok=True)

        (db.CONF_DIR / "12_hysteria2_inbounds.json").write_text(
            json.dumps(
                {
                    "inbounds": [
                        {
                            "type": "hysteria2",
                            "tag": "hy2-base",
                            "listen": "127.0.0.1",
                            "listen_port": 10001,
                            "users": [{"password": "base"}],
                        }
                    ]
                }
            ),
            encoding="utf-8",
        )
        base_url = "http" + "://127.0.0.1:18443"
        (db.USERS_DIR / "subscription-base-url").write_text(
            base_url, encoding="utf-8"
        )
        (db.SUBSCRIBE_DIR / "proxies").write_text(
            "proxies:\n"
            '  - {name: "hy2-v6", type: hysteria2, server: 2001:db8::1, port: 10001, password: base}\n'
            '  - {name: "hy2-v4", type: hysteria2, server: 192.0.2.1, port: 10001, password: base}\n',
            encoding="utf-8",
        )
        (db.SUBSCRIBE_DIR / "clash-campus-free").write_text(
            "proxy-providers:\n"
            "  所有节点:\n"
            "    type: http\n"
            f"    url: {base_url}/base/proxies\n"
            "    interval: 3600\n"
            "  仅IPv6节点:\n"
            "    type: http\n"
            f"    url: {base_url}/base/proxies\n"
            "    interval: 3600\n"
            "    override:\n"
            '      additional-suffix: " |v6"\n'
            "proxies:\n"
            "proxy-groups:\n"
            "  - name: 🆓 免流节点\n"
            "    type: select\n"
            "    proxies: ['♻️ 自动选择']\n"
            "  - name: ♻️ 自动选择\n"
            "    type: url-test\n"
            "    use: ['仅IPv6节点']\n"
            "rules:\n"
            "  - MATCH,🆓 免流节点\n",
            encoding="utf-8",
        )
        netops._stack_prev_counters.clear()
        netops._stack_window.clear()
        netops._last_access_stack.clear()
        netops._last_family_counters = {}
        monitor._speed_sample = None
        monitor._cpu_sample = None
        web._active_collector = None

    def tearDown(self) -> None:
        for k, v in self.orig.items():
            setattr(db, k, v)
        _runtime._COMPAT_GLOBALS = self._orig_compat_globals
        _runtime._COMPAT_ORIGINALS.clear()
        _runtime._COMPAT_ORIGINALS.update(self._orig_compat_originals)
        netops.EXTRA_INBOUND_BUILDERS.clear()
        clash.EXTERNAL_NODE_HOOKS.clear()
        clash.EXTRA_PROXY_GROUP_HOOKS.clear()
        web._active_collector = None
        self._tmp.cleanup()

    def test_bt_block_route_generated_on_render_inbounds(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            bt_path = db.CONF_DIR / netops.BT_BLOCK_ROUTE_CONF_NAME
            self.assertTrue(bt_path.is_file())
            data = json.loads(bt_path.read_text(encoding="utf-8"))
            rules_list = data["route"]["rules"]
            self.assertIn({"protocol": "bittorrent", "action": "reject"}, rules_list)

    def test_dual_stack_firewall_custom_chain_non_destructive(self) -> None:
        cmds: list[list[str]] = []

        def fake_run(cmd, *, check=True, capture=False):
            cmds.append(list(cmd))
            if "-nL" in cmd or "-C" in cmd:
                return subprocess.CompletedProcess(cmd, 1, "", "")
            return subprocess.CompletedProcess(cmd, 0, "", "")

        db.DRY_RUN = False
        with mock.patch.object(db, "command_exists", return_value=True), mock.patch.object(
            db, "run", side_effect=fake_run
        ):
            netops.sync_firewall_allow_rules([30001, 40001], tcp_ports=[20443])

        for tool in ("iptables", "ip6tables"):
            self.assertIn([tool, "-N", netops.FIREWALL_ALLOW_CHAIN], cmds)
            self.assertIn([tool, "-I", "INPUT", "1", "-j", netops.FIREWALL_ALLOW_CHAIN], cmds)
            self.assertIn([tool, "-F", netops.FIREWALL_ALLOW_CHAIN], cmds)
            self.assertTrue(
                any(
                    c[:4] == [tool, "-A", netops.FIREWALL_ALLOW_CHAIN, "-p"]
                    and "30001" in c
                    and "udp" in c
                    for c in cmds
                )
            )
            self.assertTrue(
                any(
                    c[:4] == [tool, "-A", netops.FIREWALL_ALLOW_CHAIN, "-p"]
                    and "20443" in c
                    and "tcp" in c
                    for c in cmds
                )
            )
        self.assertFalse(
            any(c[:3] in (["iptables", "-F", "INPUT"], ["ip6tables", "-F", "INPUT"]) for c in cmds)
        )
        self.assertFalse(any(c[0] == "ufw" for c in cmds))

    def test_personal_status_group_campus_vs_normal(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            cli.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="50"))
            cli.cmd_add(conn, argparse.Namespace(username="bob", quota_gb="100"))
            alice = db.get_user(conn, "alice")
            bob = db.get_user(conn, "bob")
            conn.execute(
                "UPDATE users SET upload_bytes=?, download_bytes=?, expires_at=? WHERE id=?",
                (int(1.24 * db.GIB), int(2.34 * db.GIB), "2027-06-30", alice["id"]),
            )
            conn.execute(
                "UPDATE users SET sub_mode='normal', upload_bytes=?, download_bytes=?, expires_at=? WHERE id=?",
                (int(4.0 * db.GIB), int(6.5 * db.GIB), "2027-12-31", bob["id"]),
            )
            conn.commit()
            policy.set_night_free_enabled(conn, True)

            netops.update_access_stacks(
                {int(alice["id"]): {"v4": 0, "v6": 2048}, int(bob["id"]): {"v4": 4096, "v6": 0}},
                [int(alice["id"]), int(bob["id"])],
            )
            clash.render_subscriptions(conn)

            alice_cfg = (db.USERS_DIR / alice["token"] / "clash-campus-free").read_text(encoding="utf-8")
            bob_cfg = (db.USERS_DIR / bob["token"] / "normal").read_text(encoding="utf-8")

            # Status/traffic placeholder groups are no longer injected into rendered YAML.
            for removed_group in ("📊 本人状态", "🖥️ 管理状态", "📊 整体流量检测", "📈 流量统计"):
                self.assertNotIn(removed_group, alice_cfg)
                self.assertNotIn(removed_group, bob_cfg)
            self.assertNotIn("    type: direct", alice_cfg)
            self.assertNotIn("    type: direct", bob_cfg)
            self.assertIn("proxies: []\n", bob_cfg)

            # Campus ordering: 🆓 免流节点 -> ♻️ 自动选择 -> 💬 QQ/微信分流
            self.assertLess(alice_cfg.index("🆓 免流节点"), alice_cfg.index("♻️ 自动选择"))
            self.assertLess(alice_cfg.index("♻️ 自动选择"), alice_cfg.index("💬 QQ/微信分流"))

            # Helper function still computes accurate role/mode status items
            alice = db.get_user(conn, "alice")
            bob = db.get_user(conn, "bob")
            alice_items = clash.build_personal_status_items(conn, alice, "campus")
            bob_items = clash.build_personal_status_items(conn, bob, "normal")
            self.assertIn("📡 当前接入: 纯IPv6免流", alice_items)
            self.assertIn("📈 本月已用: 3.6G / 50G", alice_items)
            self.assertIn("📅 有效期: 2027-06-30", alice_items)
            self.assertIn("🌐 订阅模式: 科学上网", bob_items)
            self.assertIn("📡 当前接入: IPv4", bob_items)
            self.assertFalse(any("警告" in s for s in bob_items))

            netops.update_access_stacks(
                {int(alice["id"]): {"v4": 1024, "v6": 2048}},
                [int(alice["id"])],
            )
            self.assertIn("⚠️ 警告: 检测到IPv4流量!", clash.build_personal_status_items(conn, alice, "campus"))

    def test_reorder_proxy_groups_lossless_edge_cases(self) -> None:
        # Blank line inside a group must be preserved verbatim (never drop list items).
        with_blank = (
            "proxy-groups:\n"
            "  - name: 🛑 全球拦截\n"
            "    type: select\n"
            "    proxies:\n"
            "\n"
            "      - REJECT\n"
            "  - name: 🚀 节点选择\n"
            "    type: select\n"
            "    proxies: [DIRECT]\n"
            "rules:\n"
            "  - MATCH,🚀 节点选择\n"
        )
        reordered = clash.reorder_proxy_groups(with_blank, "normal")
        self.assertLess(reordered.index("🚀 节点选择"), reordered.index("🛑 全球拦截"))
        self.assertIn("      - REJECT\n", reordered)

        # Standalone comment or 2-space nested list dashes must bail out unchanged.
        with_comment = (
            "proxy-groups:\n"
            "  - name: 🛑 全球拦截\n"
            "    type: select\n"
            "    proxies: [REJECT]\n"
            "  # keep this comment\n"
            "  - name: 🚀 节点选择\n"
            "    type: select\n"
            "    proxies: [DIRECT]\n"
            "rules:\n"
            "  - MATCH,🚀 节点选择\n"
        )
        self.assertEqual(clash.reorder_proxy_groups(with_comment, "normal"), with_comment)

        two_space_list = (
            "proxy-groups:\n"
            "  - name: 🛑 全球拦截\n"
            "    type: select\n"
            "    proxies:\n"
            "  - REJECT\n"
            "  - name: 🚀 节点选择\n"
            "    type: select\n"
            "    proxies:\n"
            "  - DIRECT\n"
            "rules:\n"
            "  - MATCH,🚀 节点选择\n"
        )
        self.assertEqual(clash.reorder_proxy_groups(two_space_list, "normal"), two_space_list)

        # Inline comments after group names still sort properly.
        inline_comment = (
            'proxy-groups:\n'
            '  - name: "🛑 全球拦截" # block\n'
            '    type: select\n'
            '    proxies: [REJECT]\n'
            '  - name: 🚀 节点选择 # main\n'
            '    type: select\n'
            '    proxies: [DIRECT]\n'
            'rules:\n'
            '  - MATCH,🚀 节点选择\n'
        )
        ic_out = clash.reorder_proxy_groups(inline_comment, "normal")
        self.assertLess(ic_out.index("🚀 节点选择"), ic_out.index("🛑 全球拦截"))
        self.assertIn('# block\n', ic_out)
        self.assertIn('# main\n', ic_out)

    def test_collector_thread_memory_sample_and_graceful_flush(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            admin = db.get_user(conn, "admin")
            uid = int(admin["id"])

        def fake_read_counters():
            netops._last_family_counters = {uid: {"v4": 0, "v6": 5000}}
            return {uid: {"up": 1500, "down": 3500}}, {(uid, "up"), (uid, "down")}

        with mock.patch.object(netops, "read_counters", side_effect=fake_read_counters):
            collector = web.CollectorThread(sample_interval=0.05, flush_interval=60.0)
            collector.sample_once()
            self.assertEqual(collector.sample_count, 1)
            self.assertEqual(collector.flush_count, 0)
            stack, _ = netops.get_user_access_stack(uid)
            self.assertEqual(stack, "ipv6")
            with contextlib.closing(db.connect_readonly()) as conn:
                row = db.get_user(conn, "admin")
                self.assertEqual(row["upload_bytes"], 0)
                self.assertEqual(row["download_bytes"], 0)

            collector.stop(flush=True)
            self.assertEqual(collector.flush_count, 1)
            with contextlib.closing(db.connect_readonly()) as conn:
                row = db.get_user(conn, "admin")
                self.assertEqual(row["upload_bytes"], 1500)
                self.assertEqual(row["download_bytes"], 3500)

    def test_phase2_extension_hooks_in_netops_and_clash(self) -> None:
        def fake_inbound_hook(_conn, row):
            p = db.CONF_DIR / f"32_sbuser_{row['id']}_vless_inbounds.json"
            return [(p, {"inbounds": [{"type": "vless", "tag": "vless-test"}]}, "vless-test")]

        def fake_node_hook(_conn, _row, _sub_mode):
            return ['  - {name: "jp-relay", type: vless, server: 198.51.100.1, port: 443}']

        netops.EXTRA_INBOUND_BUILDERS.append(fake_inbound_hook)
        clash.EXTERNAL_NODE_HOOKS.append(fake_node_hook)

        with contextlib.closing(db.connect()) as conn:
            cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            admin = db.get_user(conn, "admin")
            self.assertTrue((db.CONF_DIR / f"32_sbuser_{admin['id']}_vless_inbounds.json").is_file())
            proxies_txt = (db.USERS_DIR / admin["token"] / "proxies").read_text(encoding="utf-8")
            self.assertIn("jp-relay", proxies_txt)

    def test_firewall_allow_chain_lifecycle_no_ufw_or_firewall_cmd(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            cli.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="50"))
            admin = db.get_user(conn, "admin")
            alice = db.get_user(conn, "alice")
            expected_ports = [int(admin["port"]), int(alice["port"])]

        def run_phase(action):
            cmds: list[list[str]] = []

            def fake_run(cmd, *, check=True, capture=False):
                cmds.append(list(cmd))
                if cmd[0] in ("iptables", "ip6tables") and ("-nL" in cmd or "-C" in cmd):
                    return subprocess.CompletedProcess(cmd, 1, "", "")
                return subprocess.CompletedProcess(cmd, 0, "", "")

            def fake_exists(name: str) -> bool:
                return name not in ("tc", "ip")

            db.DRY_RUN = False
            with mock.patch.object(db, "command_exists", side_effect=fake_exists), mock.patch.object(
                db, "run", side_effect=fake_run
            ):
                action()
            self.assertFalse(
                any(c[0] in ("ufw", "firewall-cmd") for c in cmds),
                f"Legacy firewall tool invoked: {cmds}",
            )
            return cmds

        with contextlib.closing(db.connect()) as conn:
            # 1. apply_runtime() -> sync_firewall_allow_rules
            with mock.patch.object(
                netops, "sync_firewall_allow_rules", wraps=netops.sync_firewall_allow_rules
            ) as sync_spy:
                cmds_apply = run_phase(lambda: sysops.apply_runtime(conn))
                sync_spy.assert_called_once()
            for port in expected_ports:
                self.assertTrue(
                    any(
                        c[:4] == ["iptables", "-A", netops.FIREWALL_ALLOW_CHAIN, "-p"]
                        and str(port) in c
                        for c in cmds_apply
                    )
                )

            # 2. cmd_init() -> sync_firewall_allow_rules
            with mock.patch.object(
                netops, "sync_firewall_allow_rules", wraps=netops.sync_firewall_allow_rules
            ) as sync_spy:
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    cmds_init = run_phase(lambda: cli.cmd_init(conn, argparse.Namespace()))
                sync_spy.assert_called_once()
            self.assertTrue(any(netops.FIREWALL_ALLOW_CHAIN in c for c in cmds_init))

            # 3. collect_usage() reboot recovery -> sync_firewall_allow_rules
            with mock.patch.object(
                netops, "sync_firewall_allow_rules", wraps=netops.sync_firewall_allow_rules
            ) as sync_spy:
                cmds_collect = run_phase(lambda: monitor.collect_usage(conn))
                sync_spy.assert_called_once()
            self.assertTrue(any(netops.FIREWALL_ALLOW_CHAIN in c for c in cmds_collect))

            # 4. cmd_cleanup() -> remove_firewall_allow_rules
            with mock.patch.object(
                netops, "remove_firewall_allow_rules", wraps=netops.remove_firewall_allow_rules
            ) as rm_spy:
                cmds_cleanup = run_phase(lambda: cli.cmd_cleanup(conn, argparse.Namespace()))
                rm_spy.assert_called_once()
            for tool in ("iptables", "ip6tables"):
                self.assertIn([tool, "-F", netops.FIREWALL_ALLOW_CHAIN], cmds_cleanup)
                self.assertIn([tool, "-X", netops.FIREWALL_ALLOW_CHAIN], cmds_cleanup)

        # 5. firewall_backend/open/close use iptables + SB_USER_ALLOW only
        self.assertEqual(netops.firewall_backend(), "iptables")
        cmds_single = run_phase(lambda: (netops.firewall_open(31234), netops.firewall_close(31234)))
        self.assertTrue(any("31234" in c and netops.FIREWALL_ALLOW_CHAIN in c for c in cmds_single))

    def test_sbu_in_precedes_sb_user_allow_in_input_chain(self) -> None:
        cmds: list[list[str]] = []

        def fake_run_hooked(cmd, *, check=True, capture=False):
            cmds.append(list(cmd))
            if cmd[1:4] == ["-C", "INPUT", "-j"] and cmd[4] == netops.COUNTER_IN:
                return subprocess.CompletedProcess(cmd, 0, "", "")
            if "-nL" in cmd or "-C" in cmd:
                return subprocess.CompletedProcess(cmd, 1, "", "")
            return subprocess.CompletedProcess(cmd, 0, "", "")

        db.DRY_RUN = False
        with mock.patch.object(db, "command_exists", return_value=True), mock.patch.object(
            db, "run", side_effect=fake_run_hooked
        ):
            netops.ensure_firewall_allow_chain("iptables")
        self.assertIn(["iptables", "-I", "INPUT", "2", "-j", netops.FIREWALL_ALLOW_CHAIN], cmds)

        # When SB_USER_ALLOW precedes SBU_IN in INPUT, sync_counter_rules re-inserts SBU_IN at INPUT 1
        db.DRY_RUN = True
        with contextlib.closing(db.connect()) as conn:
            cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sync_cmds: list[list[str]] = []

            def fake_run_reorder(cmd, *, check=True, capture=False):
                sync_cmds.append(list(cmd))
                if cmd[1:3] == ["-S", "INPUT"]:
                    return subprocess.CompletedProcess(
                        cmd,
                        0,
                        "-P INPUT ACCEPT\n"
                        f"-A INPUT -j {netops.FIREWALL_ALLOW_CHAIN}\n"
                        f"-A INPUT -j {netops.COUNTER_IN}\n",
                        "",
                    )
                if cmd[1:4] == ["-C", "INPUT", "-j"]:
                    return subprocess.CompletedProcess(cmd, 0, "", "")
                if "-nL" in cmd:
                    return subprocess.CompletedProcess(cmd, 0, "", "")
                return subprocess.CompletedProcess(cmd, 0, "", "")

            db.DRY_RUN = False
            with mock.patch.object(db, "command_exists", return_value=True), mock.patch.object(
                db, "run", side_effect=fake_run_reorder
            ):
                netops.sync_counter_rules(conn)

            for tool in ("iptables", "ip6tables"):
                self.assertIn([tool, "-D", "INPUT", "-j", netops.COUNTER_IN], sync_cmds)
                self.assertIn([tool, "-I", "INPUT", "1", "-j", netops.COUNTER_IN], sync_cmds)

    def test_reload_sing_box_requires_systemctl_and_never_calls_rc_service(self) -> None:
        cmds: list[list[str]] = []

        def fake_run(cmd, *, check=True, capture=False):
            cmds.append(list(cmd))
            if cmd == ["systemctl", "reload", "sing-box"]:
                return subprocess.CompletedProcess(cmd, 1, "", "reload unsupported")
            return subprocess.CompletedProcess(cmd, 0, "", "")

        db.DRY_RUN = False
        # Missing systemctl raises ManagerError and never calls rc-service
        with mock.patch.object(
            db, "command_exists", side_effect=lambda name: name == "rc-service"
        ), mock.patch.object(db, "run", side_effect=fake_run):
            with self.assertRaises(db.ManagerError):
                sysops.reload_sing_box()
        self.assertEqual(cmds, [])

        # Present systemctl tries reload then restart, never rc-service
        with mock.patch.object(db, "command_exists", return_value=True), mock.patch.object(
            db, "run", side_effect=fake_run
        ):
            sysops.reload_sing_box()
        self.assertEqual(
            cmds,
            [
                ["systemctl", "reload", "sing-box"],
                ["systemctl", "restart", "sing-box"],
            ],
        )
        self.assertFalse(any(c[0] == "rc-service" for c in cmds))

    def test_cmd_cleanup_skips_policy_enforcement_and_never_restarts_sing_box(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            cli.cmd_add(conn, argparse.Namespace(username="expired_u", quota_gb="50"))
            conn.execute(
                "UPDATE users SET expires_at='2020-01-01', enabled=1 WHERE username='expired_u'"
            )
            conn.commit()

            db.DRY_RUN = False
            with mock.patch.object(netops, "read_counters", return_value=({}, set())), mock.patch.object(
                sysops, "apply_runtime"
            ) as apply_mock, mock.patch.object(
                sysops, "reload_sing_box"
            ) as reload_mock, mock.patch.object(
                netops, "sync_firewall_allow_rules"
            ) as sync_fw_mock, mock.patch.object(
                netops, "sync_counter_rules"
            ) as sync_cnt_mock, mock.patch.object(
                netops, "remove_firewall_allow_rules"
            ) as rm_fw_mock, mock.patch.object(
                netops, "remove_counter_rules"
            ) as rm_cnt_mock, mock.patch.object(
                netops, "remove_tuic_tc_limits"
            ) as rm_tc_mock:
                cli.cmd_cleanup(conn, argparse.Namespace())

            apply_mock.assert_not_called()
            reload_mock.assert_not_called()
            sync_fw_mock.assert_not_called()
            sync_cnt_mock.assert_not_called()
            rm_fw_mock.assert_called_once()
            rm_cnt_mock.assert_called_once()
            rm_tc_mock.assert_called_once()


if __name__ == "__main__":
    unittest.main()
