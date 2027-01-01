#!/usr/bin/env python3
"""Unit tests for Batch 3 modular frontend (web/css/, web/js/), static serving, CSP, and collector health."""

from __future__ import annotations

import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import threading
import unittest
import urllib.error
import urllib.request

ROOT = Path(__file__).resolve().parent.parent
WEB = ROOT / "web"

CSS_FILES = ("theme.css", "layout.css", "components.css")
JS_FILES = ("api.js", "charts.js", "datepicker.js", "rules.js", "settings.js", "users.js", "main.js")
EXPECTED_GROUPS = "['cn_papers', 'en_papers', 'campus_common', 'custom', 'direct_ips', 'cn_ipv6', 'remote_apps']"


class TestBatch3Web(unittest.TestCase):
    def test_modular_web_layout_and_no_legacy_assets(self) -> None:
        self.assertFalse((WEB / "assets").exists(), "Legacy web/assets/ directory must be removed")

        index_html = WEB / "index.html"
        self.assertTrue(index_html.is_file())
        for name in CSS_FILES:
            self.assertTrue((WEB / "css" / name).is_file(), f"Missing web/css/{name}")
        for name in JS_FILES:
            self.assertTrue((WEB / "js" / name).is_file(), f"Missing web/js/{name}")

        html_text = index_html.read_text(encoding="utf-8")
        for name in CSS_FILES:
            self.assertIn(f'href="/admin/static/css/{name}"', html_text)
        self.assertIn('<script type="module" src="/admin/static/js/main.js"></script>', html_text)
        self.assertNotIn("<style>", html_text)
        self.assertNotIn("<script>", html_text)
        self.assertIn('id="sys-collector-badge"', html_text)
        self.assertIn('id="sys-collector-detail"', html_text)
        self.assertIn('id="user-status-summary"', html_text)
        self.assertIn("7个分组", html_text)
        self.assertNotIn("4个分组", html_text)

        api_js = (WEB / "js" / "api.js").read_text(encoding="utf-8")
        rules_js = (WEB / "js" / "rules.js").read_text(encoding="utf-8")
        settings_js = (WEB / "js" / "settings.js").read_text(encoding="utf-8")
        users_js = (WEB / "js" / "users.js").read_text(encoding="utf-8")

        self.assertIn(EXPECTED_GROUPS, api_js)
        self.assertIn(EXPECTED_GROUPS, rules_js)
        self.assertIn("'cn_ipv6'", api_js)
        self.assertIn("'cn_ipv6'", rules_js)
        self.assertIn("getGroupIds().length}个分组", rules_js)
        self.assertNotIn("6个分组", rules_js)
        self.assertNotIn("4个分组", rules_js)
        self.assertIn("data.collector", settings_js)
        self.assertIn("updateUserStatusSummary", users_js)

    def test_mobile_responsive_rules_not_shadowed_by_cascade(self) -> None:
        layout_css = (WEB / "css" / "layout.css").read_text(encoding="utf-8")
        components_css = (WEB / "css" / "components.css").read_text(encoding="utf-8")

        layout_media = layout_css.split("@media (max-width: 920px)", 1)[1]
        for selector in (".admin-card-main", ".admin-stats", ".admin-actions", ".u-stats", ".qos-prof-grid", ".add-bar", ".site-list", ".placeholder-grid"):
            self.assertNotIn(
                selector,
                layout_media,
                f"{selector} mobile override must live in components.css after desktop rules",
            )
            self.assertIn(selector, components_css.split("@media (max-width: 920px)", 1)[1])

        self.assertIn("@media (max-width: 600px)", components_css)
        self.assertIn(".u-top { flex-direction: column;", components_css)
        self.assertIn("overflow-x: clip;", (WEB / "css" / "theme.css").read_text(encoding="utf-8"))

        users_js = (WEB / "js" / "users.js").read_text(encoding="utf-8")
        self.assertNotIn('data-action="copy"', users_js)
        self.assertIn('id="d-links-list"', (WEB / "index.html").read_text(encoding="utf-8"))
        self.assertIn('id="reset-result-links"', (WEB / "index.html").read_text(encoding="utf-8"))

    def test_es_modules_syntax_with_node_if_available(self) -> None:
        node = shutil.which("node")
        if not node:
            self.skipTest("node is not installed")
        for name in JS_FILES:
            path = WEB / "js" / name
            proc = subprocess.run(
                [node, "--check", str(path)],
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(proc.returncode, 0, f"{path}: {proc.stderr}")

    def test_static_serving_csp_traversal_and_collector_health_api(self) -> None:
        if str(ROOT) not in sys.path:
            sys.path.insert(0, str(ROOT))
        import panel._runtime as runtime
        import panel.db as db
        import panel.web as web

        orig_compat = runtime._COMPAT_GLOBALS
        orig_compat_orig = dict(runtime._COMPAT_ORIGINALS)
        runtime._COMPAT_GLOBALS = None
        runtime._COMPAT_ORIGINALS.clear()
        orig_vals = {
            k: getattr(db, k)
            for k in ("WORK_DIR", "WEB_DIR", "DB_PATH", "DRY_RUN", "ADMIN_PAGE_PATH")
        }

        try:
            with tempfile.TemporaryDirectory() as tmp:
                tmp_path = Path(tmp)
                shutil.copytree(WEB, tmp_path / "web")

                runtime.assign("WORK_DIR", tmp_path)
                runtime.assign("WEB_DIR", tmp_path / "web")
                runtime.assign("DB_PATH", tmp_path / "users.db")
                runtime.assign("ADMIN_PAGE_PATH", tmp_path / "admin-page.html")
                runtime.assign("DRY_RUN", True)

                conn = db.connect()
                try:
                    conn.execute(
                        """INSERT INTO users(username, password, token, port, tuic_port,
                           quota_bytes, is_admin, enabled, created_at, updated_at)
                           VALUES ('admin', 'pw', ?, 44300, 44301, 0, 1, 1,
                           '2026-01-01T00:00:00+00:00', '2026-01-01T00:00:00+00:00')""",
                        ("a" * 64,),
                    )
                    conn.commit()
                finally:
                    conn.close()

                server = web.create_web_server(0, "127.0.0.1")
                port = server.server_address[1]
                thread = threading.Thread(target=server.serve_forever, daemon=True)
                thread.start()
                try:
                    with urllib.request.urlopen(f"http://127.0.0.1:{port}/admin") as resp:
                        self.assertEqual(resp.status, 200)
                        csp = resp.headers.get("Content-Security-Policy", "")
                        self.assertIn("script-src 'self'", csp)
                        self.assertNotIn("script-src 'unsafe-inline'", csp)
                        body = resp.read().decode("utf-8")
                        self.assertIn("/admin/static/css/theme.css", body)
                        self.assertIn("/admin/static/js/main.js", body)

                    for name in CSS_FILES:
                        with urllib.request.urlopen(f"http://127.0.0.1:{port}/admin/static/css/{name}") as resp:
                            self.assertEqual(resp.status, 200)
                            self.assertIn("text/css", resp.headers.get("Content-Type", ""))

                    for name in JS_FILES:
                        with urllib.request.urlopen(f"http://127.0.0.1:{port}/admin/static/js/{name}") as resp:
                            self.assertEqual(resp.status, 200)
                            self.assertIn("javascript", resp.headers.get("Content-Type", ""))

                    for bad_path in (
                        "/admin/static/..%2Findex.html",
                        "/admin/static/css/../index.html",
                        "/admin/static/css//theme.css",
                        "/admin/static/.hidden.js",
                        "/admin/static/index.html",
                        "/admin/assets/app.js",
                    ):
                        with self.assertRaises(urllib.error.HTTPError, msg=f"Expected 404 for {bad_path}") as ctx:
                            urllib.request.urlopen(f"http://127.0.0.1:{port}{bad_path}")
                        self.assertEqual(ctx.exception.code, 404, f"Unexpected status for {bad_path}")
                        ctx.exception.close()

                    with urllib.request.urlopen(f"http://127.0.0.1:{port}/admin/api/system") as resp:
                        self.assertEqual(resp.status, 200)
                        payload = json.loads(resp.read().decode("utf-8"))
                        self.assertIn("collector", payload)
                        self.assertIn("state", payload["collector"])
                        self.assertIn("sample_count", payload["collector"])
                        self.assertIn("flush_count", payload["collector"])
                finally:
                    server.shutdown()
                    server.server_close()
                    thread.join(timeout=3)
        finally:
            for k, v in orig_vals.items():
                runtime.assign(k, v)
            runtime._COMPAT_GLOBALS = orig_compat
            runtime._COMPAT_ORIGINALS.clear()
            runtime._COMPAT_ORIGINALS.update(orig_compat_orig)


if __name__ == "__main__":
    unittest.main()
