# NEU-campus-free 控制台可视化升级交接计划（已审查定稿）

> 目标仓库：`d:\Agents\Google\免流\NEU-campus-free-main`  
> 目标服务器：KVM VPS（2 vCPU / 1 GB RAM / 30 GB Disk / 4096 GB 月流量，线上已有运行中实例，需支持**原地无痛升级**）  
> 状态：已完成源码级可行性审查与细节对齐，尚未修改代码；可直接按本计划分阶段开发与验证。

---

## 一、核心约束（不可违背）

1. **零第三方依赖**：
   * 后端（`sb-user.py`）仅使用 Python 3 标准库，不引入 `pip` 第三方包。
   * 前端（`admin-page.html`）保持单文件原生 HTML/CSS/JS，30 天柱状图与 60 秒实时波形全部用纯原生 SVG/JS 自绘，**不引入任何外部 CDN**。
2. **电脑端优先 + 现代化浅色控制台（思路 B 定稿）**：
   * 专注桌面宽屏管理界面（普通用户仅在 Clash Verge 查看订阅，本网页只面向管理员）。
   * 默认**浅色暖白墨黑风**（画布 `#F6F6F3`、纯白表面 `#FFFFFF`、细边框 `#E4E4E0`、深墨黑主按钮 `#18181B`、克制深松绿强调色 `#0F766E`），右上角提供深/浅色手动切换按钮。
   * 采用**顶部居中悬浮胶囊导航**切换 3 个分区：`总览与用户`、`直连规则`、`账单与设置`。
   * `总览与用户`：顶部采用**2×2 等宽等高四宫格概览**（左上：全服实时网速 + 60 秒波形；右上：近 30 天每日流量柱状图 + 用户筛选；左下：服务器月流量进度条；右下：`sing-box` 运行时长 + CPU/内存/磁盘资源条）→ 下方用户区支持**精致卡片视图（默认）/ 表格视图一键切换**；卡片底部保持极简（仅留 `复制订阅` + `管理`，不在卡片上堆砌直连开关），点 `管理` 滑出右侧抽屉集中编辑备注/额度/到期日/订阅模式，普通用户还提供`重置订阅与密码`、`停用`、`删除`（管理员不显示到期日期和危险操作）。
   * 视觉参考样稿：[preview-b-cards.html](file:///d:/Agents/Google/%E5%85%8D%E6%B5%81/tmp/ui-previews/preview-b-cards.html)。
3. **鉴权方式不变**：继续沿用现有 64 位管理员令牌 URL（`/user/<64位令牌>/page`）免密直入，不拆分令牌、不加额外登录页。
4. **单脚本嵌包强一致**：`sing-box.sh` 内通过 base64 嵌入了 `sb-user.py` 与 `admin-page.html`（且 `test_sb_user.py` 会校验二者字节一致）。**每次修改 `sb-user.py` 或 `admin-page.html` 后，必须同步更新 `sing-box.sh` 中对应的 base64 块及 Nginx 路由配置。**
5. **平滑迁移与原地升级兼容**：
   * SQLite 数据库升级（新增列、新增表、新增 `meta` 键）必须在 `connect()` 中自动兼容旧库，不破坏已有用户数据和流量记录。
   * `render_subscriptions()` 必须自动兼容线上已有的旧版 `/etc/sing-box/subscribe/clash-campus-free` 模板（缺少 `custom-direct` 时渲染阶段自动注入），不要求用户重新跑完整安装脚本。
6. **统一北京时间（UTC+8）口径**：账单重置日、用户到期日、30 天历史流量统计均统一按固定 UTC+8（`dt.timezone(dt.timedelta(hours=8))`）计算。
7. **2 vCPU / 1 GB RAM 性能与锁保护**：
   * 实时网速轮询（`GET api/users`，1 秒）**严禁**执行 `systemctl` 监控和 `apply_runtime()` / `sing-box reload`，且在无流量增量（`delta_up == 0 and delta_down == 0`）时跳过 SQLite `UPDATE` 与 `daily_usage` 写盘。
   * 服务器健康监控拆成独立接口 `GET api/system`，前端每 5 秒轮询一次。
   * 账单周期切换、超额/到期自动停用及 `apply_runtime()` 统一由 30 秒定时器 `sb-user-collect.timer`（`sb-user collect`）或管理员显式写操作触发。

---

## 二、涉及文件清单

| 文件 | 作用与改动点 |
| :--- | :--- |
| `sb-user.py` | SQLite 表结构升级、UTC+8 账单日与自动停用逻辑、用户备注/到期、无增量跳过写盘、`do_PUT` 注册与 `max_body_bytes = 65536`、独立 `GET api/system` 监控接口、旧模板自动注入 `custom-direct`、自托管直连规则集 `/user/<token>/direct-rules`、30 天按日流量汇总与 `GET api/history` |
| `admin-page.html` | 桌面端控制台升级：顶部系统监控条（5 秒轮询）、账单日与自动停用开关、用户备注/到期、一键复制订阅、普通用户重置订阅与密码、论文/校园直连规则左右分栏、30 天 SVG 柱状图 |
| `sing-box.sh` | 同步更新 Nginx `location` 正则（放行 `direct-rules`）与 `client_max_body_size 64k`、`clash-campus-free` 模板接入自定义 `rule-provider: custom-direct`、同步更新 `sb-user.py` 与 `admin-page.html` 的 base64 嵌包 |
| `test_sb_user.py` | 补齐所有新表、旧库迁移、UTC+8 账单日不误清保护、到期/超额自动停用与恢复、旧模板自动注入 `custom-direct`、`PUT api/direct-rules`、按用户直连开关、30 天统计及 `sing-box.sh` 嵌包一致性的单元测试 |

---

## 三、分阶段实施细节

### 第一阶段：配额规则与用户管理补齐

#### 1. 自定义账单日 + 超额自动停用开关 + 到期管理
* **SQLite `meta` 新增配置键**：
  * `billing_reset_day`：整数字符串 `1`–`31`（默认 `"1"`，按 UTC+8 账单周期计算；遇 2 月或小月自动按当月最后一天处理）。
  * `auto_disable_over_quota`：`"0"` / `"1"`（默认 `"0"`，即默认仅标红提示）。
* **SQLite `users` 新增列**：
  * `disabled_reason TEXT NOT NULL DEFAULT ''`：区分停用原因，取值 `''`（正常）、`'manual'`（手动停用）、`'quota'`（超额自动停用）、`'expired'`（到期自动停用）。
  * `note TEXT NOT NULL DEFAULT ''`：用户备注（如舍友姓名，限制长度 <= 64）。
  * `expires_at TEXT NOT NULL DEFAULT ''`：到期日期（`YYYY-MM-DD` 或空字符串表示永不过期；**包含当天**，即北京时间 `today_cn > expires_at` 才判定已过期）。
  * `sub_mode TEXT NOT NULL DEFAULT 'campus' CHECK (sub_mode IN ('campus', 'normal'))`：用户订阅模式：
    * `'campus'`（**校园免流**，默认）：沿用 `clash-campus-free` 规则（自动选择仅测 IPv6 节点 + 除白名单与论文直连外全局走节点），并自动注入 **`💬 QQ/微信分流`** 代理组（`proxies: ['🆓 免流节点', DIRECT]`，默认走免流节点防扣校园网 IPv4，用户可在 Clash Verge 代理页随时一键切 `DIRECT`）及顶部前置规则 `PROCESS-NAME,QQ.exe,💬 QQ/微信分流`、`PROCESS-NAME,Weixin.exe,💬 QQ/微信分流`。
    * `'normal'`（**非校园网免流**，正常翻墙分流）：同一订阅链接动态渲染为常规分流配置——`♻️ 自动选择` 包含 **IPv4 + IPv6 所有节点**（不强制 IPv6），不注入 `💬 QQ/微信分流`，分流规则使用 Mihomo 内置 **`GEOSITE,cn,DIRECT`** + **`GEOIP,CN,DIRECT`**（零外部规则下载依赖、秒生效），国内 App/网站直连不绕海外 VPS，国外流量走代理；同样支持 `custom-direct` 自定义直连规则。
* **防误清保护（修改账单日）**：
  * 管理员通过 `PATCH api/server-quota` 修改 `billing_reset_day` 时，同步把 `meta.traffic_cycle_month` 更新为新账单日对应的**当前周期标识**，**严禁**在修改账单日当刻把本月已用流量清零；新账单日从下一个周期切换时生效。
* **行为逻辑**：
  * `collect_usage(conn, *, render: bool = True, enforce_policy: bool = True)`：
    * 网页 1 秒轮询调用 `collect_usage(conn, render=False, enforce_policy=False)`：仅读取流量计数器增量；当某用户 `delta_up == 0 and delta_down == 0` 且计数器未重置时**跳过数据库写入**，不执行策略停用和 `sing-box reload`。
    * 30 秒定时器 `sb-user collect` 调用 `collect_usage(conn, render=True, enforce_policy=True)`，采样后依次执行：
      1. **账单周期切换**：周期变化时清零所有用户的月流量累计与计数器基线，并**仅自动恢复 `disabled_reason == 'quota'` 且未到期的普通用户**（绝不误恢复 `manual` 或 `expired` 用户）。
      2. **到期检查**：普通用户 `expires_at` 非空且 `today_cn > expires_at` 时，自动停用并标记 `disabled_reason = 'expired'`（管理员永不自动停用）。
      3. **超额检查**：若 `auto_disable_over_quota == "1"`，普通用户 `quota_bytes > 0` 且 `used >= quota_bytes` 时，自动停用并标记 `disabled_reason = 'quota'`（管理员永不自动停用）。
      4. 若上述步骤触发了任何用户启停变化，执行一次 `apply_runtime(conn)`（避免随后再重复调用 `render_subscriptions(conn)`）。
  * **管理员显式操作规则**：
    * 管理员手动停用记为 `disabled_reason = 'manual'`；手动启用清空 `disabled_reason`。
    * 调高用户额度或延长到期日后：若该用户原因为 `'quota'` 且新额度不再超额（且未过期），**自动恢复启用**并清空 `disabled_reason`；若原因为 `'expired'` 且新到期日未过期（且未超额），同样自动恢复启用，并触发 `apply_runtime(conn)` 立即生效。
* **新增/扩展 API**：
  * `PATCH api/server-quota`：扩展支持 `quota_tb`、`billing_reset_day`、`auto_disable_over_quota`。
  * `POST api/users`：扩展支持 `note`、`expires_at`、`sub_mode`。
  * `PATCH api/users/<username>/profile`（兼容保留旧 `/quota`）：修改 `quota_gb`、`note`、`expires_at`、`sub_mode`，必要时自动恢复停用用户并重渲染订阅（同一链接，用户刷新订阅立即切换模式）。
  * `POST api/users/<username>/reset-credentials`：仅限普通用户（管理员返回 403），在**同一 SQLite 事务内原子更新** `token`（订阅链接）与 `password`（Hysteria2/TUIC 节点密码），随后仅执行一次 `apply_runtime(conn)` 立即生效并返回新订阅地址（彻底踢掉外人，防止只换密码被自动拉取订阅绕过，或只换链接不断开已连节点）。
* **前端 UI**：
  * “设置月流量”弹窗改为“服务器配额与账单设置”：含月流量上限（TB）、每月账单重置日（1–31，UTC+8）、超额自动停用开关。
  * 用户表格展示备注（用户名下方小字）与到期日（剩余 <= 7 天标黄、已过期标红）以及停用原因标签（手动 / 超额 / 到期）。
  * 点击“复制订阅”直接一键复制订阅链接并弹 Toast 提示（不弹窗、不生成二维码，保持页面精简稳定）。
  * 管理抽屉中，普通用户提供单个“重置订阅与密码”按钮（二次确认后同时作废旧链接和旧密码，并自动提示复制新订阅地址）；管理员抽屉隐藏到期日期设置与重置/停用/删除操作区（后端同时保证管理员 `expires_at` 恒为空、永不过期）。

---

### 第二阶段：服务器监控与“直连规则”可视化

#### 1. 服务器健康状态条（顶部只读，独立 5 秒轮询）
* **后端接口**：新增独立接口 `GET api/system`（不合并进 1 秒轮询的 `GET api/users`，且无需抢写锁）：
  * `sing-box` 服务状态：`systemctl show -p ActiveState -p ActiveEnterTimestampMonotonic sing-box` 获取运行状态与运行时长，在 `DRY_RUN=1` 或非 systemd 环境下返回安全占位值。
  * CPU 使用率：读取 Linux `/proc/stat` 两次采样差值计算（内存缓存上次采样）。
  * 内存占用：读取 `/proc/meminfo`（`MemTotal`、`MemAvailable`）。
  * 磁盘占用：`shutil.disk_usage("/")`。
* **前端 UI**：在控制台顶部加一条紧凑的状态栏，每 5 秒轮询一次 `GET api/system`，展示 `sing-box` 运行状态/时长、CPU、内存、磁盘占用。

#### 2. 用户实时接入方式监测（IPv6 / IPv4 / 双栈 / 空闲，零额外开销）
* **实现原理**：复用 `read_counters()` 原本就要执行的 `iptables-save`（IPv4）与 `ip6tables-save`（IPv6），分别记录每个用户最近 60 秒窗口内的 IPv4 字节增量与 IPv6 字节增量（内存缓存，无需额外安装 `conntrack`、不增加子进程 fork）。
* **后端返回字段**（合并进 `GET api/users` 每个用户对象）：
  * `access_stack`：`"ipv6"` / `"ipv4"` / `"dual"` / `"idle"`（60 秒内仅有 IPv6 增量→`"ipv6"`；仅有 IPv4 增量→`"ipv4"`；两者均有→`"dual"`；均无增量→`"idle"`）。
  * `last_access_stack`：记录该用户最近一次活跃时的协议栈（供空闲态悬停提示）。
* **前端 UI 颜色标识（不标红，高对比度区分）**：
  * **`IPv6`**：翠绿胶囊（浅色模式 `#DCFCE7` / `#047857`）
  * **`IPv4`**：琥珀橙胶囊（浅色模式 `#FEF3C7` / `#B45309`）
  * **`双栈 v4+v6`**：钴蓝胶囊（浅色模式 `#DBEAFE` / `#1D4ED8`）
  * **`空闲`**：浅灰胶囊（悬停显示“超过 60 秒无流量 · 上次接入：IPv6/IPv4/双栈”）

#### 3. 论文库/校园网自定义直连规则（VPS 自托管 + 按用户开关）
* **设计原理**：
  * **保留**原仓库 `direct-whitelist`（GitHub 上的 QQ/微信/网盘/远程桌面等基础规则）不动。
  * **新增** VPS 自托管 `rule-provider`：`custom-direct`，URL 为 `{base_url}/user/{token}/direct-rules`，`path: ./ruleset/custom-direct.yaml`，`behavior: classical`、`format: yaml`、`interval: 300`（Clash 每 5 分钟自动热更新，无需重导订阅）。
  * 规则优先级放在 `rules:` 顶部（`RULE-SET,custom-direct,DIRECT` 紧邻 `direct-whitelist`，位于 `reject` 与 `MATCH` 之前）。
  * **旧模板原地兼容（幂等注入）**：`render_subscriptions()` 在渲染每个用户的 `clash-campus-free` 时，先检测是否已存在 `custom-direct:` / `💬 QQ/微信分流` 标记；若缺失则自动注入并填入 `{base_url}/user/{token}/direct-rules`，确保反复执行 `sb-user render` 绝不重复插入。
* **后端与 Nginx 同步更新**：
  * `sb-user.py`：`AdminWebHandler` 补注册 `do_PUT = _handle`，`max_body_bytes` 从 `4096` 放宽至 `65536`（64 KB），`route_re` 同步放行 `direct-rules`。
  * `sing-box.sh`：Nginx `location` 更新为：
    `location ~ "^/user/[a-f0-9]{64}/(clash-campus-free|proxies|direct-rules|page|api(?:/.*)?)$"`
    并将 `client_max_body_size` 从 `8k` 放宽至 `64k`。
* **SQLite 数据结构**：
  * `users` 新增列：`direct_rule_groups TEXT NOT NULL DEFAULT '["cn_papers","en_papers","campus_common","custom"]'`（JSON 数组，记录该用户勾选启用的直连分组 ID 列表；空数组 `[]` 表示该用户关闭所有自定义直连；旧库迁移若存在 `direct_rules_enabled == 0` 自动转为 `[]`）。
  * `meta` 新增配置键 `direct_rules_json`：**升级后 3 个论文/教育网内置分组默认关闭，`custom`（自定义直连网站）分组总开关默认开启**（空名单时不输出规则，添加网站即刻生效），结构如下：
    ```json
    {
      "enabled_groups": ["custom"],
      "disabled_domains": [],
      "custom_entries": [
        { "group": "cn_papers", "domain": "cqvip.example.cn", "label": "某中文数据库", "enabled": true },
        { "group": "custom", "domain": "lib.neu.edu.cn", "label": "东北大学图书馆", "enabled": true }
      ]
    }
    ```
    * 内置预设包（每个域名自带中文名称，供前端展示明细；可通过 `disabled_domains` 单独关闭内置包里的个别网站）：
      * `cn_papers`（中文论文库）：`cnki.net`（中国知网）、`wanfangdata.com.cn`（万方数据）、`cqvip.com`（维普期刊）、`chaoxing.com`（超星发现）、`duxiu.com`（读秀学术）、`nstl.gov.cn`（国家科技图书文献中心）
      * `en_papers`（英文论文库）：`ieee.org`、`sciencedirect.com`、`elsevier.com`、`springer.com`、`springerlink.com`、`webofscience.com`、`clarivate.com`、`acm.org`、`nature.com`、`wiley.com`、`tandfonline.com`、`mdpi.com`、`acs.org`、`aps.org`、`iop.org`、`oxfordjournals.org`、`oup.com`、`cambridge.org`、`sagepub.com`、`sciencedirectassets.com`
      * `campus_common`（教育网 `edu.cn`）：`edu.cn`（全国高校及科研院所域名）
    * `custom_entries`（支持归属到任意分组 `cn_papers` / `en_papers` / `campus_common` / `custom`）：仅支持域名/网址输入（支持粘贴完整 URL 如 `https://ieeexplore.ieee.org/document/123` + 可选中文备注名），前后端统一提取合法域名、转小写、校验格式并去重；每条支持单独开关（`enabled`）与删除，且归属到某预设分组时受该分组总开关控制；生效项统一生成 `DOMAIN-SUFFIX,<domain>`。
* **接口行为**：
  * `GET /user/<token>/direct-rules`：**只读 SQLite WAL、不抢全局 `process_lock()`**，实时校验用户令牌且用户处于启用状态；计算**全局 `enabled_groups` ∩ 该用户 `direct_rule_groups`**（取交集），合并生效分组内的内置网站（排除 `disabled_domains`）与 `custom_entries`，非空则返回 `payload:\n  - DOMAIN-SUFFIX,...\n`；若交集或规则为空，返回 `payload: []\n`。
  * `GET api/direct-rules` / `PUT api/direct-rules`：读取（同时下发内置预设包的名称/域名清单）和保存 `enabled_groups`、`disabled_domains`、`custom_entries`。
  * `PATCH api/users/<username>/direct-rules`：更新单个用户的 `direct_rule_groups` 分组数组（如 `{"groups": ["cn_papers", "en_papers"]}`）。
* **前端 UI（独立「直连规则」标签页，左右分栏）**：
  * 左侧分类栏：上方 4 个规则分组（`中文论文库`、`英文论文库`、`教育网 edu.cn`、`自定义直连网站`，各自带全局开关与生效计数），分割线下方第 5 项为**「生效用户」**（显示已配置人数）。
  * 右侧明细区：
    * 选中规则分组时：顶部提供“粘贴网址/域名 + 可选备注名 + 添加到此分组”快捷栏，以及**「导入文件」**（点击先弹出小巧导入窗口，内置 `.yaml/.yml`、`.csv`、`.json` 3 行格式示例、**「下载 CSV 模板」**按钮与**「选择文件导入」**，纯前端 `FileReader` 解析并增量合并去重导入当前分组，不覆盖原有网站）与**「导出备份」**（导出 JSON）按钮；下方展示该分组的内置网站与用户新增网站（新增项带“新增”角标和删除按钮，全部支持单独开关）。
    * 选中**「生效用户」**时：右侧列出全部用户，每个用户下方显示 4 个可点选的分组胶囊（`中文论文库`、`英文论文库`、`教育网 edu.cn`、`自定义直连网站`，全局关闭的分组自动显示虚线与「全局关」提示），单行支持「全选/清空」，顶部支持「全员全选 / 全员清空」。

---

### 第三阶段：最近 30 天历史流量柱状图

* **SQLite 新增表**：
  ```sql
  CREATE TABLE IF NOT EXISTS daily_usage (
      day TEXT NOT NULL,
      user_id INTEGER NOT NULL,
      upload_bytes INTEGER NOT NULL DEFAULT 0 CHECK (upload_bytes >= 0),
      download_bytes INTEGER NOT NULL DEFAULT 0 CHECK (download_bytes >= 0),
      PRIMARY KEY (day, user_id)
  );
  ```
* **采集与清理**：
  * `collect_usage()` 仅在 `delta_up > 0 or delta_down > 0` 时，同步 `INSERT ... ON CONFLICT(day, user_id) DO UPDATE` 写入当天（**北京时间 UTC+8** `YYYY-MM-DD`）的 `daily_usage`。
  * 在 `enforce_policy=True`（30 秒定时器）时顺带清理早于 35 天前的旧记录，避免数据库膨胀；删除用户时保留其在 `daily_usage` 中的历史记录以保证“全服总计”准确。
* **后端 API**：
  * `GET api/history?days=30&username=`：`username` 为空返回全服近 30 天每日合计，指定 `username` 返回该用户近 30 天每日上传/下载/合计（缺数据的日期补 0）。
* **前端 UI**：
  * 控制台新增“近 30 天流量趋势”卡片，支持下拉选择“全服总计”或任意单个用户；纯原生 SVG 绘制柱状图，悬停柱子显示具体日期、上传、下载、总计。

---

## 四、验收与回归测试清单

在目标仓库目录下执行：

```powershell
python -m unittest discover -s . -p "test_*.py" -v
```

每次阶段完成后必须确认：
1. `test_sb_user.py` 全部通过（覆盖旧库自动迁移、UTC+8 账单日修改不误清、到期日包含当天判定、超额/到期自动停用与调高额度自动恢复、管理员网页禁用换链、旧模板自动注入 `custom-direct`、`PUT api/direct-rules` 与 64 KB 上限、按用户开关返回直连规则、30 天统计累计及无增量跳过写盘）。
2. `sing-box.sh` 内嵌的 `sb-user.py` 与 `admin-page.html` base64 与源文件**完全一致**。
3. 在浏览器中本地起 mock 服务预览桌面端页面：无 JS 报错、无样式错位，且一键复制订阅与所有弹窗/抽屉交互正常。

---

## 五、线上存量服务器原地升级步骤（开发完成后部署用）

无需重装 `sing-box.sh`，按以下步骤即可无痛升级现有实例（保留所有用户、端口、令牌和流量数据）：

1. 备份当前数据库与配置：
   ```bash
   cp /etc/sing-box/users.db /etc/sing-box/users.db.bak.$(date +%F)
   cp /etc/sing-box/nginx.conf /etc/sing-box/nginx.conf.bak.$(date +%F)
   ```
2. 将新版 `sb-user.py` 和 `admin-page.html` 上传覆盖到 `/etc/sing-box/`，并保持 `chmod 700 /etc/sing-box/sb-user.py`。
3. 更新 `/etc/sing-box/nginx.conf` 中的 `/user/` `location` 块：
   * 正则加入 `direct-rules`：`location ~ "^/user/[a-f0-9]{64}/(clash-campus-free|proxies|direct-rules|page|api(?:/.*)?)$"`
   * 请求体上限改为 `client_max_body_size 64k;`
4. 验证并重载服务、重渲染订阅文件（自动为旧模板注入 `custom-direct`）：
   ```bash
   nginx -t && nginx -s reload
   systemctl restart sb-user-web.service
   /usr/bin/sb-user render
   ```
5. 打开原管理后台网址验证监控条、账单设置、直连规则弹窗与 30 天趋势图。

---

## 六、新会话启动提示词（可直接复制发给新会话）

> 请先阅读工作区 `NEU-campus-free-main/HANDOFF_PLAN.md`，严格按其中的约束和分阶段计划，先实现**第一阶段（配额规则与用户管理补齐）**，同步更新 `sing-box.sh` 内的 base64 嵌包并运行 `test_sb_user.py` 验证通过后向我汇报。
