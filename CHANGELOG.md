# Changelog

All notable changes to `xing-chen29/NEU-campus-ipv6-free-panel` (derivative of `SkYFly2233/NEU-campus-free`, licensed under GNU GPL v3.0) are documented in this file.

## [v1.1.0] — 2026-12-15

### Direct Rules — IP / CIDR Direct Group (`direct_ips`)
- **New `IP直连` Group (`direct_ips`, default globally OFF)**: Added a 5th direct-rule group supporting single IPv4/IPv6 addresses (auto-normalized to `/32` or `/128`), CIDR subnets, bracketed IPv6, and Clash `IP-CIDR(6)` lines; automatically appends `no-resolve`, blocks catch-all `0.0.0.0/0` & `::/0`, skips 443/80 web connectivity checks, and supports unified CSV/JSON import & export.
- **VPS Public IPv6 Quick-Add**: Displays「＋ 本机IPv6」chips below the `IP直连` input bar so admins can one-click allowlist their server's IPv6 addresses for SSH/SFTP and `/admin` direct access.
- **Smooth DB Migration**: Added idempotent `direct_ips_group_migrated` migration so existing users inherit `direct_ips` in their allowed group list while keeping the global group switch OFF until enabled. Expanded `test_sb_user.py` to 31 unit tests.

### Privacy & Subscription Mode Refinements
- **Non-Admin Usage Privacy Isolation**: Restricted full-server totals and per-user usage entries in `📊 整体流量检测` and `Subscription-Userinfo` strictly to `admin`; non-admin unlimited users (`quota_bytes == 0`) now see only their own single usage entry.
- **Mode Rename & Drawer Redesign**: Renamed `常规分流` / `常规代理` to `科学上网` across `admin-page.html`, `sb-user.py` RFC 5987 `Content-Disposition`, and `README.md`; grouped non-admin Manage Drawer & Create Dialog into 3 cards (`基础信息` / `配额管理` / `网络策略`), removed parenthetical clutter from labels/options in favor of bulleted muted notes, and streamlined priority labels to `普通` / `高级 ⚡`.
- **Settings 2-Column Equal-Height Grid**: Refactored `#tab-settings` into a balanced 2-column equal-height card grid with bottom-pinned save bars.
- **Operations Documentation**: Added campus native-IPv6 SSH anti-disconnect walkthrough (FinalShell + Clash Verge Rev), 3 direct-rule channels, zero-drop `sb-user collect` hot-update SOP, and subscription-refresh matrix in `README.md`.

## [2026-12-13] — Night Campus Free-Window Auto-Direct & Dual-Stack Overseas Routing (`v2.1.0-panel`)

- **Global Night Free-Window Toggle (`night_free_*`)**: Added global settings (`night_free_enabled` default `0`, `night_free_start` default `00:00`, `night_free_end` default `05:00`, UTC+8, cross-midnight supported) via `PATCH /admin/api/server-quota` and `GET /admin/api/users`, plus the「夜间校园网免费时段直连」card with live status badge (`已关闭` / `待命中` / `🌙 生效中`) and quick time presets in `admin-page.html`.
- **Billing Safety Buffer**: Enforces a 1-minute start delay and 3-minute early cutback (`00:00–05:00` → effective `00:01–04:57` UTC+8) paired with 60-second client polling so all `campus` clients return to IPv6-only免流 before `05:00` billing resumes.
- **Zero-Nginx-Change Dynamic Rule & Proxy Pools**:
  - Reuses allowlisted `/user/<token>/direct-rules?mode=night-cn` (lock-free read-only SQLite) to serve `GEOSITE,cn` + `GEOIP,CN` (`DIRECT`) during the active window (placed after `reject` and above `QQ.exe`/`Weixin.exe` so PC QQ/WeChat domestic transfers also use free local bandwidth at night while resuming `💬 QQ/微信分流` during the day) and `payload: []` outside it.
  - Upgrades `campus` mode `仅IPv6节点` provider to `/user/<token>/proxies?pool=auto` (`interval: 60`, `lazy: false` on `♻️ 自动选择`), serving IPv6-only nodes during billed hours and unlocking IPv4+IPv6 dual-stack latency auto-selection during the free night window.
- **Installer & Tests**: Synced embedded Base64 payloads in `sing-box.sh` (`v2.1.0-panel`) and expanded `test_sb_user.py` to 30 unit tests.

## [2026-12-07] — 3-Tier QoS Traffic Shaping, Admin Dedicated Zone & Pre-Launch Hardening

