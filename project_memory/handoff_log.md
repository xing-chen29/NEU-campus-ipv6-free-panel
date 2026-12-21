# 阶段进度与交接日志

## 当前状态（最近更新：2026-12-21）
- **项目阶段**：已完成**v2.0.2发版并合入`main`**：
  - Batch 1–4 & 一期后程：`panel/`模块化（14个Python 3.8零依赖模块）、内置`CollectorThread`、BT阻断路由、双栈`SB_USER_ALLOW`防链序、`install.sh`+`install/`纯新装脚本、`web/`原生ES Modules与严格CSP、`sb-user menu`/`health`/`backup`与`--json`。
  - **移除Clash占位分组与客户端兼容修复（`7aeaef7` / Tag `v2.0.1`）**：为修复HarmonyOS `TunBox`将`type: direct`占位节点显示为空白`DIRECT`并默认选中的问题，停用`📊 本人状态`/`🖥️ 管理状态`/`📊 整体流量检测`/`📈 流量统计`占位注入，用量与到期改由`Subscription-Userinfo`与`/admin`承载；新增无损`reorder_proxy_groups()`（`campus`首位`🆓 免流节点`、`normal`首位`🚀 节点选择`，遇到注释/2空格子列表/流式写法原样返回不丢行），并在无`direct`节点时将空`proxies:`规范化为`proxies: []`。
  - **`/admin`文案精简与文档同步（`2b2d8d5` / Tag `v2.0.2`）**：按`BadGoods/ux-writer`规范精简`web/`文案（去掉按钮`loadingText`状态字、去掉底层实现术语、统一`订阅链接`与中英文无空格排版），同步更新`README.md`、`CHANGELOG.md`与`project_memory/`。
  - **移动端与弹窗复制修复（`0de3d82`、`818017e`）**：修复HTTP源`<dialog>`内`execCommand('copy')`失效（fallback textarea挂入最顶层`dialog[open]`并校验返回值）；将8个组件`@media (max-width: 920px)`规则移至`components.css`末尾修复被桌面规则覆盖的cascade bug，补齐`<=600px`/`<=380px`手机端间距与`overflow-x: clip`。
  - **双订阅多选启用与居中双栏弹窗（`a11e771`）**：数据库新增`allowed_modes`列（自动回填保留旧`sub_mode`），每用户默认下发`/campus`与`/normal`两链（共用端口与单额度池），未启用模式严格返回`403`，旧`/clash-campus-free`统一桥接`campus`；新增`sb-user mode <user> <campus|normal|both>`与菜单项9；管理/新建弹窗重构为居中双栏宽弹窗（`min(880px, ...)`，手机端单栏）并精简UX文案，新建与重置后均弹出双链接结果窗，修复卡片用户名硬断词。
  - **发版收口与旧版迁移指引（`f091f1e` / Tag `v2.0.0`）**：移除卡片/表格外层3处重复`复制订阅`按钮；`panel/db.py`新增`_add_column_if_missing()`容忍并发加列竞态；`panel/web.py`补齐未捕获`Exception`->`500`JSON兜底；补齐8处表单`<label for>`/`aria-label`；根目录保留极简`sing-box.sh`升级提示桩（打印迁移指南与新命令后退出`1`），新增`docs/MIGRATION_FROM_V1.md`并更新`README.md`。
- **验证基线（本地+CI+VPS实机）**：
  - `python -m unittest discover -s tests` + `test_sb_user`：**70/70全部通过**（`tests/` 38项 + `test_sb_user.py` 32项）。
  - Python 3.8 AST兼容性校验、前端ESM `node --check`、`bash -n` + `shellcheck -x`、`sing-box check`：GitHub Actions Run `50757271549`（`v2.0.0`）全部通过，Release产物`neu-panel-v2.0.0.tar.gz`与`SHA256SUMS`已发布。
  - **VPS实机验收（Ubuntu 20.04.6 LTS，保留旧`users.db` 6用户+`63888`端口+旧证书）**：三项服务均为`active`，`sb-user-collect.timer`已清理，双栈防火墙`SBU_IN`排在`SB_USER_ALLOW`之前；浏览器实测已运行`f091f1e`（无外层复制按钮、居中双栏弹窗已生效、零横向溢出）。
