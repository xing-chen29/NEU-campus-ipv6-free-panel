# 阶段进度与交接日志

## 当前状态（最近更新：2026-12-15）
- **项目阶段**：已发布`v1.1.0`标签并继续完成了**`IP直连`（`direct_ips`）分组、本机IPv6一键快捷填入、`国内IPv6直连`（`cn_ipv6`）纯IPv6直连分组与AAAA检测、以及彻底去依赖化移除远程`direct-whitelist`（`rules/direct.yaml`）**，所有域名/IP/国内IPv6直连规则现完全由本项目网页控制台与订阅生成器自托管。
- **验证基线**：
  - `python -m unittest discover -s . -p "test_*.py"`：**32/32全部通过**（覆盖`direct_ips`校验与内联、`cn_ipv6`按需注入与模式隔离、内置8条东大校园网段与`tailscaled.exe`、移除`direct-whitelist`、非管理员用量隐私隔离、夜间免费时段缓冲与`sing-box.sh`内嵌Base64字节一致性）。
  - Python3.8AST兼容性校验（`feature_version=(3, 8)`）通过；`admin-page.html`内联JS经`node`语法检查通过。
- **未决待办**：`README.md`已完成重构并结合6张新版`SnowShot_2026-12-15_*.png`截图更新完毕（含新版总览、`国内IPv6直连`、安卓导入及开启`允许 Ipv6`、鸿蒙`hap-installer`签名安装、`TunBox`开启`允许明文 HTTP 订阅`与`IPv6 双栈`）；后续发新Release时可同步更新`CHANGELOG.md`并上传打包好的客户端安装包。

## 已验收功能清单
1. **免密安全管理控制台（`/admin`）**
   - 彻底关闭旧版 `/user/<token>/page` 与 `/user/<token>/api/*`（返回 `404`），订阅 token 与管理权限完全隔离。
   - 通过 `sb-user login-url` 生成 5 分钟一次性登录链接（`/admin/login/<token>`），原子签发 30 天 `HttpOnly; SameSite=Lax` Cookie 并 302 跳转至干净 `/admin`；同时保留本机回环/SSH 隧道直连免密支持与顶部「退出」按钮。
2. **用户生命周期、账单周期与额度策略**
   - UTC+8 账单重置日（`1`–`31`，短月自动截断，修改重置日不清零当期流量）、超额自动停用开关、`disabled_reason`（`manual`/`quota`/`expired`）、备注（<=64 字）、到期日（含当天，管理员免疫，写入 `Subscription-Userinfo` 的 `; expire=<unix_ts>`）。
   - 支持非管理员凭证原子轮换（`POST /admin/api/users/<username>/reset-credentials`）。
   - 自定义 3 步 `2025`–`9999` 日历选择器替代原生 `<input type="date">`。
3. **双模式订阅（`campus` / `normal`）与响应头命名**
   - URL 固定 `/user/<token>/clash-campus-free` 不因切模式失效；响应头 `Content-Disposition` 按模式输出纯中文名（`校园免流` / `常规代理`，不带 `.yaml` 后缀）。
   - `campus` 模式：保留 `💬 QQ/微信分流`、`🆓 免流节点` 与 IPv6 优先测速。
   - `normal` 模式：移除 `仅IPv6节点` provider 与 `🆓 免流节点`，精简为 4 组（`📊 整体流量检测`、`🚀 节点选择`、`♻️ 自动选择`、`🛑 全球拦截`），`♻️ 自动选择` 启用 `lazy: false` 立即测速，`MATCH,🚀 节点选择` + 国内 `GEOSITE,cn` / `GEOIP,CN` 直连。
4. **服务器监控、实时访问栈与 30 天趋势**
   - 独立 5 秒只读 `GET /admin/api/system`（不抢写锁）：`sing-box` 运行态/运行时长、CPU、内存、磁盘。
   - 基于 `iptables-save` / `ip6tables-save` 60 秒滑动窗口识别每用户实时访问栈（`IPv6` / `IPv4` / `双栈 v4+v6` / `空闲`）。
   - `daily_usage` 表（仅记录正增量、保留 35 天、删用户不丢总量）+ `GET /admin/api/history` + 原生 SVG 30 天柱状图 + 服务器月流量环形图卡片。
5. **自托管直连规则与连通性检测**
   - 预置 `cn_papers`、`en_papers`、`campus_common`、`custom` 分组，自动做 eTLD+1 根域名归一化；支持跨分组统一 CSV（UTF-8 BOM）与 JSON 一键导出/导入及覆盖模式。
   - 保存时直接内联 `- DOMAIN-SUFFIX,<domain>,DIRECT` 到各用户订阅文件，零客户端额外轮询。
   - 内置 `POST /admin/api/direct-rules/check`（SSRF 内网拦截 + 10 线程 TCP/TLS 443/80 探测 + `www.` 回退），前端支持全局测速卡片、按分组批量检测与单站点状态/延迟徽标。
   - 附带 `neu-library-direct-rules.csv`（84 条东北大学图书馆学术库根域名）。
