# 阶段进度与交接日志

## 当前状态（最近更新：2026-12-20）
- **项目阶段**：已完成**Phase 1模块化架构重构（Batch 1–4）**：
  - Batch 1：将单文件`sb-user.py`拆分为`panel/`12个Python 3.8兼容模块，引入内置`CollectorThread`（30s内存采样 / 180s落盘）替代`sb-user-collect.timer`，新增BT阻断路由`05_sbuser_bt_block_route.json`、非破坏式双栈`SB_USER_ALLOW`防火墙链（严格排在`SBU_IN`之后）、`📊 本人状态`订阅组及Phase 2扩展钩子。
  - Batch 2：全新编写`install.sh`+`install/{01_env,02_core,03_panel}.sh`纯新装脚本（支持Ubuntu 20.04+/Debian 11+、sysctl BBR/QUIC调优、独立`sb-user-nginx.service`与`sb-user-web.service`、`/usr/local/bin/sb`快捷入口及`--uninstall`）和`.github/workflows/release.yml` CI/Release流水线，彻底移除`sing-box.sh`。
  - Batch 3：将`admin-page.html`拆分为`web/index.html`+`web/css/*.css`+`web/js/*.js`（7个原生ES Modules），由`/admin/static/*`提供服务并启用严格CSP（`script-src 'self'`），删除`admin-page.html`与`web/assets/`，补充采集器健康状态与双模式/协议栈摘要。
  - Batch 4：完善`tests/`测试覆盖与静态/安装脚本修复（Batch 4a），并完成`README.md`、`AGENTS.md`、`CHANGELOG.md`与`project_memory/*.md`文档及工程记忆全量同步（Batch 4b）。
  - 一期后程（管理员终端菜单与运维扩展）：新增`panel/tui.py`与`panel/menu.py`（`sb-user menu`、`/usr/local/bin/sb`无参直入菜单），扩展`panel/sysops.py`（服务控制、`journalctl`日志、`systemd-run`防断SSH重载、一键体检、SQLite备份导出、`sing-box.bak`备份回滚），为`list`/`show`/`health`/`backup`补充`--json`输出，并优化Clash`📊 本人状态`卡片（有效缓冲时段、待连接文案、管理员专属`全服月池`）；同步修复`web/js/settings.js`空值判断与`install.sh`回滚守卫。
  - **实机修复与Clash订阅卡片重构（`f546089`，CI Run `50624492075` 25s全绿）**：修复`sb-user health`实机报错（补导出`panel/netops.py`的`_input_chain_targets`并新增全量`rt.*`导出检查单测与非沙盒`_check_iptables_order`单测）；管理员订阅重构为`🖥️ 管理状态`（真实接入栈无IPv4警告/订阅模式/夜间直连/月池重置倒计时）与`📈 流量统计`（紧凑不截断`G`/`T`+百分比）；全员状态卡占位节点从`socks5(127.0.0.1:1)`改为`type: direct`消除红字`Timeout`；普通用户保留`campus`模式IPv4告警并精简流量文案。
  - **CI维护**：`.github/workflows/release.yml`已升级`actions/checkout@v7`、`actions/setup-python@v7`、`actions/setup-node@v7`、`softprops/action-gh-release@v3`（待推送后在Actions核验）。
- **验证基线（本地+CI+VPS实机）**：
  - `python -m unittest discover -s . -p "test_*.py" -v`：**66/66全部通过**（`test_sb_user.py` 32项 + `tests/` 34项）。
  - Python 3.8 AST兼容性校验（`feature_version=(3, 8)`）：全部`sb-user.py`及`panel/*.py`通过；零第三方依赖校验通过。
  - 前端ES Modules语法检查（`node --check web/js/*.js`）：7个JS模块全部通过。
  - Bash语法与`shellcheck -x`：GitHub Actions CI（Run `50624492075`）全部通过。
  - **VPS实机验收（Ubuntu 20.04.6 LTS，保留旧`users.db` 6用户+`63888`端口+旧证书）**：`sing-box.service`、`sb-user-nginx.service`、`sb-user-web.service`三项均为`active`，`sb-user-collect.timer`已清理，`iptables`/`ip6tables`均为`SBU_IN`排在`SB_USER_ALLOW`之前，`sb-user login-url`与`/campus`订阅连接正常，用户已热更新`f546089`。