- **3-Tier QoS (HTB + `prio 0/1/2` + `fq_codel`)**: Added `users.priority` (`admin` / `vip` / `standard`) and `meta` keys `qos_enabled` (default `1`) and `qos_total_mbps` (default `500`, `10..10000`). Shapes both Hysteria2 and TUIC egress ports (`1:10` admin 45% `prio 0`, `1:20` vip 35% `prio 1`, `1:30` standard 20% `prio 2`, `1:99` system reserve `prio 0`) with `fq_codel` leaf queues and full bandwidth borrowing during idle periods; gracefully degrades to TUIC-only caps when QoS is disabled or cleans up when no caps apply.
- **Admin Unlimited Guardrail & Dedicated Zone**: Separated admin into a top dedicated `#admin-zone` card with simplified settings drawer (`note` & `sub_mode` only); backend rejects any speed limit, IP assignment, quota, expiry, or priority downgrade on admin (`HTTP 400`).
- **Normal User Priority & QoS Settings UI**: Added `#prio-filter` (`全部` / `⚡ 高级` / `普通`), priority badges & selectors, and the「QoS 流量分级保障」card in「账单与设置」with live `tc` readiness badge, `200M`/`300M`/`500M`/`1000M` presets, and 3-segment visual weight bar.
- **Pre-Launch Full-Stack Hardening**: Fixed `sing-box.sh` P0/P1/P2 audit items (`v2.0.0-panel`, `sb` menu entry guard, isolated Nginx PID, 180s `/admin` timeout, `location / { return 404; }`, `change_config` scope guard, `direct-whitelist` & issue URLs), `tc` hex classid/fwmark & reboot recovery, SSRF IPv4-mapped IPv6 guard, and `admin-page.html` drawer/dialog scroll & `state.busy` guards. Expanded `test_sb_user.py` to 29 unit tests.

## [2026-12-07] — Per-User IP Assignment & Dual-Protocol Speed Limits

- **Per-User IP Assignment (`assigned_ips`)**: Auto-discovers available public IPv4/IPv6 addresses from proxy templates and live NICs (`available_ips`); when selected per user, filters that user's subscription `proxies` to the assigned IPs and generates dedicated sing-box `direct` outbounds (`inet4_bind_address` / `inet6_bind_address`) + `route.rules` in `35_sbuser_outbound_routes.json`.
- **Dual-Protocol Speed Limits (`down_mbps` / `up_mbps`)**:
  - **Hysteria2**: Server-side hard limits (`up_mbps` = client download cap, `down_mbps` = client upload cap, `ignore_client_bandwidth: false`) synced into Clash subscription `proxies`.
  - **TUIC**: Linux `tc` HTB egress shaping + `iptables`/`ip6tables` `mangle` (`SBU_TC`) port marking for client download caps, with automatic graceful fallback when `tc` is unavailable.
- **Console UI & Tests**: Added multi-select IP picker, split download/upload speed inputs with quick presets (`不限速` / `50M/20M` / `100M/50M` / `200M/100M` / `500M/200M`), and compact user badges in `admin-page.html`. Expanded `test_sb_user.py` to 26 unit tests.

## [2026-12-06] — Console Visualization & Quota Management Upgrade

### Security Hardening — Clean `/admin` Console (One-Time Login Link + 30-Day `HttpOnly` Cookie)
- **Token-Free URL & Separation of Concerns**: Permanently disabled legacy `/user/<64-hex-token>/page` & `/api/*` URLs (`404`) so subscription tokens never grant admin access.
- **Passwordless 30-Day Browser Session**: Added `sb-user login-url` generating a 5-minute single-use login link (`/admin/login/<token>`) that atomically exchanges for a 30-day `HttpOnly; SameSite=Lax` session cookie and 302-redirects to clean `/admin`, plus `POST /admin/api/logout` and a header logout button. Direct local loopback / SSH-tunnel access (`127.0.0.1:18081/admin`, zero proxy headers) remains supported.