6. **按用户 IP 分配、双协议网速上限与三级 QoS 流量分级**
   - 自动发现可用公网 IPv4/IPv6；勾选专属 IP 后过滤订阅节点，并在 `35_sbuser_outbound_routes.json` 生成独立 `direct` outbound 绑定首 IPv4/IPv6；若勾选网卡存在但模板缺失的 IP 会自动克隆模板节点，不再静默回退全 IP。
   - Hysteria2 服务端原生上下行硬限速；三级 QoS（`sync_qos_and_tc_limits`）基于 Linux `tc` HTB + `prio 0/1/2` + `fq_codel` 覆盖 Hy2 & TUIC 双端口，内置 4 套流量分配挡位（`balanced` 45/35/20、`admin_first` 60/25/15、`dual_high` 40/45/15、`fair` 34/33/33）+ 系统保底 `1:99` `prio 0`，未单独限速的所有用户闲时均可跑满总带宽、高峰严格分级，关闭 QoS 时降级为 TUIC 独立限速，支持重启自动恢复。
   - 管理员享有绝对无限制护栏（默认备注「管理员」且可修改，后端拒绝对管理员设置限速/IP/配额/到期/降级，前端拆出顶部独立 `#admin-zone`「管理员面板」卡片与精简设置抽屉，黑底 `👑` 徽标、无“无限制”多余标签）；普通用户区标题「用户面板」支持 `全部`/`⚡ 高级`/`普通` 筛选、紫底 `⚡` 徽标、隐藏普通优先级、限速去“限速”字样、`IP分配×N`、同强调度双色模式徽标、备注加粗置顶；「账单与设置」页新增「QoS 流量分级保障」卡片。
7. **交互体验、写入稳定性与运维脚本加固**
   - `validate_and_reload()` 在写接口返回 HTTP 200/201 后延迟 0.35s 异步执行 `systemctl reload sing-box`（服务优雅退出时 flush 待执行的 Timer），彻底消除经由 VPS 代理访问 `/admin` 时的连接中断与透明重放问题。
   - 创建/删除/重置/抽屉保存均具备 `state.busy` 防重入锁、`Esc`/取消按钮关闭锁、极简毛玻璃加载环 → 绿色对勾过渡动画，以及小屏弹窗滚动支持。
   - `sing-box.sh` 已修复健康状态误进卸载重装、独立 Nginx PID (`${WORK_DIR}/nginx.pid`)、`/admin` 180s 超时与 `location / { return 404; }`、`change_config` 作用域保护、`direct-whitelist` 及报错链接指向本仓库等 P0/P1/P2 问题。
8. **夜间校园网免费时段自动直连与外网双栈择优**
   - 「账单与设置」全局开关（默认关闭，默认时段`00:00–05:00`UTC+8，支持自定义与跨午夜时段），对所有`campus`校园免流用户统一生效。
   - 复用Nginx已放行的`/user/<token>/direct-rules?mode=night-cn`与`/user/<token>/proxies?pool=auto`（均走SQLite只读无锁连接，60秒客户端轮询），无需修改存量VPS的`nginx.conf`即可热更新。
   - 内置延后1分钟开启、提前3分钟切回纯IPv6免流的安全缓冲（如`00:00–05:00`实际生效为`00:01–04:57`），并将`RULE-SET,night-cn-direct,DIRECT`置于`reject`之后、`QQ.exe`/`Weixin.exe`之前，兼顾夜间QQ/微信国内直连满速与白天`💬 QQ/微信分流`分组控制。
9. **隐私隔离、UI重构与`IP直连`分组（`direct_ips`）**
   - `📊 整体流量检测`与`Subscription-Userinfo`严格隔离：仅管理员可见全服汇总与各用户明细，普通用户（含不限量账号）仅显示自身1条用量。
   - 原`常规分流`/`常规代理`统一更名为`科学上网`；非管理员管理抽屉与新建弹窗重组为「基础信息 / 配额管理 / 网络策略」3大区块并改为弱色分行注释，优先级标签精简为`普通` / `高级 ⚡`；「账单与设置」改为双列等高卡片网格。
   - 「直连规则」新增第5组`IP直连`（`direct_ips`，默认全局关闭）：支持单IPv4/IPv6与CIDR网段、自动附加`no-resolve`、禁止`0.0.0.0/0`和`::/0`、跳过443/80网页测速、支持CSV/JSON导入导出，并提供「＋ 本机IPv6」一键快捷按钮放行VPS SSH与`/admin`后台。
