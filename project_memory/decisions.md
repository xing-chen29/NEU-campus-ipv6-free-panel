# 关键架构与设计决策记录

记录本项目中做过的核心取舍与被否决的方案，后续修改 Bug 或加功能时先核对，避免走回头路。

## 1. 管理后台认证：一次性登录链接 + 30 天 HttpOnly Cookie
- **采用方案**：永久关闭 `/user/<token>/page` 与 `/user/<token>/api/*`；命令行 `sb-user login-url` 生成 5 分钟一次性 `/admin/login/<token>` 链接，访问后原子换取 30 天 `HttpOnly; SameSite=Lax` Cookie 并 302 跳转干净 `/admin`；保留本机回环 / SSH 隧道直连免密。
- **否决方案**：
  - 仅支持 SSH 隧道访问：日常在手机或普通浏览器看流量/改用户太繁琐。
  - 复用管理员订阅 token 做网页路径：token 一旦出现在浏览器历史、截图或代理日志里就会同时泄露管理后台权限。

## 2. 直连规则分发：直接内联进订阅 YAML
- **采用方案**：`inline_direct_rules()` 在渲染订阅时直接把启用域名写成 `- DOMAIN-SUFFIX,<domain>,DIRECT` 内联进用户 `clash-campus-free` 文件；`GET /user/<token>/direct-rules` 仅保留作向后兼容。
- **否决方案**：Clash `rule-provider` 每 5 分钟轮询一次 VPS。原因：多用户高频轮询白白消耗 VPS 带宽和 CPU，内联进订阅后随客户端订阅刷新自动同步，零额外请求。

## 3. 写入后重载 sing-box：同步校验 + 延迟 0.35s 异步 reload
- **采用方案**：`validate_and_reload()` 在 HTTP 写接口内先同步运行 `sing-box check` 保证配置合法，随后用 0.35s 守护 `threading.Timer` 异步执行 `systemctl reload sing-box`。
- **原因**：当管理员经由这台 VPS 自身的代理访问 `/admin` 时，同步 reload 会瞬间打断正在回传 HTTP 200/201 的连接，触发浏览器/代理透明重放同一条 POST/DELETE，造成误报 `409 用户已存在` 或 `404 用户不存在`。延迟 0.35s 等响应发出后再重载，问题彻底根除。

## 4. 常规非免流（`normal`）订阅结构与命名
- **订阅命名**：保持 URL 路径 `/user/<token>/clash-campus-free` 不变（切模式不失效），通过 RFC 5987 `Content-Disposition` 响应头按模式输出 `常规代理` / `校园免流`（不带 `.yaml` 后缀，因为 Clash Verge Rev 会原样显示 `filename*`）。
- **分组精简**：`normal` 模式移除无用的 `仅IPv6节点` proxy-provider、`💬 QQ/微信分流` 和 `🆓 免流节点`，仅保留 4 组：`📊 整体流量检测`、`🚀 节点选择`（默认 `♻️ 自动选择` + `DIRECT`）、`♻️ 自动选择`（`url-test` + `lazy: false` + `http://www.gstatic.com/generate_204`）、`🛑 全球拦截`（保留手动切 `DIRECT` 放行误杀域名的能力），兜底 `MATCH,🚀 节点选择`。

## 5. 监控与历史接口无锁读
- **采用方案**：`GET /admin/api/system`（5 秒）和 `GET /admin/api/history`（60 秒）均走 SQLite 只读连接（WAL 模式），不获取 `process_lock()`，避免高频轮询阻塞用户创建/删除等写操作。
- **零增量跳过写库**：`collect_usage(..., enforce_policy=False)` 在流量无变化时跳过 `UPDATE` 和 `daily_usage` 写入，减少磁盘 I/O 与锁竞争。

## 6. 零外部依赖原则
- 后端 `sb-user.py` 严格只用 Python 3.8 标准库（连通性探测用 `socket` + `ssl` + `ipaddress` + `concurrent.futures`）。
- 前端 `admin-page.html` 严格单文件零 CDN（图表、环形图、日历选择器、加载动画全部原生实现），确保在内网/弱网/离线环境下也能秒开。

## 7. 夜间免费时段自动切换：复用已有Nginx路径的无锁60s双动态池+提前3分钟防计费缓冲
- **采用方案**：由于Mihomo（Clash Meta）原生路由规则不支持时间段匹配，而整包订阅刷新最短间隔为1小时，故在`campus`订阅中利用Nginx早已放行的两个路径（热更新无需改动`nginx.conf`）：
  1. `night-cn-direct`（`GET /user/<token>/direct-rules?mode=night-cn`，`interval: 60`）：无锁只读SQLite，生效期内返回`GEOSITE,cn`+`GEOIP,CN`，其余时间返回`payload: []`；规则顺序置于`reject`广告拦截与内网IP之后、`QQ.exe`/`Weixin.exe`与`MATCH`之前。
  2. `仅IPv6节点`（`GET /user/<token>/proxies?pool=auto`，`interval: 60` + `♻️ 自动选择`开启`lazy: false`）：移除客户端写死的`filter: ".*:.*"`，改由服务端无锁按时段下发——计费时段仅返回IPv6节点，免费生效期内返回该用户全部IPv4+IPv6节点自动择优。
  3. **防偷跑缓冲**：服务端固定延后1分钟开启、提前3分钟切回纯IPv6免流（如`00:00–05:00`实际生效区间为`[00:01, 04:57)`），消除60秒轮询间隔与时钟偏差导致的05:00后偷跑计费流量风险。