- **延迟至下一阶段/新机验证项**：
  - 全新空机（Ubuntu 24.04 / Debian 12）从零执行`install.sh`端到端验证及`--uninstall`清理。
- **后续规划 / 暂缓待办**：
  - **用户面板UI调整**：按用户要求延后至所有功能完成后统一处理。
  - **Phase 2功能backlog**：VLESS Reality多协议入站与节点渲染（已有扩展钩子）、WARP解锁中心、多机节点聚合、订阅`ETag/304`协商等。

## 已验收核心能力清单
1. **免密安全管理控制台（`/admin`）**：彻底关闭`/user/<token>/page`与`/user/<token>/api/*`（`404`）；`sb-user login-url`生成5分钟一次性登录链接换取30天`HttpOnly; SameSite=Lax` Cookie并跳转`/admin`；保留本机回环/SSH隧道免密直连（受Nginx代理头边界严格隔离）。
2. **用户生命周期、UTC+8账单周期与三级QoS**：UTC+8账单重置日（`1`–`31`，短月截断、改期不清零）、超额自动停用开关、备注/到期日（含当天，管理员免疫）、双协议网速上限（Hy2原生+TUIC `tc` HTB + `SBU_TC`）、按用户专属IP分配、管理员独立专区与绝对无限制护栏、3级QoS（`HTB + prio 0/1/2 + fq_codel`）。
3. **双模式订阅（`campus` / `normal`）与纯净分组**：固定订阅URL不失效（`/campus`、`/normal`独立链接，旧`/clash-campus-free`桥接`campus`），`Content-Disposition`按模式输出`校园免流`/`科学上网`；已移除假`direct`状态/流量占位组，用量与到期由`Subscription-Userinfo`头承载；`campus`首位为`🆓 免流节点`（保留`💬 QQ/微信分流`、`6️⃣ 国内IPv6直连`与夜间免费时段动态池），`normal`首位为`🚀 节点选择`（仅3组）。
4. **自托管直连规则与实时监控**：6组直连规则（`cn_papers`、`en_papers`、`campus_common`、`custom`、`direct_ips`、`cn_ipv6`），全内联渲染至用户YAML，支持CSV/JSON导入导出与443/80/IPv6并发连通性检测；内置`CollectorThread`每30s采样内存维护60s访问栈窗口、每180s及停服时落盘SQLite，配合`GET /admin/api/system`（含`collector`健康状态）与`GET /admin/api/history`。
5. **纯新装部署脚本与模块化Web控制台**：`install.sh`+`install/`全自动部署`sing-box.service`、`sb-user-nginx.service`、`sb-user-web.service`与`99-neu-bbr.conf`；`web/`原生ES Modules配合`/admin/static/*`防穿越路由与严格CSP（`script-src 'self'`）。

## 常用开发与运维命令速查

### 1. 本地全量校验（Windows PowerShell）
```powershell
Set-Location 'd:\Agents\Google\免流\project'
python -m unittest discover -s . -p "test_*.py" -v
python -c "import ast, pathlib; [ast.parse(p.read_text('utf-8'), filename=str(p), feature_version=(3,8)) for p in [pathlib.Path('sb-user.py'), *sorted(pathlib.Path('panel').glob('*.py'))]]"
Get-ChildItem web\js\*.js | ForEach-Object { node --check $_.FullName; if ($LASTEXITCODE -ne 0) { throw "Failed: $_" } }
```

### 2. VPS端不断SSH热更新（子Shell防断连，先`render`后重启Web）
完整步骤见`docs/MIGRATION_FROM_V1.md`第四章（用`( ... )`包裹`set -e`避免错误直接退出交互SSH，自动识别GitHub tar包解压目录名，并先执行`sb-user render`再重启`sb-user-web.service`）。