10. **`国内IPv6直连`分组（`cn_ipv6`）与彻底去`direct-whitelist`依赖**
    - 「直连规则」新增第6组`国内IPv6直连`（`cn_ipv6`，默认全局关闭），内置18条经教育网ECS（`202.118.1.1/24`）实测有AAAA记录的高稳站点（含`bilivideo.com`/`hdslb.com`/`zhihu.com`/`taobao.com`/`jd.com`/`163.com`/`byr.pt`等，刻意剔除`bilibili.com`、`baidu.com`等主域无AAAA站点）。
    - 按需注入订阅：仅在`campus`校园免流模式且存在生效`cn_ipv6`域名时，注入强制纯IPv6直连出站`🆓 纯IPv6直连`（`type: direct`, `ip-version: ipv6`, `udp: true`，零校园网IPv4扣费风险）与`6️⃣ 国内IPv6直连`切换组（`['🆓 纯IPv6直连', '🆓 免流节点']`），规则位于`night-cn-direct`下方；`科学上网`模式绝不注入。
    - `POST /admin/api/direct-rules/check`支持`ipv6_only: true`（专门查`AF_INET6` AAAA+IPv6端口）；左侧「全局连通性 -> 全部检测」并发合并前4组双栈检测与`cn_ipv6`纯IPv6检测（共45站）。
    - 彻底移除对远程GitHub`rules/direct.yaml`（`direct-whitelist`）的依赖：`sb-user.py`与`sing-box.sh`自动剥离旧`direct-whitelist`，并将8条东大校园网IPv4段与`tailscaled.exe`幂等内置进`campus`订阅；`rules/direct.yaml`同步移除`QQ.exe`/`Weixin.exe`防旧客户端冲突。

## 后续修 Bug 常用命令速查

### 1. 本地改完代码后同步 Base64 并跑单测（Windows PowerShell）
```powershell
# 同步 sb-user.py 到 sing-box.sh（若改了 admin-page.html，同理替换 SB_USER_ADMIN_PAGE_B64）
@'
import base64, re
from pathlib import Path

root = Path(r'd:\Agents\Google\免流\project')
for src, marker in [('sb-user.py', 'SB_USER_MANAGER_B64'), ('admin-page.html', 'SB_USER_ADMIN_PAGE_B64')]:
    data = root.joinpath(src).read_bytes().replace(b'\r\n', b'\n')
    root.joinpath(src).write_bytes(data)
    b64 = base64.b64encode(data).decode('ascii')
    wrapped = '\n'.join(b64[i:i+76] for i in range(0, len(b64), 76))
    sh = root.joinpath('sing-box.sh')
    txt = sh.read_text(encoding='utf-8')
    txt, n = re.subn(rf"(?s)(<< '{marker}'\n).*?(\n{marker}\n)", lambda m: m.group(1) + wrapped + m.group(2), txt, count=1)
    assert n == 1, f'Missing {marker}'
    sh.write_bytes(txt.replace('\r\n', '\n').encode('utf-8'))
print('Synced all base64 blocks')
'@ | python -
Set-Location 'd:\Agents\Google\免流\project'
python -m unittest discover -s . -p "test_*.py" -v
```

### 2. VPS 端不断SSH安全热更新（用最新精确commit SHA绕过GitHub Raw 5分钟缓存）
```bash
# 仅更新订阅/Web后台（未改动sing-box入站JSON结构时，用collect代替render，只重生成订阅不重启sing-box，SSH零断连）
wget --no-check-certificate -O /etc/sing-box/sb-user.py.new \
  "https://raw.githubusercontent.com/xing-chen29/NEU-campus-ipv6-free-panel/<SHA>/sb-user.py" \
  && wget --no-check-certificate -O /etc/sing-box/admin-page.html.new \
  "https://raw.githubusercontent.com/xing-chen29/NEU-campus-ipv6-free-panel/<SHA>/admin-page.html" \
  && python3 -m py_compile /etc/sing-box/sb-user.py.new \
  && chmod 700 /etc/sing-box/sb-user.py.new \
  && chmod 600 /etc/sing-box/admin-page.html.new \
  && mv -f /etc/sing-box/sb-user.py.new /etc/sing-box/sb-user.py \
  && mv -f /etc/sing-box/admin-page.html.new /etc/sing-box/admin-page.html \
  && ln -sf /etc/sing-box/sb-user.py /usr/bin/sb-user \
  && systemctl restart sb-user-web.service \
  && /etc/sing-box/sb-user.py collect \
  && systemctl is-active sing-box sb-user-web.service

# 若确实修改了sing-box入站JSON配置需要重载sing-box且当前SSH走了代理，用systemd-run后台执行避免SSH断线中断后续步骤：
# systemd-run --on-active=1s /etc/sing-box/sb-user.py render
```
