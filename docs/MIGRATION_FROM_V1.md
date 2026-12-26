# 旧版（v1.1.0）备份、迁移升级与回滚指南

适用仓库：`xing-chen29/NEU-campus-ipv6-free-panel`

- **旧版基线**：Tag `v1.1.0`（提交`8bd4c8f`，单文件`sing-box.sh`+`sb-user.py`+`admin-page.html`）
- **新版主线**：`main`分支（模块化`panel/`+`web/`+`install.sh`，内置常驻采集器、`sb-user menu`终端菜单、双订阅链接多选启用）

> 每一步单独复制执行，确认看到对应结果后再做下一步。如果某一步报错，停在这一步排查，不要继续往下跑。

---

## 新版主要变化

1. **目录与架构模块化**：`sb-user.py`精简为兼容壳，业务拆至`panel/`，前端拆至`web/`（原生HTML/CSS/ES Modules），安装脚本拆至`install.sh`+`install/*.sh`。
2. **移除`sb-user-collect.timer`**：改由`sb-user-web.service`内置`CollectorThread`常驻采集（30s内存采样，180s及退出时落盘SQLite）。
3. **双订阅链接多选启用与旧链接桥接**：
   - 每个用户默认生成`/user/<token>/campus`（校园免流）和`/user/<token>/normal`（科学上网）两个链接，共用同一端口与单一流量额度。
   - 终端通过`sb-user mode <用户名> <campus|normal|both>`控制启用哪一个或同时启用；网页「管理」弹窗内也可勾选并直接复制。
   - 旧链接`/user/<token>/clash-campus-free`统一桥接到`campus`规则；仅启用`normal`未启用`campus`时访问旧链接或`/campus`会返回`403`。
   - 迁移旧库时会自动新增`allowed_modes`列并按原有`sub_mode`回填，现有用户模式保持不变。
4. **旧版`sing-box.sh`改为提示桩**：执行旧命令不会改动服务器，只会打印本迁移指南链接和新版安装命令。

---

## 一、备份原有数据库与关键状态（不断开现有服务）

### 第1步：创建备份目录
```bash
BAK_DIR="/root/sb-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "${BAK_DIR}"
chmod 700 "${BAK_DIR}"
echo "${BAK_DIR}" > /root/sb-latest-backup-path
echo "本次备份目录：${BAK_DIR}"
```
- 确认：输出`本次备份目录：/root/sb-backup-...`。

### 第2步：在线安全备份`users.db`（自动合并WAL日志）
SQLite开了WAL模式，直接`cp users.db`可能漏掉最新流量，这里用Python内置在线备份API：
```bash
BAK_DIR="$(cat /root/sb-latest-backup-path)"
python3 - <<PY
import sqlite3, pathlib
src = pathlib.Path("/etc/sing-box/users.db")
dst = pathlib.Path("${BAK_DIR}/users.db")
if not src.is_file():
    raise SystemExit("未找到 /etc/sing-box/users.db")
s = sqlite3.connect(str(src))
d = sqlite3.connect(str(dst))
try:
    s.backup(d)
finally:
    d.close()
    s.close()
print("数据库快照已生成:", dst)
PY
```
- 确认：输出`数据库快照已生成: /root/sb-backup-.../users.db`。

### 第3步：校验备份数据库是否完好
```bash
BAK_DIR="$(cat /root/sb-latest-backup-path)"
python3 -c "import sqlite3; c=sqlite3.connect('${BAK_DIR}/users.db'); print('integrity:', c.execute('PRAGMA quick_check').fetchone()[0]); print('users:', c.execute('SELECT COUNT(*) FROM users').fetchone()[0]); c.close()"
```
- 确认：同时看到`integrity: ok`和正确的`users: <当前人数>`。

