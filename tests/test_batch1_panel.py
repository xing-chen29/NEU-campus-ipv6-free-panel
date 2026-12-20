#!/usr/bin/env python3
"""Batch 1 unit tests for modular panel/ package and new Phase 1 capabilities."""

from __future__ import annotations

import argparse
import ast
import contextlib
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import panel
from panel import auth, clash, cli, db, monitor, netops, policy, rules, sysops, web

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
        self.orig = {
            "WORK_DIR": db.WORK_DIR,
            "CONF_DIR": db.CONF_DIR,
            "SUBSCRIBE_DIR": db.SUBSCRIBE_DIR,
            "USERS_DIR": db.USERS_DIR,
            "DB_PATH": db.DB_PATH,
            "DRY_RUN": db.DRY_RUN,
        }
        db.WORK_DIR = self.root
        db.CONF_DIR = self.root / "conf"
        db.SUBSCRIBE_DIR = self.root / "subscribe"
        db.USERS_DIR = self.root / "users"
        db.DB_PATH = self.root / "users.db"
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

    def tearDown(self) -> None:
        for k, v in self.orig.items():
            setattr(db, k, v)
        netops.EXTRA_INBOUND_BUILDERS.clear()
        clash.EXTERNAL_NODE_HOOKS.clear()
        clash.EXTRA_PROXY_GROUP_HOOKS.clear()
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
            bob_cfg = (db.USERS_DIR / bob["token"] / "clash-campus-free").read_text(encoding="utf-8")

            self.assertIn('name: "📊 本人状态"', alice_cfg)
            self.assertIn("server: 127.0.0.1\n    port: 1", alice_cfg)
            self.assertIn("📡 当前接入: 纯IPv6免流 (安全)", alice_cfg)
            self.assertIn("🌙 夜间直连:", alice_cfg)
            self.assertIn("📈 本月已用: 3.6 GB / 50.0 GB", alice_cfg)
            self.assertIn("📅 有效期: 2027-06-30", alice_cfg)

            self.assertIn('name: "📊 本人状态"', bob_cfg)
            self.assertIn("🌐 当前模式: 科学上网 (双栈择优)", bob_cfg)
            self.assertIn("📡 当前接入: IPv4", bob_cfg)
            self.assertNotIn("⚠️ 警告: 检测到IPv4流量!", bob_cfg)
            self.assertNotIn("夜间直连", bob_cfg)
            self.assertIn("📈 本月已用: 10.5 GB / 100.0 GB", bob_cfg)
            self.assertIn("📅 有效期: 2027-12-31", bob_cfg)

            netops.update_access_stacks(
                {int(alice["id"]): {"v4": 1024, "v6": 2048}},
                [int(alice["id"])],
            )
            clash.render_subscriptions(conn)
            alice_leak_cfg = (db.USERS_DIR / alice["token"] / "clash-campus-free").read_text(encoding="utf-8")
            self.assertIn("⚠️ 警告: 检测到IPv4流量!", alice_leak_cfg)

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


if __name__ == "__main__":
    unittest.main()
