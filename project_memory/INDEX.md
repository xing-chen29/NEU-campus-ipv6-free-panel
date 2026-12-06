# NEU-campus-ipv6-free-panel — 局部记忆索引

- **项目目标**：基于 `SkYFly2233/NEU-campus-free`（GNU GPL v3.0）演进的 sing-box（Hysteria2 + TUIC）多用户管理与可视化控制台，支持校园免流与常规非免流双模式订阅、UTC+8 账单周期与额度/到期策略、实时主机健康与访问栈监控、自托管内联直连规则与连通性检测、30 天流量趋势统计。
- **GitHub 仓库**：`https://github.com/xing-chen29/NEU-campus-ipv6-free-panel`（分支 `main`）
- **运行环境硬约束**：
  - VPS 端：Ubuntu 20.04+，**Python 3.8.2**（`sb-user.py` 仅使用标准库，严禁使用 Python 3.9+/3.10+ 运行时语法或 API）。
  - 前端：`admin-page.html` 单文件零外部依赖（无 CDN、无构建工具、原生 HTML/CSS/JS + SVG）。
  - 单脚本分发：`sb-user.py` 与 `admin-page.html` 均以 76 列 LF Base64 嵌入 `sing-box.sh`（`SB_USER_MANAGER_B64` / `SB_USER_ADMIN_PAGE_B64`），每次修改必须同步并由单元测试校验字节级一致。

## 核心文件导航
- `sb-user.py`：核心后端 CLI + HTTP 订阅/管理服务（默认监听 `127.0.0.1:18081`，SQLite WAL 存储于 `/etc/sing-box/users.db`）。
- `admin-page.html`：单文件桌面管理控制台（亮/暗主题、总览与用户、直连规则、账单与设置）。
- `sing-box.sh`：一键安装/升级脚本（含 Nginx 配置模板、`clash-campus-free` 订阅模板、Base64 内嵌载荷）。
- `test_sb_user.py`：完整单元测试套件（24 项，含 CLI/Web API/订阅渲染/直连连通性/Base64 一致性）。
- `neu-library-direct-rules.csv`：84 条东北大学图书馆公开学术数据库 eTLD+1 直连规则（UTF-8 BOM，可直接在控制台一键导入）。
- `README.md` / `CHANGELOG.md` / `LICENSE` / `NOTICE`：部署教程、变更日志与 GPL-3.0 合规声明。

## 记忆文件导航（按需读取）
- `project_memory/handoff_log.md`：当前完结状态、全功能验收清单、本地测试与 VPS 热更新速查命令（**新会话必读**）。
- `project_memory/decisions.md`：核心架构、安全与体验设计决策及否决方案（**改逻辑前先看**）。
- `project_memory/pitfalls.md`：实机调试踩过的坑、根因与规避方法（**排错/发版前先看**）。
