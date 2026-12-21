# NEU-campus-ipv6-free-panel — 东北大学校园网IPv6免流与科学上网教程

> **开源归属与协议声明**：本项目基于[SkYFly2233/NEU-campus-free](https://github.com/SkYFly2233/NEU-campus-free)（`main`分支，GNU GPL v3.0）二次开发，底层多协议安装脚本致谢[fscarmen/sing-box](https://github.com/fscarmen/sing-box)。本项目继续以**GNU GPL v3.0**协议开源，完整归属与变更记录见[LICENSE](LICENSE)、[NOTICE](NOTICE)与[CHANGELOG.md](CHANGELOG.md)。

一套面向双栈（IPv4+IPv6）VPS的**sing-box（Hysteria2+TUIC）多用户管理与可视化控制台**方案：支持**校园免流**与**科学上网**双模式，零第三方依赖（后端模块化纯Python3标准库，前端模块化原生HTML/CSS/ES Modules），1核1G内存服务器即可长期稳定运行。

> **快捷入口**：
>
> - **普通用户（已拿到订阅链接，直接配置手机/电脑）**：跳转到 [五、客户端使用教程（Windows / 安卓 / 鸿蒙高版本）](#五客户端使用教程windows--安卓--鸿蒙高版本)
> - **不想自己折腾服务器与部署脚本**：跳转到 [八、联系方式与协助](#八联系方式与协助)

---

## 目录导航

- [一、选购服务器（VPS）与开启IPv6](#一选购服务器vps与开启ipv6)
- [二、连接服务器（SSH）与检测IPv6连通性](#二连接服务器ssh与检测ipv6连通性)
- [三、全新服务器一键安装与初始化](#三全新服务器一键安装与初始化)
- [四、登录与使用管理控制台](#四登录与使用管理控制台)
  - [4.0 打开管理控制台（免密登录`/admin`）](#40-打开管理控制台免密登录admin)
  - [4.1 总览与用户（优先级、限速与专属IP分配）](#41-总览与用户优先级限速与专属ip分配)
  - [4.2 直连规则配置与规则库导入](#42-直连规则配置与规则库导入)
  - [4.3 账单与设置（含夜间免费时段直连与QoS分级）](#43-账单与设置含夜间免费时段直连与qos分级)
- [五、客户端使用教程（Windows / 安卓 / 鸿蒙高版本）](#五客户端使用教程windows--安卓--鸿蒙高版本)
  - [客户端软件下载汇总](#客户端软件下载汇总)
  - [5.1 Windows端（Clash Verge Rev）](#51-windows端clash-verge-rev)
  - [5.2 安卓端（Clash Meta for Android，含鸿蒙4.x及以下）](#52-安卓端clash-meta-for-android含鸿蒙4x及以下)
  - [5.3 鸿蒙高版本（HarmonyOS 5.0 / NEXT及以上）](#53-鸿蒙高版本harmonyos-50--next及以上)
- [六、进阶运维与命令行速查](#六进阶运维与命令行速查)
  - [6.1 校园网日常运维必做：SSH改走原生IPv6直连（防断连）](#61-校园网日常运维必做ssh改走原生ipv6直连防断连)
  - [6.2 备份、卸载与迁移/重装说明](#62-备份卸载与迁移重装说明)
  - [6.3 仅更新控制台与管理器（5秒不断线热更新）](#63-仅更新控制台与管理器5秒不断线热更新)
  - [6.4 `sb-user`命令行速查表](#64-sb-user命令行速查表)
- [七、常见问题排查（FAQ）](#七常见问题排查faq)
- [八、联系方式与协助](#八联系方式与协助)
- [免责声明与开源协议](#免责声明与开源协议)

---

> **阅读约定**：后文中「在服务器上执行」指粘贴到SSH终端（如FinalShell、MobaXterm或Windows Terminal）；「在自己电脑上执行」指Windows命令提示符（cmd / PowerShell）。订阅地址中的**64位随机令牌即节点凭证**，请勿公开截图；管理后台已与订阅令牌彻底分离，通过一次性登录链接换取30天安全Cookie后，日常直接访问干净的`http://<服务器IP>:<端口>/admin`即可免密进入。

---

## 一、选购服务器（VPS）与开启IPv6

1. **必须同时具备IPv4+IPv6双栈地址**：仅提供IPv4的服务器无法实现校园网IPv6免流，购买前请务必确认机房支持IPv6。
2. **推荐配置**：`1 vCPU / 1 GB RAM`或`2 vCPU / 1 GB RAM`、月流量`2 TB ~ 4 TB`（宿舍/实验室多人合租成本很低）；系统推荐**Ubuntu 24.04**或**Debian 12**（兼容Ubuntu 20.04+ / Debian 11+）。
3. **开启IPv6**：部分商家（如CloudCone、RackNerd）创建实例后默认未启用IPv6，需要在商家控制面板手动点击开启IPv6并重启服务器。

以CloudCone为例：

![在VPS后台开启IPv6](images/image-20260813234440624.png)

开启成功后，商家面板会显示分配的IPv6地址：

![IPv6开启成功示例](images/image-20260813234624307.png)

---

## 二、连接服务器（SSH）与检测IPv6连通性

### 2.1 连接服务器（SSH）

可使用**FinalShell**、**MobaXterm**或Windows自带终端通过SSH连接服务器：

- **主机**：填写服务器公网IPv4或IPv6地址（首次安装尚未开启代理，直接填IPv4最方便；部署完开启Clash后建议改走IPv6防断连，见[6.1节](#61-校园网日常运维必做ssh改走原生ipv6直连防断连)）
- **端口**：默认`22`（若商家分配了非标SSH端口则填对应端口）
- **用户名**：`root`
- **密码**：VPS后台提供的root密码（或SSH密钥）

![FinalShell新建连接示例](images/image-20260813233814271.png)

连上后看到`root@主机名:~#`提示符即表示登录成功。

### 2.2 在服务器上确认双栈地址

在服务器SSH终端执行：

```bash
ip addr
```

确认网卡输出中同时存在公网`inet`（IPv4）和公网`inet6`（IPv6，非`fe80::`开头）：

![ip addr双栈检查示例](images/image-20260813234150905.png)

### 2.3 在自己电脑上测试IPv6延迟与丢包

在连接校园网的Windows电脑打开`cmd`，将`<服务器IPv6地址>`替换为你的实际地址后执行：

```cmd
ping -6 -n 20 <服务器IPv6地址>
```

![ping -6测试示例](images/image-20260813234754580.png)

**判断标准**：

- **`0%`丢包且延迟平稳**：线路质量优秀，直接进入下一步部署。
- **丢包率`> 20%`或大量超时**：该机房到你所在校园网的IPv6路由较差，建议换机房/换IP。
- **刚开启IPv6立刻ping不通**：部分商家刚分配的IPv6需要`1~2`天路由广播生效，可稍后再测。

---

## 三、全新服务器一键安装与初始化

### 3.1 全新VPS一键安装（`install.sh`）

新版采用模块化架构（`sb-user.py`+`panel/`+`web/`+`install/`），面向**全新Ubuntu 20.04+ / Debian 11+双栈VPS**（推荐**Ubuntu 24.04**或**Debian 12**）。在服务器SSH终端任选以下方式执行：

**方式一：通过最新Release压缩包直接部署（推荐，无需git）**

```bash
tmp_dir="$(mktemp -d)" \
  && curl -fsSL https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/archive/refs/heads/main.tar.gz \
  | tar -xz -C "${tmp_dir}" --strip-components=1 \
  && bash "${tmp_dir}/install.sh" \
  && rm -rf "${tmp_dir}"
```

**方式二：克隆仓库后执行（适合二次开发或指定版本/端口）**

```bash
git clone --depth 1 https://github.com/xing-chen29/NEU-campus-ipv6-free-panel.git
cd NEU-campus-ipv6-free-panel
bash install.sh
```

> **国内/受限网络加速**：若服务器直连GitHub较慢，可在命令前加`GITHUB_PROXY`前缀（不要带末尾多余斜杠也可自动规范化），例如：
> `GITHUB_PROXY=https://ghfast.top bash install.sh`

**常用安装参数说明**：

| 参数 / 环境变量 | 默认值 | 说明 |
| :--- | :--- | :--- |
| `--version vX.Y.Z` | 最新Release | 指定下载的面板Release版本（本地源码目录完整时直接使用本地文件） |
| `--http-port PORT` | `8080` | 独立Nginx对外监听的订阅与`/admin`控制台端口 |
| `--hy2-port PORT` | `44300` | Hysteria2基础入站端口（各用户额外分配`30000–39999`独立UDP端口） |
| `--tuic-port PORT` | `44301` | TUIC基础入站端口（各用户额外分配`40000–49999`独立UDP端口） |
| `--admin-user NAME` | `admin` | 安装时自动初始化的管理员用户名 |
| `--sing-box-version VER` | 最新Release | 可选指定`sing-box`内核版本（如`1.11.0`） |
| `--uninstall` | — | 卸载服务、防火墙规则、`/usr/local/bin/sb`与`/etc/sysctl.d/99-neu-bbr.conf`（加`--yes`跳过交互确认并删除`/etc/sing-box`） |
| `GITHUB_PROXY` | 空 | GitHub下载加速代理前缀（用于拉取`sing-box`二进制与Release压缩包） |

> **安装脚本自动完成的系统配置**：
>
> - **内核网络调优**：自动写入`/etc/sysctl.d/99-neu-bbr.conf`（开启`BBR + fq`队列、`nf_conntrack_max=262144`及`16 MB`UDP读写缓冲区）并立即生效。
> - **三服务分离架构**：自动配置并启动`sing-box.service`、独立`sb-user-nginx.service`（`/etc/sing-box/nginx.conf`，`Type=forking`并自动禁用系统默认`nginx.service`）与`sb-user-web.service`（内置`CollectorThread`后台采集线程：每30s采样防火墙计数器至内存保持60s访问栈窗口，每180s及优雅退出时落盘SQLite并执行超额/到期策略检查）。
> - **自动初始化与快捷命令**：自动执行`sb-user init`、创建首个不限量管理员（默认`admin`）并生成`sb-user render`；同时安装`/usr/bin/sb-user`与`/usr/local/bin/sb`快捷命令（输入`sb`或`sb-user menu`即可进入交互式终端管理菜单，支持查看状态、新建用户、设置双订阅模式、服务控制、体检与备份回滚）。
> - **旧版（v1.1.0）迁移升级**：旧版`sing-box.sh`已改为升级提示桩，保留旧数据库平滑迁移、热更新与回滚步骤见[docs/MIGRATION_FROM_V1.md](docs/MIGRATION_FROM_V1.md)。
> - **请勿在同一台服务器混装其他sing-box / Hysteria2脚本**，否则会导致端口和服务冲突。

### 3.2 查看管理员订阅与创建其他用户

`install.sh`在安装收尾阶段已自动创建管理员账号（默认`admin`，额度`0`表示不限量，共享服务器月总流量）。安装完成后可执行以下命令获取管理员链接或继续添加室友账号：

```bash
# 获取5分钟有效的一次性管理员控制台登录链接
sb-user login-url

# 查看管理员的节点参数与订阅链接
sb-user show admin

# 按需新建普通用户（例：alice，月限额50GB；可用 --modes campus|normal|both 指定启用链接）
sb-user add alice 50
sb-user add bob 50 --modes both

# 随时控制某个用户启用哪个订阅链接（共用同一端口与流量额度）
sb-user mode alice normal   # 仅启用 /normal（/campus 与旧链接返回403）
sb-user mode alice both     # 同时启用 /campus 与 /normal
```

终端会输出：

- 独立**Hysteria2端口**与**TUIC端口 / UUID / 密码**
- **双订阅地址**：
  - 校园免流：`http://<服务器IP>:<端口>/user/<64位令牌>/campus`
  - 科学上网：`http://<服务器IP>:<端口>/user/<64位令牌>/normal`
  - 旧版兼容（桥接免流，仅启用`campus`时生效）：`http://<服务器IP>:<端口>/user/<64位令牌>/clash-campus-free`
- **管理员控制台固定地址（30天免密）**：`http://<服务器IP>:<端口>/admin`
- **首次一次性登录链接（5分钟有效、点一次即废）**：`http://<服务器IP>:<端口>/admin/login/<64位一次性码>`

> **安全设计**：旧版`/user/<64位令牌>/page`已永久关闭，订阅链接不再拥有后台权限。浏览器点一次登录链接后会自动下发30天`HttpOnly`安全Cookie并跳转到干净的`/admin`——日常截图、录屏、收藏书签都不会暴露任何令牌，陌生人直接扫到`/admin`也会被拦截。

---

## 四、登录与使用管理控制台

### 4.0 打开管理控制台（免密登录`/admin`）

#### 方式一：浏览器直接访问（推荐，零本机配置）

1. **首次登录（或换新设备 / 30天到期后）**：在VPS终端运行一行命令获取一次性登录链接（5分钟内有效、点一次即作废）：
   ```bash
   sb-user login-url
   ```
2. 把终端输出的`http://<服务器IP>:<订阅端口>/admin/login/...`复制到浏览器打开，后端校验通过会自动种下**30天有效、`HttpOnly`的安全Cookie**并跳转到干净的地址：
   ```text
   http://<服务器IP>:<订阅端口>/admin
   ```
3. 把`http://<服务器IP>:<订阅端口>/admin`收藏为浏览器书签。**之后30天内直接打开这个`/admin`书签即可免密秒进**；在公用电脑上用完可点右上角**`退出`**立即注销当前浏览器会话。

#### 方式二：SSH本地隧道直连（可选，不走公网）

如果偏好纯内网隧道访问，也可以在自己电脑跑一行端口转发（或在FinalShell连接设置 →「隧道」配`本地 18081 → 目标 127.0.0.1:18081`），然后浏览器打开`http://127.0.0.1:18081/admin`免密直入：

```bash
ssh -N -L 18081:127.0.0.1:18081 root@<服务器IP>
```

> **快速排查**：如果提示`REMOTE HOST IDENTIFICATION HAS CHANGED`，先跑`ssh-keygen -R <服务器IP>`；如果打不开控制台，在VPS运行`systemctl status sb-user-web.service --no-pager`，若显示`inactive (dead)`则执行`systemctl start sb-user-web.service`。

进入控制台后，顶部悬浮胶囊导航分为三大分区：**总览与用户**、**直连规则**、**账单与设置**；右上角支持**浅色 / 深色主题**一键切换与**退出登录**。

### 4.1 总览与用户（优先级、限速与专属IP分配）

1. **顶部2×2四宫格概览**：

   - **左上 · 实时网速**：全服上传+下载合计网速与**60秒实时波形图**（每1秒轻量刷新）。
   - **右上 · 近30天流量趋势**：原生SVG柱状图，支持切换**「全服总计」**或任意单个用户（按北京时间UTC+8统计）。
   - **左下 · 服务器月流量配额**：左侧圆环展示本月已消耗比例，顶部显示**「剩余X天重置」**。
   - **右下 · 服务器健康状态**：独立5秒轮询，实时展示`sing-box`状态与运行时长，以及CPU、内存、磁盘占用。
2. **用户列表与接入协议栈监测**：

   - 支持**精致卡片视图（默认）**与**表格视图**切换，支持按`全部` / `⚡ 高级` / `普通`筛选；点击卡片底部**`复制订阅`**即可复制订阅链接。
   - 每个用户均带有**实时接入方式胶囊**（基于最近60秒双栈防火墙流量自动识别）：
     - `IPv6`（翠绿）：纯IPv6接入。
     - `IPv4`（琥珀橙）：仅走IPv4。
     - `双栈 v4+v6`（钴蓝）：IPv4与IPv6均有流量。
     - `空闲`（浅灰）：超过60秒无流量，悬停可查看上次活跃协议栈。

![新版管理控制台「总览与用户」主界面](images/SnowShot_2026-12-15_19-13-48.png)

3. **新建用户与右侧「管理」抽屉**：
   点击**`＋ 新建用户`**或普通用户卡片的**`管理`**，表单按**「基础信息」「配额管理」「网络策略」**三大区块分组呈现（管理员抽屉仅保留备注与订阅模式，防止误设限速或停用）：
   - **基础信息**：备注（如舍友姓名/设备用途，最多64字），加粗显示在卡片顶部。
   - **配额管理（仅普通用户）**：
     - **流量限额**：单位`GB`，`0`表示不限量；修改额度不会清零已用流量，调高额度后因超额停用的用户会自动恢复。已用/剩余流量与到期时间通过`Subscription-Userinfo`响应头在客户端订阅卡片显示（普通用户仅可见自身用量）。
     - **到期日期**：按北京时间**包含当天**，自动写入Clash响应头`Subscription-Userinfo`的`expire`字段。
   - **网络策略**：
     - **订阅模式**（同一订阅链接不失效，切换后通知客户端**点一次「刷新订阅」**即生效）：
       - **`校园免流`（默认，客户端显示名`校园免流`）**：计费时段`♻️ 自动选择`仅下发IPv6节点，除直连规则外其余公网流量走免流节点；提供**`💬 QQ/微信分流`**代理组（白天默认走免流节点，可手动切`DIRECT`）。
       - **`科学上网`（非校园网，客户端显示名`科学上网`）**：精简为3个分组（`🚀 节点选择`、`♻️ 自动选择`、`🛑 全球拦截`）；`♻️ 自动选择`全天覆盖**IPv4+IPv6全部节点**并立即测速，全天启用`GEOSITE,cn,DIRECT`+`GEOIP,CN,DIRECT`国内直连。
     - **流量优先级（仅普通用户）**：设为`普通`或`高级 ⚡`（配合4.3节三级QoS保障，闲时均可跑满总带宽，晚高峰拥堵时严格按`管理员 > 高级 > 普通`优先发包）。
     - **网速上限（仅普通用户）**：分别设置下载与上传上限（`0`为不限速，Hysteria2走服务端原生硬限速，TUIC下载方向走Linux`tc`限速）。
     - **分配专属IP（仅普通用户）**：多IP服务器可按用户勾选专属IP节点并绑定独立出站地址（修改后需让用户**刷新一次订阅**）。
   - **危险操作区（仅普通用户）**：支持**`重置订阅与密码`**（同时作废旧订阅链接与旧节点密码）、`停用 / 启用`与`删除`。

![新建用户与双订阅模式选择](images/Snipaste_2026-12-06_20-44-43.png)

### 4.2 直连规则配置与规则库导入

校园网免流环境中，校内网站、论文数据库或本机连接VPS的SSH需要走本地网络（`DIRECT`）而不绕海外服务器。本项目所有直连规则**完全由网页控制台与订阅生成器自托管**（已彻底移除早期外部`direct-whitelist`依赖；8条东北大学校园网IPv4网段与`tailscaled.exe`已自动内置进`校园免流`订阅）。

![「直连规则」与国内IPv6直连管理界面](images/SnowShot_2026-12-15_19-09-02.png)

**首次部署后推荐完成的4步操作**：

1. **按需开启左侧6大内置规则分组**：
   - **中文论文库（`cn_papers`）**：内置知网、万方、维普、超星、读秀、国家科技图书文献中心（**默认关闭**，校内查中文文献建议开启）。
   - **英文论文库（`en_papers`）**：内置IEEE、ScienceDirect、Elsevier、Springer、ACM、Nature、Wiley、Web of Science等20个学术库（**默认关闭**，有校园网权限建议开启）。
   - **教育网`edu.cn`（`campus_common`）**：一键直连所有`edu.cn`高校与科研院所域名（**默认关闭**，建议开启）。
   - **自定义直连网站（`custom`）**：默认开启，日常随手添加的直连域名放在此组。
   - **IP直连（`direct_ips`）**：**默认关闭**，支持单IPv4/IPv6地址与CIDR网段（自动附加`no-resolve`，禁止`0.0.0.0/0`和`::/0`）。输入框下方提供**「＋ 本机IPv6」**快捷按钮，一键即可将当前VPS公网IPv6加入直连，放行SSH/SFTP与`/admin`后台。
   - **国内IPv6直连（`cn_ipv6`）**：**默认关闭**，内置18条经教育网实测具备AAAA记录的高稳国内站。仅在`校园免流`模式且存在生效域名时，按需注入强制纯IPv6直连出站`🆓 纯IPv6直连`与`6️⃣ 国内IPv6直连`切换组（零校园网IPv4扣费风险；`科学上网`模式不注入）。
   - **生效用户核对**：点击左侧「生效用户」，可为每个用户单独勾选启用哪些分组（实际下发取**「全局分组开关 ∩ 用户勾选」**的交集）。
2. **一键导入东北大学图书馆84条学术库规则（`neu-library-direct-rules.csv`）**：
   - 下载仓库根目录附带的[neu-library-direct-rules.csv](neu-library-direct-rules.csv)，在「直连规则」页点击右上角**`导入规则`**选择该文件（默认增量合并去重，勾选「覆盖现有新增规则」可整机恢复）。
   - 自编CSV表头格式如下（`group`兼容中文组名与英文ID，域名组支持贴完整URL自动提取根域名）：
     ```csv
     group,domain,label,enabled
     中文论文库,https://www.cnki.net,中国知网,1
     英文论文库,https://ieeexplore.ieee.org/document/1,IEEE,1
     教育网 edu.cn,https://lib.neu.edu.cn,东北大学校园网,1
     自定义直连网站,example.org,示例网站,1
     IP直连,2607:f130:0:14d::1/128,VPS本机SSH直连,1
     ```
3. **日常手动添加单个直连网站或IP**：复制浏览器完整网址（如`https://bb.neu.edu.cn/webapps/login/`）粘贴添加，系统自动提取根域名（`neu.edu.cn`）覆盖全站子域；IP直连组直接填IP/CIDR或点「＋ 本机IPv6」。
4. **连通性测速与客户端同步**：点击左侧「全局连通性」卡片的**`全部检测`**，后端会并发探测前4组双栈443/80端口与`cn_ipv6`纯IPv6 AAAA连通性。**每次修改或导入保存后，通知客户端在Clash里点一次「刷新订阅」即可生效**（单台电脑个性规则可在Clash Verge Rev「编辑规则 -> 前置规则」配置）。

![直连规则「全局连通性」一键检测结果](images/Snipaste_2026-12-06_20-43-45.png)

### 4.3 账单与设置（含夜间免费时段直连与QoS分级）

![「账单与设置」周期与超额自动停用配置](images/Snipaste_2026-12-06_20-43-27.png)

- **服务器月流量上限（TB）**：所有不限额用户与管理员订阅共同展示的总流量上限（默认`4 TB`）。
- **每月账单重置日（`1–31`，北京时间UTC+8）**：适配不同VPS商家账单日，修改账单日不会误清本月已用流量。
- **超额自动停用开关**：关闭仅标红提示；开启后普通用户达限额由内置后台采集线程（每30s采样、每180s落盘并检查策略）自动停用，次月重置或管理员调高额度后自动恢复。
- **夜间校园网免费时段直连（默认关闭，支持自定义时间段）**：
  - 针对夜间校园网免费政策（默认`00:00–05:00`，支持跨午夜自定义），开启后对所有`校园免流`用户生效。
  - 生效时段内国内网站/App及PC端QQ/微信自动走本地`DIRECT`直连，外网自动放开IPv4+IPv6双栈测速择优。
  - 服务端内置**延后1分钟开启、提前3分钟切回纯IPv6免流**的安全缓冲（如`00:00–05:00`实际于`00:01–04:57`生效），客户端每60秒自动无感同步，无需每天手动刷新。
- **QoS流量分级保障（默认开启）**：
  - 基于Linux内核`tc`（`HTB + prio 0/1/2 + fq_codel`）对Hysteria2与TUIC出站流量统一整形；填写VPS实际峰值出口带宽并选择高峰并发权重后，闲时所有人均可跑满总带宽，拥堵时严格按`管理员 > 高级 > 普通`优先发包。

---

## 五、客户端使用教程（Windows / 安卓 / 鸿蒙高版本）

### 客户端软件下载汇总


| 适用系统                   | 软件名称                          | 官方开源地址 / 下载出处                                                                                 | 说明                                                 |
| :--------------------------- | :---------------------------------- | :-------------------------------------------------------------------------------------------------------- | :----------------------------------------------------- |
| **Windows**                | **Clash Verge Rev**               | [clash-verge-rev/clash-verge-rev Releases](https://github.com/clash-verge-rev/clash-verge-rev/releases) | 下载`.exe`或`.msi`安装包（主流电脑选`x64`）          |
| **安卓 / 鸿蒙4.x及以下**   | **Clash Meta for Android**        | [MetaCubeX/ClashMetaForAndroid Releases](https://github.com/MetaCubeX/ClashMetaForAndroid/releases)     | 常见手机下载`arm64-v8a`版本`.apk`                    |
| **鸿蒙5.0+（电脑端工具）** | **hap-installer（鸿蒙安装助手）** | [amw1933/hap-installer Releases](https://github.com/amw1933/hap-installer/releases)                     | 运行在Windows电脑上，用于签名并推送安装`.hap`到手机  |
| **鸿蒙5.0+（手机端代理）** | **TunBox**                        | [xiaoli8571/TunBox Releases](https://github.com/xiaoli8571/TunBox/releases)                             | 基于Mihomo内核的纯血鸿蒙原生代理客户端（`.hap`格式） |

> **下载提示**：
>
> - 以上链接均为各客户端官方GitHub Releases地址，下载前请确认出处安全；
> - 后续本仓库[Releases页面](https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/releases)也会同步提供打包好的各端安装包并标明出处，方便网络环境不方便直接获取。

---

### 5.1 Windows端（Clash Verge Rev）

#### 1. 安装与导入订阅

1. 下载并安装**Clash Verge Rev**。
2. 左侧进入**「订阅（Profiles）」**，粘贴从管理网页复制的完整订阅链接（形如`http://<服务器IP>:<端口>/user/<64位令牌>/clash-campus-free`），点击**导入**并点击选中该配置使其高亮激活。

![Clash Verge Rev导入订阅](images/image-20260814000523676.png)

#### 2. 开启系统代理与虚拟网卡（TUN）模式

- 打开**系统代理**即可让浏览器等常见软件走免流。
- 如果需要让**Steam、WeGame、微软商店、终端或游戏**也走免流，请同时开启**虚拟网卡（TUN）模式**（首次开启需点击旁边的扳手图标安装服务模式）。

![开启系统代理](images/image-20260909153919958.png)

![开启虚拟网卡TUN模式](images/image-20260909155631993.png)

#### 3. 代理组选择建议

进入左侧**「代理（Proxies）」**页面：

1. **主代理组**（已移除旧版占位分组，用量与到期时间在订阅卡片顶部查看）：
   - **校园免流模式（订阅名`校园免流`）**：`🆓 免流节点`排在首位，建议保持默认**`♻️ 自动选择`**（自动测速延迟最低的IPv6节点），也可切到**`🚀 节点选择`**手动指定某一条Hysteria2/TUIC节点。
   - **科学上网模式（订阅名`科学上网`）**：`🚀 节点选择`排在首位（默认跟随`♻️ 自动选择`自动选最快全栈节点，也可手动切换或选`DIRECT`）。
2. **`💬 QQ/微信分流`**（仅校园免流模式出现）：默认走`🆓 免流节点`防止扣校园网IPv4流量；如遇特定场景需要直连，可直接在此代理组一键切为`DIRECT`。
3. **`🛑 全球拦截`**：广告/追踪拦截组，建议保持`REJECT`，若个别网站误杀可临时切为`DIRECT`。

![自动选择代理组](images/image-20260909160223056.png)

![免流节点代理组](images/image-20260909160409217.png)

#### 4. 添加本地「前置规则」（刷新订阅永不丢失）与刷新对照表

> 新版Clash Verge Rev（v1.7+及v2.x）请在**「订阅（Profiles）」**页面**右键**当前订阅卡片 → **「编辑规则（Edit Rules）」** → 上方选**「前置规则（Prepend）」**按需添加：


| 常见手动配置场景                                           | 规则类型        | 规则内容填写示例                                      | 代理策略 | 附加选项             |
| :----------------------------------------------------------- | :---------------- | :------------------------------------------------------ | :--------- | :--------------------- |
| **本服务器SSH/SFTP与`/admin`后台走原生IPv6直连（防断连）** | `IP-CIDR6`      | `你的服务器IPv6地址/128`（如`2607:f130:xxxx::1/128`） | `DIRECT` | **勾选`no-resolve`** |
| **放行某款本地专用软件直连（按精确路径，防重名误伤）**     | `PROCESS-PATH`  | `D:\Tools\App\app.exe`                                | `DIRECT` | 无需勾选             |
| **放行某款独立进程名软件直连（进程名唯一时使用）**         | `PROCESS-NAME`  | `obs64.exe`                                           | `DIRECT` | 无需勾选             |
| **仅本机临时放行某个校内/特定域名直连**                    | `DOMAIN-SUFFIX` | `internal.neu.edu.cn`                                 | `DIRECT` | 无需勾选             |

> **避坑提示**：在校园网计费时段（白天），**请勿将会访问公网IPv4的普通软件直接设为`DIRECT`**，否则该软件发出的公网IPv4流量会直接由校园网计费网关扣费；仅纯IPv6目标（`IP-CIDR6`）或校内免流网段/白名单站点可安全全天`DIRECT`。

**服务端修改后客户端是否需要手动「刷新订阅」对照表**：


| 你在服务端或网页后台做的操作                          | 客户端是否需要手动点「刷新订阅」 | 说明                                                    |
| :------------------------------------------------------ | :--------------------------------- | :-------------------------------------------------------- |
| 网页修改/导入**「直连规则」**域名、IP或`国内IPv6直连` | **需要点一次刷新**               | 规则内联在主订阅YAML中，刷新后立即生效                  |
| 首次将服务器升级到支持**「夜间免费直连」**的版本      | **需要点一次刷新**               | 拉取一次含`night-cn-direct`与`?pool=auto`动态池的新结构 |
| 已拉取新结构后，每天到点自动切入/切回免费时段         | **无需手动刷新**                 | 客户端每60秒自动同步动态规则与双栈节点池                |
| 网页**开启/关闭夜间免费直连**或**修改免费起止时间**   | **无需手动刷新**                 | 60秒内所有在线免流客户端自动跟随新设置                  |
| 在用户管理抽屉切换**`校园免流` / `科学上网`**模式     | **需要点一次刷新**               | 切换分组结构；若想让卡片名称也同步改名，需删旧重导      |
| 修改用户的**分配专属IP**或**Hysteria2限速展示值**     | **需要点一次刷新**               | 更新本地节点列表；服务端限速与出站绑定本身即时生效      |
| 执行**`重置订阅与密码`**                              | **必须重新导入新链接**           | 旧订阅链接与旧节点密码已同时作废                        |

---

### 5.2 安卓端（Clash Meta for Android，含鸿蒙4.x及以下）

> **适用范围**：所有Android手机，以及仍兼容APK安装包的**鸿蒙4.x及以下**机型。

1. **安装与导入订阅**（按图中红框1–6顺序操作）：
   - 在手机安装**Clash Meta for Android**（导入订阅时若手机本身开着其他代理，请先关闭后再导入）。
   - 打开App首页点击**「配置」**（①）→ 点右上角**`+`**（②）→ 选择**「从URL导入」**（③）。
   - 在URL栏粘贴你的完整订阅地址（④，建议顺便配置自动更新）→ 点右上角**保存图标**（⑤）。
   - 点击选中刚导入的配置，返回首页点击顶部**「已停止 / 点此启动」**大开关（⑥）并允许创建本地VPN。

![安卓端导入订阅与启动步骤](images/SnowShot_2026-12-15_19-25-16.png)

2. **开启IPv6代理开关（校园网免流必做）**：
   - 在App首页点下方**「设置」** → 进入**「网络」**（①）。
   - 向下找到并开启**`允许 Ipv6`**（②，副标题为“通过VpnService代理Ipv6流量”）；若未开启此项，校园网下IPv6流量无法被接管，极易误走IPv4扣费。

![安卓端设置网络开启允许IPv6](images/SnowShot_2026-12-15_19-26-50.png)

3. **代理组选择与防扣费检查**（进入**「代理」**页）：

   - **主代理组**（用量与到期时间在配置卡片顶部查看）：
     - **校园免流模式（订阅名`校园免流`）**：`🆓 免流节点`排在首位，保持默认**`♻️ 自动选择`**（自动选延迟最低的IPv6节点），也可进入`🚀 节点选择`手动指定带IPv6地址的节点。**切勿误选纯IPv4节点**，否则会扣除校园网流量。
     - **科学上网模式（订阅名`科学上网`）**：`🚀 节点选择`排在首位，默认跟随`♻️ 自动选择`自动测速全栈节点即可。
   - **`💬 QQ/微信分流`**（仅校园免流模式出现）：白天默认走`🆓 免流节点`防扣费；非校园网或需直连时可切`DIRECT`。
   - **`🛑 全球拦截`**：保持`REJECT`即可。

---

### 5.3 鸿蒙高版本（HarmonyOS 5.0 / NEXT及以上）

> **适用范围**：**HarmonyOS 5.0 / HarmonyOS NEXT及以上**纯血鸿蒙设备（不再支持安卓APK，需用Windows电脑通过`hap-installer`给移动端安装hap文件）。

1. **手机端开启开发者模式与USB调试**：

   - 打开手机**设置** → **关于手机**，连续点击**版本号**`7`次，直到提示“您已处于开发者模式”。
   - 返回**设置** → **系统和更新** → **开发人员选项**，开启**USB调试**（若系统有「仅充电模式下允许ADB/HDC调试」或「USB调试（安全设置）」也一并开启）。
   - 用数据线将手机连接Windows电脑，手机弹窗选择**「传输文件」**并点击**「允许USB调试」**（建议勾选“始终允许从这台计算机调试”）。
2. **电脑使用`hap-installer`给手机安装`hapinstaller`（可选，装好后以后在手机端就能给`.hap`文件签名）和`TunBox`**（按图中红框1–4顺序操作）：

   - 在电脑解压下载好的`hap-installer`压缩包，双击运行**`鸿蒙安装助手.exe`**（Win10/Win11需具备Edge WebView2运行时，系统通常已内置）。
   - 点击右上角**「连接检测」**（①），确认设备连接区已识别到你的手机。
   - 点击**「华为账号登录」**（②），登录你的华为账号（用于工具自动向华为申请当前设备的临时调试签名Profile；建议使用普通测试账号）。
   - 将下载好的**手机端`hapinstaller`安装包（`.hap`）**和**`TunBox`安装包（`.hap`）**分别拖入窗口或点击**`浏览...`**选择（③），然后点击**`① 签名并安装`**（④），等待工具自动重签名并推送到手机桌面。
   - **提示**：手机端`hapinstaller`装好后，以后更新`TunBox`等`.hap`安装包时可直接在手机端完成安装，无需每次连电脑。

![鸿蒙HAP安装助手签名并安装步骤](images/SnowShot_2026-12-15_19-33-14.png)

3. **在`TunBox`中导入订阅、开启IPv6双栈并启动**（按图中红框1–3顺序操作）：
   - 在手机桌面打开**TunBox**（导入前若开着其他VPN请先关闭）。
   - 在`主页`右侧`订阅`卡片点击右上角**`+`**（①）。
   - 在`添加订阅`弹窗保持`URL`标签，填写`订阅名称（可选）`与完整订阅链接（②，形如`http://<服务器IP>:<端口>/user/<64位令牌>/clash-campus-free`），**务必确认下方`允许明文 HTTP 订阅`开关处于开启状态**，然后点**`添加`**并选中该订阅。
   - 点击底部导航进入**`设置`**页，在`网络与数据`中**开启`IPv6 双栈`**（③，“开启后接管IPv6流量”，校园网免流必开），同时建议在右侧`外观与交互`开启`悬浮启动按钮`，最后点击底部电源按钮（箭头所指）启动代理并授予VPN权限。

![TunBox导入订阅与开启IPv6双栈设置](images/SnowShot_2026-12-15_19-38-52.png)
4. **代理组选择与防扣费检查**（`TunBox`基于Mihomo内核，分组逻辑与安卓端一致）：

- **主代理组**（用量与到期时间在订阅卡片显示）：
  - **校园免流模式（订阅名`校园免流`）**：`🆓 免流节点`排在首位，保持默认**`♻️ 自动选择`**（自动择优IPv6节点），或手动指定带IPv6地址的节点，避免连到IPv4节点扣校园网流量。
  - **科学上网模式（订阅名`科学上网`）**：`🚀 节点选择`排在首位，默认跟随`♻️ 自动选择`全栈测速即可。
- **`💬 QQ/微信分流`**（仅校园免流模式出现）：白天默认走`🆓 免流节点`防扣费；开启了服务端「夜间免费时段直连」且处于免费时段时会自动直连。
- **`🛑 全球拦截`**：保持`REJECT`。

---

## 六、进阶运维与命令行速查

### 6.1 校园网日常运维必做：SSH改走原生IPv6直连（防断连）

电脑开启Clash免流（尤其是开启了TUN虚拟网卡模式）后，如果SSH连接仍填着服务器的**IPv4地址**，SSH流量本身会被Clash塞进这台服务器自己的`sing-box`代理隧道里——一旦你在SSH终端执行重启`sing-box`或重渲染配置的命令，代理瞬间重启就会把你正在操作的SSH会话直接掐断。

按下面步骤改好后，SSH与SFTP传文件直接走校园网免费原生IPv6通道，不扣校园网IPv4流量，哪怕手动停止`sing-box`也绝不会断SSH：

1. **修改FinalShell（或其他SSH工具）主机为服务器IPv6**：
   - 在FinalShell连接管理器右键该服务器 → **「编辑」** → 将**「主机」**改为服务器的**纯IPv6地址**（例如`2607:f130:xxxx::xxxx`）。
   - **注意**：FinalShell输入框直接填裸IPv6地址，**切勿加中括号`[]`**（浏览器地址栏才需要加`[]`）。首次换地址连接弹出密钥指纹确认时点「接受并保存」。
2. **对服务器IPv6放行直连**（开启TUN模式时必配）：
   - **方式A（推荐，全服统一下发）**：进入网页控制台**「直连规则 -> IP直连」**，点击输入框下方的**「＋ 本机IPv6」**快捷按钮一键填入服务器公网IPv6，并打开左侧「IP直连」整组开关；随后在Clash点一次「刷新订阅」。
   - **方式B（单台电脑本地前置规则）**：FinalShell底层为Java，实际发起连接常为`javaw.exe`（在Clash里只放行`finalshell.exe`容易漏匹配，放行`javaw.exe`又会导致其他Java软件偷跑IPv4）。可在Clash Verge Rev订阅卡片右键「编辑规则」→「前置规则」添加`IP-CIDR6,<你的服务器IPv6>/128,DIRECT,no-resolve`。
3. **1秒验证是否已走校园网IPv6直连**：在SSH终端执行`echo $SSH_CONNECTION`，只要第一段是以**`2001:da8:`开头的教育网原生IPv6地址**，即代表当前SSH已100%走校园网免费IPv6纯直连。

### 6.2 备份、卸载与迁移/重装说明

重构后的架构面向**纯新装VPS**，已移除旧版单脚本`sing-box.sh`与`--UPGRADE`原地迁移逻辑；旧版服务器如需切换至新版，建议先备份`/etc/sing-box`后在全新系统重新部署，或留存备份后卸载清理再安装：

1. **备份全部配置、用户数据库与证书**：

   ```bash
   systemctl stop sb-user-web.service
   /usr/bin/sb-user collect || true
   tar -czf /root/sing-box-backup-$(date +%F-%H%M).tar.gz /etc/sing-box
   systemctl start sb-user-web.service
   ```

2. **彻底卸载当前面板（如重装或更换环境）**：

   ```bash
   # 在仓库目录或解压后的install.sh目录执行（交互确认是否删除/etc/sing-box）
   bash install.sh --uninstall

   # 无交互全量卸载并清除/etc/sing-box（操作前务必先执行上面的tar备份）
   bash install.sh --uninstall --yes
   ```

   卸载流程会依次停用`sb-user-web.service`、`sing-box.service`、`sb-user-nginx.service`，执行`sb-user cleanup`清除`SB_USER_ALLOW`/`SBU_IN`/`SBU_OUT`/`SBU_TC`防火墙与`tc`规则，移除`/usr/bin/sb-user`、`/usr/local/bin/sb`、systemd unit及`/etc/sysctl.d/99-neu-bbr.conf`。

3. **验证服务状态**：

   ```bash
   systemctl status sing-box sb-user-web.service sb-user-nginx.service --no-pager
   nginx -t -c /etc/sing-box/nginx.conf
   sb-user list
   ```

### 6.3 仅更新控制台与管理器（5秒不断线热更新）

日常仅更新`sb-user.py`、`panel/`与`web/`（未改动`sing-box`底层端口结构）时，使用`sb-user.py collect`替代`render`：**仅重新生成订阅文件，不重启`sing-box`内核**，代理连接与SSH全程不断连。**严禁运行`pkill -f "sb-user"`**（会连带误杀当前SSH会话）。

```bash
# 1. 下载最新代码包（可把main换成精确commit号或Release标签）并同步到/etc/sing-box
tmp_dir="$(mktemp -d)" \
  && curl -fsSL https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/archive/refs/heads/main.tar.gz \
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
  && rm -rf "${tmp_dir}"

# 2. 校验独立Nginx配置，重启Web服务并在不重启sing-box的前提下刷新全部订阅文件
nginx -t -c /etc/sing-box/nginx.conf \
  && systemctl restart sb-user-web.service \
  && systemctl reload-or-restart sb-user-nginx.service \
  && /etc/sing-box/sb-user.py collect \
  && systemctl is-active sing-box sb-user-web.service sb-user-nginx.service
```

终端末尾输出三行`active`即代表更新完成。

### 6.4 `sb-user`命令行速查表


| 命令                               | 说明                                                                       |
| :----------------------------------- | :--------------------------------------------------------------------------- |
| `sb-user list`                     | 列出所有用户、状态、端口与上传/下载/已用流量                               |
| `sb-user show <用户名>`            | 查看该用户的密码、TUIC UUID、订阅链接（管理员含网页链接）                  |
| `sb-user add <用户名> <GB>`        | 新建用户（`0`表示不限量；首个用户自动成为管理员）                          |
| `sb-user quota <用户名> <GB>`      | 修改用户月流量限额（若原本超额停用且新额度足够会自动恢复）                 |
| `sb-user reset <用户名>`           | 清零该用户当前周期的上传/下载累计流量                                      |
| `sb-user enable <用户名>`          | 手动启用用户                                                               |
| `sb-user disable <用户名>`         | 手动停用用户（并立即关闭其入站端口）                                       |
| `sb-user rotate-token <用户名>`    | 单独轮换订阅令牌（旧订阅URL立即失效）                                      |
| `sb-user rotate-password <用户名>` | 单独轮换Hysteria2/TUIC密码（旧节点立即断开）                               |
| `sb-user delete <用户名> --yes`    | 删除用户并回收端口（保留`daily_usage`全服历史统计）                        |
| `sb-user login-url`                | 生成5分钟有效的一次性管理员网页登录链接（换取30天免密Cookie）              |
| `sb-user collect`                  | 采集流量并仅刷新所有用户订阅文件（**不重启`sing-box`**，适合不断线热更新） |
| `sb-user render`                   | 重新生成全部用户入站配置、订阅文件与防火墙规则并重载`sing-box`             |

---

## 七、常见问题排查（FAQ）

**Q1：导入订阅后显示「没有可用节点」或节点全部超时？**

- 先在本地电脑运行`ping -6 -n 10 <服务器IPv6>`确认IPv6通畅。
- 在服务器执行`systemctl status sing-box --no-pager`确认内核处于`active (running)`。
- 检查VPS商家安全组/防火墙是否放行了UDP`30000-49999`端口段（脚本会自动配置系统防火墙，但部分云厂商还有外层安全组）。

**Q2：校园网免流时发现扣了校园网流量？**

- 打开管理网页「总览与用户」，查看该用户卡片上的**协议栈胶囊**：如果显示橙色`IPv4`或蓝色`双栈 v4+v6`，说明客户端连到了IPv4节点。
- 检查该用户的订阅模式是否为**`校园免流`**，并在客户端「代理」页确认`🆓 免流节点`选的是`♻️ 自动选择`或带IPv6地址的节点：Windows端需开启TUN模式，安卓端需确认`设置 → 网络 → 允许 Ipv6`已开启，鸿蒙`TunBox`端需确认`设置 → 网络与数据 → IPv6 双栈`已开启。

**Q3：访问订阅返回`403`或管理网页提示未登录 / 打不开？**

- 订阅`403`常见原因：链接里的64位令牌拼写不全，或用户已因手动/超额/到期被停用。
- 管理网页提示「管理控制台未登录」：当前浏览器尚未授权或30天会话已过期，在VPS终端执行`sb-user login-url`点一下新链接即可重新授权30天。
- 浏览器连不上端口：在VPS检查`systemctl status sb-user-web.service sb-user-nginx.service --no-pager`（若停掉了分别运行`systemctl start sb-user-web.service sb-user-nginx.service`）与`nginx -t -c /etc/sing-box/nginx.conf`。

**Q4：修改了「直连规则」，客户端什么时候生效？**

- 保存后后端会立即把最新直连规则直接内联写入各用户的订阅配置文件，客户端自动更新订阅或手动点击「刷新订阅」后立即生效，无需重新导入订阅链接。

**Q5：用户超额或到期被自动停用后如何恢复？**

- 打开管理网页 → 点击该用户**`管理`**抽屉：调高流量限额或延长到期日期并点击保存，系统会**自动恢复启用**并立即生效；也可在账单周期重置后由系统自动恢复超额停用的用户。

**Q6：出现`sb-user: command not found`？**

- 说明`install.sh`安装过程在中途被中断，尚未执行到`install_cli_commands`建立`/usr/bin/sb-user -> /etc/sing-box/sb-user.py`软链接。检查`/etc/sing-box/sb-user.py`是否存在，或按[3.1节](#31-全新vps一键安装installsh)重新执行`bash install.sh`直到输出安装成功提示。

**Q7：为什么在SSH终端运行`sb-user render`或更新命令时，SSH连接会突然断开？**

- **原因**：电脑开着Clash（尤其是TUN模式）且SSH软件填的是服务器**IPv4地址**，导致SSH连接本身走了这台服务器的`sing-box`代理；当`sb-user render`重载`sing-box`时就会顺带切断代理隧道里的SSH会话。
- **解决办法**：按[6.1节](#61-校园网日常运维必做ssh改走原生ipv6直连防断连)把SSH主机改为**服务器纯IPv6地址**（不加`[]`）并放行`IP-CIDR6`直连；日常仅更新`sb-user.py`/`panel/`/`web/`时，按[6.3节](#63-仅更新控制台与管理器5秒不断线热更新)用`sb-user collect`代替`render`。

**Q8：开启「夜间校园网免费时段直连」后需要每天手动刷新订阅吗？有哪些注意事项？**

- **无需每天手动刷新**：仅在服务器首次升级后让客户端点一次「刷新订阅」拉取新版动态池结构即可；之后客户端每60秒无感同步，每天到点自动切国内`DIRECT`直连+外网双栈择优，计费恢复前3分钟（默认`04:57`）自动退回纯IPv6免流。
- **跨点大文件下载注意**：Mihomo（Clash）内核在动态规则切换时不会强行掐断**已建立**的TCP/UDP连接——请勿跨`05:00`计费恢复时刻挂单连接大文件直连下载。

---

## 八、联系方式与协助

如果懒得自己折腾服务器选购、IPv6调试与部署脚本，或者在安装升级过程中遇到无法解决的问题，欢迎直接通过以下方式联系沟通协助：

- **邮箱联系**：`2650229438@qq.com`（来信可简述你的需求、校园网环境或具体问题，看到后会尽快回复）
- **GitHub Issues**：遇到Bug或有新功能建议，欢迎直接在[Issues页面](https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/issues)提单交流。

---

## 免责声明与开源协议

- **免责声明**：本项目仅供网络技术学习与校园网IPv6双栈环境研究使用，请严格遵守服务器所在地与使用者所在国家及校园网的相关法律法规，作者与维护者不对任何违规或商业用途负责。
- **开源协议**：本项目依据**GNU General Public License v3.0**许可开源（详见[LICENSE](LICENSE)）。任何复制、修改、分发或衍生作品必须保留原有版权与修改声明、附带许可证文本，并以相同的GPL-3.0协议开源。
- **上游致谢**：感谢[SkYFly2233/NEU-campus-free](https://github.com/SkYFly2233/NEU-campus-free)与[fscarmen/sing-box](https://github.com/fscarmen/sing-box)提供的优秀基础架构，完整归属与更新日志见[NOTICE](NOTICE)与[CHANGELOG.md](CHANGELOG.md)。
