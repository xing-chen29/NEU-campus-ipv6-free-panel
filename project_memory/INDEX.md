# NEU-campus-ipv6-free-panel — 局部记忆索引

- **项目目标**：基于`SkYFly2233/NEU-campus-free`（GNU GPL v3.0）演进的sing-box（Hysteria2+TUIC）多用户管理与可视化控制台，支持校园免流与科学上网双模式订阅、UTC+8账单周期与额度/到期策略、实时主机健康与访问栈监控、自托管内联直连规则与连通性检测、30天流量趋势统计。
- **GitHub仓库**：`https://github.com/xing-chen29/NEU-campus-ipv6-free-panel`（分支`main`）
- **运行环境硬约束**：
  - VPS端：全新**Ubuntu 20.04+ / Debian 11+**双栈VPS（推荐Ubuntu 24.04 / Debian 12），**Python 3.8.2+**（`sb-user.py`与`panel/`仅使用Python 3.8标准库，严禁Python 3.9+/3.10+运行时语法或API）。
  - 前端：`web/`模块化原生HTML/CSS/ES Modules（零外部CDN、零npm/构建工具，受严格CSP `script-src 'self'`约束）。
  - 分发方式：已合并至`main`（`HEAD: 0cf684a`），最新Release为`v2.0.2`（`6e414be`）；旧版`sing-box.sh`仅保留为升级提示桩（打印迁移指南链接与新命令后退出`1`），新装统一使用`install.sh`+`install/`与CI构建扁平Release压缩包`neu-panel-<tag>.tar.gz`；旧库迁移/回滚指南见`docs/MIGRATION_FROM_V1.md`。
  - 本地语法检查：Node 22+用于执行`node --check web/js/*.js`（ES Modules校验）。

## 核心文件导航
- `sb-user.py`：兼容入口薄壳（导入`panel.*`并通过`panel._runtime.bind_compat_globals`保持全局兼容）。
- `panel/`：核心后端包（Python 3.8兼容）：
  - `__init__.py`、`_runtime.py`（共享符号解析与运行时重绑定，跨模块`rt.*`调用须导出至归属模块`__all__`）
  - `db.py`（SQLite WAL连接/自动迁移/进程锁/原子写）
  - `policy.py`（配额/UTC+8账单周期/到期/QoS/夜间免费时段策略）
  - `rules.py`（6组自托管直连规则/`direct_ips`/`cn_ipv6`与SSRF安全探测）
  - `clash.py`（双模式订阅渲染、无占位假节点、`reorder_proxy_groups()`安全重排、`proxies: []`规范化、`Subscription-Userinfo`头承载用量/到期、Phase 2扩展钩子）
  - `netops.py`（Hy2/TUIC入站渲染、BT屏蔽路由`05_sbuser_bt_block_route.json`、`SB_USER_ALLOW`双栈防链顺序、计数器与3级QoS `tc`）
  - `monitor.py`（`collect_usage`、实时网速、`sing-box`/CPU/内存/磁盘、`collector_health_payload`与30天历史）
  - `sysops.py`（服务控制、`journalctl`日志、`systemd-run`防断SSH重载、一键体检、SQLite备份导出、`sing-box`内核备份回滚）
  - `telemetry.py`（线程安全遥测状态、`RLock`快照、旧测试访问栈字典绑定、活跃浏览者加速状态）
  - `services.py`（事务级业务用例、`update_server_settings()`单次原子提交，解耦`web.py`/`cli.py`与SQL）
  - `auth.py`（5分钟一次性登录令牌与30天`HttpOnly`会话的SHA-256存储、`/campus`/`/normal`双模式链接，已移除外部`/clash-campus-free`路由）
  - `web.py`（`AdminWebHandler`、`/admin/static/*`静态资源与CSP、内置`CollectorThread`后台采样/落盘线程）
  - `cli.py`（`sb-user` CLI子命令解析、`menu`/`health`/`backup`与`--json`输出）
  - `tui.py`、`menu.py`（零依赖终端ANSI表格与交互式管理员控制台`sb-user menu`）
- `web/`：模块化管理控制台（`index.html`、`css/{theme,layout,components}.css`、`js/{api,charts,datepicker,icons,main,rules,settings,theme-init,users,utils}.js`）。
- `install.sh` + `install/{01_env,02_core,03_panel}.sh`：纯新装VPS一键安装与卸载脚本（含sysctl BBR/QUIC调优、独立`sb-user-nginx.service`、`sing-box.service`、`sb-user-web.service`与`/usr/local/bin/sb`）。
- `.github/workflows/release.yml`：CI静态/单测/真机`sing-box check`流水线及`v*`标签Release自动打包发布。
- `test_sb_user.py` + `tests/{__init__,test_batch1_panel,test_batch2_deploy,test_batch3_web,test_phase1_admin_ops,test_phase1_fixes,test_phase3_perf,test_dual_sub_links,test_anti_leak_hardening,test_per_user_reset}.py`：完整单元测试套件（共**101项**；Windows本地`99/101`通过，2项为既有CRLF检出断言差异）。
- `neu-library-direct-rules.csv`：84条东北大学图书馆公开学术数据库eTLD+1直连规则（UTF-8 BOM，可直接在控制台一键导入）。
- `README.md` / `CHANGELOG.md` / `LICENSE` / `NOTICE`：部署教程、变更日志与GPL-3.0合规声明。

## 记忆文件导航（按需读取）
- `project_memory/handoff_log.md`：当前完结状态、Batch 1–4验收清单、测试与延迟项、常用命令速查（**新会话必读**）。
- `project_memory/decisions.md`：核心架构、安全与体验设计决策及否决方案（**改逻辑前先看**）。
- `project_memory/pitfalls.md`：实机调试踩过的坑、根因与规避方法（**排错/发版前先看**）。
