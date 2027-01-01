# 阶段进度与交接日志

## 当前状态（最近更新：2027-01-01）
- **最新本地变更（未提交/未推送）——分层解耦、Bug/安全加固、批量性能优化与Apple风格`/admin`重做**：
  - **第一阶段（Bug/安全修复与移除旧订阅链）**：修复`last_ipv4_counter`/`last_ipv6_counter`重建与重置清零、`update_access_stacks()`局部读保护、`server_monthly_quota()`纯读、HTB QoS总带宽归一化与不重叠mark/classid、日间`campus ?pool=auto`无IPv6时回退`proxies: []`、损坏`direct_rule_groups`回退`[]`、`admin_login_tokens`/`admin_sessions`的SHA-256哈希（兼容一次性明文会话平滑升级）、DoH禁重定向+64KB上限、`atomic_write()`临时文件竞态与`_LOCAL_PROCESS_LOCK`、`request_queue_size=128`/30s超时、`menu.py`字段名、`cli.py`字面量SQL、`clash.py`lambda替换与IPv6引号、`v4-ratio-badge`早退、轮询错误状态与`mode`/`remote_apps`导入导出保真。完全移除对外`/user/<token>/clash-campus-free`路由及重复输出文件，基础模板改名为`subscribe/base-template.yaml`（保留旧盘上`subscribe/clash-campus-free`读取兜底）。
  - **第二阶段（分层解耦）**：新增`panel/telemetry.py`（`TelemetryState`+`RLock`+旧测试`_stack_*`动态绑定）与`panel/services.py`（事务级用例、`update_server_settings()`单次原子提交）；清理`web.py`与`cli.py`内联业务SQL和伪造`argparse.Namespace`；新增`web/js/utils.js`。AST扫描显示`panel/`15个非`__init__`模块直接循环导入对为`0`。
  - **第三阶段（性能与网关）**：`db.connect(fast=True)`与3个新索引（`idx_daily_usage_user_day`、`idx_admin_login_expires`、`idx_admin_sessions_expires`）；订阅YAML内存缓存与预计算`ETag`/`304`（移除`GET`上的`process_lock()`和重渲染）；`apply_firewall_batch()`批量`iptables-restore --noflush`/`ip6tables-restore --noflush`/`tc -batch -`；`HTTP/1.1`长连接、`/admin/static/*`的`ETag`、快照版`GET /admin/api/users`（预查`daytime_ipv4_bytes`避免N+1且不用SQLite `RETURNING`）、`CollectorThread`活跃浏览者加速（1.5s/30s）；`install/02_core.sh`补充Nginx `gzip`与`/admin/static/`直出别名。
  - **第四阶段（Apple macOS/iCloud风格`/admin`与微交互）**：新增`web/js/theme-init.js`（消除深色模式闪烁，`theme.css`设置`color-scheme: dark`）与`web/js/icons.js`（SVG图标替换`/admin` emoji）；重写`web/css/{theme,layout,components}.css`、`charts.js`（`ResizeObserver` 1:1 `viewBox`）、`datepicker.js`（Esc隔离/键盘导航）、`main.js`（`visibilitychange`智能轮询、弹窗遮罩防误关）、`rules.js`（实时搜索、5s撤销删除Toast、批量修改加固）、`settings.js`（编辑序号防竞态、`.dirty-dot`）、`users.js`（按可见视图局部更新、未封顶原始百分比）。最后3处细节微调已完成（`.t-user`最小宽`158px`不折行、`.site-domain`按词换行、移动端分段与删除按钮触控尺寸、弹窗遮罩点击排除打开的日历）。
  - **实测基准（`bench_perf.py`，50用户，Windows本地SSD）**：`50u_render_subscriptions=379.05ms`，`cached_sub_get=0.0098ms/req`（相对重渲染**38,490x**），`50u_snapshot_users_payload=4.582ms/req`（0次子进程fork、0次写锁），`db_fast=0.852ms` vs `db_full_ddl=1.295ms`（本地**1.5x**）。
  - **Ubuntu 20.04.6 LTS实机全真验收与5处修复（`192.168.128.128`，`Python 3.8.10`/`SQLite 3.31.1`/`sing-box v1.14.13`/`Nginx 1.18.0`/`iptables 1.8.4`）**：
    - 抓出并修复5处真实问题：`install/02_core.sh`总行数超`650`上限（合并`gzip`与`proxy_*_timeout`行：`654->648`）；`panel/monitor.py`在Linux测试顺序下残留旧`telemetry.state`遮盖`_last_family_ok`（改为对比`_last_counter_read_mono`）；`install/02_core.sh`缺少`^~`导致正则抢走`/admin/static/`（改为`location ^~ /admin/static/`）；`panel/web.py`读路由仅匹配`GET`导致`HEAD`返回`404`（放开`GET`/`HEAD`，`admin_login`保持仅`GET`）；`panel/web.py`强比较`ETag`导致Nginx`gzip`转弱`W/`后无法返回`304`（新增`_etag_matches()`弱比较）。已补回归测试到`tests/test_phase3_perf.py`。
    - 实测结果：全量`102`项单测`OK (skipped=1)`（仅缺`shellcheck`）；`install.sh --yes`一次性成功、`sb-user health` `11/11`通过、`sing-box`/`sb-user-nginx`/`sb-user-web`均为`active`（系统`nginx.service`已停用禁用）；`iptables`/`ip6tables`均`SBU_IN`排在`SB_USER_ALLOW`之前；真实`ens33` HTB队列`50+202+157+91=500Mbit`无超配；`apply_firewall_batch()`实测`72.88ms`；快照版`/admin/api/users`稳态`2.27–2.90ms`；`/admin/static/css/theme.css`与`js/main.js`均`200`+`gzip`+`304`；`/campus`均`HEAD 200`+`gzip`+`304`；`/clash-campus-free`返回`404`；未启用`/normal`返回`403`；无IPv6出网时`/proxies?pool=auto`返回`proxies: []`；`admin_login_tokens`仅存SHA-256哈希；`sb-user backup --json`生成`6181`B备份包。
    - 小提醒：`install/02_core.sh`同时写了`expires 1h;`和`add_header Cache-Control "public, max-age=3600";`，响应会出现两条`Cache-Control`（功能正常，后续可只留一条）。
  - **本地校验与浏览器QA**：`python -m unittest discover -s . -p "test_*.py"` **99/101通过**（仅2项Windows检出CRLF的既有`.sh`行尾断言：`test_batch2_deploy.py`与`test_dual_sub_links.py`）；Python 3.8 AST **17文件通过**；Node `node --check web/js/*.js` **通过**；浏览器QA（`127.0.0.1:18899`）在1440×900浅/深色、表格、管理弹窗、日历、直连规则、账单设置、920×800与390×844下均无控制台/HTTP错误，零横向溢出。
  - **VPS热更新提醒**：上线前须同步更新`sb-user-nginx.service`配置（补齐`gzip`、`/admin/static/`直出别名并移除`clash-campus-free`正则）并重启`sb-user-web.service`；既有VPS盘上的`subscribe/clash-campus-free`无需重装即可作为回退模板读取。