- **延迟至下一阶段/新机验证项**：
  - 全新空机（Ubuntu 24.04 / Debian 12）从零执行`install.sh`端到端验证及`--uninstall`清理（当前VPS为已过标准支持的Ubuntu 20.04.6 LTS，且为保留旧库升级场景）。
  - 合并`refactor/phase1-modular-panel`→`main`并发布首个Release Tag（如`v2.0.0`，待用户确认）。
- **后续规划 / 暂缓待办**：
  - **订阅链接按模式区分后缀（已完成共享额度池版）**：已落地`/user/<token>/campus`（固定校园免流规则）、`/user/<token>/normal`（固定科学上网规则）、`/user/<token>/clash-campus-free`（兼容旧客户端，按DB`sub_mode`返回）；后台`web_user_payload()`同步返回`subscription`/`subscription_campus`/`subscription_normal`，Nginx正则同步放行；**待后续阶段设计**：每用户为`campus`与`normal`各自独立分配Hy2/TUIC端口、独立计数器与独立额度池（真·一链接一额度池）。
  - **用户面板UI调整**：按用户要求延后至所有功能完成后统一处理。
  - **Phase 2功能backlog**：VLESS Reality多协议入站与节点渲染（已有`TCP_REALITY_PORT_MIN`/`MAX`与`EXTRA_INBOUND_BUILDERS`/`EXTERNAL_NODE_HOOKS`占位钩子）、WARP解锁中心、多机节点聚合、订阅`ETag/304`协商等。

## 已验收核心能力清单
1. **免密安全管理控制台（`/admin`）**：彻底关闭`/user/<token>/page`与`/user/<token>/api/*`（`404`）；`sb-user login-url`生成5分钟一次性登录链接换取30天`HttpOnly; SameSite=Lax` Cookie并跳转`/admin`；保留本机回环/SSH隧道免密直连（受Nginx代理头边界严格隔离）。
2. **用户生命周期、UTC+8账单周期与三级QoS**：UTC+8账单重置日（`1`–`31`，短月截断、改期不清零）、超额自动停用开关、备注/到期日（含当天，管理员免疫）、双协议网速上限（Hy2原生+TUIC `tc` HTB + `SBU_TC`）、按用户专属IP分配、管理员独立专区与绝对无限制护栏、3级QoS（`HTB + prio 0/1/2 + fq_codel`）。
3. **双模式订阅（`campus` / `normal`）与`📊 本人状态`**：固定订阅URL不失效，`Content-Disposition`按模式输出`校园免流`/`科学上网`；`campus`保留`💬 QQ/微信分流`、`6️⃣ 国内IPv6直连`与夜间免费时段动态池（`+1m/-3m`防偷跑缓冲）；新增`📊 本人状态`（0.1GB粒度防ETag抖动，免流模式检测IPv4泄露并告警）。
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

### 2. VPS端不断SSH热更新（模块化目录同步）
```bash
# 仅更新sb-user.py、panel/与web/（不重启sing-box，SSH不断连）
tmp_dir="$(mktemp -d)" \
  && curl -fsSL "https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/archive/<SHA>.tar.gz" \
  | tar -xz -C "${tmp_dir}" --strip-components=1 \
  && python3 -m py_compile "${tmp_dir}/sb-user.py" "${tmp_dir}"/panel/*.py \
  && cp -f "${tmp_dir}/sb-user.py" /etc/sing-box/sb-user.py \
  && cp -f "${tmp_dir}/neu-library-direct-rules.csv" /etc/sing-box/neu-library-direct-rules.csv \
  && rm -rf /etc/sing-box/panel /etc/sing-box/web \
  && cp -r "${tmp_dir}/panel" /etc/sing-box/panel \
  && cp -r "${tmp_dir}/web" /etc/sing-box/web \
  && chmod 700 /etc/sing-box/sb-user.py \
  && find /etc/sing-box/panel -type f -name '*.py' -exec chmod 644 {} + \
  && find /etc/sing-box/web -type f -exec chmod 644 {} + \
  && ln -sf /etc/sing-box/sb-user.py /usr/bin/sb-user \
  && rm -rf "${tmp_dir}" \
  && systemctl restart sb-user-web.service \
  && /etc/sing-box/sb-user.py collect \
  && systemctl is-active sing-box sb-user-web.service sb-user-nginx.service

# 若改动了sing-box入站JSON结构且当前SSH走了代理，用systemd-run脱离当前终端重载：
# systemd-run --on-active=1s /etc/sing-box/sb-user.py render
```
