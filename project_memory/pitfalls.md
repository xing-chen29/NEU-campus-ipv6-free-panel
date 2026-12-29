# 项目专属坑点与排查手册

记录开发和实机运维中真实踩过的坑，后续修Bug或部署前先对照核查。

## 1. VPS为Python 3.8.2（Ubuntu 20.04兼容底线）
- **现象**：在本地Python 3.11+能跑的语法放到Ubuntu 20.04 VPS上直接`SyntaxError` / `AttributeError` / `TypeError`。
- **规避**：`sb-user.py`与`panel/*.py`顶部虽有`from __future__ import annotations`，但运行时严禁使用Python 3.9+/3.10+特性（如`str.removeprefix`、`match/case`、`isinstance(x, A | B)`、`list[str]`运行时构造等）。每次提交必须跑`ast.parse(..., feature_version=(3, 8))`。

## 2. 独立Nginx服务（`sb-user-nginx.service`）与`Type=forking`
- **现象**：直接跑`nginx -s reload`或`systemctl reload nginx`会报错或未重载到目标端口；systemd中若错误配置为`Type=simple`则Nginx守护进程fork后会被判定退出。
- **规避**：安装脚本会禁用宿主默认`nginx.service`，并创建`sb-user-nginx.service`（`Type=forking`、`PIDFile=/etc/sing-box/nginx.pid`、`ExecStart=/usr/sbin/nginx -c /etc/sing-box/nginx.conf`）；手动检查与重载必须显式带`-c /etc/sing-box/nginx.conf`或操作`sb-user-nginx.service`。

## 3. Nginx代理头与本机隧道免密边界（`X-Real-IP` / `X-Forwarded-For`）
- **现象**：`sb-user-web.service`仅监听`127.0.0.1:18081`，对`127.0.0.1`直接SSH隧道访问允许免密进入（`_is_direct_local_tunnel()`）。若Nginx反代`/admin`时漏设`X-Real-IP`或`X-Forwarded-For`，外部经过Nginx转发的请求在后端看来也是来自`127.0.0.1`且无代理头，会直接绕过登录认证！
- **规避**：`nginx.conf`的`/admin`与`/user` location必须严格保留`proxy_set_header X-Real-IP $remote_addr;`与`proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;`，`install/02_core.sh`与单元测试均对此做了强断言。

## 4. `SB_USER_ALLOW`与`SBU_IN`的`INPUT`链顺序
- **现象**：如果`SB_USER_ALLOW`（动作`ACCEPT`）排在`SBU_IN`（动作`RETURN`）之前，入站UDP包命中`ACCEPT`后直接结束`INPUT`链遍历，导致`SBU_IN`计数器永远为`0`。
- **规避**：`ensure_firewall_allow_chain()`会优先检测`SBU_IN`是否存在并把`SB_USER_ALLOW`插到第2位；`sync_counter_rules()`通过`_ensure_counter_before_allow()`检查`INPUT`规则序，一旦发现`SB_USER_ALLOW`在`SBU_IN`之前就自动删掉重插`SBU_IN`到第1位。

## 5. `cmd_cleanup`卸载清理严禁触发策略或重启`sing-box`
- **现象**：`install.sh --uninstall`会在停服后调用`/usr/bin/sb-user cleanup`保存最后一次流量并清理防火墙/`tc`规则。如果`cmd_cleanup`调用`collect_usage()`时未传`enforce_policy=False`，遇到到期或超额用户会尝试调用`apply_runtime()`重启刚被停掉的`sing-box`，导致卸载失败。
- **规避**：`cmd_cleanup()`固定调用`rt.collect_usage(conn, render=False, enforce_policy=False)`，只记录剩余流量计数器增量而不执行任何策略停用或重载。

## 6. 经由VPS自身代理访问`/admin`时的假性409 / 404
- **根因**：如果写操作接口内同步执行`systemctl reload sing-box`，代理连接会在HTTP响应发完前被切断，浏览器/代理重放请求就会撞上已创建（409）或已删除（404）。
- **规避**：所有写接口触发重载必须走`schedule_deferred_sing_box_reload()`（0.35s延迟），不要改回同步reload。

## 7. 热更新必须同步`panel/`与`web/`并重启`sb-user-web.service`，禁止`pkill -f`
- **坑点A**：只覆盖`/etc/sing-box/sb-user.py`或`panel/*.py`而不重启`sb-user-web.service`，内存里的旧进程和`CollectorThread`会在下次刷新或定时落盘时继续用旧逻辑覆盖磁盘订阅文件；仅更新`web/`静态文件虽实时生效，但建议与后端更新一并校验。
- **坑点B**：在SSH终端里绝对不要跑`pkill -f "sb-user.*web"`，`-f`会匹配包含该字符串的当前SSH bash命令行，直接把SSH会话杀掉导致掉线。
- **正确做法**：用`systemctl restart sb-user-web.service && /etc/sing-box/sb-user.py collect`（不重启`sing-box`内核）。