- **前一轮本地变更（2026-12-29，未提交/未推送）——校园免流全链路防漏流、稳定性与监控准确性加固**：
  - **`campus`严格IPv6隔离与硬编码远控规则剥离（`install/02_core.sh`、`panel/clash.py`、`panel/rules.py`）**：
    - `campus`模式白天彻底移除`所有节点`（IPv4节点入口），`🚀 节点选择`仅引用`['仅IPv6节点']`、`🆓 免流节点`仅引用`['♻️ 自动选择', '🚀 节点选择']`；DNS改为IPv6优先+IPv4兜底（`['2400:3200::1', '2402:4e00::', '223.5.5.5', '119.29.29.29']`）。
    - 移除模板硬编码的5个远控`PROCESS-NAME`（`GameViewer.exe`/`GameViewerServer.exe`/`Moonlight.exe`/`Sunshine.exe`/`ToDesk.exe`），迁至默认关闭的`remote_apps`可选分组；`custom`新增`mode`（`pure_ipv6`/`dual_stack`）一键切换，`cn_papers`/`en_papers`/`campus_common`/`remote_apps`标明双栈IPv4风险提示。
  - **IPv6内部轮询与Nginx去502（`panel/clash.py`、`panel/web.py`、`install/02_core.sh`）**：
    - 新增`subscription_provider_base_url()`：`campus`内部`proxy-providers`与`night-cn-direct`改走`http://[<VPS_IPv6>]:<port>`（外部旧订阅链接不失效、`normal`保持IPv4/双栈）。
    - Nginx配置新增`upstream sb_user_web`（`keepalive 16`、`proxy_set_header Connection ""`、超时与`proxy_next_upstream error timeout http_502 http_503`），解决并发刷新时的`502`/`10054`；动态YAML接口补齐`ETag`/`304`并保留`Cache-Control: no-store`，捕获`BrokenPipeError`/`ConnectionResetError`。
  - **夜间免费时段容错与缓冲可配（`panel/rules.py`、`panel/policy.py`）**：
    - 修复`render_user_night_cn_rules_yaml()`与`render_user_auto_pool_proxies_yaml()`改查`"campus" in user_allowed_modes(row)`；默认缓冲扩大至延后`2`分钟开启、提前`5`分钟切回（`00:02–04:55`），并在`/admin`开放配置与睡眠唤醒缓存提醒。
  - **计数器防双倍、首帧误报修复与IPv4/IPv6分族落盘（`panel/netops.py`、`panel/db.py`、`panel/monitor.py`、`web/`）**：
    - `read_counters()`严格校验`iptables-save`/`ip6tables-save`返回码并记录`_last_family_ok`，单族读取失败时跳过更新防清零双倍计费；`update_access_stacks()`首帧仅建基线不写入60s滑窗。
    - `users`新增`last_ipv4_counter`/`last_ipv6_counter`/`last_ipv4_leak_at`，`daily_usage`新增`ipv4_bytes`/`ipv6_bytes`/`daytime_ipv4_bytes`；新增`ipv4_leak_alert_mb`（默认`10`MB，后台可调）及用户卡片`v4占比`/白天超阈值标红告警与趋势图Tooltip分族明细。
  - **本地校验**：新增`tests/test_anti_leak_hardening.py`（6项全绿），`test_sb_user`+`tests/test_anti_leak_hardening`+`test_batch1_panel`+`test_batch3_web`+`test_per_user_reset`+`test_phase1_admin_ops` **75/75通过**（全量89项中仅2项Windows检出CRLF的既有`.sh`行尾断言差异），Python 3.8 AST、`node --check`与CSP静态检查全绿。
