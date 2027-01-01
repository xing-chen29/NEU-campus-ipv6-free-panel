#!/usr/bin/env python3
"""Interactive admin terminal menu (`sb-user menu` / `/usr/local/bin/sb`)."""

from __future__ import annotations

import argparse
import sqlite3
import sys

from . import _runtime, tui
from ._runtime import rt
from .db import ManagerError


def render_dashboard_text(conn: sqlite3.Connection) -> str:
    rows = rt.all_users(conn)
    campus_cnt = sum(1 for r in rows if "campus" in rt.user_allowed_modes(r))
    normal_cnt = sum(1 for r in rows if "normal" in rt.user_allowed_modes(r))
    enabled_cnt = sum(1 for r in rows if r["enabled"])
    total_used = sum(int(r["upload_bytes"]) + int(r["download_bytes"]) for r in rows)
    monthly_quota = rt.server_monthly_quota(conn)
    cycle = rt.current_billing_cycle(conn)
    services = rt.all_services_status()
    col = rt.collector_health_payload()

    def _svc_badge(unit: str) -> str:
        st = str((services.get(unit) or {}).get("active_state", "unknown"))
        if st == "active":
            return tui.green("运行中")
        if st == "dry-run":
            return tui.cyan("沙盒")
        return tui.red(st)

    col_state = str(col.get("state", "stopped"))
    col_label = (
        tui.green("运行中") if col_state == "running"
        else tui.cyan("沙盒") if col_state == "dry-run"
        else tui.yellow(col_state)
    )

    lines = [
        tui.draw_header(
            "NEU-campus-ipv6-free-panel 管理员终端控制台",
            f"账单周期：{cycle}  ·  工作目录：{rt.WORK_DIR}",
        ),
        (
            f"  服务状态：sing-box {_svc_badge('sing-box.service')}"
            f"  |  Nginx {_svc_badge('sb-user-nginx.service')}"
            f"  |  Web {_svc_badge('sb-user-web.service')}"
            f"  |  采集器 {col_label}"
        ),
        (
            f"  用户统计：共{len(rows)}人（启用{enabled_cnt}）"
            f" · 校园免流{campus_cnt} · 科学上网{normal_cnt}"
        ),
        (
            f"  全服流量：已用{rt.fmt_traffic(total_used)}"
            f" / 月上限{rt.fmt_traffic(monthly_quota)}"
            f"  ·  sing-box：{rt.read_sing_box_version()}"
        ),
        tui.rule_line(68, "─"),
    ]
    return "\n".join(lines)


def _print_users_table(conn: sqlite3.Connection) -> None:
    rows = rt.all_users(conn)
    if not rows:
        print("暂无用户。")
        return
    table_rows: list[list[str]] = []
    for r in rows:
        role = "管理员" if r["is_admin"] else "普通"
        allowed = rt.user_allowed_modes(r)
        mode = "+".join("免流" if m == "campus" else "科学" for m in allowed)
        status = "启用" if r["enabled"] else f"停用({r['disabled_reason'] or 'manual'})"
        used = int(r["upload_bytes"]) + int(r["download_bytes"])
        quota = "不限量" if int(r["quota_bytes"]) == 0 else rt.fmt_traffic(int(r["quota_bytes"]))
        table_rows.append([
            str(r["id"]),
            r["username"],
            role,
            mode,
            status,
            f"{rt.fmt_traffic(used)} / {quota}",
            str(r["port"]),
            str(r["tuic_port"]),
        ])
    print(tui.draw_table(
        ["ID", "用户名", "角色", "模式", "状态", "已用/配额", "Hy2", "TUIC"],
        table_rows,
        ["right", "left", "left", "left", "left", "right", "right", "right"],
    ))


