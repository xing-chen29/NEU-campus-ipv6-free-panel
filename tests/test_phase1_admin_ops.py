#!/usr/bin/env python3
"""Unit tests for Phase 1 admin terminal menu, sysops extensions, CLI --json, and Clash card polish."""

from __future__ import annotations

import argparse
import ast
import contextlib
import io
import json
from pathlib import Path
import tarfile
import tempfile
import unittest
from unittest import mock

from panel import _runtime, clash, cli, db, menu, netops, policy, sysops, tui

PROJECT_ROOT = Path(__file__).resolve().parent.parent


class TestPhase1AdminOps(unittest.TestCase):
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

    def test_python38_ast_new_modules(self) -> None:
        for name in ("tui.py", "menu.py", "sysops.py", "cli.py", "clash.py"):
            path = PROJECT_ROOT / "panel" / name
            ast.parse(path.read_text(encoding="utf-8"), filename=str(path), feature_version=(3, 8))

    def test_sysops_health_backup_and_rollback(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            with contextlib.redirect_stdout(io.StringIO()):
                cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            report = sysops.run_health_check(conn)
            self.assertTrue(report["ok"])
            self.assertEqual(report["passed"], report["total"])

            # Service validation
            with self.assertRaises(db.ManagerError):
                sysops.service_status("unknown.service")
            with self.assertRaises(db.ManagerError):
                sysops.service_action("sing-box.service", "destroy")
            self.assertTrue(sysops.service_action("sing-box", "restart")["ok"])
            self.assertIn("dry-run", sysops.read_service_logs("sb-user-web", 20))
            self.assertEqual(sysops.schedule_safe_reload()["method"], "dry-run")

            # Backup archive contains users.db and conf
            bak_res = sysops.export_backup_archive(self.root / "out.tar.gz")
            self.assertTrue(bak_res["ok"])
            with tarfile.open(bak_res["path"], "r:gz") as tf:
                names = set(tf.getnames())
            self.assertIn("users.db", names)
            self.assertIn("conf/12_hysteria2_inbounds.json", names)

            # sing-box backup and rollback
            db.SING_BOX.write_bytes(b"fake-bin-v1")
            bak_file = sysops.backup_sing_box_binary()
            self.assertTrue(bak_file.is_file())
            db.SING_BOX.write_bytes(b"fake-bin-v2")
            rb = sysops.rollback_sing_box_binary()
            self.assertTrue(rb["ok"])
            self.assertEqual(db.SING_BOX.read_bytes(), b"fake-bin-v1")

    def test_all_runtime_rt_attrs_exported(self) -> None:
        missing = []
        for path in sorted((PROJECT_ROOT / "panel").glob("*.py")):
            tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
            for node in ast.walk(tree):
                if isinstance(node, ast.Attribute) and isinstance(node.value, ast.Name) and node.value.id == "rt":
                    try:
                        _runtime.resolve(node.attr)
                    except AttributeError:
                        missing.append((path.name, node.lineno, node.attr))
        self.assertEqual(missing, [], f"Unexported rt.* attributes: {missing}")

    def test_check_iptables_order_non_dry_run(self) -> None:
        orig_dry = db.DRY_RUN
        orig_exists = db.command_exists
        orig_run = db.run
        try:
            db.DRY_RUN = False
            db.command_exists = lambda name: name == "iptables"
            _runtime.register_module("db", db, ["DRY_RUN", "command_exists", "run"])

            db.run = lambda *a, **kw: type("R", (), {"returncode": 0, "stdout": "-A INPUT -j SBU_IN\n-A INPUT -j SB_USER_ALLOW\n", "stderr": ""})()
            ok_res = sysops._check_iptables_order("iptables")
            self.assertTrue(ok_res["ok"])
            self.assertEqual(ok_res["status"], "ok")

            db.run = lambda *a, **kw: type("R", (), {"returncode": 0, "stdout": "-A INPUT -j SB_USER_ALLOW\n-A INPUT -j SBU_IN\n", "stderr": ""})()
            bad_res = sysops._check_iptables_order("iptables")
            self.assertFalse(bad_res["ok"])
            self.assertEqual(bad_res["status"], "bad_order")
        finally:
            db.DRY_RUN = orig_dry
            db.command_exists = orig_exists
            db.run = orig_run
            _runtime.register_module("db", db, ["DRY_RUN", "command_exists", "run"])

    def test_tui_alignment_and_menu_dashboard(self) -> None:
        self.assertEqual(tui.display_width("中文AB"), 6)
        self.assertEqual(tui.display_width(tui.pad_cell("你好", 8)), 8)
        table = tui.draw_table(["列A", "列B"], [["值1", "100"], ["abcdef", "20"]])
        self.assertIn("列A", table)
        self.assertIn("abcdef", table)

        with contextlib.closing(db.connect()) as conn:
            with contextlib.redirect_stdout(io.StringIO()):
                cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            dash = menu.render_dashboard_text(conn)
            self.assertIn("管理员终端控制台", dash)
            self.assertIn("用户统计：共1人", dash)
            buf = io.StringIO()
            with mock.patch("builtins.input", return_value="0"), contextlib.redirect_stdout(buf):
                menu.cmd_menu(conn, argparse.Namespace())
            self.assertIn("1. 用户与配额管理", buf.getvalue())

    def test_cli_json_outputs(self) -> None:
        parser = cli.build_parser()
        self.assertEqual(parser.parse_args(["menu"]).command, "menu")
        self.assertTrue(parser.parse_args(["list", "--json"]).json)
        self.assertTrue(parser.parse_args(["show", "admin", "--json"]).json)
        self.assertTrue(parser.parse_args(["health", "--json"]).json)
        self.assertTrue(parser.parse_args(["backup", "--json"]).json)

        with contextlib.closing(db.connect()) as conn:
            with contextlib.redirect_stdout(io.StringIO()):
                cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                cli.cmd_list(conn, argparse.Namespace(json=True))
            list_data = json.loads(buf.getvalue())
            self.assertEqual(list_data["totals"]["user_count"], 1)

            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                cli.cmd_show(conn, argparse.Namespace(username="admin", json=True))
            show_data = json.loads(buf.getvalue())
            self.assertEqual(show_data["username"], "admin")
            self.assertIn("password", show_data)

            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                cli.cmd_health(conn, argparse.Namespace(json=True))
            health_data = json.loads(buf.getvalue())
            self.assertTrue(health_data["ok"])

            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                cli.cmd_backup(conn, argparse.Namespace(out=str(self.root / "b.tar.gz"), json=True))
            bak_data = json.loads(buf.getvalue())
            self.assertTrue(bak_data["ok"])

    def test_clash_status_cards_polish_and_admin_privacy(self) -> None:
        with contextlib.closing(db.connect()) as conn:
            with contextlib.redirect_stdout(io.StringIO()):
                cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
                cli.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="50"))
            policy.set_night_free_enabled(conn, True)
            admin = db.get_user(conn, "admin")
            alice = db.get_user(conn, "alice")

            # First sample establishes baseline; second sample records live dual-stack delta.
            netops.update_access_stacks(
                {int(admin["id"]): {"v4": 0, "v6": 0}},
                [int(admin["id"])],
            )
            netops.update_access_stacks(
                {int(admin["id"]): {"v4": 2048, "v6": 4096}},
                [int(admin["id"])],
            )
            admin_campus_items = clash.build_personal_status_items(conn, admin, "campus")
            admin_normal_items = clash.build_personal_status_items(conn, admin, "normal")
            alice_campus_items = clash.build_personal_status_items(conn, alice, "campus")
            alice_normal_items = clash.build_personal_status_items(conn, alice, "normal")

            self.assertIn("📡 当前接入: 双栈", admin_campus_items)
            self.assertIn("🌐 订阅模式: 校园免流", admin_campus_items)
            self.assertIn("🌐 订阅模式: 科学上网", admin_normal_items)
            self.assertFalse(any("警告" in s for s in admin_campus_items))
            self.assertFalse(any("有效期" in s for s in admin_campus_items))
            self.assertFalse(any("本月已用" in s for s in admin_campus_items))
            self.assertTrue(any("月池重置:" in s for s in admin_campus_items))
            self.assertTrue(any("00:02-04:55" in s for s in admin_campus_items))
            self.assertFalse(any("夜间直连" in s for s in admin_normal_items))

            # Non-admin privacy & campus night-free / normal idle
            self.assertFalse(any("全服" in s for s in alice_campus_items))
            self.assertFalse(any("月池重置:" in s for s in alice_campus_items))
            self.assertFalse(any("月池重置:" in s for s in alice_normal_items))
            self.assertTrue(any("00:02-04:55" in s for s in alice_campus_items))
            self.assertIn("📡 当前接入: 待连接", alice_normal_items)

            # Traffic group uses compact format & separates admin vs regular user
            everyone = db.all_users(conn)
            quota = policy.server_monthly_quota(conn)
            self.assertTrue(clash.subscription_summary_proxy_name(admin, everyone, quota).startswith("🌐 全服: "))
            self.assertTrue(clash.usage_proxy_name(admin, quota, quota).startswith("👑 admin: "))
            self.assertIn("👤 alice: 0.0G / 50G", clash.usage_proxy_name(alice, quota, quota))

    def test_sb_shortcut_launches_menu(self) -> None:
        txt = (PROJECT_ROOT / "install" / "03_panel.sh").read_text(encoding="utf-8")
        self.assertIn("exec /usr/bin/sb-user menu", txt)


if __name__ == "__main__":
    unittest.main()