- **项目阶段**：`main`此前基线为**`0cf684a`**（最新Release为**`v2.0.2`** / `6e414be`）：
  - Batch 1–4 & 一期后程：`panel/`模块化（14个Python 3.8零依赖模块）、内置`CollectorThread`、BT阻断路由、双栈`SB_USER_ALLOW`防链序、`install.sh`+`install/`纯新装脚本、`web/`原生ES Modules与严格CSP、`sb-user menu`/`health`/`backup`与`--json`。
  - **移除Clash占位分组与客户端兼容修复（`7aeaef7` / Tag `v2.0.1`）**：为修复HarmonyOS `TunBox`将`type: direct`占位节点显示为空白`DIRECT`并默认选中的问题，停用`📊 本人状态`/`🖥️ 管理状态`/`📊 整体流量检测`/`📈 流量统计`占位注入，用量与到期改由`Subscription-Userinfo`与`/admin`承载；新增无损`reorder_proxy_groups()`（`campus`首位`🆓 免流节点`、`normal`首位`🚀 节点选择`，遇到注释/2空格子列表/流式写法原样返回不丢行），并在无`direct`节点时将空`proxies:`规范化为`proxies: []`。
  - **`/admin`文案精简与文档同步（`2b2d8d5`、`6e414be` / Tag `v2.0.2`）**：按`ux-writer`规范精简`web/`文案（去掉按钮`loadingText`状态字、去掉`Linux HTB`/`prio 0`/`tc`等底层实现术语、统一`订阅链接`与中英文无空格排版），同步更新`README.md`、`CHANGELOG.md`与`project_memory/`。
  - **用户卡片标识固定下置（`0cf684a`，未打Tag）**：修改`web/css/components.css`，将所有普通用户卡片`.u-top`改为`flex-direction: column`使标识统一固定在用户名下方一行，`.u-foot`加`margin-top: auto`确保左右卡片`管理`按钮底齐（管理员通栏卡片保持右上角不变）。
  - **移动端与弹窗复制修复（`0de3d82`、`818017e`）**：修复HTTP源`<dialog>`内`execCommand('copy')`失效（fallback textarea挂入最顶层`dialog[open]`并校验返回值）；将8个组件`@media (max-width: 920px)`规则移至`components.css`末尾修复被桌面规则覆盖的cascade bug，补齐`<=600px`/`<=380px`手机端间距与`overflow-x: clip`。
  - **双订阅多选启用与居中双栏弹窗（`a11e771`）**：数据库新增`allowed_modes`列（自动回填保留旧`sub_mode`），每用户默认下发`/campus`与`/normal`两链（共用端口与单额度池），未启用模式严格返回`403`，旧`/clash-campus-free`统一桥接`campus`；新增`sb-user mode <user> <campus|normal|both>`与菜单项9；管理/新建弹窗重构为居中双栏宽弹窗（`min(880px, ...)`，手机端单栏）并精简UX文案，新建与重置后均弹出双链接结果窗，修复卡片用户名硬断词。
  - **发版收口与旧版迁移指引（`f091f1e` / Tag `v2.0.0`）**：移除卡片/表格外层3处重复`复制订阅`按钮；`panel/db.py`新增`_add_column_if_missing()`容忍并发加列竞态；`panel/web.py`补齐未捕获`Exception`->`500`JSON兜底；补齐8处表单`<label for>`/`aria-label`；根目录保留极简`sing-box.sh`升级提示桩（打印迁移指南与新命令后退出`1`），新增`docs/MIGRATION_FROM_V1.md`并更新`README.md`。
