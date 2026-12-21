#!/usr/bin/env python3
"""Unit tests for Batch 2 fresh-VPS installer (install.sh, install/*.sh) and release CI."""

from __future__ import annotations

import argparse
import contextlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

from panel import _runtime, clash, cli, db, netops

ROOT = Path(__file__).resolve().parent.parent
INSTALL_SH = ROOT / "install.sh"
INSTALL_DIR = ROOT / "install"
INSTALL_SCRIPTS = [
    INSTALL_SH,
    INSTALL_DIR / "01_env.sh",
    INSTALL_DIR / "02_core.sh",
    INSTALL_DIR / "03_panel.sh",
]
WORKFLOW_FILE = ROOT / ".github" / "workflows" / "release.yml"


def _find_bash() -> str | None:
    win_git_bash = Path(r"D:\Git\bin\bash.exe")
    if win_git_bash.is_file():
        return str(win_git_bash)
    return shutil.which("bash")


class TestBatch2Deploy(unittest.TestCase):
    def test_installer_layout_and_no_deploy_dir(self) -> None:
        self.assertFalse((ROOT / "deploy").exists(), "Legacy deploy/ directory must be removed")
        for path in [*INSTALL_SCRIPTS, WORKFLOW_FILE]:
            self.assertTrue(path.is_file(), f"Missing required file: {path}")

    def test_shell_scripts_lf_line_budget_and_no_legacy_markers(self) -> None:
        total_lines = 0
        forbidden_markers = (
            "--UPGRADE",
            "SB_USER_MANAGER_B64",
            "SB_USER_ADMIN_PAGE_B64",
            "caddy",
            "Caddyfile",
            "acme",
        )
        for path in INSTALL_SCRIPTS:
            raw = path.read_bytes()
            self.assertNotIn(b"\r\n", raw, f"CRLF found in {path}")
            text = raw.decode("utf-8")
            self.assertTrue(text.startswith("#!/usr/bin/env bash\n"), f"Bad shebang in {path}")
            self.assertIn("set -euo pipefail", text, f"Missing set -euo pipefail in {path}")
            for marker in forbidden_markers:
                self.assertNotIn(
                    marker.lower(),
                    text.lower(),
                    f"Forbidden legacy marker {marker!r} found in {path}",
                )
            total_lines += len(text.splitlines())

        self.assertGreaterEqual(total_lines, 450, f"Total shell lines too low: {total_lines}")
        self.assertLessEqual(total_lines, 650, f"Total shell lines exceeded 650: {total_lines}")

    def test_bash_syntax_and_help_if_available(self) -> None:
        bash = _find_bash()
        if not bash:
            self.skipTest("bash is not installed")
        proc = subprocess.run(
            [bash, "-n", *[str(p) for p in INSTALL_SCRIPTS]],
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stderr)

        help_proc = subprocess.run(
            [bash, str(INSTALL_SH), "--help"],
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(help_proc.returncode, 0, help_proc.stderr)
        for flag in ("--uninstall", "--yes", "--version", "--http-port", "--hy2-port", "--tuic-port", "--admin-user"):
            self.assertIn(flag, help_proc.stdout)

    def test_install_sh_flags_proxy_and_uninstall_ordering(self) -> None:
        text = INSTALL_SH.read_text(encoding="utf-8")
        for token in (
            "--uninstall",
            "--yes",
            "--version",
            "--http-port",
            "--hy2-port",
            "--tuic-port",
            "--admin-user",
            "--sing-box-version",
            "GITHUB_PROXY",
            "${GITHUB_PROXY%/}",
            "ROLLBACK_REQUIRED=0",
            "trap rollback_on_failure EXIT",
        ):
            self.assertIn(token, text)

        uninstall_match = re.search(
            r"uninstall_panel\(\)\s*\{(.*?)\n\}", text, re.DOTALL
        )
        self.assertIsNotNone(uninstall_match)
        uninstall_body = uninstall_match.group(1)
        self.assertIn("ROLLBACK_REQUIRED=0", uninstall_body)
        stop_pos = uninstall_body.find("systemctl disable --now")
        cleanup_pos = uninstall_body.find("/usr/bin/sb-user cleanup")
        rm_pos = uninstall_body.find("rm -f ")
        self.assertGreaterEqual(stop_pos, 0)
        self.assertGreater(cleanup_pos, stop_pos)
        self.assertGreater(rm_pos, cleanup_pos)
        self.assertIn("/usr/local/bin/sb", uninstall_body)
        self.assertIn("/etc/sysctl.d/99-neu-bbr.conf", uninstall_body)

    def test_01_env_os_numeric_check_and_sysctl_bbr(self) -> None:
        text = (INSTALL_DIR / "01_env.sh").read_text(encoding="utf-8")
        self.assertIn("OS_VERSION_MAJOR > 20", text)
        self.assertIn("os_minor >= 4", text)
        self.assertIn("OS_VERSION_MAJOR >= 11", text)
        self.assertNotIn('VERSION_ID" >', text)
        self.assertIn("/etc/sysctl.d/99-neu-bbr.conf", text)
        for sysctl_line in (
            "net.core.default_qdisc = fq",
            "net.ipv4.tcp_congestion_control = bbr",
            "net.netfilter.nf_conntrack_max = 262144",
            "net.core.rmem_max = 16777216",
            "net.core.wmem_max = 16777216",
            "net.ipv4.udp_mem = 65536 131072 262144",
        ):
            self.assertIn(sysctl_line, text)
        self.assertIn("https://github.com/*", text)

    def test_02_core_nginx_isolation_headers_and_systemd_units(self) -> None:
        text = (INSTALL_DIR / "02_core.sh").read_text(encoding="utf-8")
        for token in (
            "pid ${work_dir}/nginx.pid;",
            "server_tokens off;",
            "client_max_body_size 64k;",
            "proxy_read_timeout 180s;",
            "proxy_send_timeout 180s;",
            "location / { return 404; }",
            "/admin(?:/(?:login/[a-f0-9]{64}|static/[A-Za-z0-9_./-]+|api(?:/.*)?))?/?$",
            "nginx -t -c",
            "systemctl disable --now nginx.service",
            "Type=forking",
            "PIDFile=${work_dir}/nginx.pid",
            "sb-user-nginx.service",
            "ExecStart=/usr/sbin/nginx -c ${work_dir}/nginx.conf",
            "ExecReload=/usr/sbin/nginx -c ${work_dir}/nginx.conf -s reload",
            "ExecStop=/usr/sbin/nginx -c ${work_dir}/nginx.conf -s quit",
        ):
            self.assertIn(token, text)

        for directive in (
            "proxy_http_version 1.1;",
            "proxy_set_header Host \\$host;",
            "proxy_set_header X-Real-IP \\$remote_addr;",
            "proxy_set_header X-Forwarded-For \\$proxy_add_x_forwarded_for;",
            "proxy_set_header X-Forwarded-Proto \\$scheme;",
            "proxy_redirect off;",
        ):
            self.assertGreaterEqual(
                text.count(directive),
                2,
                f"Expected {directive!r} in both Nginx location blocks",
            )

    def test_02_core_clash_and_proxies_templates_compatible_with_panel_clash(self) -> None:
        core_txt = (INSTALL_DIR / "02_core.sh").read_text(encoding="utf-8")
        tpl_match = re.search(
            r'cat > "\$\{work_dir\}/subscribe/clash-campus-free" <<EOF\n(.*?)\nEOF',
            core_txt,
            re.DOTALL,
        )
        self.assertIsNotNone(tpl_match)
        clash_tpl = tpl_match.group(1).replace("${SUB_BASE_URL}", "http://198.51.100.1:8080")
        self.assertNotIn("direct-whitelist", clash_tpl)

        hy2_line = (
            '  - {name: "Hysteria2 [2001:db8::1]", type: hysteria2, server: 2001:db8::1, '
            'port: 44300, up: "200 Mbps", down: "1000 Mbps", password: basepass, '
            "sni: bing.com, skip-cert-verify: false, fingerprint: deadbeef}\n"
        )
        tuic_line = (
            '  - {name: "TUIC [2001:db8::1]", type: tuic, server: 2001:db8::1, '
            "port: 44301, uuid: 00000000-0000-4000-8000-000000000001, password: basepass, "
            "alpn: [h3], reduce-rtt: true, request-timeout: 8000, udp-relay-mode: native, "
            "congestion-controller: bbr, sni: bing.com, skip-cert-verify: false, "
            "fingerprint: deadbeef, udp: true}\n"
        )
        self.assertIn("reduce-rtt: true, request-timeout: 8000, udp-relay-mode: native", core_txt)

        orig_compat = _runtime._COMPAT_GLOBALS
        orig_compat_orig = dict(_runtime._COMPAT_ORIGINALS)
        _runtime._COMPAT_GLOBALS = None
        _runtime._COMPAT_ORIGINALS.clear()
        orig_vals = {
            k: getattr(db, k)
            for k in ("WORK_DIR", "CONF_DIR", "SUBSCRIBE_DIR", "USERS_DIR", "DB_PATH", "DRY_RUN")
        }
        try:
            with tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                db.WORK_DIR = root
                db.CONF_DIR = root / "conf"
                db.SUBSCRIBE_DIR = root / "subscribe"
                db.USERS_DIR = root / "users"
                db.DB_PATH = root / "users.db"
                db.DRY_RUN = True
                db.CONF_DIR.mkdir(parents=True)
                db.SUBSCRIBE_DIR.mkdir(parents=True)
                db.USERS_DIR.mkdir(parents=True)

                (db.CONF_DIR / "12_hysteria2_inbounds.json").write_text(
                    json.dumps(
                        {
                            "inbounds": [
                                {
                                    "type": "hysteria2",
                                    "tag": "hy2-base-in",
                                    "listen": "::",
                                    "listen_port": 44300,
                                    "users": [{"password": "basepass"}],
                                }
                            ]
                        }
                    ),
                    encoding="utf-8",
                )
                (db.CONF_DIR / "13_tuic_inbounds.json").write_text(
                    json.dumps(
                        {
                            "inbounds": [
                                {
                                    "type": "tuic",
                                    "tag": "tuic-base-in",
                                    "listen": "::",
                                    "listen_port": 44301,
                                    "users": [
                                        {
                                            "uuid": "00000000-0000-4000-8000-000000000001",
                                            "password": "basepass",
                                        }
                                    ],
                                    "congestion_control": "bbr",
                                }
                            ]
                        }
                    ),
                    encoding="utf-8",
                )
                (db.USERS_DIR / "subscription-base-url").write_text(
                    "http://198.51.100.1:8080\n", encoding="utf-8"
                )
                (db.SUBSCRIBE_DIR / "proxies").write_text(
                    "proxies:\n" + hy2_line + tuic_line, encoding="utf-8"
                )
                (db.SUBSCRIBE_DIR / "clash-campus-free").write_text(clash_tpl, encoding="utf-8")

                lines = clash.base_proxy_lines()
                self.assertEqual(len(lines), 2)

                with contextlib.closing(db.connect()) as conn:
                    cli.cmd_add(conn, argparse.Namespace(username="admin", quota_gb="0"))
                    cli.cmd_add(conn, argparse.Namespace(username="bob", quota_gb="20", sub_mode="normal"))
                    admin = db.get_user(conn, "admin")
                    bob = db.get_user(conn, "bob")

                    admin_cfg = (db.USERS_DIR / admin["token"] / "clash-campus-free").read_text(encoding="utf-8")
                    admin_proxies = (db.USERS_DIR / admin["token"] / "proxies").read_text(encoding="utf-8")
                    bob_cfg = (db.USERS_DIR / bob["token"] / "normal").read_text(encoding="utf-8")

                    self.assertIn("?pool=auto", admin_cfg)
                    self.assertIn("night-cn-direct:", admin_cfg)
                    self.assertIn("💬 QQ/微信分流", admin_cfg)
                    self.assertNotIn("📈 流量统计", admin_cfg)
                    self.assertNotIn("🖥️ 管理状态", admin_cfg)
                    self.assertNotIn("    type: direct", admin_cfg)
                    # Primary routing group must appear first for client compatibility
                    pg_admin = admin_cfg.split("proxy-groups:\n", 1)[1]
                    self.assertTrue(pg_admin.lstrip().startswith("- name: 🆓 免流节点"))
                    self.assertLess(pg_admin.index("🆓 免流节点"), pg_admin.index("♻️ 自动选择"))
                    self.assertLess(pg_admin.index("♻️ 自动选择"), pg_admin.index("🚀 节点选择"))
                    self.assertLess(pg_admin.index("🚀 节点选择"), pg_admin.index("💬 QQ/微信分流"))
                    self.assertLess(pg_admin.index("💬 QQ/微信分流"), pg_admin.index("🛑 全球拦截"))
                    pg_bob = bob_cfg.split("proxy-groups:\n", 1)[1]
                    self.assertTrue(pg_bob.lstrip().startswith("- name: 🚀 节点选择"))
                    self.assertLess(pg_bob.index("🚀 节点选择"), pg_bob.index("♻️ 自动选择"))
                    self.assertLess(pg_bob.index("♻️ 自动选择"), pg_bob.index("🛑 全球拦截"))
                    self.assertIn(f"port: {admin['port']}", admin_proxies)
                    self.assertIn(f"port: {admin['tuic_port']}", admin_proxies)
                    self.assertNotIn("仅IPv6节点:", bob_cfg)
                    self.assertIn("MATCH,🚀 节点选择", bob_cfg)
        finally:
            for k, v in orig_vals.items():
                setattr(db, k, v)
            _runtime._COMPAT_GLOBALS = orig_compat
            _runtime._COMPAT_ORIGINALS.clear()
            _runtime._COMPAT_ORIGINALS.update(orig_compat_orig)

    def test_03_panel_sha256_sb_wrapper_ordered_init_and_admin_check(self) -> None:
        text = (INSTALL_DIR / "03_panel.sh").read_text(encoding="utf-8")
        self.assertIn(
            "awk -v f=\"${pkg}\" '$2 == f {print; found=1} END {exit !found}' SHA256SUMS | sha256sum -c -",
            text,
        )
        self.assertIn("/usr/local/bin/sb", text)
        self.assertIn("sb-user menu", text)
        self.assertIn("TimeoutStopSec=15s", text)
        self.assertIn("sb-user-collect.timer", text)
        self.assertIn(
            "awk -v u=\"${admin_user}\" '$2 == u {found=1} END {exit !found}'",
            text,
        )
        self.assertNotIn('grep -q "^${ADMIN_USER}"', text)

        init_pos = text.find("/usr/bin/sb-user init")
        add_pos = text.find('/usr/bin/sb-user add "${admin_user}" 0')
        render_pos = text.find("/usr/bin/sb-user render")
        start_pos = text.find("systemctl enable --now sing-box.service sb-user-nginx.service sb-user-web.service")
        self.assertGreaterEqual(init_pos, 0)
        self.assertGreater(add_pos, init_pos)
        self.assertGreater(render_pos, add_pos)
        self.assertGreater(start_pos, render_pos)

    def test_release_workflow_checks_and_flat_tarball(self) -> None:
        wf = WORKFLOW_FILE.read_text(encoding="utf-8")
        for token in (
            "feature_version=(3,8)",
            'python3 -m unittest discover -s . -p "test_*.py" -v',
            "shellcheck -x install.sh install/01_env.sh install/02_core.sh install/03_panel.sh",
            "node-version: \"22\"",
            "node --check",
            "verify_singbox_config",
            "neu-panel-${GITHUB_REF_NAME}.tar.gz",
            "sb-user.py panel web neu-library-direct-rules.csv",
            "SHA256SUMS",
        ):
            self.assertIn(token, wf)


if __name__ == "__main__":
    unittest.main()