### 第4步：完整备份`/etc/sing-box`目录与`systemd`服务文件
```bash
BAK_DIR="$(cat /root/sb-latest-backup-path)"
cp -a /etc/sing-box "${BAK_DIR}/etc-sing-box-full"
mkdir -p "${BAK_DIR}/systemd"
cp -a /etc/systemd/system/sing-box.service \
      /etc/systemd/system/sb-user-web.service \
      /etc/systemd/system/sb-user-nginx.service \
      /etc/systemd/system/sb-user-collect.service \
      /etc/systemd/system/sb-user-collect.timer \
      "${BAK_DIR}/systemd/" 2>/dev/null || true
ls -ld "${BAK_DIR}/etc-sing-box-full" "${BAK_DIR}/systemd"
```
- 确认：两个目录都存在。

### 第5步：记下旧版HTTP订阅端口
```bash
cat /etc/sing-box/users/subscription-base-url
```
- 确认：记下URL末尾端口号（例如`8080`或`63888`）。

### 第6步：打包压缩（建议下载到本地电脑保存）
```bash
BAK_DIR="$(cat /root/sb-latest-backup-path)"
tar -czf "${BAK_DIR}.tar.gz" -C /root "$(basename "${BAK_DIR}")"
ls -lh "${BAK_DIR}.tar.gz"
```
- 确认：压缩包非0字节，建议用SFTP/FinalShell/Termius下载一份到本地。

---

## 二、保留原有数据库，平滑迁移到新版（`main`）

新版`panel/db.py`保留全部防御性`ALTER TABLE`自动补列逻辑（含并发幂等保护），打开旧`users.db`时会自动补齐缺列，保留全部用户、密码、Token、配额、30天历史流量、直连规则、QoS与夜间免费时段设置。

### 第1步：设定旧版HTTP端口变量（改成第一章第5步记下的端口）
```bash
BAK_DIR="$(cat /root/sb-latest-backup-path)"
OLD_HTTP_PORT=8080
echo "备份目录=${BAK_DIR}  旧端口=${OLD_HTTP_PORT}"
```
- 确认：`OLD_HTTP_PORT`与旧版`subscription-base-url`里的端口一致。

### 第2步：停掉旧版服务并移除旧采集定时器
```bash
systemctl disable --now sb-user-web.service sb-user-collect.timer sb-user-collect.service sing-box.service 2>/dev/null || true
[ -f /etc/sing-box/nginx.pid ] && kill "$(cat /etc/sing-box/nginx.pid)" 2>/dev/null || true
rm -f /etc/systemd/system/sb-user-collect.timer /etc/systemd/system/sb-user-collect.service
systemctl daemon-reload
```

### 第3步：清理旧目录并拉取最新`main`分支
```bash
rm -rf /etc/sing-box /tmp/neu-panel
git clone --depth 1 https://github.com/xing-chen29/NEU-campus-ipv6-free-panel.git /tmp/neu-panel
```
*(若服务器直连GitHub较慢，可在`git clone`前使用代理或下载tar包解压。)*

### 第4步：安装新版基础环境与三项服务
```bash
cd /tmp/neu-panel
bash install.sh --http-port "${OLD_HTTP_PORT}"
```
- 确认：输出`[INFO] 安装成功：...`。

### 第5步：暂停新版Web与`sing-box`准备导入旧数据
```bash
systemctl stop sb-user-web.service sing-box.service
```

### 第6步：导入旧版一致性`users.db`
```bash
BAK_DIR="$(cat /root/sb-latest-backup-path)"
rm -f /etc/sing-box/users.db /etc/sing-box/users.db-wal /etc/sing-box/users.db-shm
cp -a "${BAK_DIR}/users.db" /etc/sing-box/users.db
chmod 600 /etc/sing-box/users.db
ls -lh /etc/sing-box/users.db
```

