import argparse
import base64
import contextlib
import datetime as dt
import importlib.util
import json
import os
import re
import sqlite3
import subprocess
import tempfile
import threading
import unittest
import unittest.mock
import urllib.error
import urllib.request
from pathlib import Path


SCRIPT = Path(__file__).with_name("sb-user.py")
SPEC = importlib.util.spec_from_file_location("sb_user", SCRIPT)
sb_user = importlib.util.module_from_spec(SPEC)
assert SPEC.loader
SPEC.loader.exec_module(sb_user)


class MultiUserManagerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        root = Path(self.temp.name)
        sb_user.WORK_DIR = root
        sb_user.CONF_DIR = root / "conf"
        sb_user.SUBSCRIBE_DIR = root / "subscribe"
        sb_user.USERS_DIR = root / "users"
        sb_user.DB_PATH = root / "users.db"
        sb_user.SING_BOX = root / "sing-box"
        sb_user.ADMIN_PAGE_PATH = root / "admin-page.html"
        sb_user.DRY_RUN = True
        sb_user._speed_sample = None
        sb_user.CONF_DIR.mkdir()
        sb_user.SUBSCRIBE_DIR.mkdir()
        base = {
            "inbounds": [{
                "type": "hysteria2",
                "tag": "base hysteria2",
                "listen": "::",
                "listen_port": 11451,
                "users": [{"password": "base-password"}],
                "ignore_client_bandwidth": False,
                "tls": {
                    "enabled": True,
                    "certificate_path": str(root / "cert.pem"),
                    "key_path": str(root / "private.key"),
                },
            }]
        }
        (sb_user.CONF_DIR / "12_hysteria2_inbounds.json").write_text(json.dumps(base), encoding="utf-8")
        tuic_base = {
            "inbounds": [{
                "type": "tuic",
                "tag": "base tuic",
                "listen": "::",
                "listen_port": 11452,
                "users": [{"uuid": "00000000-0000-4000-8000-000000000001", "password": "base-password"}],
                "congestion_control": "bbr",
                "zero_rtt_handshake": False,
                "tls": {
                    "enabled": True,
                    "certificate_path": str(root / "cert.pem"),
                    "key_path": str(root / "private.key"),
                },
            }]
        }
        (sb_user.CONF_DIR / "13_tuic_inbounds.json").write_text(json.dumps(tuic_base), encoding="utf-8")
        (sb_user.SUBSCRIBE_DIR / "proxies").write_text(
            'proxies:\n'
            '  - {name: "base hysteria2 [2001:db8::1]", type: hysteria2, server: 2001:db8::1, port: 11451, up: "200 Mbps", down: "1000 Mbps", password: base-password, sni: example.com, skip-cert-verify: false, fingerprint: AA:BB}\n'
            '  - {name: "base tuic [2001:db8::1]", type: tuic, server: 2001:db8::1, port: 11452, uuid: 00000000-0000-4000-8000-000000000001, password: base-password, alpn: [h3], udp-relay-mode: native, congestion-controller: bbr, sni: example.com, skip-cert-verify: false, fingerprint: AA:BB}\n',
            encoding="utf-8",
        )
        template = """mixed-port: 7890
proxy-providers:
  所有节点:
    type: http
    url: http://192.0.2.1:8080/old-token/proxies
    interval: 3600
  仅IPv6节点:
    type: http
    url: http://192.0.2.1:8080/old-token/proxies
    interval: 3600
rule-providers:
  reject:
    type: http
    behavior: domain
    url: https://example.invalid/reject.txt
    path: ./ruleset/reject.yaml
    interval: 86400
proxies:
proxy-groups:
  - name: 节点选择
    type: select
    proxies: [DIRECT]
rules:
  - RULE-SET,reject,REJECT
  - MATCH,PROXY
"""
        (sb_user.SUBSCRIBE_DIR / "clash-campus-free").write_text(template, encoding="utf-8")
        (sb_user.USERS_DIR / "subscription-base-url").parent.mkdir(parents=True, exist_ok=True)
        (sb_user.USERS_DIR / "subscription-base-url").write_text(
            "http://198.51.100.1:8443\n", encoding="utf-8"
        )
        (root / "list").write_text(
            "http://192.0.2.1:8080/old-token/clash-campus-free\n",
            encoding="utf-8",
        )
        sb_user.ADMIN_PAGE_PATH.write_text(
            SCRIPT.with_name("admin-page.html").read_text(encoding="utf-8"),
            encoding="utf-8",
        )

    def tearDown(self):
        self.temp.cleanup()

    def test_quick_install_selects_only_hysteria2_and_tuic(self):
        shell = SCRIPT.with_name("sing-box.sh").read_text(encoding="utf-8")
        match = re.search(r"(?ms)^quick_install_hy2_tuic\(\) \{.*?^\}", shell)
        self.assertIsNotNone(match)
        body = match.group(0)
        self.assertIn("CHOOSE_PROTOCOLS='cd'", body)
        self.assertIn("IS_SUB='is_sub'", body)
        self.assertIn("IS_ARGO='no_argo'", body)
        self.assertIn("IS_HOPPING='no_hopping'", body)
        self.assertIn("unset HY2_PORT_HOPPING_RANGE", body)
        self.assertIn("unset IS_HY2_REALM IS_HY2_WARP", body)
        self.assertNotIn("CHOOSE_PROTOCOLS='a'", body)
        self.assertNotIn("IS_ARGO='is_argo'", body)

        install_match = re.search(r"(?ms)^install_sing-box\(\) \{.*?^\}", shell)
        self.assertIsNotNone(install_match)
        install_body = install_match.group(0)
        self.assertIn("if [ \"$IS_ARGO\" = 'is_argo' ]; then", install_body)
        self.assertIn('cp "$TEMP_DIR/cloudflared" "${WORK_DIR}/cloudflared"', install_body)
        self.assertNotIn("cp $TEMP_DIR/cloudflared ${WORK_DIR}", install_body)
        self.assertIn("systemctl disable --now argo", shell)
        self.assertIn('"$ARGO_DAEMON_FILE"', shell)
        self.assertIn('$(text 197) ${REINSTALL_BACKUP_DIR}', shell)
        self.assertIn("preserve_multi_user_state()", shell)
        self.assertIn("restore_preserved_certificate", shell)
        self.assertIn("restore_preserved_users", shell)
        self.assertIn("--UPGRADE", shell)
        prepare_match = re.search(r"(?ms)^prepare_clean_reinstall\(\) \{.*?^\}", shell)
        self.assertIsNotNone(prepare_match)
        prepare_body = prepare_match.group(0)
        self.assertIn("$(text 205)", prepare_body)
        self.assertLess(
            prepare_body.index("preserve_multi_user_state"),
            prepare_body.index("backup_and_remove_existing_singbox"),
        )
        upgrade_call = shell.index("if [ \"$UPGRADE_PRESERVE\" = true ]; then")
        wipe_call = shell.index("if [ \"$IS_FAST_INSTALL\" = 'is_fast_install' ]; then\n  prepare_clean_reinstall", upgrade_call)
        self.assertLess(upgrade_call, wipe_call)

        admin_page = SCRIPT.with_name("admin-page.html").read_text(encoding="utf-8")
        self.assertIn("个人已用</th>", admin_page)
        self.assertIn("<th>总流量</th>", admin_page)
        self.assertIn("实时速度</th>", admin_page)
        self.assertIn('id="live-speed"', admin_page)
        self.assertIn("formatBytes(user.used_bytes)", admin_page)
        self.assertIn(", 1000);", admin_page)
        self.assertIn("账单与设置", admin_page)
        self.assertIn("重置订阅与密码", admin_page)
        self.assertNotIn('type="date"', admin_page)
        self.assertEqual(admin_page.count('placeholder="永不过期，点击选择日期"'), 2)
        self.assertIn("dp-popover", admin_page)
        self.assertIn("DP_MAX_YEAR = 9999", admin_page)
        self.assertIn("+30天", admin_page)
        self.assertIn("+90天", admin_page)
        self.assertIn("+1年", admin_page)
        self.assertIn("direct-rules", admin_page)
        self.assertIn("normalizeRootDomain", admin_page)
        self.assertIn("loadSystem", admin_page)
        self.assertIn("hist-svg", admin_page)
        self.assertIn("hist-user-select", admin_page)
        self.assertIn("loadHistory", admin_page)
        self.assertNotIn("第三阶段上线", admin_page)
        self.assertIn(
            'location ~ \\"^/user/[a-f0-9]{64}/(clash-campus-free|proxies|direct-rules)$\\"',
            shell,
        )
        self.assertIn(
            'location ~ \\"^/admin(?:/(?:login/[a-f0-9]{64}|api(?:/.*)?))?/?$\\"',
            shell,
        )
        self.assertIn("client_max_body_size 64k;", shell)
        self.assertNotIn("  custom-direct:\n", shell)
        self.assertNotIn("  - RULE-SET,custom-direct,DIRECT\n", shell)
        embedded_page = re.search(
            r"<< 'SB_USER_ADMIN_PAGE_B64'\n(.*?)\nSB_USER_ADMIN_PAGE_B64", shell, re.S
        )
        self.assertIsNotNone(embedded_page)
        self.assertEqual(
            base64.b64decode(embedded_page.group(1)),
            SCRIPT.with_name("admin-page.html").read_bytes(),
        )
        embedded_manager = re.search(
            r"<< 'SB_USER_MANAGER_B64'\n(.*?)\nSB_USER_MANAGER_B64", shell, re.S
        )
        self.assertIsNotNone(embedded_manager)
        self.assertEqual(
            base64.b64decode(embedded_manager.group(1)),
            SCRIPT.read_bytes(),
        )

        export_start = shell.index("\nexport_list() {")
        export_end = shell.index("\n# 创建快捷方式", export_start)
        export_body = shell[export_start:export_end]
        self.assertIn("check_install status_only", export_body)
        self.assertIn("if ! is_strict_multi_user_mode; then", export_body)
        self.assertNotIn("wget --no-check-certificate --continue", export_body)
        self.assertLess(
            export_body.index("install_multi_user_manager || error"),
            export_body.index("if ensure_stats_data; then"),
        )

    def test_clash_orders_ipv6_nodes_and_group_defaults_first(self):
        proxy_path = sb_user.SUBSCRIBE_DIR / "proxies"
        proxy_path.write_text(
            "proxies:\n"
            '  - {name: "hy2-v4", type: hysteria2, server: 192.0.2.1, port: 10001, password: base-password}\n'
            '  - {name: "hy2-v6-a", type: hysteria2, server: 2001:db8::1, port: 10001, password: base-password}\n'
            '  - {name: "hy2-v6-b", type: hysteria2, server: 2001:db8::2, port: 10001, password: base-password}\n'
            '  - {name: "hy2-v6-c", type: hysteria2, server: 2001:db8::3, port: 10001, password: base-password}\n'
            '  - {name: "tuic-v4", type: tuic, server: 192.0.2.1, port: 10002, uuid: 00000000-0000-4000-8000-000000000001, password: base-password}\n'
            '  - {name: "tuic-v6-a", type: tuic, server: 2001:db8::1, port: 10002, uuid: 00000000-0000-4000-8000-000000000001, password: base-password}\n'
            '  - {name: "tuic-v6-b", type: tuic, server: 2001:db8::2, port: 10002, uuid: 00000000-0000-4000-8000-000000000001, password: base-password}\n'
            '  - {name: "tuic-v6-c", type: tuic, server: 2001:db8::3, port: 10002, uuid: 00000000-0000-4000-8000-000000000001, password: base-password}\n',
            encoding="utf-8",
        )

        ordered_names = [
            re.search(r'name: "([^"]+)"', line).group(1)
            for line in sb_user.base_proxy_lines()
        ]
        self.assertEqual(
            ordered_names,
            [
                "hy2-v6-a", "hy2-v6-b", "hy2-v6-c",
                "tuic-v6-a", "tuic-v6-b", "tuic-v6-c",
                "hy2-v4", "tuic-v4",
            ],
        )

        shell = SCRIPT.with_name("sing-box.sh").read_text(encoding="utf-8")
        self.assertIn(
            "proxies: ['♻️ 自动选择', '🚀 节点选择']",
            shell,
        )
        self.assertIn('additional-suffix: " |v4v6"', shell)
        self.assertIn('additional-suffix: " |v6"', shell)
        self.assertIn("enhanced-mode: fake-ip", shell)
        self.assertIn("fake-ip-range: 198.18.0.1/16", shell)
        self.assertIn("- 119.29.29.29", shell)
        self.assertNotIn("enhanced-mode: redir-host", shell)
        self.assertNotIn("dns.google", shell)
        self.assertNotIn("1.12.12.12", shell)
        self.assertIn("CAMPUS_DIRECT_DOMAINS=''", shell)
        self.assertIn("DOMAIN-SUFFIX,${_domain},DIRECT", shell)
        self.assertIn("DOMAIN-SUFFIX,neu.edu.cn,DIRECT", shell)
        self.assertIn("${_cidr_type},${_cidr},DIRECT,no-resolve", shell)
        self.assertIn("IP-CIDR6", shell)
        self.assertIn("PROCESS-NAME,GameViewer.exe,DIRECT", shell)
        self.assertIn("PROCESS-NAME,ToDesk.exe,DIRECT", shell)
        self.assertIn("- IP-CIDR,10.0.0.0/8,DIRECT,no-resolve", shell)
        self.assertNotIn("IP-CIDR6,::/0,🌐 IPv6代理组", shell)
        self.assertNotIn("- IP-CIDR,10.0.0.0/8,DIRECT\n", shell)
        self.assertIn("其余所有公网地址（包括 IPv4 与 IPv6）→ 免流节点", shell)

    def test_adds_distinct_users_and_renders_admin_summary(self):
        conn = sb_user.connect()
        try:
            sb_user.cmd_init(conn, argparse.Namespace())
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="10"))
            users = sb_user.all_users(conn)
            self.assertEqual(len(users), 2)
            self.assertEqual(users[0]["is_admin"], 1)
            self.assertEqual(users[1]["is_admin"], 0)
            self.assertNotEqual(users[0]["token"], users[1]["token"])
            self.assertNotEqual(users[0]["password"], users[1]["password"])
            self.assertNotEqual(users[0]["port"], users[1]["port"])
            self.assertNotEqual(users[0]["tuic_port"], users[1]["tuic_port"])
            self.assertTrue(sb_user.TUIC_PORT_MIN <= users[0]["tuic_port"] <= sb_user.TUIC_PORT_MAX)
            self.assertRegex(users[0]["token"], r"^[a-f0-9]{64}$")
            self.assertEqual(
                sb_user.admin_page_link(users[0]),
                "http://198.51.100.1:8443/admin",
            )

            conn.execute(
                "UPDATE users SET upload_bytes=?,download_bytes=? WHERE username='alice'",
                (6 * sb_user.GIB, 5 * sb_user.GIB),
            )
            conn.commit()
            sb_user.render_subscriptions(conn)

            admin_proxies = (sb_user.USERS_DIR / users[0]["token"] / "proxies").read_text(encoding="utf-8")
            alice_proxies = (sb_user.USERS_DIR / users[1]["token"] / "proxies").read_text(encoding="utf-8")
            admin_config = (sb_user.USERS_DIR / users[0]["token"] / "clash-campus-free").read_text(encoding="utf-8")
            alice_config = (sb_user.USERS_DIR / users[1]["token"] / "clash-campus-free").read_text(encoding="utf-8")
            self.assertNotIn("总计", admin_proxies)
            self.assertNotIn("⚠️超额 alice", admin_proxies)
            self.assertNotIn("⚠️超额 alice", alice_proxies)
            self.assertEqual(admin_proxies.count("- {name:"), 2)
            self.assertIn("[2001:db8::1]", alice_proxies)
            self.assertIn("type: hysteria2", alice_proxies)
            self.assertIn("type: tuic", alice_proxies)
            self.assertIn(f"port: {users[1]['port']}", alice_proxies)
            self.assertIn(f"port: {users[1]['tuic_port']}", alice_proxies)
            self.assertIn(f"uuid: \"{sb_user.tuic_uuid(users[1])}\"", alice_proxies)
            self.assertIn('name: "📊 整体流量检测"', admin_config)
            self.assertIn('name: "📊 整体流量检测"', alice_config)
            self.assertIn("📊 月流量总计 已用11.00 GB 可用3.99 TB 上限4.00 TB", admin_config)
            self.assertIn("📊 管理员 admin 已用0.00 GB 共享可用3.99 TB 月上限4.00 TB", admin_config)
            self.assertIn("📊 用户 ⚠️超额 alice 已用11.00 GB 可用0.00 GB 限额10.00 GB", admin_config)
            self.assertNotIn("📊 管理员 admin", alice_config)
            self.assertIn("📊 用户 ⚠️超额 alice 已用11.00 GB 可用0.00 GB 限额10.00 GB", alice_config)
            self.assertEqual(admin_config.count("    type: direct"), 3)
            self.assertEqual(alice_config.count("    type: direct"), 1)
            self.assertNotIn("月流量总计", alice_config)
            self.assertIn("type: select\n    proxies:\n", alice_config)
            self.assertIn(f"/user/{users[1]['token']}/proxies", alice_config)
            self.assertIn(f"url: http://198.51.100.1:8443/user/{users[1]['token']}/proxies", alice_config)
            self.assertNotIn("old-token/proxies", alice_config)
            self.assertIn("interval: 300", alice_config)
            self.assertIn("rule-providers:\n  reject:", alice_config)
            self.assertIn("RULE-SET,reject,REJECT", alice_config)

            configs = list(sb_user.CONF_DIR.glob("30_sbuser_*_hysteria2_inbounds.json"))
            self.assertEqual(len(configs), 2)
            generated = json.loads(configs[1].read_text(encoding="utf-8"))["inbounds"][0]
            self.assertEqual(generated["users"][0]["name"], "alice")
            self.assertEqual(generated["listen_port"], users[1]["port"])
            self.assertEqual(generated["listen"], "::")
            tuic_configs = list(sb_user.CONF_DIR.glob("31_sbuser_*_tuic_inbounds.json"))
            self.assertEqual(len(tuic_configs), 2)
            generated_tuic = json.loads(tuic_configs[1].read_text(encoding="utf-8"))["inbounds"][0]
            self.assertEqual(generated_tuic["users"][0]["name"], "alice")
            self.assertEqual(generated_tuic["users"][0]["uuid"], sb_user.tuic_uuid(users[1]))
            self.assertEqual(generated_tuic["listen_port"], users[1]["tuic_port"])
            self.assertEqual(generated_tuic["listen"], "::")

            base_after_init = json.loads(
                (sb_user.CONF_DIR / "12_hysteria2_inbounds.json").read_text(encoding="utf-8")
            )["inbounds"][0]
            self.assertEqual(base_after_init["listen"], "127.0.0.1")
            tuic_base_after_init = json.loads(
                (sb_user.CONF_DIR / "13_tuic_inbounds.json").read_text(encoding="utf-8")
            )["inbounds"][0]
            self.assertEqual(tuic_base_after_init["listen"], "127.0.0.1")
        finally:
            conn.close()

    def test_combines_ipv4_and_ipv6_firewall_counters(self):
        sample_v4 = '[12:1024] -A SBU_IN -p udp --dport 30000 -m comment --comment "SBU:1:up" -j RETURN\n'
        sample_v6 = '[20:2048] -A SBU_IN -p udp --dport 30000 -m comment --comment "SBU:1:up" -j RETURN\n[30:4096] -A SBU_OUT -p udp --sport 30000 -m comment --comment "SBU:1:down" -j RETURN\n'
        original_exists = sb_user.command_exists
        original_run = sb_user.run
        try:
            sb_user.command_exists = lambda name: name in {"iptables-save", "ip6tables-save"}

            def fake_run(cmd, **_kwargs):
                output = sample_v4 if cmd[0] == "iptables-save" else sample_v6
                return subprocess.CompletedProcess(cmd, 0, output, "")

            sb_user.run = fake_run
            counters, seen = sb_user.read_counters()
            self.assertEqual(counters[1]["up"], 3072)
            self.assertEqual(counters[1]["down"], 4096)
            self.assertEqual(seen, {(1, "up"), (1, "down")})
        finally:
            sb_user.command_exists = original_exists
            sb_user.run = original_run

    def test_existing_hysteria2_user_gains_tuic_after_protocol_install(self):
        tuic_config = sb_user.CONF_DIR / "13_tuic_inbounds.json"
        saved_tuic_config = tuic_config.read_text(encoding="utf-8")
        tuic_config.unlink()
        proxy_path = sb_user.SUBSCRIBE_DIR / "proxies"
        proxy_lines = proxy_path.read_text(encoding="utf-8").splitlines()
        tuic_line = next(line for line in proxy_lines if "type: tuic" in line)
        proxy_path.write_text(
            "\n".join(line for line in proxy_lines if "type: tuic" not in line) + "\n",
            encoding="utf-8",
        )

        conn = sb_user.connect()
        try:
            sb_user.cmd_init(conn, argparse.Namespace())
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            before = sb_user.get_user(conn, "admin")
            self.assertEqual(before["tuic_port"], 0)

            tuic_config.write_text(saved_tuic_config, encoding="utf-8")
            with proxy_path.open("a", encoding="utf-8") as stream:
                stream.write(tuic_line + "\n")
            sb_user.cmd_init(conn, argparse.Namespace())

            after = sb_user.get_user(conn, "admin")
            self.assertTrue(sb_user.TUIC_PORT_MIN <= after["tuic_port"] <= sb_user.TUIC_PORT_MAX)
            self.assertTrue((sb_user.CONF_DIR / "31_sbuser_1_tuic_inbounds.json").exists())
            rendered = (sb_user.USERS_DIR / after["token"] / "proxies").read_text(encoding="utf-8")
            self.assertIn("type: hysteria2", rendered)
            self.assertIn("type: tuic", rendered)
        finally:
            conn.close()

    def test_collects_only_counter_deltas_and_handles_counter_reset(self):
        conn = sb_user.connect()
        original_reader = sb_user.read_counters
        try:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="1"))
            row = sb_user.get_user(conn, "admin")
            user_id = row["id"]
            samples = iter([
                ({user_id: {"up": 1000, "down": 2000}}, {(user_id, "up"), (user_id, "down")}),
                ({user_id: {"up": 1300, "down": 2600}}, {(user_id, "up"), (user_id, "down")}),
                ({user_id: {"up": 50, "down": 70}}, {(user_id, "up"), (user_id, "down")}),
            ])
            sb_user.read_counters = lambda: next(samples)
            sb_user.collect_usage(conn, render=False)
            sb_user.collect_usage(conn, render=False)
            sb_user.collect_usage(conn, render=False)
            result = sb_user.get_user(conn, "admin")
            self.assertEqual(result["upload_bytes"], 1350)
            self.assertEqual(result["download_bytes"], 2670)
        finally:
            sb_user.read_counters = original_reader
            conn.close()

    def test_monthly_cycle_resets_usage_and_counter_baselines(self):
        conn = sb_user.connect()
        original_month = sb_user.current_traffic_month
        try:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            conn.execute(
                "UPDATE users SET upload_bytes=?,download_bytes=?,last_upload_counter=?,last_download_counter=?",
                (3 * sb_user.GIB, 2 * sb_user.GIB, 1234, 5678),
            )
            conn.execute(
                "UPDATE meta SET value='2025-12' WHERE key=?",
                (sb_user.TRAFFIC_MONTH_META_KEY,),
            )
            conn.commit()
            sb_user.current_traffic_month = lambda: "2026-01"
            sb_user.collect_usage(conn, render=False)
            row = sb_user.get_user(conn, "admin")
            self.assertEqual(row["upload_bytes"], 0)
            self.assertEqual(row["download_bytes"], 0)
            self.assertEqual(row["last_upload_counter"], 0)
            self.assertEqual(row["last_download_counter"], 0)
            month = conn.execute(
                "SELECT value FROM meta WHERE key=?", (sb_user.TRAFFIC_MONTH_META_KEY,)
            ).fetchone()["value"]
            self.assertEqual(month, "2026-01")
        finally:
            sb_user.current_traffic_month = original_month
            conn.close()

    def test_merged_speed_adds_upload_and_download(self):
        rows = [{"id": 1, "upload_bytes": 100, "download_bytes": 400}]
        total, per_user = sb_user.measure_speeds(rows, now=10)
        self.assertIsNone(total)
        self.assertIsNone(per_user[1])
        rows[0]["upload_bytes"] = 300
        rows[0]["download_bytes"] = 2200
        total, per_user = sb_user.measure_speeds(rows, now=12)
        self.assertEqual(per_user[1], 1000)
        self.assertEqual(total, 1000)
        rows.append({"id": 2, "upload_bytes": 0, "download_bytes": 0})
        rows[0]["download_bytes"] = 4200
        total, per_user = sb_user.measure_speeds(rows, now=14)
        self.assertEqual(per_user[1], 1000)
        self.assertIsNone(per_user[2])
        self.assertEqual(total, 1000)

    def test_admin_web_page_authentication_and_user_management(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_init(conn, argparse.Namespace())
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="10"))
            admin = sb_user.get_user(conn, "admin")
            alice = sb_user.get_user(conn, "alice")
            admin_token = admin["token"]
            alice_token = alice["token"]

        server = sb_user.create_web_server(0)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        origin = f"http://127.0.0.1:{server.server_address[1]}"

        def request(path, method="GET", payload=None, headers=None):
            body = None if payload is None else json.dumps(payload).encode("utf-8")
            request_headers = {"Accept": "application/json", **(headers or {})}
            if method != "GET":
                request_headers.setdefault("Content-Type", "application/json")
            req = urllib.request.Request(
                origin + path,
                data=body,
                headers=request_headers,
                method=method,
            )
            return urllib.request.urlopen(req, timeout=5)

        admin_base = "/admin"
        try:
            with request(f"{admin_base}") as response:
                self.assertEqual(response.status, 200)
                self.assertIn("流量管理控制台", response.read().decode("utf-8"))
                self.assertEqual(response.headers["Cache-Control"], "no-store, max-age=0")

            # Reverse-proxied public requests without session cookie MUST be rejected with 403
            with self.assertRaises(urllib.error.HTTPError) as proxied_admin:
                request("/admin", headers={"X-Forwarded-For": "203.0.113.10"})
            self.assertEqual(proxied_admin.exception.code, 403)
            proxied_admin.exception.close()

            with self.assertRaises(urllib.error.HTTPError) as proxied_api:
                request("/admin/api/users", headers={"X-Real-IP": "203.0.113.10"})
            self.assertEqual(proxied_api.exception.code, 403)
            proxied_api.exception.close()

            # One-time login link exchanges for 30-day HttpOnly session cookie & 302 -> /admin
            with contextlib.closing(sb_user.connect()) as conn:
                login_token = sb_user.create_admin_login_token(conn)

            class NoRedirect(urllib.request.HTTPRedirectHandler):
                def redirect_request(self, req, fp, code, msg, headers, newurl):
                    return None

            no_redirect_opener = urllib.request.build_opener(NoRedirect())
            with self.assertRaises(urllib.error.HTTPError) as login_redir:
                no_redirect_opener.open(
                    urllib.request.Request(
                        origin + f"/admin/login/{login_token}",
                        headers={"X-Forwarded-For": "203.0.113.10"},
                    ),
                    timeout=5,
                )
            self.assertEqual(login_redir.exception.code, 302)
            self.assertEqual(login_redir.exception.headers["Location"], "/admin")
            set_cookie = login_redir.exception.headers["Set-Cookie"]
            self.assertIn("sb_admin_session=", set_cookie)
            self.assertIn("HttpOnly", set_cookie)
            session_cookie = set_cookie.split(";", 1)[0]
            login_redir.exception.close()

            # Reusing the same one-time login link MUST fail (403)
            with self.assertRaises(urllib.error.HTTPError) as replay_login:
                request(f"/admin/login/{login_token}", headers={"X-Forwarded-For": "203.0.113.10"})
            self.assertEqual(replay_login.exception.code, 403)
            replay_login.exception.close()

            # With the session cookie, public proxied requests to /admin and /admin/api/users succeed
            with request("/admin", headers={"X-Forwarded-For": "203.0.113.10", "Cookie": session_cookie}) as resp:
                self.assertEqual(resp.status, 200)
                self.assertIn("流量管理控制台", resp.read().decode("utf-8"))
            with request("/admin/api/users", headers={"X-Forwarded-For": "203.0.113.10", "Cookie": session_cookie}) as resp:
                self.assertEqual(resp.status, 200)

            # Logging out revokes the session immediately
            with request(
                "/admin/api/logout",
                "POST",
                {},
                {"X-SB-Admin": "1", "X-Forwarded-For": "203.0.113.10", "Cookie": session_cookie},
            ) as resp:
                self.assertEqual(resp.status, 200)
            with self.assertRaises(urllib.error.HTTPError) as after_logout:
                request("/admin/api/users", headers={"X-Forwarded-For": "203.0.113.10", "Cookie": session_cookie})
            self.assertEqual(after_logout.exception.code, 403)
            after_logout.exception.close()

            # Legacy token-in-URL admin routes are permanently disabled (404)
            with self.assertRaises(urllib.error.HTTPError) as legacy_admin_page:
                request(f"/user/{admin_token}/page")
            self.assertEqual(legacy_admin_page.exception.code, 404)
            legacy_admin_page.exception.close()

            with self.assertRaises(urllib.error.HTTPError) as ordinary_page:
                request(f"/user/{alice_token}/page")
            self.assertEqual(ordinary_page.exception.code, 404)
            ordinary_page.exception.close()

            with request(f"{admin_base}/api/users") as response:
                data = json.load(response)
            self.assertEqual(data["admin"], "admin")
            self.assertEqual(data["totals"]["user_count"], 2)
            self.assertIsNone(data["totals"]["speed_bps"])
            self.assertIsNone(data["users"][0]["speed_bps"])
            self.assertEqual({item["username"] for item in data["users"]}, {"admin", "alice"})
            self.assertIn("subscription", data["users"][0])
            self.assertEqual(data["server_monthly_quota_bytes"], 4 * sb_user.TIB)
            self.assertEqual(data["server_monthly_remaining_bytes"], 4 * sb_user.TIB)
            admin_payload = next(item for item in data["users"] if item["username"] == "admin")
            alice_payload = next(item for item in data["users"] if item["username"] == "alice")
            self.assertTrue(admin_payload["uses_server_quota"])
            self.assertEqual(admin_payload["display_total_bytes"], 4 * sb_user.TIB)
            self.assertFalse(alice_payload["uses_server_quota"])
            self.assertEqual(alice_payload["display_total_bytes"], 10 * sb_user.GIB)

            with request(f"/user/{admin_token}/clash-campus-free") as response:
                self.assertEqual(
                    response.headers["Subscription-Userinfo"],
                    f"upload=0; download=0; total={4 * sb_user.TIB}",
                )
            with request(f"/user/{alice_token}/clash-campus-free") as response:
                self.assertEqual(
                    response.headers["Subscription-Userinfo"],
                    f"upload=0; download=0; total={10 * sb_user.GIB}",
                )

            with self.assertRaises(urllib.error.HTTPError) as missing_confirmation:
                request(
                    f"{admin_base}/api/users",
                    "POST",
                    {"username": "bob", "quota_gb": 25},
                )
            self.assertEqual(missing_confirmation.exception.code, 403)
            missing_confirmation.exception.close()

            write_headers = {"X-SB-Admin": "1"}
            with request(
                f"{admin_base}/api/server-quota",
                "PATCH",
                {"quota_tb": 5},
                write_headers,
            ) as response:
                self.assertEqual(response.status, 200)
            with request(f"{admin_base}/api/users") as response:
                quota_data = json.load(response)
            self.assertEqual(quota_data["server_monthly_quota_bytes"], 5 * sb_user.TIB)

            with request(
                f"{admin_base}/api/users",
                "POST",
                {"username": "bob", "quota_gb": 25},
                write_headers,
            ) as response:
                self.assertEqual(response.status, 201)

            with request(
                f"{admin_base}/api/users/bob/quota",
                "PATCH",
                {"quota_gb": 12.5},
                write_headers,
            ) as response:
                self.assertEqual(response.status, 200)
            with request(
                f"{admin_base}/api/users/bob/status",
                "PATCH",
                {"enabled": False},
                write_headers,
            ) as response:
                self.assertEqual(response.status, 200)

            with contextlib.closing(sb_user.connect()) as conn:
                bob = sb_user.get_user(conn, "bob")
                bob_token = bob["token"]
                self.assertEqual(bob["quota_bytes"], int(sb_user.decimal.Decimal("12.5") * sb_user.GIB))
                self.assertEqual(bob["enabled"], 0)

            with self.assertRaises(urllib.error.HTTPError) as disabled_subscription:
                request(f"/user/{bob_token}/clash-campus-free")
            self.assertEqual(disabled_subscription.exception.code, 403)
            disabled_subscription.exception.close()

            with request(
                f"{admin_base}/api/users",
                "POST",
                {"username": "shared", "quota_gb": 0},
                write_headers,
            ) as response:
                self.assertEqual(response.status, 201)
            with contextlib.closing(sb_user.connect()) as conn:
                shared_token = sb_user.get_user(conn, "shared")["token"]
            with request(f"/user/{shared_token}/clash-campus-free") as response:
                self.assertEqual(
                    response.headers["Subscription-Userinfo"],
                    f"upload=0; download=0; total={5 * sb_user.TIB}",
                )
                shared_yaml = response.read().decode("utf-8")
                self.assertIn("📊 用户 shared 已用0.00 GB", shared_yaml)
                self.assertNotIn("月流量总计", shared_yaml)
                self.assertNotIn("管理员 admin", shared_yaml)
                self.assertNotIn("用户 alice", shared_yaml)
                self.assertEqual(shared_yaml.count("    type: direct"), 1)

            # Verify non-admin unlimited user in normal mode also sees only own usage in YAML & header
            with contextlib.closing(sb_user.connect()) as conn:
                conn.execute("UPDATE users SET upload_bytes=?, download_bytes=? WHERE username='admin'", (20 * sb_user.GIB, 80 * sb_user.GIB))
                conn.execute("UPDATE users SET upload_bytes=?, download_bytes=?, sub_mode='normal' WHERE username='shared'", (1 * sb_user.GIB, 3 * sb_user.GIB))
                conn.commit()
                sb_user.render_subscriptions(conn)
            with request(f"/user/{shared_token}/clash-campus-free") as response:
                self.assertEqual(
                    response.headers["Subscription-Userinfo"],
                    f"upload={1 * sb_user.GIB}; download={3 * sb_user.GIB}; total={5 * sb_user.TIB}",
                )
                shared_normal_yaml = response.read().decode("utf-8")
                self.assertIn("📊 用户 shared 已用4.00 GB", shared_normal_yaml)
                self.assertNotIn("月流量总计", shared_normal_yaml)
                self.assertNotIn("管理员 admin", shared_normal_yaml)
                self.assertNotIn("用户 alice", shared_normal_yaml)
                self.assertEqual(shared_normal_yaml.count("    type: direct"), 1)

            with self.assertRaises(urllib.error.HTTPError) as delete_admin:
                request(f"{admin_base}/api/users/admin", "DELETE", None, write_headers)
            self.assertEqual(delete_admin.exception.code, 403)
            delete_admin.exception.close()

            with request(f"{admin_base}/api/users/bob", "DELETE", None, write_headers) as response:
                self.assertEqual(response.status, 200)
            with request(f"{admin_base}/api/users/shared", "DELETE", None, write_headers) as response:
                self.assertEqual(response.status, 200)
            with contextlib.closing(sb_user.connect()) as conn:
                self.assertIsNone(conn.execute("SELECT 1 FROM users WHERE username='bob'").fetchone())
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_legacy_db_auto_migration_preserves_usage(self):
        legacy_month = sb_user.now_cn().strftime("%Y-%m")
        raw = sqlite3.connect(sb_user.DB_PATH)
        try:
            raw.executescript(
                """
                CREATE TABLE users (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    username TEXT NOT NULL UNIQUE,
                    is_admin INTEGER NOT NULL DEFAULT 0,
                    token TEXT NOT NULL UNIQUE,
                    password TEXT NOT NULL,
                    port INTEGER NOT NULL UNIQUE,
                    tuic_port INTEGER NOT NULL DEFAULT 0,
                    quota_bytes INTEGER NOT NULL DEFAULT 0,
                    upload_bytes INTEGER NOT NULL DEFAULT 0,
                    download_bytes INTEGER NOT NULL DEFAULT 0,
                    last_upload_counter INTEGER NOT NULL DEFAULT 0,
                    last_download_counter INTEGER NOT NULL DEFAULT 0,
                    enabled INTEGER NOT NULL DEFAULT 1,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );
                CREATE TABLE meta (
                    key TEXT PRIMARY KEY,
                    value TEXT NOT NULL
                );
                """
            )
            raw.execute(
                """INSERT INTO users
                   (username,is_admin,token,password,port,tuic_port,quota_bytes,
                    upload_bytes,download_bytes,last_upload_counter,last_download_counter,
                    enabled,created_at,updated_at)
                   VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
                (
                    "admin", 1, "a" * 64, "p" * 64, 30001, 40001, 0,
                    123456, 654321, 1000, 2000, 1,
                    "2026-01-01T00:00:00+00:00", "2026-01-01T00:00:00+00:00",
                ),
            )
            raw.execute(
                "INSERT INTO meta(key,value) VALUES (?,?)",
                (sb_user.TRAFFIC_MONTH_META_KEY, legacy_month),
            )
            raw.commit()
        finally:
            raw.close()

        with contextlib.closing(sb_user.connect()) as conn:
            cols = {row[1] for row in conn.execute("PRAGMA table_info(users)")}
            self.assertTrue({"disabled_reason", "note", "expires_at", "sub_mode"}.issubset(cols))
            self.assertEqual(sb_user.billing_reset_day(conn), 1)
            self.assertFalse(sb_user.auto_disable_over_quota(conn))
            cycle = conn.execute(
                "SELECT value FROM meta WHERE key=?", (sb_user.TRAFFIC_MONTH_META_KEY,)
            ).fetchone()["value"]
            self.assertEqual(cycle, f"{legacy_month}-01")

            sb_user.collect_usage(conn, render=False, enforce_policy=True)
            row = sb_user.get_user(conn, "admin")
            self.assertEqual(row["upload_bytes"], 123456)
            self.assertEqual(row["download_bytes"], 654321)
            self.assertEqual(row["disabled_reason"], "")
            self.assertEqual(row["note"], "")
            self.assertEqual(row["expires_at"], "")
            self.assertEqual(row["sub_mode"], "campus")

    def test_utc8_billing_reset_day_clamping_and_change_preserves_usage(self):
        # Feb non-leap, Feb leap, Apr 30-day clamping, and rollover before reset day
        self.assertEqual(sb_user.billing_cycle_start(31, dt.date(2025, 2, 28)), "2025-02-28")
        self.assertEqual(sb_user.billing_cycle_start(31, dt.date(2025, 2, 27)), "2025-01-31")
        self.assertEqual(sb_user.billing_cycle_start(31, dt.date(2024, 2, 29)), "2024-02-29")
        self.assertEqual(sb_user.billing_cycle_start(31, dt.date(2024, 2, 28)), "2024-01-31")
        self.assertEqual(sb_user.billing_cycle_start(31, dt.date(2025, 4, 30)), "2025-04-30")
        self.assertEqual(sb_user.billing_cycle_start(31, dt.date(2025, 4, 29)), "2025-03-31")
        self.assertEqual(sb_user.billing_cycle_start(15, dt.date(2026, 1, 10)), "2025-12-15")
        self.assertEqual(sb_user.billing_cycle_start(15, dt.date(2026, 1, 15)), "2026-01-15")

        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            conn.execute(
                "UPDATE users SET upload_bytes=?, download_bytes=? WHERE username='admin'",
                (2 * sb_user.GIB, 3 * sb_user.GIB),
            )
            conn.commit()
            sb_user.set_billing_reset_day(conn, 20)
            self.assertEqual(sb_user.billing_reset_day(conn), 20)
            cycle = conn.execute(
                "SELECT value FROM meta WHERE key=?", (sb_user.TRAFFIC_MONTH_META_KEY,)
            ).fetchone()["value"]
            self.assertEqual(cycle, sb_user.billing_cycle_start(20))

            sb_user.collect_usage(conn, render=False, enforce_policy=True)
            row = sb_user.get_user(conn, "admin")
            self.assertEqual(row["upload_bytes"], 2 * sb_user.GIB)
            self.assertEqual(row["download_bytes"], 3 * sb_user.GIB)

    def test_collect_usage_without_policy_skips_zero_delta_write_and_policy(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="1"))
            alice = sb_user.get_user(conn, "alice")
            past_day = (sb_user.now_cn().date() - dt.timedelta(days=2)).isoformat()
            fixed_stamp = "2020-01-01T00:00:00+00:00"
            conn.execute(
                """UPDATE users SET upload_bytes=?, download_bytes=?,
                   last_upload_counter=500, last_download_counter=700,
                   expires_at=?, updated_at=? WHERE id=?""",
                (2 * sb_user.GIB, 0, past_day, fixed_stamp, alice["id"]),
            )
            conn.execute(
                "UPDATE meta SET value='2020-01-01' WHERE key=?",
                (sb_user.TRAFFIC_MONTH_META_KEY,),
            )
            sb_user.set_auto_disable_over_quota(conn, True)
            conn.commit()

            orig_reader = sb_user.read_counters
            orig_apply = sb_user.apply_runtime
            apply_calls = []
            try:
                sb_user.read_counters = lambda: (
                    {alice["id"]: {"up": 500, "down": 700}},
                    {(alice["id"], "up"), (alice["id"], "down")},
                )
                sb_user.apply_runtime = lambda *a, **kw: apply_calls.append((a, kw))
                sb_user.collect_usage(conn, render=False, enforce_policy=False)
            finally:
                sb_user.read_counters = orig_reader
                sb_user.apply_runtime = orig_apply

            after = sb_user.get_user(conn, "alice")
            self.assertEqual(after["updated_at"], fixed_stamp)
            self.assertEqual(after["enabled"], 1)
            self.assertEqual(after["upload_bytes"], 2 * sb_user.GIB)
            self.assertEqual(apply_calls, [])

    def test_expiry_check_inclusive_day_and_admin_immunity(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(conn, argparse.Namespace(username="today_u", quota_gb="10"))
            sb_user.cmd_add(conn, argparse.Namespace(username="past_u", quota_gb="10"))
            today = sb_user.today_cn_str()
            yesterday = (sb_user.now_cn().date() - dt.timedelta(days=1)).isoformat()
            conn.execute("UPDATE users SET expires_at=? WHERE username='admin'", (yesterday,))
            conn.execute("UPDATE users SET expires_at=? WHERE username='today_u'", (today,))
            conn.execute("UPDATE users SET expires_at=? WHERE username='past_u'", (yesterday,))
            conn.commit()

            sb_user.collect_usage(conn, render=False, enforce_policy=True)
            admin = sb_user.get_user(conn, "admin")
            today_u = sb_user.get_user(conn, "today_u")
            past_u = sb_user.get_user(conn, "past_u")
            self.assertEqual(admin["enabled"], 1)
            self.assertEqual(admin["disabled_reason"], "")
            self.assertEqual(today_u["enabled"], 1)
            self.assertEqual(today_u["disabled_reason"], "")
            self.assertEqual(past_u["enabled"], 0)
            self.assertEqual(past_u["disabled_reason"], "expired")

    def test_over_quota_auto_disable_rollover_and_recovery(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="1"))
            sb_user.cmd_add(conn, argparse.Namespace(username="quota_u", quota_gb="10"))
            sb_user.cmd_add(conn, argparse.Namespace(username="manual_u", quota_gb="10"))
            sb_user.cmd_add(conn, argparse.Namespace(username="expired_u", quota_gb="10"))
            sb_user.set_auto_disable_over_quota(conn, True)

            yesterday = (sb_user.now_cn().date() - dt.timedelta(days=1)).isoformat()
            tomorrow = (sb_user.now_cn().date() + dt.timedelta(days=1)).isoformat()
            conn.execute(
                "UPDATE users SET upload_bytes=? WHERE username IN ('admin', 'quota_u')",
                (12 * sb_user.GIB,),
            )
            conn.execute(
                "UPDATE users SET enabled=0, disabled_reason='manual' WHERE username='manual_u'"
            )
            conn.execute(
                "UPDATE users SET expires_at=? WHERE username='expired_u'",
                (yesterday,),
            )
            conn.commit()

            sb_user.collect_usage(conn, render=False, enforce_policy=True)
            self.assertEqual(sb_user.get_user(conn, "admin")["enabled"], 1)
            self.assertEqual(sb_user.get_user(conn, "quota_u")["enabled"], 0)
            self.assertEqual(sb_user.get_user(conn, "quota_u")["disabled_reason"], "quota")
            self.assertEqual(sb_user.get_user(conn, "expired_u")["enabled"], 0)
            self.assertEqual(sb_user.get_user(conn, "expired_u")["disabled_reason"], "expired")

            # Raising quota auto-recovers quota-disabled user
            sb_user.cmd_quota(conn, argparse.Namespace(username="quota_u", quota_gb="20"))
            self.assertEqual(sb_user.get_user(conn, "quota_u")["enabled"], 1)
            self.assertEqual(sb_user.get_user(conn, "quota_u")["disabled_reason"], "")

            # Re-trigger quota disable, then test billing cycle rollover recovery rules
            conn.execute(
                "UPDATE users SET upload_bytes=? WHERE username='quota_u'",
                (25 * sb_user.GIB,),
            )
            conn.commit()
            sb_user.collect_usage(conn, render=False, enforce_policy=True)
            self.assertEqual(sb_user.get_user(conn, "quota_u")["disabled_reason"], "quota")

            conn.execute(
                "UPDATE meta SET value='2020-01-01' WHERE key=?",
                (sb_user.TRAFFIC_MONTH_META_KEY,),
            )
            conn.commit()
            sb_user.collect_usage(conn, render=False, enforce_policy=True)

            self.assertEqual(sb_user.get_user(conn, "quota_u")["enabled"], 1)
            self.assertEqual(sb_user.get_user(conn, "quota_u")["disabled_reason"], "")
            self.assertEqual(sb_user.get_user(conn, "manual_u")["enabled"], 0)
            self.assertEqual(sb_user.get_user(conn, "manual_u")["disabled_reason"], "manual")
            self.assertEqual(sb_user.get_user(conn, "expired_u")["enabled"], 0)
            self.assertEqual(sb_user.get_user(conn, "expired_u")["disabled_reason"], "expired")

            # Extending expiry auto-recovers expired user
            conn.execute(
                "UPDATE users SET expires_at=? WHERE username='expired_u'",
                (tomorrow,),
            )
            conn.commit()
            self.assertTrue(sb_user.maybe_recover_user(conn, sb_user.get_user(conn, "expired_u")))
            self.assertEqual(sb_user.get_user(conn, "expired_u")["enabled"], 1)
            self.assertEqual(sb_user.get_user(conn, "expired_u")["disabled_reason"], "")

    def test_sub_mode_campus_and_normal_rendering_idempotency(self):
        rich_template = """mixed-port: 7890
proxy-providers:
  所有节点:
    type: http
    url: http://192.0.2.1:8080/old-token/proxies
    interval: 3600
  仅IPv6节点:
    type: http
    url: http://192.0.2.1:8080/old-token/proxies
    interval: 3600
rule-providers:
  direct-whitelist:
    type: http
    behavior: classical
    url: https://example.invalid/direct.yaml
    path: ./ruleset/direct-whitelist.yaml
    interval: 86400
  reject:
    type: http
    behavior: domain
    url: https://example.invalid/reject.txt
    path: ./ruleset/reject.yaml
    interval: 86400
proxies:
proxy-groups:
  - name: ♻️ 自动选择
    type: url-test
    use: ['仅IPv6节点']
  - name: 🆓 免流节点
    type: select
    proxies: ['♻️ 自动选择']
  - name: 🛑 全球拦截
    type: select
    proxies: [REJECT, DIRECT]
rules:
  - RULE-SET,direct-whitelist,DIRECT
  - RULE-SET,reject,🛑 全球拦截
  - MATCH,🆓 免流节点
"""
        (sb_user.SUBSCRIBE_DIR / "clash-campus-free").write_text(rich_template, encoding="utf-8")
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(
                conn,
                argparse.Namespace(username="norm", quota_gb="10", sub_mode="normal"),
            )
            # Re-render twice to verify idempotency
            sb_user.render_subscriptions(conn)
            sb_user.render_subscriptions(conn)
            admin = sb_user.get_user(conn, "admin")
            norm = sb_user.get_user(conn, "norm")
            campus_cfg = (sb_user.USERS_DIR / admin["token"] / "clash-campus-free").read_text(encoding="utf-8")
            normal_cfg = (sb_user.USERS_DIR / norm["token"] / "clash-campus-free").read_text(encoding="utf-8")

            self.assertEqual(campus_cfg.count("name: 💬 QQ/微信分流"), 1)
            self.assertEqual(campus_cfg.count("PROCESS-NAME,QQ.exe,💬 QQ/微信分流"), 1)
            self.assertEqual(campus_cfg.count("PROCESS-NAME,Weixin.exe,💬 QQ/微信分流"), 1)
            self.assertIn("use: ['仅IPv6节点']", campus_cfg)
            self.assertNotIn("GEOSITE,cn,DIRECT", campus_cfg)

            self.assertNotIn("💬 QQ/微信分流", normal_cfg)
            self.assertNotIn("PROCESS-NAME,QQ.exe", normal_cfg)
            self.assertNotIn("仅IPv6节点:", normal_cfg)
            self.assertNotIn("🆓 免流节点", normal_cfg)
            self.assertIn('name: "📊 整体流量检测"', normal_cfg)
            self.assertIn("name: 🚀 节点选择", normal_cfg)
            self.assertIn("proxies: ['♻️ 自动选择', DIRECT]", normal_cfg)
            self.assertIn("name: ♻️ 自动选择", normal_cfg)
            self.assertIn("lazy: false", normal_cfg)
            self.assertIn("name: 🛑 全球拦截", normal_cfg)
            self.assertIn("use: ['所有节点']", normal_cfg)
            self.assertNotIn("use: ['仅IPv6节点']", normal_cfg)
            self.assertNotIn("direct-whitelist", normal_cfg)
            self.assertIn("RULE-SET,reject,🛑 全球拦截", normal_cfg)
            self.assertIn("GEOSITE,cn,DIRECT", normal_cfg)
            self.assertIn("GEOIP,CN,DIRECT", normal_cfg)
            self.assertIn("MATCH,🚀 节点选择", normal_cfg)

    def test_subscription_userinfo_expire_header(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(
                conn,
                argparse.Namespace(username="exp_u", quota_gb="10", expires_at="2099-12-31"),
            )
            sb_user.cmd_add(conn, argparse.Namespace(username="noexp_u", quota_gb="10"))
            everyone = sb_user.all_users(conn)
            quota = sb_user.server_monthly_quota(conn)
            expected_ts = int(dt.datetime(2099, 12, 31, 23, 59, 59, tzinfo=sb_user.TZ_CN).timestamp())

            exp_header = sb_user.subscription_userinfo_header(
                sb_user.get_user(conn, "exp_u"), everyone, quota
            )
            noexp_header = sb_user.subscription_userinfo_header(
                sb_user.get_user(conn, "noexp_u"), everyone, quota
            )
            admin_header = sb_user.subscription_userinfo_header(
                sb_user.get_user(conn, "admin"), everyone, quota
            )
            self.assertIn(f"; expire={expected_ts}", exp_header)
            self.assertNotIn("expire=", noexp_header)
            self.assertNotIn("expire=", admin_header)

    def test_phase1_web_api_endpoints(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_init(conn, argparse.Namespace())
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            admin_token = sb_user.get_user(conn, "admin")["token"]

        server = sb_user.create_web_server(0)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        origin = f"http://127.0.0.1:{server.server_address[1]}"
        admin_base = "/admin"
        write_headers = {"X-SB-Admin": "1"}

        def request(path, method="GET", payload=None, headers=None):
            body = None if payload is None else json.dumps(payload).encode("utf-8")
            req_headers = {"Accept": "application/json", **(headers or {})}
            if method != "GET":
                req_headers.setdefault("Content-Type", "application/json")
            req = urllib.request.Request(origin + path, data=body, headers=req_headers, method=method)
            return urllib.request.urlopen(req, timeout=5)

        try:
            # PATCH api/server-quota rejects empty payload
            with self.assertRaises(urllib.error.HTTPError) as empty_sq:
                request(f"{admin_base}/api/server-quota", "PATCH", {}, write_headers)
            self.assertEqual(empty_sq.exception.code, 400)
            empty_sq.exception.close()

            # PATCH api/server-quota updates quota_tb, billing_reset_day, auto_disable_over_quota
            with request(
                f"{admin_base}/api/server-quota",
                "PATCH",
                {"quota_tb": 6, "billing_reset_day": 15, "auto_disable_over_quota": True},
                write_headers,
            ) as resp:
                self.assertEqual(resp.status, 200)

            # POST api/users with note, expires_at, sub_mode
            future_day = (sb_user.now_cn().date() + dt.timedelta(days=30)).isoformat()
            with request(
                f"{admin_base}/api/users",
                "POST",
                {
                    "username": "roommate",
                    "quota_gb": 50,
                    "note": "舍友小王",
                    "expires_at": future_day,
                    "sub_mode": "normal",
                },
                write_headers,
            ) as resp:
                self.assertEqual(resp.status, 201)

            with request(f"{admin_base}/api/users") as resp:
                payload = json.load(resp)
            self.assertEqual(payload["billing_reset_day"], 15)
            self.assertTrue(payload["auto_disable_over_quota"])
            self.assertEqual(payload["today_cn"], sb_user.today_cn_str())
            rm = next(u for u in payload["users"] if u["username"] == "roommate")
            self.assertEqual(rm["note"], "舍友小王")
            self.assertEqual(rm["expires_at"], future_day)
            self.assertEqual(rm["sub_mode"], "normal")
            self.assertEqual(rm["disabled_reason"], "")

            # PATCH api/users/admin/profile rejects non-empty expires_at (admin guardrail) and allows note
            with self.assertRaises(urllib.error.HTTPError) as adm_exp_err:
                request(
                    f"{admin_base}/api/users/admin/profile",
                    "PATCH",
                    {"note": "主账号", "expires_at": "2099-01-01"},
                    write_headers,
                )
            self.assertEqual(adm_exp_err.exception.code, 400)
            adm_exp_err.exception.close()
            with request(
                f"{admin_base}/api/users/admin/profile",
                "PATCH",
                {"note": "主账号", "expires_at": ""},
                write_headers,
            ) as resp:
                self.assertEqual(resp.status, 200)
            with contextlib.closing(sb_user.connect()) as conn:
                adm = sb_user.get_user(conn, "admin")
                self.assertEqual(adm["note"], "主账号")
                self.assertEqual(adm["expires_at"], "")

            # Disable roommate via expiry, then auto-recover via PATCH /profile
            past_day = (sb_user.now_cn().date() - dt.timedelta(days=1)).isoformat()
            with request(
                f"{admin_base}/api/users/roommate/profile",
                "PATCH",
                {"expires_at": past_day},
                write_headers,
            ) as resp:
                self.assertEqual(resp.status, 200)
            with contextlib.closing(sb_user.connect()) as conn:
                rm_row = sb_user.get_user(conn, "roommate")
                self.assertEqual(rm_row["enabled"], 0)
                self.assertEqual(rm_row["disabled_reason"], "expired")

            with request(
                f"{admin_base}/api/users/roommate/profile",
                "PATCH",
                {"expires_at": future_day, "sub_mode": "campus", "quota_gb": 80},
                write_headers,
            ) as resp:
                self.assertEqual(resp.status, 200)
            with contextlib.closing(sb_user.connect()) as conn:
                rm_row = sb_user.get_user(conn, "roommate")
                old_token = rm_row["token"]
                old_password = rm_row["password"]
                self.assertEqual(rm_row["enabled"], 1)
                self.assertEqual(rm_row["disabled_reason"], "")
                self.assertEqual(rm_row["sub_mode"], "campus")

            # POST api/users/admin/reset-credentials returns 403
            with self.assertRaises(urllib.error.HTTPError) as reset_admin:
                request(f"{admin_base}/api/users/admin/reset-credentials", "POST", {}, write_headers)
            self.assertEqual(reset_admin.exception.code, 403)
            reset_admin.exception.close()

            # POST api/users/roommate/reset-credentials atomically rotates token + password
            with request(
                f"{admin_base}/api/users/roommate/reset-credentials", "POST", {}, write_headers
            ) as resp:
                self.assertEqual(resp.status, 200)
                reset_data = json.load(resp)
            self.assertTrue(reset_data["ok"])
            self.assertEqual(reset_data["username"], "roommate")
            with contextlib.closing(sb_user.connect()) as conn:
                rm_after = sb_user.get_user(conn, "roommate")
                self.assertNotEqual(rm_after["token"], old_token)
                self.assertNotEqual(rm_after["password"], old_password)
                self.assertEqual(reset_data["subscription"], sb_user.user_link(rm_after))

            # Old token is immediately rejected, new token works with expire header
            with self.assertRaises(urllib.error.HTTPError) as old_sub:
                request(f"/user/{old_token}/clash-campus-free")
            self.assertEqual(old_sub.exception.code, 403)
            old_sub.exception.close()

            with request(f"/user/{rm_after['token']}/clash-campus-free") as resp:
                self.assertEqual(resp.status, 200)
                expected_ts = sb_user.expires_at_unix_ts(future_day)
                self.assertIn(f"; expire={expected_ts}", resp.headers["Subscription-Userinfo"])
                cd_campus = resp.headers.get("Content-Disposition", "")
                self.assertIn('filename="campus-free"', cd_campus)
                self.assertIn("filename*=UTF-8''%E6%A0%A1%E5%9B%AD%E5%85%8D%E6%B5%81", cd_campus)
                self.assertNotIn(".yaml", cd_campus)

            with request(f"/user/{rm_after['token']}/proxies") as resp:
                self.assertEqual(resp.status, 200)
                self.assertIsNone(resp.headers.get("Content-Disposition"))

            with request(
                f"{admin_base}/api/users/roommate/profile",
                "PATCH",
                {"sub_mode": "normal"},
                write_headers,
            ) as resp:
                self.assertEqual(resp.status, 200)

            with request(f"/user/{rm_after['token']}/clash-campus-free") as resp:
                self.assertEqual(resp.status, 200)
                cd_normal = resp.headers.get("Content-Disposition", "")
                self.assertIn('filename="normal-proxy"', cd_normal)
                self.assertIn("filename*=UTF-8''%E7%A7%91%E5%AD%A6%E4%B8%8A%E7%BD%91", cd_normal)
                self.assertNotIn(".yaml", cd_normal)
                body_normal = resp.read().decode("utf-8")
                self.assertNotIn("🆓 免流节点", body_normal)
                self.assertIn("MATCH,🚀 节点选择", body_normal)
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_phase2_domain_normalization_etld_plus_1(self):
        self.assertEqual(sb_user.normalize_direct_domain("https://lib.neu.edu.cn/a/b?q=1"), "neu.edu.cn")
        self.assertEqual(sb_user.normalize_direct_domain("https://ieeexplore.ieee.org/document/123"), "ieee.org")
        self.assertEqual(sb_user.normalize_direct_domain("edu.cn"), "edu.cn")
        self.assertEqual(sb_user.normalize_direct_domain("DOMAIN-SUFFIX,www.cnki.net"), "cnki.net")
        self.assertEqual(sb_user.normalize_direct_domain("www.wanfangdata.com.cn:443"), "wanfangdata.com.cn")
        for invalid in ("", "localhost", "192.168.1.1", "http://[2001:db8::1]/", "bad domain.com"):
            with self.assertRaises(sb_user.ManagerError):
                sb_user.normalize_direct_domain(invalid)

    def test_phase2_access_stack_tracking_v4_v6_dual_idle(self):
        orig_exists = sb_user.command_exists
        orig_run = sb_user.run
        sb_user._last_family_counters.clear()
        sb_user._stack_prev_counters.clear()
        sb_user._stack_window.clear()
        sb_user._last_access_stack.clear()
        try:
            sb_user.command_exists = lambda name: name in {"iptables-save", "ip6tables-save"}
            with contextlib.closing(sb_user.connect()) as conn:
                sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
                sb_user.cmd_add(conn, argparse.Namespace(username="u_v6", quota_gb="10"))
                sb_user.cmd_add(conn, argparse.Namespace(username="u_v4", quota_gb="10"))
                sb_user.cmd_add(conn, argparse.Namespace(username="u_dual", quota_gb="10"))
                id_v6 = sb_user.get_user(conn, "u_v6")["id"]
                id_v4 = sb_user.get_user(conn, "u_v4")["id"]
                id_dual = sb_user.get_user(conn, "u_dual")["id"]
                uids = [id_v6, id_v4, id_dual]

                samples = [
                    (
                        f'[1:100] -A SBU_IN -p udp --dport 30002 -m comment --comment "SBU:{id_v4}:up" -j RETURN\n'
                        f'[1:100] -A SBU_IN -p udp --dport 30003 -m comment --comment "SBU:{id_dual}:up" -j RETURN\n',
                        f'[1:100] -A SBU_IN -p udp --dport 30001 -m comment --comment "SBU:{id_v6}:up" -j RETURN\n'
                        f'[1:100] -A SBU_IN -p udp --dport 30003 -m comment --comment "SBU:{id_dual}:up" -j RETURN\n',
                    ),
                    (
                        f'[2:600] -A SBU_IN -p udp --dport 30002 -m comment --comment "SBU:{id_v4}:up" -j RETURN\n'
                        f'[2:600] -A SBU_IN -p udp --dport 30003 -m comment --comment "SBU:{id_dual}:up" -j RETURN\n',
                        f'[2:600] -A SBU_IN -p udp --dport 30001 -m comment --comment "SBU:{id_v6}:up" -j RETURN\n'
                        f'[2:600] -A SBU_IN -p udp --dport 30003 -m comment --comment "SBU:{id_dual}:up" -j RETURN\n',
                    ),
                ]
                idx = {"n": 0}

                def fake_run(cmd, **_kwargs):
                    v4_out, v6_out = samples[idx["n"]]
                    return subprocess.CompletedProcess(
                        cmd, 0, v4_out if cmd[0] == "iptables-save" else v6_out, ""
                    )

                sb_user.run = fake_run
                sb_user.read_counters()
                sb_user.update_access_stacks(sb_user._last_family_counters, uids, now=100.0)
                idx["n"] = 1
                sb_user.read_counters()
                sb_user.update_access_stacks(sb_user._last_family_counters, uids, now=105.0)

                self.assertEqual(sb_user.get_user_access_stack(id_v6, now=110.0), ("ipv6", "ipv6"))
                self.assertEqual(sb_user.get_user_access_stack(id_v4, now=110.0), ("ipv4", "ipv4"))
                self.assertEqual(sb_user.get_user_access_stack(id_dual, now=110.0), ("dual", "dual"))
                # After 60s window expires, becomes idle but preserves last_access_stack
                self.assertEqual(sb_user.get_user_access_stack(id_v6, now=170.0), ("idle", "ipv6"))
                self.assertEqual(sb_user.get_user_access_stack(id_dual, now=170.0), ("idle", "dual"))
        finally:
            sb_user.command_exists = orig_exists
            sb_user.run = orig_run
            sb_user._last_family_counters.clear()
            sb_user._stack_prev_counters.clear()
            sb_user._stack_window.clear()
            sb_user._last_access_stack.clear()

    def test_phase2_custom_direct_legacy_template_injection_idempotency(self):
        legacy_template = """mixed-port: 7890
proxy-providers:
  所有节点:
    type: http
    url: http://192.0.2.1:8080/old-token/proxies
    interval: 3600
  仅IPv6节点:
    type: http
    url: http://192.0.2.1:8080/old-token/proxies
    interval: 3600
rule-providers:
  direct-whitelist:
    type: http
    behavior: classical
    url: https://example.invalid/direct.yaml
    path: ./ruleset/direct-whitelist.yaml
    interval: 300
  custom-direct:
    type: http
    behavior: classical
    format: yaml
    url: "http://127.0.0.1:18081/user/old/direct-rules"
    path: ./ruleset/custom-direct.yaml
    interval: 300
  reject:
    type: http
    behavior: domain
    url: https://example.invalid/reject.txt
    path: ./ruleset/reject.yaml
    interval: 86400
proxies:
proxy-groups:
  - name: ♻️ 自动选择
    type: url-test
    use: ['仅IPv6节点']
  - name: 🆓 免流节点
    type: select
    proxies: ['♻️ 自动选择']
  - name: 🛑 全球拦截
    type: select
    proxies: [REJECT, DIRECT]
rules:
  - RULE-SET,direct-whitelist,DIRECT
  - RULE-SET,custom-direct,DIRECT
  - RULE-SET,reject,🛑 全球拦截
  - MATCH,🆓 免流节点
"""
        (sb_user.SUBSCRIBE_DIR / "clash-campus-free").write_text(legacy_template, encoding="utf-8")
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(conn, argparse.Namespace(username="norm", quota_gb="10", sub_mode="normal"))
            sb_user.save_direct_rules_config(conn, {
                "enabled_groups": ["cn_papers", "custom"],
                "disabled_domains": ["duxiu.com"],
                "custom_entries": [
                    {"group": "custom", "domain": "https://lib.neu.edu.cn/books", "label": "东大", "enabled": True}
                ],
            })
            sb_user.render_subscriptions(conn)
            sb_user.render_subscriptions(conn)
            for uname in ("admin", "norm"):
                u = sb_user.get_user(conn, uname)
                cfg = (sb_user.USERS_DIR / u["token"] / "clash-campus-free").read_text(encoding="utf-8")
                self.assertNotIn("custom-direct:", cfg)
                self.assertNotIn("RULE-SET,custom-direct,DIRECT", cfg)
                self.assertEqual(cfg.count("  - DOMAIN-SUFFIX,cnki.net,DIRECT"), 1)
                self.assertEqual(cfg.count("  - DOMAIN-SUFFIX,neu.edu.cn,DIRECT"), 1)
                self.assertNotIn("DOMAIN-SUFFIX,duxiu.com,DIRECT", cfg)
                self.assertLess(
                    cfg.index("  - DOMAIN-SUFFIX,cnki.net,DIRECT"),
                    cfg.index("RULE-SET,reject,🛑 全球拦截"),
                )

    def test_phase2_web_api_system_and_direct_rules(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_init(conn, argparse.Namespace())
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="10"))
            admin_token = sb_user.get_user(conn, "admin")["token"]
            alice_token = sb_user.get_user(conn, "alice")["token"]

        server = sb_user.create_web_server(0)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        origin = f"http://127.0.0.1:{server.server_address[1]}"
        admin_base = "/admin"
        write_headers = {"X-SB-Admin": "1"}

        def request(path, method="GET", payload=None, headers=None):
            body = None if payload is None else json.dumps(payload).encode("utf-8")
            req_headers = {"Accept": "application/json", **(headers or {})}
            if method != "GET":
                req_headers.setdefault("Content-Type", "application/json")
            req = urllib.request.Request(origin + path, data=body, headers=req_headers, method=method)
            return urllib.request.urlopen(req, timeout=5)

        try:
            # GET api/system returns safe DRY_RUN placeholders and 403 for non-admin
            with request(f"{admin_base}/api/system") as resp:
                self.assertEqual(resp.status, 200)
                sys_data = json.load(resp)
            self.assertEqual(sys_data["sing_box"]["active_state"], "dry-run")
            self.assertFalse(sys_data["sing_box"]["available"])
            self.assertIsNone(sys_data["sing_box"]["uptime_seconds"])
            self.assertIn("disk", sys_data)
            self.assertIn("refreshed_at", sys_data)

            with self.assertRaises(urllib.error.HTTPError) as non_admin_sys:
                request(f"/user/{alice_token}/api/system")
            self.assertEqual(non_admin_sys.exception.code, 404)
            non_admin_sys.exception.close()

            # Default direct-rules for alice -> enabled_groups=['custom'], no entries -> payload: []
            with request(f"/user/{alice_token}/direct-rules") as resp:
                self.assertEqual(resp.status, 200)
                self.assertEqual(resp.read().decode("utf-8"), "payload: []\n")

            # GET api/direct-rules returns presets and defaults
            with request(f"{admin_base}/api/direct-rules") as resp:
                dr = json.load(resp)
            self.assertEqual(dr["enabled_groups"], ["custom"])
            self.assertIn("cn_papers", dr["presets"])
            self.assertIn("en_papers", dr["presets"])

            # PUT api/direct-rules with >4KB payload (verifies 64KB limit) + eTLD+1 normalization
            bulk_entries = [
                {
                    "group": "custom",
                    "domain": f"https://sub{i}.example{i}.org/path",
                    "label": f"站点{i}",
                    "enabled": True,
                }
                for i in range(120)
            ]
            bulk_entries.append({
                "group": "custom",
                "domain": "https://lib.neu.edu.cn/books",
                "label": "东大图书馆",
                "enabled": True,
            })
            put_body = {
                "enabled_groups": ["cn_papers", "campus_common", "custom"],
                "disabled_domains": ["duxiu.com"],
                "custom_entries": bulk_entries,
            }
            self.assertGreater(len(json.dumps(put_body).encode("utf-8")), 4096)
            with request(f"{admin_base}/api/direct-rules", "PUT", put_body, write_headers) as resp:
                self.assertEqual(resp.status, 200)
                updated_dr = json.load(resp)
            self.assertIn("cn_papers", updated_dr["enabled_groups"])

            # Verify PUT api/direct-rules immediately re-rendered user subscriptions with inlined rules
            alice_cfg_after_put = (sb_user.USERS_DIR / alice_token / "clash-campus-free").read_text(encoding="utf-8")
            self.assertIn("  - DOMAIN-SUFFIX,cnki.net,DIRECT", alice_cfg_after_put)
            self.assertIn("  - DOMAIN-SUFFIX,edu.cn,DIRECT", alice_cfg_after_put)
            self.assertNotIn("custom-direct:", alice_cfg_after_put)

            # Restrict alice's direct_rule_groups to only ['cn_papers', 'custom'] (excludes campus_common)
            with request(
                f"{admin_base}/api/users/alice/direct-rules",
                "PATCH",
                {"groups": ["cn_papers", "custom"]},
                write_headers,
            ) as resp:
                self.assertEqual(resp.status, 200)
                patch_res = json.load(resp)
            self.assertEqual(patch_res["direct_rule_groups"], ["cn_papers", "custom"])

            # Verify PATCH api/users/alice/direct-rules immediately updated alice's subscription
            alice_cfg_after_patch = (sb_user.USERS_DIR / alice_token / "clash-campus-free").read_text(encoding="utf-8")
            self.assertIn("  - DOMAIN-SUFFIX,cnki.net,DIRECT", alice_cfg_after_patch)
            self.assertIn("  - DOMAIN-SUFFIX,neu.edu.cn,DIRECT", alice_cfg_after_patch)
            self.assertNotIn("  - DOMAIN-SUFFIX,edu.cn,DIRECT", alice_cfg_after_patch)

            # Verify GET /user/<alice>/direct-rules computes intersection and excludes disabled_domains
            with request(f"/user/{alice_token}/direct-rules") as resp:
                yaml_text = resp.read().decode("utf-8")
            self.assertIn("  - DOMAIN-SUFFIX,cnki.net", yaml_text)
            self.assertIn("  - DOMAIN-SUFFIX,neu.edu.cn", yaml_text)
            self.assertNotIn("DOMAIN-SUFFIX,duxiu.com", yaml_text)
            self.assertNotIn("  - DOMAIN-SUFFIX,edu.cn\n", yaml_text)

            # Disabled user gets 403 on /direct-rules
            with request(
                f"{admin_base}/api/users/alice/status",
                "PATCH",
                {"enabled": False},
                write_headers,
            ) as resp:
                self.assertEqual(resp.status, 200)
            with self.assertRaises(urllib.error.HTTPError) as disabled_dr:
                request(f"/user/{alice_token}/direct-rules")
            self.assertEqual(disabled_dr.exception.code, 403)
            disabled_dr.exception.close()
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_phase3_daily_usage_accumulation_zero_delta_and_pruning(self):
        orig_reader = sb_user.read_counters
        try:
            with contextlib.closing(sb_user.connect()) as conn:
                sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
                sb_user.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="10"))
                alice_id = sb_user.get_user(conn, "alice")["id"]
                today = sb_user.today_cn_str()
                today_dt = dt.date.fromisoformat(today)
                old_day = (today_dt - dt.timedelta(days=40)).isoformat()
                keep_day = (today_dt - dt.timedelta(days=10)).isoformat()

                # Seed 1 old row (>35d) and 1 recent row
                conn.execute(
                    "INSERT INTO daily_usage(day, user_id, upload_bytes, download_bytes) VALUES (?,?,?,?)",
                    (old_day, alice_id, 100, 200),
                )
                conn.execute(
                    "INSERT INTO daily_usage(day, user_id, upload_bytes, download_bytes) VALUES (?,?,?,?)",
                    (keep_day, alice_id, 300, 400),
                )
                conn.commit()

                # Zero-delta poll with enforce_policy=False skips daily_usage write & pruning
                sb_user.read_counters = lambda: (
                    {alice_id: {"up": 0, "down": 0}},
                    {(alice_id, "up"), (alice_id, "down")},
                )
                sb_user.collect_usage(conn, render=False, enforce_policy=False)
                self.assertIsNone(
                    conn.execute(
                        "SELECT 1 FROM daily_usage WHERE day=? AND user_id=?", (today, alice_id)
                    ).fetchone()
                )
                self.assertIsNotNone(
                    conn.execute(
                        "SELECT 1 FROM daily_usage WHERE day=? AND user_id=?", (old_day, alice_id)
                    ).fetchone()
                )

                # Two positive counter deltas accumulate into today's daily_usage row
                samples = iter([
                    ({alice_id: {"up": 1000, "down": 2500}}, {(alice_id, "up"), (alice_id, "down")}),
                    ({alice_id: {"up": 1400, "down": 3100}}, {(alice_id, "up"), (alice_id, "down")}),
                ])
                sb_user.read_counters = lambda: next(samples)
                sb_user.collect_usage(conn, render=False, enforce_policy=False)
                sb_user.collect_usage(conn, render=False, enforce_policy=True)

                today_row = conn.execute(
                    "SELECT upload_bytes, download_bytes FROM daily_usage WHERE day=? AND user_id=?",
                    (today, alice_id),
                ).fetchone()
                self.assertIsNotNone(today_row)
                self.assertEqual(today_row["upload_bytes"], 1400)
                self.assertEqual(today_row["download_bytes"], 3100)

                # enforce_policy=True pruned >35-day old row but kept 10-day old row
                self.assertIsNone(
                    conn.execute(
                        "SELECT 1 FROM daily_usage WHERE day=? AND user_id=?", (old_day, alice_id)
                    ).fetchone()
                )
                self.assertIsNotNone(
                    conn.execute(
                        "SELECT 1 FROM daily_usage WHERE day=? AND user_id=?", (keep_day, alice_id)
                    ).fetchone()
                )
        finally:
            sb_user.read_counters = orig_reader

    def test_phase3_web_api_history_and_retention_on_delete(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_init(conn, argparse.Namespace())
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="10"))
            sb_user.cmd_add(conn, argparse.Namespace(username="bob", quota_gb="10"))
            admin_token = sb_user.get_user(conn, "admin")["token"]
            alice_id = sb_user.get_user(conn, "alice")["id"]
            bob_id = sb_user.get_user(conn, "bob")["id"]
            today = sb_user.today_cn_str()
            yesterday = (dt.date.fromisoformat(today) - dt.timedelta(days=1)).isoformat()

            conn.execute(
                "INSERT INTO daily_usage(day, user_id, upload_bytes, download_bytes) VALUES (?,?,?,?)",
                (today, alice_id, 1000, 2000),
            )
            conn.execute(
                "INSERT INTO daily_usage(day, user_id, upload_bytes, download_bytes) VALUES (?,?,?,?)",
                (yesterday, bob_id, 5000, 7000),
            )
            conn.commit()
            # Delete bob; his daily_usage rows must remain in server-wide totals
            sb_user.cmd_delete(conn, argparse.Namespace(username="bob", yes=True))

        server = sb_user.create_web_server(0)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        origin = f"http://127.0.0.1:{server.server_address[1]}"
        admin_base = "/admin"

        def get_json(path):
            req = urllib.request.Request(origin + path, headers={"Accept": "application/json"})
            with urllib.request.urlopen(req, timeout=5) as resp:
                self.assertEqual(resp.status, 200)
                return json.load(resp)

        try:
            # Server-wide 30-day history includes deleted bob + active alice, zero-filled to 30 days
            srv = get_json(f"{admin_base}/api/history?days=30")
            self.assertEqual(srv["days"], 30)
            self.assertEqual(srv["username"], "")
            self.assertEqual(len(srv["series"]), 30)
            self.assertEqual(srv["series"][-1]["day"], today)
            self.assertEqual(srv["series"][-1]["used_bytes"], 3000)
            self.assertEqual(srv["series"][-2]["day"], yesterday)
            self.assertEqual(srv["series"][-2]["used_bytes"], 12000)
            self.assertEqual(srv["series"][0]["used_bytes"], 0)
            self.assertEqual(srv["total_upload_bytes"], 6000)
            self.assertEqual(srv["total_download_bytes"], 9000)
            self.assertEqual(srv["total_used_bytes"], 15000)

            # Per-user history for alice only includes alice
            alice_hist = get_json(f"{admin_base}/api/history?days=30&username=alice")
            self.assertEqual(alice_hist["username"], "alice")
            self.assertEqual(len(alice_hist["series"]), 30)
            self.assertEqual(alice_hist["total_upload_bytes"], 1000)
            self.assertEqual(alice_hist["total_download_bytes"], 2000)
            self.assertEqual(alice_hist["total_used_bytes"], 3000)

            # 404 on unknown/deleted user
            with self.assertRaises(urllib.error.HTTPError) as unknown_u:
                get_json(f"{admin_base}/api/history?days=30&username=bob")
            self.assertEqual(unknown_u.exception.code, 404)
            unknown_u.exception.close()

            # 400 on invalid days
            for bad_days in ("0", "36", "abc"):
                with self.assertRaises(urllib.error.HTTPError) as bad_req:
                    get_json(f"{admin_base}/api/history?days={bad_days}")
                self.assertEqual(bad_req.exception.code, 400)
                bad_req.exception.close()
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_direct_rules_connectivity_check_and_ssrf_guard(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_init(conn, argparse.Namespace())
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))

        self.assertFalse(sb_user._is_public_ip("127.0.0.1"))
        self.assertFalse(sb_user._is_public_ip("10.0.0.1"))
        self.assertFalse(sb_user._is_public_ip("169.254.169.254"))
        self.assertFalse(sb_user._is_public_ip("192.168.1.1"))
        self.assertTrue(sb_user._is_public_ip("8.8.8.8"))

        orig_probe = sb_user._probe_host_tcp_tls

        def fake_probe(host, timeout=2.5):
            if host == "cnki.net":
                return True, 42, ""
            if host == "www.ieee.org":
                return True, 215, ""
            if host == "bad-domain.invalid":
                return False, None, "DNS 解析失败"
            return False, None, "连接超时或被拒绝"

        sb_user._probe_host_tcp_tls = fake_probe
        server = sb_user.create_web_server(0)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        origin = f"http://127.0.0.1:{server.server_address[1]}"
        try:
            req = urllib.request.Request(
                origin + "/admin/api/direct-rules/check",
                data=json.dumps({"domains": ["https://www.cnki.net/a", "ieee.org", "edu.cn", "bad-domain.invalid"]}).encode("utf-8"),
                headers={"Accept": "application/json", "Content-Type": "application/json", "X-SB-Admin": "1"},
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=5) as resp:
                self.assertEqual(resp.status, 200)
                data = json.load(resp)
            by_dom = {item["domain"]: item for item in data["results"]}
            self.assertTrue(by_dom["cnki.net"]["ok"])
            self.assertEqual(by_dom["cnki.net"]["latency_ms"], 42)
            self.assertTrue(by_dom["ieee.org"]["ok"])
            self.assertEqual(by_dom["ieee.org"]["latency_ms"], 215)
            self.assertTrue(by_dom["edu.cn"]["ok"])
            self.assertEqual(by_dom["edu.cn"]["status"], "suffix")
            self.assertFalse(by_dom["bad-domain.invalid"]["ok"])
            self.assertIsNone(by_dom["bad-domain.invalid"]["latency_ms"])
            self.assertEqual(data["summary"]["ok"], 3)
            self.assertEqual(data["summary"]["fail"], 1)
            self.assertEqual(data["summary"]["avg_latency_ms"], 128)

            # Proxied unauthenticated request MUST return 403
            unauth = urllib.request.Request(
                origin + "/admin/api/direct-rules/check",
                data=json.dumps({"domains": ["cnki.net"]}).encode("utf-8"),
                headers={"Accept": "application/json", "Content-Type": "application/json", "X-SB-Admin": "1", "X-Forwarded-For": "203.0.113.10"},
                method="POST",
            )
            with self.assertRaises(urllib.error.HTTPError) as denied:
                urllib.request.urlopen(unauth, timeout=5)
            self.assertEqual(denied.exception.code, 403)
            denied.exception.close()
        finally:
            sb_user._probe_host_tcp_tls = orig_probe
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_ip_assignment_filters_proxies_and_generates_outbound_routes(self):
        (sb_user.SUBSCRIBE_DIR / "proxies").write_text(
            'proxies:\n'
            '  - {name: "hy2 [2001:db8::1]", type: hysteria2, server: 2001:db8::1, port: 11451, up: "200 Mbps", down: "1000 Mbps", password: base-password, sni: example.com, skip-cert-verify: false, fingerprint: AA:BB}\n'
            '  - {name: "hy2 [2001:db8::2]", type: hysteria2, server: 2001:db8::2, port: 11451, up: "200 Mbps", down: "1000 Mbps", password: base-password, sni: example.com, skip-cert-verify: false, fingerprint: AA:BB}\n'
            '  - {name: "hy2 [198.51.100.2]", type: hysteria2, server: 198.51.100.2, port: 11451, up: "200 Mbps", down: "1000 Mbps", password: base-password, sni: example.com, skip-cert-verify: false, fingerprint: AA:BB}\n'
            '  - {name: "tuic [2001:db8::1]", type: tuic, server: 2001:db8::1, port: 11452, uuid: 00000000-0000-4000-8000-000000000001, password: base-password, alpn: [h3], udp-relay-mode: native, congestion-controller: bbr, sni: example.com, skip-cert-verify: false, fingerprint: AA:BB}\n'
            '  - {name: "tuic [2001:db8::2]", type: tuic, server: 2001:db8::2, port: 11452, uuid: 00000000-0000-4000-8000-000000000001, password: base-password, alpn: [h3], udp-relay-mode: native, congestion-controller: bbr, sni: example.com, skip-cert-verify: false, fingerprint: AA:BB}\n',
            encoding="utf-8",
        )
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(
                conn,
                argparse.Namespace(
                    username="alice",
                    quota_gb="50",
                    assigned_ips=["2001:db8::2", "198.51.100.2"],
                ),
            )
            alice = sb_user.get_user(conn, "alice")
            proxies_txt = (sb_user.USERS_DIR / alice["token"] / "proxies").read_text(encoding="utf-8")
            self.assertIn("server: 2001:db8::2", proxies_txt)
            self.assertIn("server: 198.51.100.2", proxies_txt)
            self.assertNotIn("server: 2001:db8::1", proxies_txt)

            out_conf = sb_user.CONF_DIR / sb_user.OUTBOUND_ROUTES_CONF_NAME
            self.assertTrue(out_conf.is_file())
            out_data = json.loads(out_conf.read_text(encoding="utf-8"))
            self.assertEqual(len(out_data["outbounds"]), 1)
            ob = out_data["outbounds"][0]
            self.assertEqual(ob["type"], "direct")
            self.assertEqual(ob["inet4_bind_address"], "198.51.100.2")
            self.assertEqual(ob["inet6_bind_address"], "2001:db8::2")
            rule = out_data["route"]["rules"][0]
            self.assertEqual(rule["outbound"], ob["tag"])
            self.assertIn(f"sb-user-{alice['id']}-alice", rule["inbound"])
            self.assertIn(f"sb-user-tuic-{alice['id']}-alice", rule["inbound"])

            # Clearing assigned_ips removes the outbound routes file
            conn.execute("UPDATE users SET assigned_ips='[]' WHERE username='alice'")
            conn.commit()
            sb_user.render_inbounds(conn)
            self.assertFalse(out_conf.exists())

    def test_speed_limits_hysteria2_tuic_tc_and_web_api(self):
        (sb_user.SUBSCRIBE_DIR / "proxies").write_text(
            'proxies:\n'
            '  - {name: "hy2 [2001:db8::1]", type: hysteria2, server: 2001:db8::1, port: 11451, up: "200 Mbps", down: "1000 Mbps", password: base-password, sni: example.com, skip-cert-verify: false, fingerprint: AA:BB}\n'
            '  - {name: "hy2 [198.51.100.2]", type: hysteria2, server: 198.51.100.2, port: 11451, up: "200 Mbps", down: "1000 Mbps", password: base-password, sni: example.com, skip-cert-verify: false, fingerprint: AA:BB}\n'
            '  - {name: "tuic [2001:db8::1]", type: tuic, server: 2001:db8::1, port: 11452, uuid: 00000000-0000-4000-8000-000000000001, password: base-password, alpn: [h3], udp-relay-mode: native, congestion-controller: bbr, sni: example.com, skip-cert-verify: false, fingerprint: AA:BB}\n',
            encoding="utf-8",
        )
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
        server = sb_user.SbUserWebServer(("127.0.0.1", 0), sb_user.AdminWebHandler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        origin = f"http://127.0.0.1:{server.server_address[1]}"
        write_headers = {"Accept": "application/json", "Content-Type": "application/json", "X-SB-Admin": "1"}
        try:
            # Create user with speed limits + assigned IP via Web API
            req = urllib.request.Request(
                origin + "/admin/api/users",
                data=json.dumps({
                    "username": "bob",
                    "quota_gb": 50,
                    "down_mbps": 120,
                    "up_mbps": 40,
                    "assigned_ips": ["2001:db8::1"],
                }).encode("utf-8"),
                headers=write_headers,
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=5) as resp:
                self.assertEqual(resp.status, 201)

            # Verify Hysteria2 server inbound direction (server up=client down, server down=client up)
            with contextlib.closing(sb_user.connect()) as conn:
                bob = sb_user.get_user(conn, "bob")
            hy2_conf = json.loads(
                (sb_user.CONF_DIR / f"30_sbuser_{bob['id']}_hysteria2_inbounds.json").read_text(encoding="utf-8")
            )
            inb = hy2_conf["inbounds"][0]
            self.assertFalse(inb["ignore_client_bandwidth"])
            self.assertEqual(inb["up_mbps"], 120)
            self.assertEqual(inb["down_mbps"], 40)

            # Verify Clash proxies line reflects client perspective
            proxies_txt = (sb_user.USERS_DIR / bob["token"] / "proxies").read_text(encoding="utf-8")
            self.assertIn('down: "120 Mbps"', proxies_txt)
            self.assertIn('up: "40 Mbps"', proxies_txt)
            self.assertNotIn("198.51.100.2", proxies_txt)

            # Verify GET /admin/api/users exposes available_ips and user fields
            with urllib.request.urlopen(origin + "/admin/api/users", timeout=5) as resp:
                overview = json.load(resp)
            avail = {item["ip"] for item in overview["available_ips"]}
            self.assertEqual(avail, {"2001:db8::1", "198.51.100.2"})
            bob_item = next(u for u in overview["users"] if u["username"] == "bob")
            self.assertEqual(bob_item["down_mbps"], 120)
            self.assertEqual(bob_item["up_mbps"], 40)
            self.assertEqual(bob_item["assigned_ips"], ["2001:db8::1"])

            # Verify invalid/unavailable IP is rejected with 400
            bad_req = urllib.request.Request(
                origin + "/admin/api/users/bob/profile",
                data=json.dumps({"assigned_ips": ["203.0.113.99"]}).encode("utf-8"),
                headers=write_headers,
                method="PATCH",
            )
            with self.assertRaises(urllib.error.HTTPError) as bad_err:
                urllib.request.urlopen(bad_req, timeout=5)
            self.assertEqual(bad_err.exception.code, 400)
            bad_err.exception.close()

            # Verify TUIC Linux tc command synthesis when DRY_RUN=False
            recorded: list[list[str]] = []
            orig_dry = sb_user.DRY_RUN
            orig_exists = sb_user.command_exists
            orig_run = sb_user.run
            try:
                sb_user.DRY_RUN = False
                sb_user.command_exists = lambda name: name in {"tc", "ip", "iptables", "ip6tables"}
                def fake_run(cmd, *, check=True, capture=False):
                    recorded.append(list(cmd))
                    stdout = "default via 198.51.100.1 dev eth0\n" if cmd[:3] == ["ip", "route", "show"] else ""
                    return subprocess.CompletedProcess(cmd, 0, stdout, "")
                sb_user.run = fake_run
                with contextlib.closing(sb_user.connect()) as conn:
                    sb_user.sync_tuic_tc_limits(conn)
            finally:
                sb_user.DRY_RUN = orig_dry
                sb_user.command_exists = orig_exists
                sb_user.run = orig_run

            self.assertTrue(any(cmd[:3] == ["tc", "qdisc", "add"] and "htb" in cmd for cmd in recorded))
            self.assertTrue(any(cmd[:3] == ["tc", "class", "add"] and "120mbit" in cmd for cmd in recorded))
            self.assertTrue(any(cmd[:3] == ["tc", "filter", "add"] and "fw" in cmd for cmd in recorded))
            self.assertTrue(any(cmd[0] == "ip6tables" and "-t" in cmd and "mangle" in cmd and str(bob["tuic_port"]) in cmd for cmd in recorded))
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_audit_tc_hex_classid_failure_cleanup_and_reboot_recovery(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(conn, argparse.Namespace(username="highid", quota_gb="10", down_mbps=80))
            sb_user.set_qos_enabled(conn, False)
            # Force a high autoincrement id (>9999) to verify tc hex classid never overflows 16-bit
            conn.execute("UPDATE users SET id=12345 WHERE username='highid'")
            conn.commit()

            recorded: list[list[str]] = []
            orig_dry = sb_user.DRY_RUN
            orig_exists = sb_user.command_exists
            orig_run = sb_user.run
            try:
                sb_user.DRY_RUN = False
                sb_user.command_exists = lambda name: name in {"tc", "ip", "iptables", "ip6tables"}

                def ok_run(cmd, *, check=True, capture=False):
                    recorded.append(list(cmd))
                    stdout = "default via 198.51.100.1 dev eth0\n" if cmd[:3] == ["ip", "route", "show"] else ""
                    return subprocess.CompletedProcess(cmd, 0, stdout, "")

                sb_user.run = ok_run
                sb_user.sync_tuic_tc_limits(conn)
                class_cmds = [c for c in recorded if c[:3] == ["tc", "class", "add"] and "80mbit" in c]
                filter_cmds = [c for c in recorded if c[:3] == ["tc", "filter", "add"] and "fw" in c]
                mangle_cmds = [c for c in recorded if c[0] == "iptables" and "--set-mark" in c]
                self.assertEqual(len(class_cmds), 1)
                self.assertIn("1:10", class_cmds[0])
                self.assertIn("0x2710", filter_cmds[0])
                self.assertIn("1:10", filter_cmds[0])
                self.assertIn("0x2710", mangle_cmds[0])

                # If tc qdisc add fails, orphaned mangle rules must be cleaned up
                recorded.clear()
                deleted_hooks: set[str] = set()

                def fail_qdisc_run(cmd, *, check=True, capture=False):
                    recorded.append(list(cmd))
                    if cmd[:3] == ["ip", "route", "show"]:
                        return subprocess.CompletedProcess(cmd, 0, "default via 198.51.100.1 dev eth0\n", "")
                    if cmd[:3] == ["tc", "qdisc", "add"]:
                        return subprocess.CompletedProcess(cmd, 2, "", "RTNETLINK answers: Operation not supported")
                    if "-C" in cmd and sb_user.TC_MANGLE_CHAIN in cmd:
                        rc = 1 if cmd[0] in deleted_hooks else 0
                        return subprocess.CompletedProcess(cmd, rc, "", "")
                    if "-D" in cmd and sb_user.TC_MANGLE_CHAIN in cmd:
                        deleted_hooks.add(cmd[0])
                        return subprocess.CompletedProcess(cmd, 0, "", "")
                    return subprocess.CompletedProcess(cmd, 0, "", "")

                sb_user.run = fail_qdisc_run
                sb_user.sync_tuic_tc_limits(conn)
                self.assertTrue(
                    any(c[0] == "iptables" and "-X" in c and sb_user.TC_MANGLE_CHAIN in c for c in recorded)
                )

                # Reboot recovery: collect_usage restores tc limits when counter chains are missing
                recorded.clear()
                sb_user.run = ok_run
                sb_user.collect_usage(conn, render=False, enforce_policy=True)
                self.assertTrue(any(c[:3] == ["tc", "class", "add"] and "80mbit" in c for c in recorded))
            finally:
                sb_user.DRY_RUN = orig_dry
                sb_user.command_exists = orig_exists
                sb_user.run = orig_run

    def test_audit_proxy_synthesis_missing_up_down_ssrf_and_profile_policy(self):
        # SSRF guard blocks IPv4-mapped IPv6 and CGNAT
        self.assertFalse(sb_user._is_public_ip("::ffff:127.0.0.1"))
        self.assertFalse(sb_user._is_public_ip("::ffff:169.254.169.254"))
        self.assertFalse(sb_user._is_public_ip("100.64.0.1"))
        self.assertTrue(sb_user._is_public_ip("1.1.1.1"))

        # Proxy template without up/down fields and only one IP
        (sb_user.SUBSCRIBE_DIR / "proxies").write_text(
            'proxies:\n'
            '  - {name: "hy2 [2001:db8::1]", type: hysteria2, server: 2001:db8::1, port: 11451, password: base-password}\n'
            '  - {name: "tuic [2001:db8::1]", type: tuic, server: 2001:db8::1, port: 11452, uuid: 00000000-0000-4000-8000-000000000001, password: base-password}\n',
            encoding="utf-8",
        )
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(
                conn,
                argparse.Namespace(
                    username="extraip",
                    quota_gb="20",
                    assigned_ips=["198.51.100.9"],
                    down_mbps=60,
                    up_mbps=20,
                ),
            )
            u = sb_user.get_user(conn, "extraip")
            proxies_txt = (sb_user.USERS_DIR / u["token"] / "proxies").read_text(encoding="utf-8")
            # Must synthesize 198.51.100.9 instead of falling back to 2001:db8::1
            self.assertIn("server: 198.51.100.9", proxies_txt)
            self.assertNotIn("server: 2001:db8::1", proxies_txt)
            # Must inject up/down into Hysteria2 line even when template omitted them
            self.assertIn('up: "20 Mbps"', proxies_txt)
            self.assertIn('down: "60 Mbps"', proxies_txt)

        # Profile PATCH setting both down_mbps and past expires_at must still enforce expiry immediately
        server = sb_user.create_web_server(0)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        origin = f"http://127.0.0.1:{server.server_address[1]}"
        write_headers = {"Accept": "application/json", "Content-Type": "application/json", "X-SB-Admin": "1"}
        try:
            req = urllib.request.Request(
                origin + "/admin/api/users/extraip/profile",
                data=json.dumps({"down_mbps": 50, "expires_at": "2020-01-01"}).encode("utf-8"),
                headers=write_headers,
                method="PATCH",
            )
            with urllib.request.urlopen(req, timeout=5) as resp:
                self.assertEqual(resp.status, 200)
            with contextlib.closing(sb_user.connect()) as conn:
                u2 = sb_user.get_user(conn, "extraip")
                self.assertEqual(u2["enabled"], 0)
                self.assertEqual(u2["disabled_reason"], "expired")
                self.assertEqual(u2["down_mbps"], 50)

                # Verify Set-Cookie includes Secure when X-Forwarded-Proto: https
                login_tok = sb_user.create_admin_login_token(conn)
            no_redirect = urllib.request.build_opener(urllib.request.HTTPRedirectHandler())

            class _NoRedirect(urllib.request.HTTPRedirectHandler):
                def redirect_request(self, req, fp, code, msg, headers, newurl):
                    return None

            opener = urllib.request.build_opener(_NoRedirect())
            https_req = urllib.request.Request(
                f"{origin}/admin/login/{login_tok}",
                headers={"X-Forwarded-For": "203.0.113.5", "X-Forwarded-Proto": "https"},
            )
            try:
                opener.open(https_req, timeout=5)
                self.fail("Expected 302 redirect")
            except urllib.error.HTTPError as redir:
                self.assertEqual(redir.code, 302)
                self.assertIn("; Secure;", redir.headers["Set-Cookie"])
                redir.close()
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_three_tier_qos_and_admin_unlimited_guardrail(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_init(conn, argparse.Namespace())
            # Admin created with attempted limits must still be forced unlimited + admin priority
            sb_user.cmd_add(
                conn,
                argparse.Namespace(
                    username="admin",
                    quota_gb="10",
                    down_mbps=50,
                    up_mbps=20,
                    assigned_ips=["2001:db8::1"],
                    priority="standard",
                ),
            )
            admin_row = sb_user.get_user(conn, "admin")
            self.assertEqual(admin_row["priority"], "admin")
            self.assertEqual(admin_row["quota_bytes"], 0)
            self.assertEqual(admin_row["down_mbps"], 0)
            self.assertEqual(admin_row["up_mbps"], 0)
            self.assertEqual(admin_row["assigned_ips"], "[]")
            self.assertTrue(sb_user.qos_enabled(conn))
            self.assertEqual(sb_user.qos_total_mbps(conn), 500)

            sb_user.cmd_add(
                conn,
                argparse.Namespace(username="vipuser", quota_gb="50", priority="vip", down_mbps=200),
            )
            sb_user.cmd_add(
                conn,
                argparse.Namespace(username="stduser", quota_gb="50", priority="standard", down_mbps=60),
            )
            vip_row = sb_user.get_user(conn, "vipuser")
            std_row = sb_user.get_user(conn, "stduser")

            # Verify 3-tier HTB + prio 0/1/2 + fq_codel + Hy2&TUIC dual-port fwmark synthesis
            recorded: list[list[str]] = []
            orig_dry = sb_user.DRY_RUN
            orig_exists = sb_user.command_exists
            orig_run = sb_user.run
            try:
                sb_user.DRY_RUN = False
                sb_user.command_exists = lambda name: name in {"tc", "ip", "iptables", "ip6tables"}

                def fake_run(cmd, *, check=True, capture=False):
                    recorded.append(list(cmd))
                    stdout = "default via 198.51.100.1 dev eth0\n" if cmd[:3] == ["ip", "route", "show"] else ""
                    if cmd[:3] == ["tc", "qdisc", "show"]:
                        stdout = "qdisc htb 1: root refcnt 2 default 99\n"
                    return subprocess.CompletedProcess(cmd, 0, stdout, "")

                sb_user.run = fake_run
                sb_user.sync_qos_and_tc_limits(conn)

                self.assertTrue(any(c[:3] == ["tc", "qdisc", "add"] and "default" in c and "99" in c for c in recorded))
                self.assertTrue(any(c[:3] == ["tc", "class", "add"] and "1:1" in c and "500mbit" in c for c in recorded))
                self.assertTrue(any(c[:3] == ["tc", "class", "add"] and "1:99" in c and "prio" in c and "0" in c for c in recorded))
                self.assertTrue(any(c[:3] == ["tc", "class", "add"] and "1:10" in c and "prio" in c and "225mbit" in c for c in recorded))
                self.assertTrue(any(c[:3] == ["tc", "class", "add"] and "1:20" in c and "prio" in c and "175mbit" in c for c in recorded))
                self.assertTrue(any(c[:3] == ["tc", "class", "add"] and "1:30" in c and "prio" in c and "100mbit" in c for c in recorded))
                self.assertTrue(any(c[:3] == ["tc", "class", "add"] and "1:100" in c and "200mbit" in c for c in recorded))
                self.assertTrue(any(c[:3] == ["tc", "class", "add"] and "1:200" in c and "60mbit" in c for c in recorded))
                self.assertGreaterEqual(sum(1 for c in recorded if c[:3] == ["tc", "qdisc", "add"] and "fq_codel" in c), 3)
                # Both Hy2 and TUIC ports must be marked for admin, vip, and standard
                for row_u, mark_hex in ((admin_row, "0x2000"), (vip_row, "0x2100"), (std_row, "0x2200")):
                    self.assertTrue(
                        any(c[0] == "iptables" and str(row_u["port"]) in c and mark_hex in c for c in recorded)
                    )
                    self.assertTrue(
                        any(c[0] == "ip6tables" and str(row_u["tuic_port"]) in c and mark_hex in c for c in recorded)
                    )

                # When QoS is disabled and no user has down_mbps > 0, tc & mangle must be cleaned up
                conn.execute("UPDATE users SET down_mbps=0")
                conn.commit()
                sb_user.set_qos_enabled(conn, False)
                recorded.clear()
                deleted_hooks: set[str] = set()

                def cleanup_run(cmd, *, check=True, capture=False):
                    recorded.append(list(cmd))
                    if cmd[:3] == ["ip", "route", "show"]:
                        return subprocess.CompletedProcess(cmd, 0, "default via 198.51.100.1 dev eth0\n", "")
                    if cmd[:3] == ["tc", "qdisc", "show"]:
                        return subprocess.CompletedProcess(cmd, 0, "qdisc htb 1: root default 99\n", "")
                    if "-C" in cmd and sb_user.TC_MANGLE_CHAIN in cmd:
                        return subprocess.CompletedProcess(cmd, 1 if cmd[0] in deleted_hooks else 0, "", "")
                    if "-D" in cmd and sb_user.TC_MANGLE_CHAIN in cmd:
                        deleted_hooks.add(cmd[0])
                    return subprocess.CompletedProcess(cmd, 0, "", "")

                sb_user.run = cleanup_run
                sb_user.sync_qos_and_tc_limits(conn)
                self.assertTrue(any(c[:3] == ["tc", "qdisc", "del"] for c in recorded))
                self.assertTrue(any(c[0] == "iptables" and "-X" in c and sb_user.TC_MANGLE_CHAIN in c for c in recorded))
            finally:
                sb_user.DRY_RUN = orig_dry
                sb_user.command_exists = orig_exists
                sb_user.run = orig_run

        # Web API tests for priority, QoS settings, and admin guardrail
        server = sb_user.create_web_server(0)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        origin = f"http://127.0.0.1:{server.server_address[1]}"
        write_headers = {"Accept": "application/json", "Content-Type": "application/json", "X-SB-Admin": "1"}

        def api_req(path, method="GET", body=None):
            req = urllib.request.Request(
                origin + path,
                data=None if body is None else json.dumps(body).encode("utf-8"),
                headers=write_headers if method != "GET" else {"Accept": "application/json"},
                method=method,
            )
            return urllib.request.urlopen(req, timeout=5)

        try:
            # PATCH server-quota with qos_enabled, qos_total_mbps, and qos_profile
            with api_req("/admin/api/server-quota", "PATCH", {"qos_enabled": True, "qos_total_mbps": 1000}) as resp:
                self.assertEqual(resp.status, 200)
            with api_req("/admin/api/users") as resp:
                data = json.load(resp)
            self.assertTrue(data["qos_enabled"])
            self.assertEqual(data["qos_total_mbps"], 1000)
            self.assertEqual(data["qos_profile"], "balanced")
            self.assertEqual(data["qos_weights"], {"admin": 45, "vip": 35, "standard": 20})

            # Switch qos_profile to admin_first (60/25/15) @ 500M -> 300mbit / 125mbit / 75mbit
            with api_req("/admin/api/server-quota", "PATCH", {"qos_total_mbps": 500, "qos_profile": "admin_first"}) as resp:
                self.assertEqual(resp.status, 200)
            with api_req("/admin/api/users") as resp:
                data_af = json.load(resp)
            self.assertEqual(data_af["qos_profile"], "admin_first")
            self.assertEqual(data_af["qos_weights"], {"admin": 60, "vip": 25, "standard": 15})

            recorded_af: list[list[str]] = []
            orig_dry = sb_user.DRY_RUN
            orig_exists = sb_user.command_exists
            orig_run = sb_user.run
            try:
                sb_user.DRY_RUN = False
                sb_user.command_exists = lambda name: name in {"tc", "ip", "iptables", "ip6tables"}
                def fake_af_run(cmd, *, check=True, capture=False):
                    recorded_af.append(list(cmd))
                    stdout = "default via 198.51.100.1 dev eth0\n" if cmd[:3] == ["ip", "route", "show"] else ""
                    return subprocess.CompletedProcess(cmd, 0, stdout, "")
                sb_user.run = fake_af_run
                with contextlib.closing(sb_user.connect()) as conn:
                    sb_user.sync_qos_and_tc_limits(conn)
            finally:
                sb_user.DRY_RUN = orig_dry
                sb_user.command_exists = orig_exists
                sb_user.run = orig_run
            self.assertTrue(any(c[:3] == ["tc", "class", "add"] and "1:10" in c and "300mbit" in c for c in recorded_af))
            self.assertTrue(any(c[:3] == ["tc", "class", "add"] and "1:20" in c and "125mbit" in c for c in recorded_af))
            self.assertTrue(any(c[:3] == ["tc", "class", "add"] and "1:30" in c and "75mbit" in c for c in recorded_af))

            # Invalid qos_profile rejected with 400
            for bad_profile in ("turbo", "", 123, None):
                with self.assertRaises(urllib.error.HTTPError) as p_err:
                    api_req("/admin/api/server-quota", "PATCH", {"qos_profile": bad_profile})
                self.assertEqual(p_err.exception.code, 400)
                p_err.exception.close()

            by_name = {u["username"]: u for u in data["users"]}
            self.assertEqual(by_name["admin"]["priority"], "admin")
            self.assertEqual(by_name["vipuser"]["priority"], "vip")
            self.assertEqual(by_name["stduser"]["priority"], "standard")

            # Invalid qos_total_mbps rejected with 400
            for bad_total in (5, 10001, "abc", True):
                with self.assertRaises(urllib.error.HTTPError) as err:
                    api_req("/admin/api/server-quota", "PATCH", {"qos_total_mbps": bad_total})
                self.assertEqual(err.exception.code, 400)
                err.exception.close()

            # Creating non-admin with priority='admin' rejected with 400
            with self.assertRaises(urllib.error.HTTPError) as bad_prio:
                api_req("/admin/api/users", "POST", {"username": "badu", "quota_gb": 10, "priority": "admin"})
            self.assertEqual(bad_prio.exception.code, 400)
            bad_prio.exception.close()

            # Admin profile allows note/sub_mode and default 0/[]/""/"admin"
            with api_req(
                "/admin/api/users/admin/profile",
                "PATCH",
                {"note": "主管理员", "sub_mode": "normal", "down_mbps": 0, "assigned_ips": [], "priority": "admin"},
            ) as resp:
                self.assertEqual(resp.status, 200)

            # Admin profile rejects non-zero limits / IP / expiry / non-admin priority with 400
            for bad_patch in (
                {"down_mbps": 100},
                {"up_mbps": 50},
                {"quota_gb": 10},
                {"assigned_ips": ["2001:db8::1"]},
                {"expires_at": "2099-01-01"},
                {"priority": "vip"},
            ):
                with self.assertRaises(urllib.error.HTTPError) as guard_err:
                    api_req("/admin/api/users/admin/profile", "PATCH", bad_patch)
                self.assertEqual(guard_err.exception.code, 400)
                guard_err.exception.close()

            # Updating non-admin priority works
            with api_req("/admin/api/users/stduser/profile", "PATCH", {"priority": "vip"}) as resp:
                self.assertEqual(resp.status, 200)
            with contextlib.closing(sb_user.connect()) as conn:
                self.assertEqual(sb_user.get_user(conn, "stduser")["priority"], "vip")
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_night_free_window_buffer_dynamic_endpoints_and_web_api(self):
        # Provide dual-stack (IPv6 + IPv4) base proxies and realistic campus template
        (sb_user.SUBSCRIBE_DIR / "proxies").write_text(
            'proxies:\n'
            '  - {name: "hy2 [2001:db8::1]", type: hysteria2, server: 2001:db8::1, port: 11451, password: base-password, sni: example.com}\n'
            '  - {name: "hy2 [198.51.100.8]", type: hysteria2, server: 198.51.100.8, port: 11451, password: base-password, sni: example.com}\n'
            '  - {name: "tuic [2001:db8::1]", type: tuic, server: 2001:db8::1, port: 11452, uuid: 00000000-0000-4000-8000-000000000001, password: base-password, sni: example.com}\n'
            '  - {name: "tuic [198.51.100.8]", type: tuic, server: 198.51.100.8, port: 11452, uuid: 00000000-0000-4000-8000-000000000001, password: base-password, sni: example.com}\n',
            encoding="utf-8",
        )
        campus_tpl = """mixed-port: 7890
proxy-providers:
  所有节点:
    type: http
    url: http://192.0.2.1:8080/old-token/proxies
    interval: 3600
    override:
      additional-suffix: " |v4v6"
  仅IPv6节点:
    type: http
    url: http://192.0.2.1:8080/old-token/proxies
    interval: 3600
    # 节点名后缀是 [IP]，IPv6 地址含冒号，IPv4 不含 → 只留 IPv6。过滤发生在加后缀之前。
    filter: ".*:.*"
    override:
      additional-suffix: " |v6"
    health-check:
      enable: true
      url: https://www.gstatic.com/generate_204
      interval: 300
rule-providers:
  direct-whitelist:
    type: http
    behavior: classical
    url: https://example.invalid/direct.yaml
    path: ./ruleset/direct-whitelist.yaml
    interval: 300
  reject:
    type: http
    behavior: domain
    url: https://example.invalid/reject.txt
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
  - RULE-SET,direct-whitelist,DIRECT
  - RULE-SET,reject,🛑 全球拦截
  - IP-CIDR,10.0.0.0/8,DIRECT,no-resolve
  - MATCH,🆓 免流节点
"""
        (sb_user.SUBSCRIBE_DIR / "clash-campus-free").write_text(campus_tpl, encoding="utf-8")

        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_init(conn, argparse.Namespace())
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="50", sub_mode="campus"))
            sb_user.cmd_add(conn, argparse.Namespace(username="bob", quota_gb="50", sub_mode="normal"))
            # Verify defaults: disabled, 00:00-05:00 -> effective 00:01-04:57
            st0 = sb_user.night_free_status(conn, now=dt.datetime(2026, 12, 13, 2, 0, tzinfo=sb_user.TZ_CN))
            self.assertFalse(st0["enabled"])
            self.assertEqual(st0["start_time"], "00:00")
            self.assertEqual(st0["end_time"], "05:00")
            self.assertEqual(st0["effective_start"], "00:01")
            self.assertEqual(st0["effective_end"], "04:57")
            self.assertTrue(st0["in_window_now"])
            self.assertFalse(st0["active_now"])

            # Verify subscription rendering idempotency and exact rule ordering
            sb_user.render_subscriptions(conn)
            sb_user.render_subscriptions(conn)
            alice = sb_user.get_user(conn, "alice")
            bob = sb_user.get_user(conn, "bob")
            alice_cfg = (sb_user.USERS_DIR / alice["token"] / "clash-campus-free").read_text(encoding="utf-8")
            bob_cfg = (sb_user.USERS_DIR / bob["token"] / "clash-campus-free").read_text(encoding="utf-8")

            self.assertEqual(alice_cfg.count("night-cn-direct:"), 1)
            self.assertIn(f"/user/{alice['token']}/proxies?pool=auto", alice_cfg)
            self.assertIn(f"/user/{alice['token']}/direct-rules?mode=night-cn", alice_cfg)
            self.assertNotIn('filter: ".*:.*"', alice_cfg)
            self.assertIn('additional-suffix: " |auto"', alice_cfg)
            self.assertIn("lazy: false", alice_cfg)
            # Rule ordering: reject < IP-CIDR < night-cn-direct < QQ.exe < Weixin.exe < MATCH
            idx_reject = alice_cfg.index("RULE-SET,reject,🛑 全球拦截")
            idx_lan = alice_cfg.index("IP-CIDR,10.0.0.0/8,DIRECT,no-resolve")
            idx_night = alice_cfg.index("RULE-SET,night-cn-direct,DIRECT")
            idx_qq = alice_cfg.index("PROCESS-NAME,QQ.exe,💬 QQ/微信分流")
            idx_wx = alice_cfg.index("PROCESS-NAME,Weixin.exe,💬 QQ/微信分流")
            idx_match = alice_cfg.index("MATCH,🆓 免流节点")
            self.assertTrue(idx_reject < idx_lan < idx_night < idx_qq < idx_wx < idx_match)

            # Normal mode does not carry campus night-cn-direct or IPv6-only pool
            self.assertNotIn("night-cn-direct", bob_cfg)
            self.assertNotIn("pool=auto", bob_cfg)

            # Buffer minute boundary checks for 00:00-05:00 (effective [00:01, 04:57))
            sb_user.set_night_free_enabled(conn, True)
            for hh, mm, expected in (
                (23, 59, False),
                (0, 0, False),   # 1-min start delay
                (0, 1, True),    # active!
                (2, 30, True),
                (4, 56, True),
                (4, 57, False),  # 3-min early cutback before 05:00!
                (5, 0, False),
                (12, 0, False),
            ):
                t_cn = dt.datetime(2026, 12, 13, hh, mm, 30, tzinfo=sb_user.TZ_CN)
                self.assertEqual(
                    sb_user.is_night_free_active_now(conn, now=t_cn),
                    expected,
                    f"unexpected active state at {hh:02d}:{mm:02d}",
                )

            # Cross-midnight window check: 23:30-05:30 -> effective [23:31, 05:27)
            sb_user.set_night_free_window(conn, "23:30", "05:30")
            for hh, mm, expected in (
                (23, 30, False),
                (23, 31, True),
                (0, 0, True),
                (5, 26, True),
                (5, 27, False),
                (14, 0, False),
            ):
                t_cn = dt.datetime(2026, 12, 13, hh, mm, 0, tzinfo=sb_user.TZ_CN)
                self.assertEqual(sb_user.is_night_free_active_now(conn, now=t_cn), expected)

            # Reset back to disabled 00:00-05:00 before testing HTTP Web API
            sb_user.set_night_free_enabled(conn, False)
            sb_user.set_night_free_window(conn, "00:00", "05:00")
            alice_token = alice["token"]

        server = sb_user.create_web_server(0)
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, kwargs={"poll_interval": 0.05}, daemon=True)
        thread.start()
        base_http = f"http://127.0.0.1:{port}"
        write_headers = {"X-SB-Admin": "1", "Content-Type": "application/json"}

        def http_req(path, method="GET", payload=None):
            data = None if payload is None else json.dumps(payload).encode("utf-8")
            headers = write_headers if method != "GET" else {}
            req = urllib.request.Request(f"{base_http}{path}", data=data, headers=headers, method=method)
            return urllib.request.urlopen(req, timeout=5)

        try:
            # Admin page includes night-free form controls
            with http_req("/admin") as resp:
                page_html = resp.read().decode("utf-8")
                self.assertIn('id="night-free-form"', page_html)
                self.assertIn('id="night-free-badge"', page_html)

            # Validation errors via PATCH /admin/api/server-quota
            for bad_body in (
                {"night_free_enabled": "yes"},
                {"night_free_start": "25:00", "night_free_end": "05:00"},
                {"night_free_start": "03:00", "night_free_end": "03:00"},
                {"night_free_start": "03:00", "night_free_end": "03:05"},
            ):
                with self.assertRaises(urllib.error.HTTPError) as bad_err:
                    http_req("/admin/api/server-quota", "PATCH", bad_body)
                self.assertEqual(bad_err.exception.code, 400)
                bad_err.exception.close()

            # Enable night-free 00:00-05:00 via Web API
            with http_req(
                "/admin/api/server-quota",
                "PATCH",
                {"night_free_enabled": True, "night_free_start": "00:00", "night_free_end": "05:00"},
            ) as resp:
                self.assertEqual(resp.status, 200)

            # Mock daytime (14:00 UTC+8): night-cn returns empty, pool=auto returns ONLY IPv6 nodes
            with unittest.mock.patch.object(
                sb_user, "now_cn", return_value=dt.datetime(2026, 12, 13, 14, 0, tzinfo=sb_user.TZ_CN)
            ):
                with http_req(f"/user/{alice_token}/direct-rules?mode=night-cn") as resp:
                    self.assertEqual(resp.read().decode("utf-8"), "payload: []\n")
                with http_req(f"/user/{alice_token}/proxies?pool=auto") as resp:
                    day_proxies = resp.read().decode("utf-8")
                    self.assertIn("2001:db8::1", day_proxies)
                    self.assertNotIn("198.51.100.8", day_proxies)
                with http_req("/admin/api/users") as resp:
                    ov_day = json.loads(resp.read().decode("utf-8"))
                    self.assertTrue(ov_day["night_free"]["enabled"])
                    self.assertFalse(ov_day["night_free"]["active_now"])

            # Mock nighttime (02:15 UTC+8): night-cn returns GEOSITE,cn + GEOIP,CN, pool=auto returns IPv6 + IPv4
            with unittest.mock.patch.object(
                sb_user, "now_cn", return_value=dt.datetime(2026, 12, 13, 2, 15, tzinfo=sb_user.TZ_CN)
            ):
                with http_req(f"/user/{alice_token}/direct-rules?mode=night-cn") as resp:
                    night_rules = resp.read().decode("utf-8")
                    self.assertIn("GEOSITE,cn", night_rules)
                    self.assertIn("GEOIP,CN", night_rules)
                with http_req(f"/user/{alice_token}/proxies?pool=auto") as resp:
                    night_proxies = resp.read().decode("utf-8")
                    self.assertIn("2001:db8::1", night_proxies)
                    self.assertIn("198.51.100.8", night_proxies)
                # Legacy /direct-rules without ?mode=night-cn remains untouched
                with http_req(f"/user/{alice_token}/direct-rules") as resp:
                    legacy_dr = resp.read().decode("utf-8")
                    self.assertNotIn("GEOSITE,cn", legacy_dr)
                with http_req("/admin/api/users") as resp:
                    ov_night = json.loads(resp.read().decode("utf-8"))
                    self.assertTrue(ov_night["night_free"]["active_now"])
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_direct_ip_group_normalization_guard_and_subscription_inlining(self):
        # Normalization checks
        self.assertEqual(sb_user.normalize_direct_ip("202.118.1.1"), "202.118.1.1/32")
        self.assertEqual(sb_user.normalize_direct_ip("202.118.1.5/19"), "202.118.0.0/19")
        self.assertEqual(
            sb_user.normalize_direct_ip("[2607:f130:0:14d::ee5a:5f70]"),
            "2607:f130:0:14d::ee5a:5f70/128",
        )
        self.assertEqual(
            sb_user.normalize_direct_ip("- IP-CIDR6,2607:f130:0:14d::ee5a:5f70/128,DIRECT,no-resolve"),
            "2607:f130:0:14d::ee5a:5f70/128",
        )
        self.assertEqual(
            sb_user.normalize_direct_ip("IP-CIDR,202.118.0.0/19,DIRECT,no-resolve"),
            "202.118.0.0/19",
        )
        # Reject 0.0.0.0/0, ::/0 and invalid inputs
        for bad in ("0.0.0.0/0", "::/0", "not-an-ip", "202.118.1.1/33", ""):
            with self.assertRaises(sb_user.ManagerError):
                sb_user.normalize_direct_ip(bad)

        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_init(conn, argparse.Namespace())
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="50"))

            # Default: direct_ips is in all_groups but globally OFF
            api0 = sb_user.direct_rules_api_payload(conn)
            self.assertIn("direct_ips", api0["all_groups"])
            self.assertNotIn("direct_ips", api0["enabled_groups"])

            # Add IP entries while globally OFF -> not rendered yet
            sb_user.save_direct_rules_config(conn, {
                "enabled_groups": ["custom"],
                "disabled_domains": [],
                "custom_entries": [
                    {"group": "direct_ips", "domain": "[2607:f130:0:14d::ee5a:5f70]", "label": "本机IPv6", "enabled": True},
                    {"group": "direct_ips", "domain": "202.118.0.0/19", "label": "校内网段", "enabled": True},
                ],
            })
            sb_user.render_subscriptions(conn)
            admin = sb_user.get_user(conn, "admin")
            alice = sb_user.get_user(conn, "alice")
            cfg_off = (sb_user.USERS_DIR / admin["token"] / "clash-campus-free").read_text(encoding="utf-8")
            self.assertNotIn("2607:f130:0:14d::ee5a:5f70/128", cfg_off)

            # Turn on direct_ips globally, exclude direct_ips for alice -> only admin gets IP rules
            sb_user.save_direct_rules_config(conn, {
                "enabled_groups": ["custom", "direct_ips"],
                "disabled_domains": [],
                "custom_entries": [
                    {"group": "direct_ips", "domain": "[2607:f130:0:14d::ee5a:5f70]", "label": "本机IPv6", "enabled": True},
                    {"group": "direct_ips", "domain": "202.118.0.0/19", "label": "校内网段", "enabled": True},
                ],
            })
            conn.execute(
                "UPDATE users SET direct_rule_groups=? WHERE username='alice'",
                (json.dumps(["custom"]),),
            )
            conn.commit()
            # Render twice to verify idempotency
            sb_user.render_subscriptions(conn)
            sb_user.render_subscriptions(conn)

            admin = sb_user.get_user(conn, "admin")
            alice = sb_user.get_user(conn, "alice")
            admin_cfg = (sb_user.USERS_DIR / admin["token"] / "clash-campus-free").read_text(encoding="utf-8")
            alice_cfg = (sb_user.USERS_DIR / alice["token"] / "clash-campus-free").read_text(encoding="utf-8")

            self.assertEqual(admin_cfg.count("  - IP-CIDR6,2607:f130:0:14d::ee5a:5f70/128,DIRECT,no-resolve"), 1)
            self.assertEqual(admin_cfg.count("  - IP-CIDR,202.118.0.0/19,DIRECT,no-resolve"), 1)
            self.assertLess(
                admin_cfg.index("IP-CIDR6,2607:f130:0:14d::ee5a:5f70/128,DIRECT,no-resolve"),
                admin_cfg.index("RULE-SET,reject,REJECT"),
            )
            self.assertNotIn("2607:f130:0:14d::ee5a:5f70/128", alice_cfg)

            admin_dr_yaml = sb_user.render_user_direct_rules_yaml(conn, admin)
            self.assertIn("  - IP-CIDR6,2607:f130:0:14d::ee5a:5f70/128,no-resolve", admin_dr_yaml)
            self.assertIn("  - IP-CIDR,202.118.0.0/19,no-resolve", admin_dr_yaml)
            alice_dr_yaml = sb_user.render_user_direct_rules_yaml(conn, alice)
            self.assertEqual(alice_dr_yaml, "payload: []\n")

    def test_cn_ipv6_direct_group_ondemand_injection_and_mode_isolation(self):
        with contextlib.closing(sb_user.connect()) as conn:
            sb_user.cmd_init(conn, argparse.Namespace())
            sb_user.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
            sb_user.cmd_add(conn, argparse.Namespace(username="alice", quota_gb="50"))
            sb_user.cmd_add(conn, argparse.Namespace(username="bob", quota_gb="50"))
            conn.execute("UPDATE users SET sub_mode='normal' WHERE username='bob'")
            conn.commit()

            # Default: cn_ipv6 is in all_groups but globally OFF -> zero extra proxy/group injected
            api0 = sb_user.direct_rules_api_payload(conn)
            self.assertIn("cn_ipv6", api0["all_groups"])
            self.assertNotIn("cn_ipv6", api0["enabled_groups"])
            sb_user.render_subscriptions(conn)
            admin = sb_user.get_user(conn, "admin")
            cfg_off = (sb_user.USERS_DIR / admin["token"] / "clash-campus-free").read_text(encoding="utf-8")
            self.assertNotIn("🆓 纯IPv6直连", cfg_off)
            self.assertNotIn("6️⃣ 国内IPv6直连", cfg_off)

            # Turn on cn_ipv6 globally; disable zhihu.com; exclude cn_ipv6 for alice
            sb_user.save_direct_rules_config(conn, {
                "enabled_groups": ["custom", "cn_ipv6"],
                "disabled_domains": ["zhihu.com"],
                "custom_entries": [
                    {"group": "cn_ipv6", "domain": "https://img.example-v6.cn/a", "label": "自定义IPv6站", "enabled": True},
                ],
            })
            conn.execute(
                "UPDATE users SET direct_rule_groups=? WHERE username='alice'",
                (json.dumps(["custom"]),),
            )
            conn.commit()
            sb_user.render_subscriptions(conn)
            sb_user.render_subscriptions(conn)  # idempotency check

            admin = sb_user.get_user(conn, "admin")
            alice = sb_user.get_user(conn, "alice")
            bob = sb_user.get_user(conn, "bob")
            admin_cfg = (sb_user.USERS_DIR / admin["token"] / "clash-campus-free").read_text(encoding="utf-8")
            alice_cfg = (sb_user.USERS_DIR / alice["token"] / "clash-campus-free").read_text(encoding="utf-8")
            bob_cfg = (sb_user.USERS_DIR / bob["token"] / "clash-campus-free").read_text(encoding="utf-8")

            # Admin (campus mode, cn_ipv6 checked): gets IPv6-only direct outbound, select group, and rules below night-cn-direct
            self.assertEqual(admin_cfg.count(f"name: {sb_user.yaml_quote('🆓 纯IPv6直连')}"), 1)
            self.assertIn("ip-version: ipv6", admin_cfg)
            self.assertEqual(admin_cfg.count(f"name: {sb_user.yaml_quote('6️⃣ 国内IPv6直连')}"), 1)
            self.assertEqual(admin_cfg.count("  - DOMAIN-SUFFIX,bilivideo.com,6️⃣ 国内IPv6直连"), 1)
            self.assertEqual(admin_cfg.count("  - DOMAIN-SUFFIX,byr.pt,6️⃣ 国内IPv6直连"), 1)
            self.assertEqual(admin_cfg.count("  - DOMAIN-SUFFIX,example-v6.cn,6️⃣ 国内IPv6直连"), 1)
            self.assertNotIn("direct-whitelist", admin_cfg)
            self.assertIn("  - PROCESS-NAME,tailscaled.exe,DIRECT", admin_cfg)
            self.assertIn("  - IP-CIDR,202.118.0.0/19,DIRECT,no-resolve", admin_cfg)
            self.assertNotIn("DOMAIN-SUFFIX,zhihu.com,6️⃣ 国内IPv6直连", admin_cfg)
            self.assertNotIn("DOMAIN-SUFFIX,bilivideo.com,DIRECT", admin_cfg)
            self.assertLess(
                admin_cfg.index("RULE-SET,night-cn-direct,DIRECT"),
                admin_cfg.index("DOMAIN-SUFFIX,bilivideo.com,6️⃣ 国内IPv6直连"),
            )
            self.assertLess(
                admin_cfg.index("DOMAIN-SUFFIX,bilivideo.com,6️⃣ 国内IPv6直连"),
                admin_cfg.index("  - MATCH,"),
            )

            # Legacy direct-rules YAML must NOT leak cn_ipv6 into dual-stack DIRECT
            admin_dr_yaml = sb_user.render_user_direct_rules_yaml(conn, admin)
            self.assertNotIn("bilivideo.com", admin_dr_yaml)

            # Alice (campus mode, cn_ipv6 unchecked) & Bob (normal/科学上网 mode): zero cn_ipv6 injection
            self.assertNotIn("🆓 纯IPv6直连", alice_cfg)
            self.assertNotIn("6️⃣ 国内IPv6直连", alice_cfg)
            self.assertNotIn("🆓 纯IPv6直连", bob_cfg)
            self.assertNotIn("6️⃣ 国内IPv6直连", bob_cfg)

            # Turn cn_ipv6 OFF again -> cleanly strips proxy, group, and rules
            sb_user.save_direct_rules_config(conn, {
                "enabled_groups": ["custom"],
                "disabled_domains": [],
                "custom_entries": [],
            })
            sb_user.render_subscriptions(conn)
            admin_cfg_off2 = (sb_user.USERS_DIR / admin["token"] / "clash-campus-free").read_text(encoding="utf-8")
            self.assertNotIn("🆓 纯IPv6直连", admin_cfg_off2)
            self.assertNotIn("6️⃣ 国内IPv6直连", admin_cfg_off2)


if __name__ == "__main__":
    unittest.main()
