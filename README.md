# NEU-campus-ipv6-free-panel — 一款基于sing-box的东北大学校园网 IPv6 免流上网/常规科学上网教程

> **开源归属与协议声明**：本项目基于 [SkYFly2233/NEU-campus-free](https://github.com/SkYFly2233/NEU-campus-free)（`main` 分支，GNU GPL v3.0）二次开发，底层多协议安装脚本致谢 [fscarmen/sing-box](https://github.com/fscarmen/sing-box)。本项目继续以 **GNU GPL v3.0** 协议开源，完整归属与变更记录见 [LICENSE](LICENSE)、[NOTICE](NOTICE) 与 [CHANGELOG.md](CHANGELOG.md)。

一套面向双栈（IPv4 + IPv6）VPS 的 **sing-box（Hysteria2 + TUIC）多用户管理与可视化控制台**方案：支持校园网 IPv6 免流与常规海外分流双模式，零第三方依赖（后端纯 Python 3 标准库，前端单文件原生 HTML/CSS/JS），1 核 1G 内存服务器即可长期稳定运行。

> 不想自己折腾服务器与部署脚本？可直接点击跳转到文末的 [九、联系方式与协助](#九联系方式与协助)。

---

## 目录导航

- [一、服务器选型与前置准备](#一服务器选型与前置准备)
- [二、检测服务器 IPv6 连通性](#二检测服务器-ipv6-连通性)
- [三、部署与升级（全新安装 / 存量无痛升级）](#三部署与升级全新安装--存量无痛升级)
- [四、新版管理控制台使用指南](#四新版管理控制台使用指南)
  - [4.0 打开管理控制台（免密登录 `/admin`）](#40-打开管理控制台免密登录-admin)
  - [4.1 总览与用户](#41-总览与用户)
  - [4.2 直连规则（订阅内联）](#42-直连规则订阅内联)
  - [4.3 账单与设置](#43-账单与设置)
- [五、电脑端配置（Clash Verge Rev）](#五电脑端配置clash-verge-rev)
- [六、安卓端配置（Clash Meta for Android）](#六安卓端配置clash-meta-for-android)
- [七、`sb-user` 命令行速查表](#七sb-user-命令行速查表)
- [八、常见问题排查（FAQ）](#八常见问题排查faq)
- [九、联系方式与协助](#九联系方式与协助)
- [免责声明与开源协议](#免责声明与开源协议)

---

> **阅读约定**：后文中「在服务器上执行」指粘贴到 SSH 终端（如 FinalShell、MobaXterm 或 Windows Terminal）；「在自己电脑上执行」指 Windows 命令提示符（cmd / PowerShell）。订阅地址中的 **64 位随机令牌即节点凭证**，请勿公开截图；管理后台已与订阅令牌彻底分离，通过一次性登录链接换取 30 天安全 Cookie 后，日常直接访问干净的 `http://<服务器IP>:<端口>/admin` 即可免密进入。

---

## 一、服务器选型与前置准备

### 1.1 VPS 选购要求

1. **必须同时具备 IPv4 + IPv6 双栈地址**：仅提供 IPv4 的服务器无法实现校园网 IPv6 免流，购买前请务必确认机房支持 IPv6。
2. **推荐配置**：`1 vCPU / 1 GB RAM` 或 `2 vCPU / 1 GB RAM`、月流量 `2 TB ~ 4 TB`（宿舍/实验室多人合租成本很低）；系统推荐 **Ubuntu 22.04 / 24.04** 或 **Debian 12**。
3. **开启 IPv6**：部分商家（如 CloudCone、RackNerd）创建实例后默认未启用 IPv6，需要在商家控制面板手动点击开启 IPv6 并重启服务器。

以cloudcone为例

![在 VPS 后台开启 IPv6](images/image-20260813234440624.png)

开启成功后，商家面板会显示分配的 IPv6 地址：

![IPv6 开启成功示例](images/image-20260813234624307.png)

### 1.2 连接服务器（SSH）

可使用 **FinalShell**、**MobaXterm** 或 Windows 自带终端通过 SSH 连接服务器：

- **主机**：服务器 IPv4 地址
- **端口**：默认 `22`
- **用户名**：`root`
- **密码**：VPS 后台提供的 root 密码（或 SSH 密钥）

![FinalShell 新建连接示例](images/image-20260813233814271.png)

连上后看到 `root@主机名:~#` 提示符即表示登录成功。

---

## 二、检测服务器 IPv6 连通性

### 2.1 在服务器上确认双栈地址

在服务器 SSH 终端执行：

```bash
ip addr
```

确认网卡输出中同时存在公网 `inet`（IPv4）和公网 `inet6`（IPv6，非 `fe80::` 开头）：

![ip addr 双栈检查示例](images/image-20260813234150905.png)

### 2.2 在自己电脑上测试 IPv6 延迟与丢包

在连接校园网的 Windows 电脑打开 `cmd`，将 `<服务器IPv6地址>` 替换为你的实际地址后执行：

```cmd
ping -6 -n 20 <服务器IPv6地址>
```

![ping -6 测试示例](images/image-20260813234754580.png)

**判断标准**：

- **0% 丢包且延迟平稳**：线路质量优秀，直接进入部署。
- **丢包率 > 20% 或大量超时**：该机房到你所在校园网的 IPv6 路由较差，建议换机房/换 IP。
- **刚开启 IPv6 立刻 ping 不通**：部分商家刚分配的 IPv6 需要 **1~2 天** 路由广播生效，可稍后再测。

---

## 三、部署与升级（全新安装 / 存量无痛升级）

### 3.1 全新服务器一键安装

在服务器 SSH 终端执行（单脚本已内置最新 `sb-user.py` 与 `admin-page.html`）：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/xing-chen29/NEU-campus-ipv6-free-panel/main/sing-box.sh) -l
```

> **安装注意事项**：
>
> - `-l` 参数代表**极速安装 Hysteria2 + TUIC 双协议 + 严格多用户管理**，会自动配置 `sing-box`、独立 Nginx（`/etc/sing-box/nginx.conf`）、`sb-user-web.service` 与 30 秒流量采集定时器 `sb-user-collect.timer`。
> - 看到 `Sing-box 开启成功` 后**不要按 `Ctrl+C`**，继续等待脚本输出「多用户管理器已就绪」并回到命令提示符。
> - **请勿在同一台服务器混装其他 sing-box / Hysteria2 脚本**，否则会导致端口和服务冲突。

### 3.2 创建第一个管理员账号

安装完成后，在服务器终端运行以下命令创建首个用户（数据库中创建的**第一个用户自动成为管理员**）：

```bash
sb-user add admin 0
```

- `admin`：用户名（可自定义，支持字母、数字、下划线、连字符，1–32 位）。
- `0`：个人月流量限额，单位 `GB`，`0` 表示不限量（共享服务器月总流量）。

创建成功后终端会输出：

- 独立 **Hysteria2 端口** 与 **TUIC 端口 / UUID / 密码**
- **管理员订阅地址**：`http://<服务器IP>:<订阅端口>/user/<64位令牌>/clash-campus-free`
- **管理员控制台固定地址（30 天免密）**：`http://<服务器IP>:<订阅端口>/admin`
- **首次一次性登录链接（5 分钟有效、点一次即废）**：`http://<服务器IP>:<订阅端口>/admin/login/<64位一次性码>`

> **安全设计**：旧版 `/user/<64位令牌>/page` 已永久关闭，订阅链接不再拥有后台权限。浏览器点一次登录链接后会自动下发 30 天 `HttpOnly` 安全 Cookie 并跳转到干净的 `/admin`——日常截图、录屏、收藏书签都不会暴露任何令牌，陌生人直接扫到 `/admin` 也会被拦截。

### 3.3 存量旧版服务器原地无痛升级（`--UPGRADE`）

如果你的服务器之前已部署过本仓库或上游 `SkYFly2233/NEU-campus-free` 旧版，**无需删库重装**，按下面步骤即可保留全部用户、已用流量、证书与原订阅链接完成升级。

#### 第一步：手动留一份整目录备份（双保险）

```bash
systemctl stop sb-user-web.service
/usr/bin/sb-user collect || true
tar -czf /root/sing-box-backup-$(date +%F-%H%M).tar.gz /etc/sing-box
```

> **重要提醒（避免踩坑）**：上面第一条命令为了保证 SQLite 数据库（WAL 模式）备份完整，会先**停掉 `sb-user-web.service` 网页服务**。如果你执行完这三条备份命令后**没有立刻继续执行第二步升级**，或者升级过程中中途取消/报错退出了，网页服务会一直保持停止状态（`inactive (dead)`），此时后台会打不开——必须继续跑完第二步升级，或者先执行下面这条命令**手动重新开启网页服务**：
>
> ```bash
> systemctl start sb-user-web.service
> ```

#### 第二步：拉取新版脚本并执行原地升级

```bash
wget --no-check-certificate -O /root/sing-box.sh \
  "https://raw.githubusercontent.com/xing-chen29/NEU-campus-ipv6-free-panel/main/sing-box.sh" \
  && chmod +x /root/sing-box.sh \
  && bash /root/sing-box.sh --UPGRADE -c
```

升级脚本会自动备份 `users.db`（含 `-wal`/`-shm`）、证书与配置到 `/root/sing-box-user-preserve-*`，写入新版 `sb-user.py`、`admin-page.html` 与新版 `/etc/sing-box/nginx.conf`（公网仅放行订阅，关闭公网管理入口），随后平滑迁移 SQLite 新表新列、重渲染所有用户订阅并自动重启各项服务。

#### 第三步：升级后验收（确认服务均已重新开启）

```bash
systemctl status sing-box sb-user-web.service sb-user-collect.timer --no-pager
nginx -t -c /etc/sing-box/nginx.conf && pgrep -af "nginx.*sing-box"
sb-user list
```

确认输出中 `sing-box` 和 `sb-user-web.service` 都是 **`active (running)`**。如果发现 `sb-user-web.service` 仍显示 `inactive (dead)`，直接补跑一条 `systemctl enable --now sb-user-web.service` 即可拉起。以后在 VPS 上执行 `sb` 菜单在线升级也会自动拉取本仓库最新版。

#### 进阶：仅更新控制台与管理器（5 秒热更新，不断开代理连接）

如果只需要更新 `sb-user.py`、`admin-page.html` 与 `/admin` 路由（不想重新跑整套 `--UPGRADE`，或刚推完代码遇到 `raw.githubusercontent.com` 5 分钟 CDN 缓存导致 `sb-user login-url` 提示 `invalid choice`），可直接执行原地热更新（把 URL 中的 `main` 换成具体 commit 号可立即绕过 GitHub Raw 缓存）：

```bash
# 1. 拉取最新 sb-user.py 和 admin-page.html（刚提交 5 分钟内可把 main 换成最新 commit 号绕过 CDN 缓存）
wget --no-check-certificate -O /etc/sing-box/sb-user.py \
  "https://raw.githubusercontent.com/xing-chen29/NEU-campus-ipv6-free-panel/main/sb-user.py" \
  && chmod 700 /etc/sing-box/sb-user.py
wget --no-check-certificate -O /etc/sing-box/admin-page.html \
  "https://raw.githubusercontent.com/xing-chen29/NEU-campus-ipv6-free-panel/main/admin-page.html"

# 2. 若 nginx.conf 尚未放行 /admin 路由，自动补齐并重载独立 Nginx
grep -q '/admin' /etc/sing-box/nginx.conf || python3 -c '
p = "/etc/sing-box/nginx.conf"
s = open(p, encoding="utf-8").read()
block = """    location ~ "^/admin(?:/(?:login/[a-f0-9]{64}|api(?:/.*)?))?/?$" {
      access_log off;
      client_max_body_size 64k;
      proxy_pass http://127.0.0.1:18081;
      proxy_http_version 1.1;
      proxy_set_header Host $host;
      proxy_set_header X-Real-IP $remote_addr;
      proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Proto $scheme;
      proxy_redirect off;
    }
"""
idx = s.rfind("  }\n}")
assert idx != -1, "nginx.conf format unexpected"
open(p, "w", encoding="utf-8").write(s[:idx] + block + s[idx:])
'
nginx -t -c /etc/sing-box/nginx.conf && nginx -s reload -c /etc/sing-box/nginx.conf

# 3. 重启网页服务并生成一次性登录链接
systemctl enable --now sb-user-web.service
systemctl restart sb-user-web.service
sb-user login-url
```

---

## 四、新版管理控制台使用指南

### 4.0 打开管理控制台（免密登录 `/admin`）

管理后台已在 VPS 端全部配置好，电脑和手机浏览器都可以直接访问，不需要记密码，也不在地址栏暴露 64 位令牌：

#### 方式一：浏览器直接访问（推荐，零本机配置）

1. **首次登录（或换新设备 / 30 天到期后）**：在 VPS 终端运行一行命令获取一次性登录链接（5 分钟内有效、点一次即作废）：
   ```bash
   sb-user login-url
   ```
2. 把终端输出的 `http://<服务器IP>:<订阅端口>/admin/login/...` 复制到浏览器打开，后端校验通过会自动种下 **30 天有效、`HttpOnly` 的安全 Cookie** 并跳转到干净的地址：
   ```text
   http://<服务器IP>:<订阅端口>/admin
   ```
3. 把 `http://<服务器IP>:<订阅端口>/admin` 收藏为浏览器书签。**之后 30 天内直接打开这个 `/admin` 书签即可免密秒进**；在公用电脑上用完可点右上角 **`退出`** 立即注销当前浏览器会话。

#### 方式二：SSH 本地隧道直连（可选，不走公网）

如果偏好纯内网隧道访问，也可以在自己电脑跑一行端口转发（或在 FinalShell 连接设置 →「隧道」配 `本地 18081 → 目标 127.0.0.1:18081`），然后浏览器打开 `http://127.0.0.1:18081/admin` 免密直入：

```bash
ssh -N -L 18081:127.0.0.1:18081 root@<服务器IP>
```

> **如果提示 `REMOTE HOST IDENTIFICATION HAS CHANGED`**：说明该 VPS 重装过系统、本机还留着旧指纹，先跑一次 `ssh-keygen -R <服务器IP>` 再重连即可。

> **如果打不开控制台，快速排查**：在 VPS 终端运行 `systemctl status sb-user-web.service --no-pager`。若显示 `inactive (dead)`（例如做完备份停过服务忘了重新开启），执行 `systemctl start sb-user-web.service` 即可。

进入控制台后，顶部悬浮胶囊导航分为三大分区：**总览与用户**、**直连规则**、**账单与设置**；右上角支持**浅色 / 深色主题**一键切换与**退出登录**。

### 4.1 总览与用户

#### 1. 顶部 2×2 四宫格概览

- **左上 · 实时网速**：全服上传+下载合计网速与 **60 秒实时波形图**（每 1 秒轻量刷新，无流量增量时自动跳过数据库写盘）。
- **右上 · 近 30 天流量趋势**：纯原生 SVG 柱状图，右上角下拉框支持切换 **「全服总计」** 或任意单个用户，鼠标悬停柱子查看当日上传/下载/总计（按北京时间 UTC+8 统计，删除用户仍保留历史以保证全服总计准确）。
- **左下 · 服务器月流量配额**：左侧圆环直观展示本月已消耗比例，顶部显示 **「剩余 X 天重置」**（点击直达账单设置），右侧列出月总量上限、本月已用、上传/下载与当前剩余。
- **右下 · 服务器健康状态**：独立 5 秒轮询，实时展示 `sing-box` 服务运行状态与运行时长，以及服务器 CPU、内存、磁盘占用进度条。

#### 2. 用户列表与接入协议栈监测

- 支持 **精致卡片视图（默认）** 与 **表格视图** 一键切换。
- 每个用户均带有高对比度**实时接入方式胶囊**（基于最近 60 秒双栈防火墙流量自动识别）：
  - `IPv6`（翠绿）：纯 IPv6 接入，校园网免流正常。
  - `IPv4`（琥珀橙）：仅走 IPv4，若在校园网内使用请注意检查客户端节点选择。
  - `双栈 v4+v6`（钴蓝）：IPv4 与 IPv6 均有流量。
  - `空闲`（浅灰）：超过 60 秒无流量，悬停可查看上次活跃协议栈。
- 点击卡片底部的 **`复制订阅`** 可直接复制该用户订阅链接（无多余弹窗）。

![新版管理控制台「总览与用户」主界面](images/Snipaste_2026-12-06_20-41-39.png)

#### 3. 新建用户与右侧「管理」抽屉

点击 **`＋ 新建用户`** 或用户卡片的 **`管理`**，可统一配置：

- **备注**：如舍友姓名/设备用途（最多 64 字），直接显示在用户名下方。
- **流量限额（GB）**：`0` 表示不限量；修改额度不会清零已用流量。
- **订阅模式**（同一订阅链接不失效，客户端导入时通过响应头自动显示对应中文名）：
  - **`校园免流`（默认，客户端显示名 `校园免流`）**：自动选择仅测 IPv6 节点；除白名单与直连规则外其余公网流量走免流节点；自动提供 **`💬 QQ/微信分流`** 代理组（默认走免流节点，客户端可随时一键切直连）。
  - **`常规分流`（非校园网，客户端显示名 `常规代理`）**：移除无用的 `仅IPv6节点` 与 `🆓 免流节点`，精简为 4 个分组（`📊 整体流量检测`、`🚀 节点选择`、`♻️ 自动选择`、`🛑 全球拦截`）；`♻️ 自动选择` 覆盖 **IPv4 + IPv6 全部节点** 并开启立即测速（`lazy: false`）；启用 Mihomo 内置 `GEOSITE,cn,DIRECT` + `GEOIP,CN,DIRECT`，国内网站/App 直连不绕海外 VPS，国外流量走 `🚀 节点选择`。
- **到期日期（仅普通用户）**：采用只读三步日历选择器（年份 `2025`–`9999` → 月份 → 日期，支持 `+30天` / `+90天` / `+1年` / `永不过期` 快捷选项）；按北京时间 **包含当天**，且会自动写入 Clash 订阅响应头 `Subscription-Userinfo` 的 `expire` 字段，客户端可直接显示到期日。
- **危险操作区（仅普通用户，管理员自动隐藏防误操作）**：
  - **`重置订阅与密码`**：二次确认后在同一事务内**同时作废旧订阅链接与旧 Hysteria2/TUIC 节点密码**并立即重载生效，弹窗提供新链接一键复制（防止只换密码被自动更新订阅绕过，或只换链接不断开已连设备）。
  - **`停用 / 启用`** 与 **`删除`**：支持查看停用原因标签（手动停用 / 超额停用 / 到期停用）。

![新建用户与双订阅模式（校园免流 / 常规分流）选择](images/Snipaste_2026-12-06_20-44-43.png)

### 4.2 直连规则（订阅内联）

切换到顶部 **`直连规则`** 标签页，无需修改客户端本地配置即可管理论文库与校园网直连规则。保存后后端会立即将各用户生效的 `DOMAIN-SUFFIX` 规则**直接内联进用户订阅配置**，随客户端自动/手动更新订阅同步（零额外轮询开销）。

![「直连规则」管理与连通性检测界面](images/Snipaste_2026-12-06_20-43-16.png)

1. **左侧 4 个规则分组 + 「生效用户」**：
   - **中文论文库（`cn_papers`）**：内置知网、万方、维普、超星、读秀、国家科技图书文献中心（默认全局关，一键开启）。
   - **英文论文库（`en_papers`）**：内置 IEEE、ScienceDirect、Elsevier、Springer、ACM、Nature、Wiley、Web of Science 等 20 个学术数据库（默认全局关）。
   - **教育网 `edu.cn`（`campus_common`）**：一键直连所有 `edu.cn` 高校与科研院所域名（默认全局关）。
   - **自定义直连网站（`custom`）**：默认全局开启，添加域名即刻生效。
   - **生效用户**：每个用户可独立勾选生效的分组（新用户默认全选 4 组），最终规则取 **「全局开关 ∩ 用户勾选」** 交集，全局关闭的分组会自动虚线标注「全局关」。
2. **精准根域名自动提取**：
   - 在顶部快捷栏直接粘贴完整网址（例如 `https://lib.neu.edu.cn/xxx` 或 `https://ieeexplore.ieee.org/document/123`），会自动提取精准根域名（`neu.edu.cn`、`ieee.org`），一条规则即可覆盖整个校园网或论文站点下的所有子域名，同时支持单条单独开关或删除。
3. **跨分组一键导入 / 导出备份**：
   - 点击 **`导出 CSV`**（UTF-8 BOM，Excel 双击打开不乱码）或 **`导出 JSON`** 可一键备份全部 4 个分组的内置项、新增项与开关状态。
   - 点击 **`导入规则`** 可下载同款 4 列 CSV 模板（支持 `.csv` / `.json` / `.yaml`），`group` 列同时兼容中文组名与英文 ID，默认增量合并去重，也可勾选「覆盖现有新增规则」做整机还原：
     ```csv
     group,domain,label,enabled
     中文论文库,https://www.cnki.net,中国知网,1
     英文论文库,https://ieeexplore.ieee.org/document/1,IEEE,1
     教育网 edu.cn,https://lib.neu.edu.cn,东北大学校园网,1
     自定义直连网站,example.org,示例网站,1
     ```
   - 仓库根目录已附带 [neu-library-direct-rules.csv](neu-library-direct-rules.csv)（84 条东北大学图书馆公开学术数据库根域名），可直接在「导入规则」中一键导入。
4. **一键连通性检测与延迟测速**：
   - 支持点击左侧 **`全局连通性`** 卡片的 **`全部检测`**（一次校验全部分组），或在右侧按当前分组批量检测；后端采用纯标准库 10 线程 TCP/TLS（443/80 + `www.` 回退）并发探测并内置内网 SSRF 防护，逐条标出绿/琥珀/红分级延迟或失败状态，方便快速剔除失效域名。

![直连规则「全局连通性」一键检测结果](images/Snipaste_2026-12-06_20-43-45.png)

### 4.3 账单与设置

切换到顶部 **`账单与设置`** 标签页：

- **服务器月流量上限（TB）**：所有不限额用户与管理员订阅共同展示的总流量上限（默认 `4 TB`）。
- **每月账单重置日（1–31，北京时间 UTC+8）**：适配不同 VPS 商家的账单日；遇 2 月或小月自动按月末处理。**修改账单日不会误清本月已用流量**，新账单日从下个周期生效。
- **超额自动停用开关**：
  - 关闭（默认）：用户超额后仅在网页和订阅名称中标红提示，不中断连接。
  - 开启：普通用户达到个人限额后由 30 秒定时器自动停用并标记「超额停用」（管理员永不自动停用）。当**新账单周期重置**或**管理员调高其额度**后，系统会自动恢复启用（绝不会误恢复手动停用或已到期的用户）。
- **夜间校园网免费时段直连（默认关闭，支持自定义时间段）**：
  - 针对学校夜间校园网免费政策（默认`00:00–05:00`，北京时间UTC+8，支持跨午夜时段修改），开启后对所有**`校园免流`**订阅统一生效（`常规分流`用户本身全天国内直连，不受影响）。
  - **国内直连+外网双栈择优**：在生效时段内，国内网站/App及PC端`QQ`/`微信`自动走本地`DIRECT`直连（低延迟且零服务器流量消耗），外网`♻️ 自动选择`自动放开IPv4+IPv6双栈节点测速择优。
  - **防计费安全缓冲**：客户端每60秒自动同步动态规则与节点池，服务端内置**延后1分钟开启、提前3分钟切回纯IPv6免流**（例如`00:00–05:00`实际于`00:01–04:57`下发），确保`05:00`校园网恢复计费前所有客户端均已退回IPv6免流。首次升级服务器后，请让已导入旧订阅的客户端点一次「刷新订阅」，此后每天到点自动切换（注意：切回时Clash不会主动掐断已建立的单条持续下载长连接，请勿跨计费恢复时刻挂单连接直连大文件下载）。
- **QoS流量分级保障**：支持开启/关闭Linux`tc`（`HTB + prio + fq_codel`）三级流量调度、配置服务器出站总带宽基准并切换4套高峰并发权重挡位。

![「账单与设置」周期与超额自动停用配置](images/Snipaste_2026-12-06_20-43-27.png)

---

## 五、电脑端配置（Clash Verge Rev）

### 5.1 安装与导入订阅

1. 下载并安装 **Clash Verge Rev**。
2. 左侧进入 **「订阅（Profiles）」**，粘贴从管理网页复制的完整订阅链接（形如 `http://<服务器IP>:<端口>/user/<64位令牌>/clash-campus-free`），点击 **导入** 并点击选中该配置使其高亮激活。

![Clash Verge Rev 导入订阅](images/image-20260814000523676.png)

### 5.2 开启系统代理与虚拟网卡（TUN）模式

- 打开 **系统代理** 即可让浏览器等常见软件走免流。
- 如果需要让 **Steam、WeGame、微软商店、终端或游戏** 也走免流，请同时开启 **虚拟网卡（TUN）模式**（首次开启需点击旁边的扳手图标安装服务模式）。

![开启系统代理](images/image-20260909153919958.png)

![开启虚拟网卡 TUN 模式](images/image-20260909155631993.png)

### 5.3 代理组选择建议

进入左侧 **「代理（Proxies）」** 页面：

1. **`📊 整体流量检测`**：仅用于快捷展示已用/剩余流量，不是真实代理出口，查看即可。
2. **主代理组**：
   - **校园免流模式（订阅名 `校园免流`）**：`🆓 免流节点` 建议保持默认 **`♻️ 自动选择`**（自动测速延迟最低的 IPv6 节点），也可切到 **`🚀 节点选择`** 手动指定某一条 Hysteria2 / TUIC 节点。
   - **常规分流模式（订阅名 `常规代理`）**：已精简去掉 `🆓 免流节点`，仅保留 `🚀 节点选择`（默认跟随 `♻️ 自动选择` 自动选最快全栈节点，也可手动切换或选 `DIRECT`）。
3. **`💬 QQ/微信分流`**（仅校园免流模式出现）：默认走 `🆓 免流节点` 防止扣校园网 IPv4 流量；如遇特定场景需要直连，可直接在此代理组一键切为 `DIRECT`。
4. **`🛑 全球拦截`**：广告/追踪拦截组，建议保持 `REJECT`，若个别网站误杀可临时切为 `DIRECT`。

![整体流量检测代理组](images/image-20260909160027707.png)

![自动选择代理组](images/image-20260909160223056.png)

![免流节点代理组](images/image-20260909160409217.png)

---

## 六、安卓端配置（Clash Meta for Android）

1. 在安卓手机安装 **Clash Meta for Android**（或 FlClash 等 Mihomo 内核客户端）。
2. 底部进入 **「配置」** → 点右上角 **`+`** → 选择 **「从 URL 导入」**，粘贴你的完整订阅地址并保存（建议开启定时自动更新）。
3. 点击选中刚导入的配置，返回首页点击大开关启动代理并允许创建本地 VPN。

![安卓端导入订阅示例](images/fe2257adf466c5a73eea1a2363773472.jpeg)

> 导入订阅时若手机本身开着其他代理，请先关闭后再导入。

---

## 七、`sb-user` 命令行速查表

日常管理推荐直接使用网页控制台；若需在服务器终端排查或批量脚本操作，可使用以下命令：


| 命令                               | 说明                                                               |
| :----------------------------------- | :------------------------------------------------------------------- |
| `sb-user list`                     | 列出所有用户、状态、端口与上传/下载/已用流量                       |
| `sb-user show <用户名>`            | 查看该用户的密码、TUIC UUID、订阅链接（管理员含网页链接）          |
| `sb-user add <用户名> <GB>`        | 新建用户（`0` 表示不限量；首个用户自动成为管理员）                 |
| `sb-user quota <用户名> <GB>`      | 修改用户月流量限额（若原本超额停用且新额度足够会自动恢复）         |
| `sb-user reset <用户名>`           | 清零该用户当前周期的上传/下载累计流量                              |
| `sb-user enable <用户名>`          | 手动启用用户                                                       |
| `sb-user disable <用户名>`         | 手动停用用户（并立即关闭其入站端口）                               |
| `sb-user rotate-token <用户名>`    | 单独轮换订阅令牌（旧订阅 URL 立即失效）                            |
| `sb-user rotate-password <用户名>` | 单独轮换 Hysteria2/TUIC 密码（旧节点立即断开）                     |
| `sb-user delete <用户名> --yes`    | 删除用户并回收端口（保留 `daily_usage` 全服历史统计）              |
| `sb-user login-url`                | 生成 5 分钟有效的一次性管理员网页登录链接（换取 30 天免密 Cookie） |
| `sb-user render`                   | 重新生成全部用户入站配置、订阅文件与防火墙计数规则                 |

---

## 八、常见问题排查（FAQ）

**Q1：导入订阅后显示「没有可用节点」或节点全部超时？**

- 先在本地电脑运行 `ping -6 -n 10 <服务器IPv6>` 确认 IPv6 通畅。
- 在服务器执行 `systemctl status sing-box --no-pager` 确认内核处于 `active (running)`。
- 检查 VPS 商家安全组/防火墙是否放行了 UDP `30000-49999` 端口段（脚本会自动配置系统防火墙，但部分云厂商还有外层安全组）。

**Q2：校园网免流时发现扣了校园网流量？**

- 打开管理网页「总览与用户」，查看该用户卡片上的**协议栈胶囊**：如果显示橙色 `IPv4` 或蓝色 `双栈 v4+v6`，说明客户端连到了 IPv4 节点。
- 检查该用户的订阅模式是否为 **`校园免流`**，并在客户端「代理」页确认 `🆓 免流节点` 选的是 `♻️ 自动选择` 或带 IPv6 地址的节点，且已开启虚拟网卡（TUN）模式。

**Q3：访问订阅返回 `403` 或管理网页提示未登录 / 打不开？**

- 订阅 `403` 常见原因：链接里的 64 位令牌拼写不全，或用户已因手动/超额/到期被停用。
- 管理网页提示「管理控制台未登录」：说明当前浏览器尚未授权或 30 天会话已过期，在 VPS 终端执行 `sb-user login-url` 点一下新链接即可重新授权 30 天。
- 如果浏览器直接连不上端口：在 VPS 检查 `systemctl status sb-user-web.service`（若停掉了运行 `systemctl start sb-user-web.service`）与 `nginx -t -c /etc/sing-box/nginx.conf`。

**Q4：修改了「直连规则」，客户端什么时候生效？**

- 保存后后端会立即把最新直连规则直接内联写入各用户的订阅配置文件（零额外轮询开销），客户端自动更新订阅或手动点击订阅刷新按钮后立即生效，无需重新导入订阅链接。

**Q5：用户超额或到期被自动停用后如何恢复？**

- 打开管理网页 → 点击该用户 **`管理`** 抽屉：调高流量限额或延长到期日期并点击保存，系统会**自动恢复启用**并立即生效；也可以在账单周期重置后由系统自动恢复超额停用的用户。

**Q6：出现 `sb-user: command not found`？**

- 说明安装脚本中途被中断，尚未完成多用户管理器释放。重新执行 3.1 的一键安装命令，等待输出「多用户管理器已就绪」后再运行 `sb-user`。

---

## 九、联系方式与协助

如果懒得自己折腾服务器选购、IPv6 调试与部署脚本，或者在安装升级过程中遇到无法解决的问题，欢迎直接通过以下方式联系沟通协助：

- **邮箱联系**：`2650229438@qq.com`（来信可简述你的需求、校园网环境或具体需求，看到后会尽快回复）
- **GitHub Issues**：遇到 Bug 或有新功能建议，欢迎直接在 [Issues 页面](https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues) 提单交流。

---

## 免责声明与开源协议

- **免责声明**：本项目仅供网络技术学习与校园网 IPv6 双栈环境研究使用，请严格遵守服务器所在地与使用者所在国家及校园网的相关法律法规，作者与维护者不对任何违规或商业用途负责。
- **开源协议**：本项目依据 **GNU General Public License v3.0** 许可开源（详见 [LICENSE](LICENSE)）。任何复制、修改、分发或衍生作品必须保留原有版权与修改声明、附带许可证文本，并以相同的 GPL-3.0 协议开源。
- **上游致谢**：感谢 [SkYFly2233/NEU-campus-free](https://github.com/SkYFly2233/NEU-campus-free) 与 [fscarmen/sing-box](https://github.com/fscarmen/sing-box) 提供的优秀基础架构，完整归属与更新日志见 [NOTICE](NOTICE) 与 [CHANGELOG.md](CHANGELOG.md)。