def _menu_users(conn: sqlite3.Connection) -> None:
    while True:
        print("")
        print(tui.draw_header("用户与配额管理"))
        print("  1. 查看全部用户")
        print("  2. 新建用户")
        print("  3. 查看指定用户详情与订阅链接")
        print("  4. 修改用户流量额度")
        print("  5. 清零用户流量")
        print("  6. 启用/停用用户")
        print("  7. 轮换订阅令牌/协议密码")
        print("  8. 删除用户")
        print("  9. 设置启用订阅链接（免流 / 科学 / 双开）")
        print("  0. 返回主菜单")
        choice = tui.prompt_text("请选择")
        if choice in ("0", ""):
            return
        try:
            if choice == "1":
                _print_users_table(conn)
            elif choice == "2":
                username = tui.prompt_text("用户名")
                quota_gb = tui.prompt_text("流量额度(GB，0表示不限量)", "50")
                mode_pick = tui.prompt_text("启用模式(1=免流 / 2=科学 / 3=双开)", "1")
                mode_map = {"1": "campus", "2": "normal", "3": "both"}
                if username:
                    rt.cmd_add(conn, argparse.Namespace(
                        username=username,
                        quota_gb=quota_gb,
                        allowed_modes=mode_map.get(mode_pick, "campus"),
                    ))
            elif choice == "3":
                username = tui.prompt_text("用户名")
                if username:
                    rt.cmd_show(conn, argparse.Namespace(username=username, json=False))
            elif choice == "4":
                username = tui.prompt_text("用户名")
                quota_gb = tui.prompt_text("新额度(GB，0表示不限量)")
                if username and quota_gb != "":
                    rt.cmd_quota(conn, argparse.Namespace(username=username, quota_gb=quota_gb))
            elif choice == "5":
                username = tui.prompt_text("用户名")
                if username and tui.prompt_confirm(f"确认清零 {username} 的当期流量"):
                    rt.cmd_reset(conn, argparse.Namespace(username=username))
            elif choice == "6":
                username = tui.prompt_text("用户名")
                act = tui.prompt_text("输入 1=启用 / 2=停用", "1")
                if username and act in ("1", "2"):
                    rt.cmd_toggle(conn, argparse.Namespace(username=username), act == "1")
            elif choice == "7":
                username = tui.prompt_text("用户名")
                kind = tui.prompt_text("输入 1=订阅令牌 / 2=协议密码", "1")
                if username and kind in ("1", "2"):
                    rt.cmd_rotate(conn, argparse.Namespace(username=username), "token" if kind == "1" else "password")
            elif choice == "8":
                username = tui.prompt_text("要删除的用户名")
                if username and tui.prompt_confirm(f"确认永久删除 {username}"):
                    rt.cmd_delete(conn, argparse.Namespace(username=username, yes=True))
            elif choice == "9":
                username = tui.prompt_text("用户名")
                mode_pick = tui.prompt_text("启用模式(1=仅免流 / 2=仅科学 / 3=双开)", "1")
                mode_map = {"1": "campus", "2": "normal", "3": "both"}
                if username and mode_pick in mode_map:
                    rt.cmd_mode(conn, argparse.Namespace(username=username, modes=mode_map[mode_pick]))
                elif username:
                    print(tui.yellow("无效模式选项。"))
            else:
                print(tui.yellow("无效选项。"))
        except (ManagerError, OSError, sqlite3.Error) as exc:
            print(tui.red(f"操作失败：{exc}"))
        tui.pause()


def _menu_services(conn: sqlite3.Connection) -> None:
    while True:
        print("")
        print(tui.draw_header("服务状态与控制"))
        services = rt.all_services_status()
        for idx, unit in enumerate(rt.MANAGED_SERVICES, start=1):
            info = services.get(unit, {})
            print(f"  {idx}. {unit} -> {info.get('active_state', 'unknown')} ({info.get('sub_state', 'unknown')})")
        print("  4. 防断SSH安全重载sing-box（systemd-run延迟1秒重建订阅与重载）")
        print("  5. 立即重建全部用户配置与订阅")
        print("  0. 返回主菜单")
        choice = tui.prompt_text("请选择")
        if choice in ("0", ""):
            return
        try:
            if choice in ("1", "2", "3"):
                unit = rt.MANAGED_SERVICES[int(choice) - 1]
                act = tui.prompt_text("输入操作(start/stop/restart/reload)", "restart")
                res = rt.service_action(unit, act)
                print(tui.green(f"已执行 {act} {unit}：{res.get('status', {}).get('active_state', 'ok')}"))
            elif choice == "4":
                res = rt.schedule_safe_reload(1.0)
                print(tui.green(f"安全重载完成：method={res.get('method')}"))
            elif choice == "5":
                rt.cmd_render(conn, argparse.Namespace())
            else:
                print(tui.yellow("无效选项。"))
        except (ManagerError, OSError, sqlite3.Error) as exc:
            print(tui.red(f"操作失败：{exc}"))
        tui.pause()


def _menu_logs_and_health(conn: sqlite3.Connection) -> None:
    while True:
        print("")
        print(tui.draw_header("日志查看与一键体检"))
        print("  1. 执行一键全面体检（配置/服务/防火墙链序/tc/数据库/采集器）")
        print("  2. 查看 sing-box 最近40行日志")
        print("  3. 查看 sb-user-web 最近40行日志")
        print("  4. 查看 sb-user-nginx 最近40行日志")
        print("  0. 返回主菜单")
        choice = tui.prompt_text("请选择")
        if choice in ("0", ""):
            return
        try:
            if choice == "1":
                report = rt.run_health_check(conn)
                rows = [
                    [item["name"], "通过" if item["ok"] else "异常", str(item["detail"])]
                    for item in report["checks"]
                ]
                print(tui.draw_table(["检查项", "状态", "详情"], rows))
                print(f"\n汇总：{report['passed']}/{report['total']} 项通过")
            elif choice in ("2", "3", "4"):
                unit = rt.MANAGED_SERVICES[int(choice) - 2]
                print(rt.read_service_logs(unit, 40) or "(暂无日志输出)")
            else:
                print(tui.yellow("无效选项。"))
        except (ManagerError, OSError, sqlite3.Error) as exc:
            print(tui.red(f"操作失败：{exc}"))
        tui.pause()


