# 关键架构与设计决策记录

记录本项目中做过的核心取舍与被否决的方案，后续修改Bug或加功能时先核对，避免走回头路。

## 1. 管理后台认证：一次性登录链接 + 30天HttpOnly Cookie
- **采用方案**：永久关闭`/user/<token>/page`与`/user/<token>/api/*`；命令行`sb-user login-url`生成5分钟一次性`/admin/login/<token>`链接，访问后原子换取30天`HttpOnly; SameSite=Lax` Cookie并302跳转干净`/admin`；保留本机回环/SSH隧道直连免密。
- **否决方案**：
  - 仅支持SSH隧道访问：日常在手机或普通浏览器看流量/改用户太繁琐。
  - 复用管理员订阅token做网页路径：token一旦出现在浏览器历史、截图或代理日志里就会同时泄露管理后台权限。

## 2. 直连规则分发：直接内联进订阅YAML
- **采用方案**：`inline_direct_rules()`在渲染订阅时直接把启用域名与IP段写成`- DOMAIN-SUFFIX,<domain>,DIRECT` / `- IP-CIDR(6),...,no-resolve`内联进用户`clash-campus-free`文件；`GET /user/<token>/direct-rules`除兼容外还用于`?mode=night-cn`动态规则池。
- **否决方案**：Clash `rule-provider`每5分钟轮询一次VPS。原因：多用户高频轮询白白消耗VPS带宽和CPU，内联进订阅后随客户端订阅刷新自动同步，零额外请求。

## 3. 写入后重载sing-box：同步校验 + 延迟0.35s异步reload
- **采用方案**：`validate_and_reload()`在HTTP写接口内先同步运行`sing-box check`保证配置合法，随后用0.35s守护`threading.Timer`异步执行`systemctl reload sing-box`（`sb-user-web`退出时flush待执行Timer）。
- **原因**：当管理员经由这台VPS自身的代理访问`/admin`时，同步reload会瞬间打断正在回传HTTP 200/201的连接，触发浏览器/代理透明重放同一条POST/DELETE，造成误报`409用户已存在`或`404用户不存在`。

## 4. 科学上网（`normal`）与校园免流（`campus`）双模式订阅
- **订阅命名**：保持URL路径`/user/<token>/clash-campus-free`不变（切模式不失效），通过RFC 5987 `Content-Disposition`响应头按模式输出`科学上网` / `校园免流`（不带`.yaml`后缀，因为Clash Verge Rev会原样显示`filename*`）。
- **分组精简**：`normal`模式移除`仅IPv6节点`、`💬 QQ/微信分流`和`🆓 免流节点`，仅保留`🚀 节点选择`（默认`♻️ 自动选择`+`DIRECT`）、`♻️ 自动选择`（`url-test`+`lazy: false`）、`🛑 全球拦截`，兜底`MATCH,🚀 节点选择`。

## 5. 监控与历史接口无锁读 + 零增量跳过写库
- **采用方案**：`GET /admin/api/system`（5秒）和`GET /admin/api/history`（60秒）均走SQLite只读连接（WAL模式），不获取`process_lock()`，避免高频轮询阻塞写操作。
- **零增量跳过写库**：`collect_usage(..., enforce_policy=False)`在流量无变化时跳过`UPDATE`和`daily_usage`写入，减少磁盘I/O与锁竞争。

## 6. 零外部依赖原则
- 后端`sb-user.py`与`panel/`严格只用Python 3.8标准库（连通性探测用`socket`+`ssl`+`ipaddress`+`concurrent.futures`）。
- 前端`web/`严格采用原生HTML/CSS/ES Modules，零CDN、零构建工具（图表、环形图、日历选择器、加载动画全部原生实现），确保在内网/弱网/离线环境下也能秒开。

## 7. 夜间免费时段自动切换：复用已有Nginx路径的无锁60s双动态池 + 提前3分钟防计费缓冲
- **采用方案**：由于Mihomo原生路由规则不支持时间段匹配，在`campus`订阅中复用`/user/<token>/direct-rules?mode=night-cn`（`interval: 60`）与`/user/<token>/proxies?pool=auto`（`interval: 60`+`lazy: false`），并在服务端固定延后1分钟开启、提前3分钟切回纯IPv6免流（如`00:00–05:00`实际生效区间为`[00:01, 04:57)`），消除60秒轮询间隔与时钟偏差导致的05:00后偷跑计费流量风险。

## 8. 模块化`panel/`拆分与`sb-user.py`兼容薄壳（`_runtime.py`）
- **采用方案**：将后端拆分为`panel/`下12个职责清晰的模块，内部跨模块调用与全局变量读写通过`panel._runtime.rt`代理（支持`sb-user.py`执行`bind_compat_globals(globals())`）。这样既消除了单文件维护瓶颈，又让旧版外部调用方与`test_sb_user.py`中的`mock.patch`无需重写即可继续生效。
- **约束**：除`cli.py`与`web.py`外，其余库模块禁止直接调用`print()`/`input()`。