- **验证基线（本地+CI+VPS实机）**：
  - `python -m unittest discover -s . -p "test_*.py"`：**71/71项**（`tests/` 39项 + `test_sb_user.py` 32项；Windows本地仅存在已提交`i/lf`脚本检出为CRLF导致的1项行尾断言差异，Linux CI全绿）。
  - **GitHub Actions CI与Release**：
    - `v2.0.1`（`7aeaef7`）：Run `50803610622`全绿（`neu-panel-v2.0.1.tar.gz` `142011`B + `SHA256SUMS`）。
    - `2b2d8d5`（`main`）：Run `50807040113` `test`通过（`32s`）。
    - `v2.0.2`（`6e414be`）：Run `50809628787`全绿（`test` `17s`、`release` `15s`；`neu-panel-v2.0.2.tar.gz` `141090`B + `SHA256SUMS` `90`B）。
  - **VPS实机验收（Ubuntu 20.04.6 LTS，保留旧`users.db` 6用户+`63888`端口+旧证书）**：三项服务均为`active`，`sb-user-collect.timer`已清理，双栈防火墙`SBU_IN`排在`SB_USER_ALLOW`之前；`v2.0.1`已在HarmonyOS `TunBox`实测验证（中心圆环恢复显示真实`campus hysteria2 ...`节点，不再显示`DIRECT`，`Subscription-Userinfo`用量/有效期正常）。待确认：`v2.0.2`整包与`0cf684a`的`web/css/components.css`已给出热更新命令，待用户在VPS执行后强刷`/admin`。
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