### 第7步：还原旧版证书、基础入站与订阅模板（老客户端无需重新导入）
```bash
BAK_DIR="$(cat /root/sb-latest-backup-path)"
cp -a "${BAK_DIR}/etc-sing-box-full/cert/." /etc/sing-box/cert/
cp -a "${BAK_DIR}/etc-sing-box-full/conf/12_hysteria2_inbounds.json" /etc/sing-box/conf/
[ -f "${BAK_DIR}/etc-sing-box-full/conf/13_tuic_inbounds.json" ] && \
  cp -a "${BAK_DIR}/etc-sing-box-full/conf/13_tuic_inbounds.json" /etc/sing-box/conf/ || true
cp -a "${BAK_DIR}/etc-sing-box-full/subscribe/proxies" /etc/sing-box/subscribe/proxies
[ -f "${BAK_DIR}/etc-sing-box-full/subscribe/clash-campus-free" ] && \
  cp -a "${BAK_DIR}/etc-sing-box-full/subscribe/clash-campus-free" /etc/sing-box/subscribe/clash-campus-free || true
cp -a "${BAK_DIR}/etc-sing-box-full/users/subscription-base-url" /etc/sing-box/users/subscription-base-url
```

### 第8步：先迁移旧库并渲染全部订阅，再启动服务
先执行`init`与`render`完成数据库补列和双订阅渲染，再启动`sb-user-web.service`（避免并发初始化）：
```bash
sb-user init
sb-user render
systemctl restart sing-box.service sb-user-nginx.service sb-user-web.service
```

---

## 三、新版验收

```bash
systemctl is-active sing-box.service sb-user-nginx.service sb-user-web.service
sb-user health
sb-user list
iptables -S INPUT | grep -E "SBU_IN|SB_USER_ALLOW"
ip6tables -S INPUT | grep -E "SBU_IN|SB_USER_ALLOW"
sb-user login-url
```

检查要点：
- 3项服务均为`active`，`sb-user health`全部`[OK  ]`。
- IPv4和IPv6都是`SBU_IN`排在`SB_USER_ALLOW`之前。
- 现有用户、端口、流量与原模式全部保留（`yjr`等原`normal`用户保持仅启用`normal`，若原客户端还在用`/clash-campus-free`，请改用`/normal`或运行`sb-user mode <用户名> both`）。
- 强制刷新`/admin`（`Ctrl+F5`），确认电脑端居中双栏弹窗与手机端窄屏正常显示。

---

## 四、后续热更新新版`main`（不断开`sing-box`）

日常更新`panel/`和`web/`时，先备份`users.db`，并在子Shell`( ... )`中执行（防止出错误断SSH）；`sb-user render`会自动完成数据库无损补列（含`allowed_modes`、`traffic_cycle_start`）与`server_cycle_*`服务器独立计数回填：

```bash
(
  set -e
  BAK="/root/users-before-update-$(date +%Y%m%d-%H%M%S).db"
  python3 -c "import sqlite3; s=sqlite3.connect('/etc/sing-box/users.db'); d=sqlite3.connect('${BAK}'); s.backup(d); d.close(); s.close(); print('DB backup:', '${BAK}')"

  TMP="$(mktemp -d)"
  trap 'rm -rf "${TMP}"' EXIT
  curl -fsSL "https://github.com/xing-chen29/NEU-campus-ipv6-free-panel/archive/refs/heads/main.tar.gz" | tar -xz -C "${TMP}"
  SRC="$(find "${TMP}" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
  test -d "${SRC}/panel" && test -d "${SRC}/web"

  rm -rf /etc/sing-box/panel.new /etc/sing-box/web.new
  cp -r "${SRC}/panel" /etc/sing-box/panel.new
  cp -r "${SRC}/web" /etc/sing-box/web.new
  find /etc/sing-box/panel.new /etc/sing-box/web.new -type d -exec chmod 755 {} +
  find /etc/sing-box/panel.new /etc/sing-box/web.new -type f -exec chmod 644 {} +

  rm -rf /etc/sing-box/panel.bak /etc/sing-box/web.bak
  mv /etc/sing-box/panel /etc/sing-box/panel.bak
  mv /etc/sing-box/web /etc/sing-box/web.bak
  mv /etc/sing-box/panel.new /etc/sing-box/panel
  mv /etc/sing-box/web.new /etc/sing-box/web

  # 先完成库迁移与订阅渲染，再重启 Web 服务
  sb-user render
  systemctl restart sb-user-web.service
  sleep 2
  sb-user health
)
```

确认无误后清理`rm -rf /etc/sing-box/panel.bak /etc/sing-box/web.bak`。