## 9. 常驻`CollectorThread`取代`sb-user-collect.timer`
- **采用方案**：在`sb-user.py web`进程内启动守护线程`CollectorThread`，每`30s`调用`sample_once()`将防火墙计数器与双栈访问栈窗口（`60s`）更新至内存，每`180s`及`SIGTERM`/优雅停机时调用`flush_now()`统一持锁落盘SQLite并执行超额/到期策略检查；通过`GET /admin/api/system`的`collector`字段暴露实时健康状态。
- **否决方案**：继续保留30秒间隔的`systemd`一次性定时器`sb-user-collect.timer`。原因：每30秒冷启动一次Python解释器会带来周期性CPU尖峰并频繁抢占`process_lock()`，在1核1G VPS上不如常驻线程轻量平滑。

## 10. 非破坏式双栈防火墙链`SB_USER_ALLOW`与BT阻断路由
- **采用方案**：
  - 防火墙放行不再调用`ufw`/`firewall-cmd`或清空宿主`INPUT`链，而是在`iptables`与`ip6tables`中维护独立自定义链`SB_USER_ALLOW`，并在`sync_counter_rules()`中强制校序确保`SBU_IN`永远位于`SB_USER_ALLOW`之前（`_ensure_counter_before_allow`）。
  - `render_inbounds()`同步写入`05_sbuser_bt_block_route.json`（`{"protocol": "bittorrent", "action": "reject"}`），从`sing-box`路由层阻断BT流量。
- **原因**：`SB_USER_ALLOW`规则动作是`ACCEPT`，若排在`SBU_IN`（动作`RETURN`）前面会导致入站包直接放行而绕过流量统计。

## 11. 移除Clash占位状态/流量分组，改由`Subscription-Userinfo`承载（v2.0.1修订）
- **变更原因**：HarmonyOS `TunBox`等客户端会把所有`type: direct`节点名替换为字面量`DIRECT`并默认选中首组，导致满屏空白`DIRECT`卡片和`已连接 DIRECT`误导。
- **采用方案**：`_render_user_clash_config()`不再注入`📊 本人状态`/`🖥️ 管理状态`/`📊 整体流量检测`/`📈 流量统计`占位组（辅助函数保留兼容导出）；改为调用无损`reorder_proxy_groups()`确保主路由组始终在首位（`campus`为`🆓 免流节点`，`normal`为`🚀 节点选择`，未知扩展组置于`🛑 全球拦截`前），并将无`direct`节点时的空`proxies:`规范化为`proxies: []`。用量与到期继续通过`Subscription-Userinfo`响应头和`/admin`展示。

## 12. 前端`web/` ES Modules拆分与严格CSP
- **采用方案**：将`admin-page.html`拆分为`web/index.html`、`web/css/{theme,layout,components}.css`与7个原生ES Modules（`web/js/*.js`），由`AdminWebHandler`的`/admin/static/*`路由（带路径穿越与后缀白名单校验）分发，响应头启用`script-src 'self'`（彻底移除`script-src 'unsafe-inline'`）。

## 13. 纯新装`install.sh`体系与独立`sb-user-nginx.service`
- **采用方案**：放弃对旧版`sing-box.sh`（Base64嵌包）与`--UPGRADE`的向后兼容包袱，聚焦全新Ubuntu 20.04+/Debian 11+双栈VPS；通过`install.sh`+`install/{01_env,02_core,03_panel}.sh`完成内核sysctl调优（`/etc/sysctl.d/99-neu-bbr.conf`）、独立`sb-user-nginx.service`（`Type=forking`+`PIDFile=/etc/sing-box/nginx.pid`）托管与有序初始化，并由GitHub Actions自动构建扁平`neu-panel-<tag>.tar.gz`与`SHA256SUMS`校验发布包。

## 14. `/admin`文案精简与按钮无状态文字
- **采用方案**：按`ux-writer`规范清理`/admin`可见文案——移除按钮`loadingText`（禁用态保持原动作名，进度由遮罩承担）、移出`Linux HTB + prio + fq_codel`/`prio 0`/`Linux tc`等底层实现词、精简夜间免费直连说明并去掉升级过渡话术、统一`订阅链接`术语与`0表示不限量`表述，全文统一中文与英文/数字间不加空格。

## 15. 用户卡片标识固定下置（桌面与手机统一）
- **采用方案**：普通用户卡片`.u-top`固定为`flex-direction: column; align-items: stretch; gap: 10px;`（`.u-id`为`flex: 0 0 auto`），标识统一放在用户名与端口下方一行，`.u-foot`设置`margin-top: auto`保证左右卡片`管理`按钮底齐；管理员通栏卡片（`.admin-card`）宽度充足，标识维持右上角不变。