### Phase 1 — Quota Policies, Billing Cycles & Option B Admin Console
- **UTC+8 Billing Cycle & Protection**: Added `billing_reset_day` (`1`–`31`, clamped for Feb/short months) and `auto_disable_over_quota` settings in SQLite `meta`; changing `billing_reset_day` updates the active cycle ID without zeroing current usage.
- **User Lifecycle & Policies**: Added `note` (<=64 chars), `expires_at` (`YYYY-MM-DD`, inclusive of expiry day, admin immune), `disabled_reason` (`manual`/`quota`/`expired`), and `sub_mode` (`campus`/`normal`) with smooth SQLite auto-migration from legacy databases.
- **Subscription Modes & Headers**: `campus` mode idempotently injects `💬 QQ/微信分流` + QQ/Weixin top rules; `normal` mode removes the unused `仅IPv6节点` provider and simplifies proxy groups to 4 (`📊 整体流量检测`, `🚀 节点选择`, `♻️ 自动选择` with `lazy: false`, `🛑 全球拦截`) plus `GEOSITE,cn,DIRECT` / `GEOIP,CN,DIRECT` and `MATCH,🚀 节点选择`. `GET /user/<token>/clash-campus-free` returns mode-specific RFC 5987 `Content-Disposition` names (`校园免流` / `常规代理`, no `.yaml` suffix), and `Subscription-Userinfo` appends `; expire=<unix_ts>` (UTC+8 23:59:59) when `expires_at` is set.
- **Atomic Credential Reset**: Added `POST api/users/<username>/reset-credentials` (non-admin only, 403 for admin) to rotate both subscription token and Hysteria2/TUIC password in one transaction.
- **Option B Desktop Console (`admin-page.html`)**: Rebuilt with zero external dependencies (light/dark theme toggle, floating pill nav, 2x2 overview grid, card/table view toggle, slide-over management drawer, and custom 3-step `2025`–`9999` calendar picker replacing native `<input type="date">`).

### Phase 2 — Server Health, Access-Stack Detection & Self-Hosted Direct Rules
- **Server Health Monitor (`GET api/system`)**: Independent 5-second read-only endpoint (no `process_lock()`) reporting `sing-box` service status/uptime, CPU %, memory, and disk usage.
- **Real-Time Access Stack**: Reuses existing `iptables-save` / `ip6tables-save` counters with a 60-second sliding window to display `IPv6`, `IPv4`, `双栈 v4+v6`, or `空闲` (with last-seen tooltip) per user.
- **Inlined Direct Rules**:
  - Direct rules are inlined directly as `- DOMAIN-SUFFIX,<domain>,DIRECT` into each user's subscription file (`campus` and `normal` modes), syncing whenever clients auto-update or manually refresh subscriptions with zero extra polling overhead (legacy `custom-direct` blocks are stripped cleanly; `GET /user/<token>/direct-rules` kept as backward-compat endpoint).
  - Built-in presets (`cn_papers`, `en_papers`, `campus_common`, `custom`), eTLD+1 root domain normalization, `GET/PUT api/direct-rules` (64 KB body limit), and `PATCH api/users/<username>/direct-rules` (both immediately re-render user subscriptions).
  - Unified cross-group CSV (UTF-8 BOM) & JSON all-in-one export/import with optional full-overwrite mode.

### Phase 3 — 30-Day Daily Traffic History & Quota Donut Card
- **Daily Traffic Accounting**: Added `daily_usage` table (upserted only on positive deltas, 35-day retention pruned during `enforce_policy=True`, retained on user deletion for accurate server-wide totals).
- **History API & SVG Chart**: Added read-only `GET api/history?days=30&username=` and a pure native SVG 30-day bar chart with user filter, 60-second independent polling, and hover tooltip.
- **Monthly Quota Donut Card**: Redesigned the bottom-left server quota card with a native SVG circular donut ring, UTC+8 countdown pill (`剩余 X 天重置`), and 4-row breakdown (`月总量上限`, `本月已用`, `上传 / 下载`, `当前剩余`).

### Installer, Compliance & Tests
- Updated `sing-box.sh`: Nginx `/user/` regex includes `direct-rules`, `client_max_body_size 64k`, `SCRIPT_UPDATE_URL` pointed to `xing-chen29/NEU-campus-ipv6-free-panel`, GPL-3.0 §5(a) header notices, and byte-identical base64 payloads.
- Added deferred `sing-box` reload (`0.35s` post-response timer) to prevent proxy-induced duplicate `POST`/`DELETE` replays, plus minimal frosted-glass spinner/checkmark transition overlays in `admin-page.html`.
- Added direct-rules connectivity & latency checker (`POST /admin/api/direct-rules/check` with SSRF guard + 10-thread TCP/TLS probe) and `neu-library-direct-rules.csv` (84 NEU library eTLD+1 root domains).
- Added `NOTICE`, `CHANGELOG.md`, `AGENTS.md`, `project_memory/` engineering memory docs, and expanded `test_sb_user.py` to 24 unit tests.