def _menu_direct_rules(conn: sqlite3.Connection) -> None:
    cfg = rt.load_direct_rules_config(conn)
    payload = rt.direct_rules_api_payload(conn)
    presets = payload.get("presets") or {}
    groups = payload.get("all_groups") or []
    enabled_set = set(cfg.get("enabled_groups") or [])
    custom_entries = cfg.get("custom_entries") or []
    print("")
    print(tui.draw_header(f"直连规则概览（{len(groups)}组自托管）"))
    rows: list[list[str]] = []
    for gid in groups:
        p_info = presets.get(gid) or {}
        title = p_info.get("name", gid)
        enabled = "开启" if gid in enabled_set else "关闭"
        custom_cnt = sum(1 for entry in custom_entries if isinstance(entry, dict) and entry.get("group") == gid)
        rows.append([gid, str(title), enabled, str(len(p_info.get("domains", []))), str(custom_cnt)])
    print(tui.draw_table(["分组ID", "名称", "预设", "内置数", "自定义数"], rows))
    print("\n说明：完整导入导出与连通性测速请在网页后台「直连规则」页操作。")
    tui.pause()


def _menu_policy_overview(conn: sqlite3.Connection) -> None:
    print("")
    print(tui.draw_header("策略与参数概览"))
    nf = rt.night_free_status(conn)
    print(f"  服务器月流量上限：{rt.fmt_traffic(rt.server_monthly_quota(conn))}")
    print(f"  账单重置日：每月 {rt.billing_reset_day(conn)} 日（UTC+8）")
    print(f"  超额自动停用：{'开启' if rt.auto_disable_over_quota(conn) else '关闭'}")
    print(
        f"  三级QoS分级：{'开启' if rt.qos_enabled(conn) else '关闭'}"
        f"（总带宽 {rt.qos_total_mbps(conn)} Mbps，挡位 {rt.qos_profile(conn)}）"
    )
    print(
        f"  夜间免费直连：{'开启' if nf.get('enabled') else '关闭'}"
        f"（配置 {nf.get('start_time')}–{nf.get('end_time')}，实际缓冲 {nf.get('effective_start')}–{nf.get('effective_end')}）"
    )
    print("\n说明：可视化修改QoS/账单/夜间时段请在网页后台「账单与设置」页操作。")
    tui.pause()


def _menu_backup_and_core(conn: sqlite3.Connection) -> None:
    while True:
        print("")
        print(tui.draw_header("备份、内核回滚与维护"))
        print("  1. 导出一致性备份包（users.db + conf + subscribe）")
        print("  2. 备份当前 sing-box 内核为 sing-box.bak")
        print("  3. 从 sing-box.bak 回滚内核并校验重载")
        print("  0. 返回主菜单")
        choice = tui.prompt_text("请选择")
        if choice in ("0", ""):
            return
        try:
            if choice == "1":
                custom = tui.prompt_text("输出路径（留空保存到默认 backups/ 目录）")
                res = rt.export_backup_archive(custom or None)
                print(tui.green(f"备份已生成：{res['path']} ({rt.fmt_traffic(int(res['size_bytes']))})"))
            elif choice == "2":
                bak = rt.backup_sing_box_binary()
                print(tui.green(f"已备份 sing-box 内核到：{bak}"))
            elif choice == "3":
                if tui.prompt_confirm("确认从 sing-box.bak 回滚并重载 sing-box"):
                    res = rt.rollback_sing_box_binary()
                    print(tui.green(f"已完成回滚：{res['binary']}"))
            else:
                print(tui.yellow("无效选项。"))
        except (ManagerError, OSError, sqlite3.Error) as exc:
            print(tui.red(f"操作失败：{exc}"))
        tui.pause()


def run_admin_menu(conn: sqlite3.Connection) -> None:
    while True:
        tui.clear_screen()
        print(render_dashboard_text(conn))
        print("  1. 用户与配额管理")
        print("  2. 网页控制台与一次性登录链接")
        print("  3. 服务状态与控制")
        print("  4. 日志查看与一键体检")
        print("  5. 直连规则概览（6组自托管）")
        print("  6. 策略与参数概览（QoS/账单/夜间免费）")
        print("  7. 备份与内核回滚")
        print("  0. 退出")
        choice = tui.prompt_text("请选择")
        if choice in ("0", "q", "exit"):
            return
        if choice == "1":
            _menu_users(conn)
        elif choice == "2":
            try:
                rt.cmd_login_url(conn, argparse.Namespace())
            except ManagerError as exc:
                print(tui.red(f"操作失败：{exc}"))
            tui.pause()
        elif choice == "3":
            _menu_services(conn)
        elif choice == "4":
            _menu_logs_and_health(conn)
        elif choice == "5":
            _menu_direct_rules(conn)
        elif choice == "6":
            _menu_policy_overview(conn)
        elif choice == "7":
            _menu_backup_and_core(conn)
        else:
            print(tui.yellow("无效选项，请输入 0–7。"))


def cmd_menu(conn: sqlite3.Connection, _args: argparse.Namespace) -> None:
    run_admin_menu(conn)


__all__ = ["render_dashboard_text", "run_admin_menu", "cmd_menu"]

_runtime.register_module("menu", sys.modules[__name__], __all__)