## 8. GitHub Raw / Archive CDN缓存与下载加速
- **现象**：刚`git push`到`main`，立刻拉取`main`分支archive或raw链接可能碰到短暂缓存；国内服务器直连GitHub可能超时。
- **规避**：热更新可用精确commit SHA压缩包；`install.sh`支持通过`GITHUB_PROXY=https://...`为`https://github.com/*`下载自动加加速前缀（脚本内部会规范化去掉末尾斜杠）。

## 9. Clash Verge Rev客户端怪癖
- **标题不自动刷新**：旧订阅卡片点“刷新”只会更新规则和分组，不会改卡片标题；需要删掉旧卡片重新导入才会读取新的`Content-Disposition`名称。
- **不剥离扩展名**：Clash Verge Rev会把`filename*`原样当标题显示，所以`Content-Disposition`不能带`.yaml`后缀。
- **`url-test`惰性测速**：不写`lazy: false`时，Mihomo默认在有流量命中该组前不测速，界面长期显示`COMPATIBLE`。

## 10. 前端表单、CSP与滚动画布陷阱
- **严格CSP禁止内联脚本**：`AdminWebHandler`已启用`script-src 'self'`，`web/index.html`严禁添加`<script>...</script>`内联块或`onclick=`等内联事件处理，全部通过`web/js/*.js`模块化绑定。
- **Chrome `/v`正则模式**：HTML `pattern`属性在现代Chrome下按Unicode v模式解析，字符类里的`-`必须转义为`\-`（如`pattern="[A-Za-z0-9_\-]{1,32}"`）。
- **HTTP 415 on `DELETE`**：前端所有非`GET`请求（即使`body`为空）都必须显式带`Content-Type: application/json`。
- **768p小屏弹窗与日历**：保持自定义3步`2025`–`9999`日历选择器（勿改回原生`<input type="date">`）与可滚动容器对齐逻辑。

## 11. Linux `tc`十六进制`classid`与重启恢复
- **现象**：`tc class` / `tc filter`中的`classid`与`handle`必须使用十六进制（`1:{0x100+idx:x}`与`0x...` fwmark）；若用十进制会在大ID时超出16位hex上限报错。
- **规避**：`sync_qos_and_tc_limits()`使用顺序0-based十六进制classid/fwmark，且在`collect_usage()`的防火墙重建分支自动重新下发；若内核不支持`sch_htb`，失败时自动清理残留`mangle/SBU_TC`。

## 12. 单元测试发现（`tests/__init__.py`）与Node版本要求
- **坑点A**：Python `unittest discover -s . -p "test_*.py"`只会递归进入包含`__init__.py`的包目录。如果删除或缺少`tests/__init__.py`，`tests/test_batch*.py`将完全不被发现（仅跑32项而不报异常）。
- **坑点B**：`web/js/*.js`使用原生ES Modules（`import`/`export`），旧版Node执行`node --check`会因默认按CommonJS解析而报`SyntaxError: Cannot use import statement outside a module`。校验与CI必须使用**Node 22+**（已内置ESM语法自动检测）。

## 13. 开着Clash TUN代理连SSH时运行`sb-user render`会掐断SSH会话
- **根因**：客户端开启TUN模式并用VPS的IPv4地址连SSH时，SSH流量本身走了VPS上的`sing-box`代理；而`sb-user render`内部调用`apply_runtime()`重启`sing-box`，瞬间切断SSH连接。
- **规避**：
  1. 未改动`sing-box`入站配置的热更新一律用`/etc/sing-box/sb-user.py collect`替代`render`。
  2. 必须重载`sing-box`时用`systemd-run --on-active=1s /etc/sing-box/sb-user.py render`脱离当前终端，或把SSH工具主机改为VPS的**纯IPv6地址**并放行直连。

## 14. `panel/*`跨模块`rt.*`调用必须导出至归属模块`__all__`
- **现象**：`sb-user health`在沙盒测试（`DRY_RUN=True`）全部通过，但上VPS实机跑时直接抛出`AttributeError: _input_chain_targets`。
- **根因**：`panel/sysops.py`通过`rt._input_chain_targets(tool)`调用`panel/netops.py`中的私有函数，而`_input_chain_targets`未写入`panel/netops.py`的`__all__`，`panel._runtime.resolve()`无法解析。
- **规避**：已补导出并在`tests/test_phase1_admin_ops.py`中增加`test_all_runtime_rt_attrs_exported`全量AST扫描与非沙盒`_check_iptables_order`单测，后续新增任何`rt.*`调用都会被CI自动拦截。