---

## 五、彻底卸载新版并回滚旧版（保留原有数据库）

### A. 彻底删除新版
```bash
if [ -f /tmp/neu-panel/install.sh ]; then
  bash /tmp/neu-panel/install.sh --uninstall --yes
else
  systemctl disable --now sb-user-web.service sing-box.service sb-user-nginx.service \
    sb-user-collect.timer sb-user-collect.service 2>/dev/null || true
  [ -e /usr/bin/sb-user ] && sb-user cleanup 2>/dev/null || true
  rm -f /etc/systemd/system/sb-user-web.service \
        /etc/systemd/system/sb-user-nginx.service \
        /etc/systemd/system/sing-box.service \
        /etc/systemd/system/sb-user-collect.timer \
        /etc/systemd/system/sb-user-collect.service \
        /usr/bin/sb-user /usr/local/bin/sb /etc/sysctl.d/99-neu-bbr.conf
  systemctl daemon-reload
  sysctl --system >/dev/null 2>&1 || true
  rm -rf /etc/sing-box
fi
rm -rf /tmp/neu-panel
```

### B. 还原旧版（有整目录备份，推荐）
```bash
BAK_DIR="$(cat /root/sb-latest-backup-path)"
rm -rf /etc/sing-box
cp -a "${BAK_DIR}/etc-sing-box-full" /etc/sing-box
rm -f /etc/sing-box/users.db /etc/sing-box/users.db-wal /etc/sing-box/users.db-shm
cp -a "${BAK_DIR}/users.db" /etc/sing-box/users.db
chmod 600 /etc/sing-box/users.db
ln -sf /etc/sing-box/sb-user.py /usr/bin/sb-user
cp -a "${BAK_DIR}/systemd/." /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now sing-box.service sb-user-web.service
[ -e /etc/systemd/system/sb-user-collect.timer ] && systemctl enable --now sb-user-collect.timer || true
nginx -t -c /etc/sing-box/nginx.conf && nginx -c /etc/sing-box/nginx.conf
/etc/sing-box/sb-user.py init
/etc/sing-box/sb-user.py list
```

### C. 还原旧版（仅有`users.db`快照）
```bash
wget -O /root/sing-box-old.sh "https://raw.githubusercontent.com/xing-chen29/NEU-campus-ipv6-free-panel/8bd4c8f/sing-box.sh"
bash /root/sing-box-old.sh
BAK_DIR="$(cat /root/sb-latest-backup-path)"
systemctl stop sb-user-web.service sing-box.service
rm -f /etc/sing-box/users.db /etc/sing-box/users.db-wal /etc/sing-box/users.db-shm
cp -a "${BAK_DIR}/users.db" /etc/sing-box/users.db
chmod 600 /etc/sing-box/users.db
/etc/sing-box/sb-user.py init
/etc/sing-box/sb-user.py render
systemctl start sing-box.service sb-user-web.service
```

---

## 六、常见迁移问题排查

| 现象 | 原因 | 解决方法 |
| :--- | :--- | :--- |
| 仅启用科学上网的用户访问`/clash-campus-free`报`403` | 新版旧链统一桥接校园免流 | 让客户端改用`/normal`链接，或运行`sb-user mode <用户名> both` |
| 切换新版后老客户端TLS握手失败 | 新版生成了新自签证书 | 执行第二章第7步恢复旧`cert/`与`subscribe/proxies`，或重新导入订阅 |
| `/admin`打开提示`403未登录` | 公网访问需先换取30天Cookie | 运行`sb-user login-url`打开5分钟一次性登录链接 |
| `sb-user-nginx.service`启动失败 | 系统默认`nginx.service`占端口 | `systemctl disable --now nginx.service`后再启动`sb-user-nginx.service` |
| 有流量但后台显示`0 GB` | `SB_USER_ALLOW`排在`SBU_IN`前 | 运行`sb-user init`自动调回链序 |
| 提示`duplicate column name` | 旧版升级并发启动导致（新版已修复幂等） | 先执行`sb-user render`再重启`sb-user-web.service` |
