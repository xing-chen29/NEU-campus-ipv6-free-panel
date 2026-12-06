# 项目专属坑点与排查手册

记录开发和实机运维中真实踩过的坑，后续修 Bug 或部署前先对照核查。

## 1. VPS 为 Python 3.8.2（Ubuntu 20.04）
- **现象**：在本地 Python 3.11+ 能跑的语法放到 VPS 上直接 `SyntaxError` / `AttributeError` / `TypeError`。
- **规避**：`sb-user.py` 顶部虽有 `from __future__ import annotations`，但运行时严禁使用 Python 3.9+/3.10+ 特性（如 `str.removeprefix`、`match/case`、`isinstance(x, A | B)`、`list[str]` 运行时构造等）。

## 2. Nginx 使用独立配置文件启动
- **现象**：直接跑 `nginx -s reload` 或 `systemctl reload nginx` 可能报找不到配置或没重载到目标端口。
- **规避**：本项目 Nginx 以 `nginx -c /etc/sing-box/nginx.conf` 独立运行，测试和重载配置必须显式带 `-c /etc/sing-box/nginx.conf`。

## 3. 经由 VPS 自身代理访问 `/admin` 时的假性 409 / 404
- **根因**：如果写操作接口内同步执行 `systemctl reload sing-box`，代理连接会在 HTTP 响应发完前被切断，浏览器/代理重放请求就会撞上已创建（409）或已删除（404）。
- **规避**：所有写接口触发重载必须走 `schedule_deferred_sing_box_reload()`（0.35s 延迟），不要改回同步 reload。

## 4. GitHub Raw CDN 5 分钟缓存
- **现象**：刚 `git push` 到 `main`，立刻在 VPS 上 `wget .../main/sb-user.py` 下载到的仍是 5 分钟前的旧文件。
- **规避**：热更新命令一律使用精确的短 commit SHA URL（`https://raw.githubusercontent.com/xing-chen29/NEU-campus-ipv6-free-panel/<SHA>/sb-user.py`），下载后 `grep` 核对关键函数名。

## 5. 更新 `sb-user.py` 后必须重启 `sb-user-web.service` 且禁止使用 `pkill -f`
- **坑点 A**：只覆盖 `/etc/sing-box/sb-user.py` 并运行 `sb-user render` 而不重启 `sb-user-web.service`，内存里的旧进程会在客户端下次拉取订阅时触发 `collect_usage(render=True)`，把磁盘上新渲染的订阅文件又覆盖回旧版。
- **坑点 B**：在 SSH 终端里绝对不要跑 `pkill -f "sb-user.*web"`，`-f` 会匹配包含该字符串的当前 SSH bash 命令行，直接把 SSH 会话杀掉导致掉线。
- **正确做法**：直接用 `systemctl restart sb-user-web.service && /etc/sing-box/sb-user.py render`。

## 6. Clash Verge Rev 客户端怪癖
- **标题不自动刷新**：旧订阅卡片点“刷新”只会更新规则和分组，不会改卡片标题；需要删掉旧卡片重新导入才会读取新的 `Content-Disposition` 名称。
- **不剥离扩展名**：Clash Verge Rev 会把 `filename*` 原样当标题显示，所以 `Content-Disposition` 不能带 `.yaml` 后缀。
- **`url-test` 惰性测速**：不写 `lazy: false` 时，Mihomo 默认在有流量命中该组前不测速，界面长期显示 `COMPATIBLE`。

## 7. 前端表单与请求细节
- **Chrome `/v` 正则模式**：HTML `pattern` 属性在现代 Chrome 下按 Unicode v 模式解析，字符类里的 `-` 必须转义为 `\-`（如 `pattern="[A-Za-z0-9_\-]{1,32}"`），否则会报无效正则并阻止表单提交。
- **HTTP 415 on `DELETE`**：前端所有非 `GET` 请求（即使 `body` 为空）都必须显式带 `Content-Type: application/json`，否则后端 JSON 校验会返回 `415`。
- **原生 `<input type="date">` 6 位年份**：不要改回原生日期输入框，保持自定义 3 步 `2025`–`9999` 日历选择器。

## 8. 升级前手动停服务导致备份后服务未恢复
- **现象**：用户手动 `systemctl stop sb-user-web.service` 备份后若未跑完升级流程，控制台会一直无法访问。
- **规避**：日常热更新无需手动停服务，直接用 `systemctl restart sb-user-web.service`；若无法访问先查 `systemctl is-active sing-box sb-user-web.service`。

## 9. `sing-box.sh` Base64 强一致性
- 每次修改 `sb-user.py` 或 `admin-page.html` 后，必须同步更新 `sing-box.sh` 中的 `SB_USER_MANAGER_B64` / `SB_USER_ADMIN_PAGE_B64`（LF 换行、76 列折行），并运行 `test_sb_user.py` 确认全部通过。