## 15. 区分`sb-user login-url`与`/user/<token>/...`，还原旧库后旧临时令牌必报403
- **现象**：Clash Verge导入链接报`failed to fetch remote profile with status 403 Forbidden`。
- **原因与规避**：
  1. `sb-user login-url`生成的是浏览器一次性登录后台链接（`/admin/login/<hex>`），只能用浏览器打开一次，不能导进Clash；Clash订阅须用`sb-user show <username>`输出的`/user/<token>/campus`、`/normal`或`/clash-campus-free`。
  2. 执行`install.sh`后再还原旧`users.db`会覆盖安装时临时生成的新库令牌，还原前记下的临时链接会因查无此令牌直接返回`403`。

## 16. CSS加载顺序导致`layout.css`里的手机端规则被`components.css`覆盖
- **现象**：手机窄屏下管理员面板仍维持3列并冲破边框、整页出现右侧空白溢出。
- **规避**：`web/index.html`加载顺序为`theme.css`→`layout.css`→`components.css`，所有组件级`@media`覆盖规则必须放在`components.css`末尾（已由`test_mobile_responsive_rules_not_shadowed_by_cascade`强断言）。

## 17. HTTP源打开`<dialog>`弹窗时`execCommand('copy')`失效
- **现象**：纯HTTP地址下`navigator.clipboard`不可用，fallback把`<textarea>`挂到`document.body`会被原生`dialog.showModal()`的inert状态拦截导致复制失败。
- **规避**：`web/js/api.js`的`copyText()`将fallback `<textarea readonly>`挂载到最顶层`dialog[open]`内，并严格检查`document.execCommand('copy')`返回值。

## 18. 交互式SSH切忌直接粘贴`set -e`，GitHub tar包目录名带完整40位SHA
- **现象**：在交互bash粘贴`set -e`后，因`archive/<7位短SHA>.tar.gz`解压目录含完整40位SHA导致`cp`报错，bash立即退出并显示`连接断开`。
- **规避**：热更新命令一律包在子Shell`( ... )`里，并用`find "${TMP}" -mindepth 1 -maxdepth 1 -type d | head -n 1`自动识别解压目录。

## 19. 数据库升级热更新并发启动引发`duplicate column name`
- **现象**：先`systemctl restart sb-user-web.service`紧接着跑`sb-user render`，两进程同时检测到缺列并执行`ALTER TABLE`，后者报错退出。
- **规避**：`panel/db.py`已通过`_add_column_if_missing()`捕获`duplicate column name`保证幂等；热更新顺序仍保持先`sb-user render`再`systemctl restart sb-user-web.service`。

## 20. HarmonyOS `TunBox`将`type: direct`占位名替换为字面量`DIRECT`并默认选中首组
- **现象**：旧版Clash订阅顶部注入`📊 本人状态`/`📈 流量统计`等`type: direct`占位节点后，TunBox会把每个占位名都显示成空白`DIRECT`卡片并默认选中，主界面长期显示`已连接 DIRECT`；删除占位组后首次刷新会弹`无法确认原选点，不自动匹配其他节点`（属客户端正常提示，手动进`免流`选一次`♻️ 自动选择`或IPv6节点即可消除）。
- **规避**：`v2.0.1`起停止注入全部状态/流量占位组，改由`Subscription-Userinfo`响应头与`/admin`展示用量/到期；无`direct`节点时将顶层空`proxies:`规范化为`proxies: []`避免YAML `null`。另外，`campus`圆环显示VPS的IPv4地址可能只是出口IP回显，但仍需确认`🆓 免流节点`选在`♻️ 自动选择`或带IPv6地址的节点。

## 21. `reorder_proxy_groups()`正则切块易在非标准YAML排版下静默丢行
- **现象**：若用`entry_re.finditer`只拼接匹配到的`4+`空格缩进行，遇到分组内空行、`2`空格嵌套子列表（如`  - REJECT`）或组间注释时会把未匹配行直接丢弃，留下空`proxies:`。
- **规避**：`panel/clash.py`改为按分组起始行切片，保留组内空行原样；遇到前置非空行（流式写法/注释）、独立注释或非`4+`空格子行时直接原样返回不重排。

## 22. Windows检出CRLF与`read_bytes()`换行差异
- **现象**：Windows本地git工作区会将index内为`i/lf`的`sing-box.sh`、`install.sh`、`install/*.sh`检出为CRLF，导致本地跑`test_batch2_deploy`/`test_dual_sub_links`报LF断言失败；`test_sb_user.py`读订阅`read_bytes()`也会遇到`\r\n`。
- **规避**：`test_sb_user.py`对订阅行内容使用`.splitlines()`兼容LF/CRLF；校验`.sh`脚本行尾以`git ls-files --eol`的`i/lf`和Linux CI为准，不要盲目改写git索引。
