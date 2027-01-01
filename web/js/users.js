import {
  $, $$, copyText, escapeHtml, formatBytes, formatSpeed, getTodayCn,
  mutate, parseYmdUtc, request, setError, smoothCloseDialog, state, toast
} from './api.js';
import { drawWave, syncHistoryUserOptions } from './charts.js';
import { closeDatePicker, isDatePickerOpen } from './datepicker.js';
import { renderDirectRules } from './rules.js';
import { hydrateSettings } from './settings.js';

function expiryBadgeHtml(user) {
  if (user.is_admin || !user.expires_at) return '';
  const expMs = parseYmdUtc(user.expires_at);
  const todayMs = parseYmdUtc(getTodayCn());
  if (expMs === null || todayMs === null) {
    return `<span class="badge">到期 ${escapeHtml(user.expires_at)}</span>`;
  }
  const days = Math.round((expMs - todayMs) / 86400000);
  if (days < 0) return `<span class="badge danger">已过期 ${escapeHtml(user.expires_at)}</span>`;
  if (days === 0) return `<span class="badge warn">今日到期 ${escapeHtml(user.expires_at)}</span>`;
  if (days <= 7) return `<span class="badge warn">${escapeHtml(user.expires_at)} · 剩${days}天</span>`;
  return `<span class="badge">到期 ${escapeHtml(user.expires_at)}</span>`;
}

function statusBadgeHtml(user) {
  if (user.enabled) return '<span class="badge good">启用中</span>';
  const reasonMap = { manual: '手动停用', quota: '超额停用', expired: '到期停用' };
  const label = reasonMap[user.disabled_reason] || '已停用';
  return `<span class="badge danger">${label}</span>`;
}

function getAllowedModes(user) {
  if (Array.isArray(user.allowed_modes) && user.allowed_modes.length) {
    return user.allowed_modes.filter(m => m === 'campus' || m === 'normal');
  }
  return [user.sub_mode === 'normal' ? 'normal' : 'campus'];
}

function modeBadgeHtml(user) {
  const modes = getAllowedModes(user);
  const parts = [];
  if (modes.includes('campus')) parts.push('<span class="badge mode-campus">校园免流</span>');
  if (modes.includes('normal')) parts.push('<span class="badge mode-normal">科学上网</span>');
  return parts.join('');
}

function setModeChecks(container, modes) {
  if (!container) return;
  const set = new Set(Array.isArray(modes) && modes.length ? modes : ['campus']);
  container.querySelectorAll('input[type="checkbox"]').forEach(el => {
    el.checked = set.has(el.value);
  });
}

function readModeChecks(container) {
  if (!container) return ['campus'];
  return Array.from(container.querySelectorAll('input[type="checkbox"]:checked')).map(el => el.value);
}

function renderSubLinkCards(container, info) {
  if (!container || !info) return;
  const modes = Array.isArray(info.allowed_modes) && info.allowed_modes.length
    ? info.allowed_modes
    : [info.sub_mode === 'normal' ? 'normal' : 'campus'];
  const campusOn = modes.includes('campus');
  const normalOn = modes.includes('normal');
  const campusUrl = info.subscription_campus || '';
  const normalUrl = info.subscription_normal || '';
  const card = (title, badgeHtml, url, isOff, copyLabel) => `
    <div class="sub-link-card${isOff ? ' is-off' : ''}">
      <div class="sub-link-head">
        <div class="sub-link-title"><span>${escapeHtml(title)}</span>${badgeHtml}</div>
        <button class="btn sm" type="button" data-copy-url="${escapeHtml(url)}" data-copy-label="${escapeHtml(copyLabel)}">复制</button>
      </div>
      <div class="sub-link-url">${escapeHtml(url)}</div>
    </div>`;
  const rows = [];
  if (campusUrl) {
    rows.push(card(
      '校园免流 /campus',
      campusOn ? '<span class="badge good">已启用</span>' : '<span class="badge">未启用</span>',
      campusUrl,
      !campusOn,
      '校园免流订阅已复制'
    ));
  }
  if (normalUrl) {
    rows.push(card(
      '科学上网 /normal',
      normalOn ? '<span class="badge good">已启用</span>' : '<span class="badge">未启用</span>',
      normalUrl,
      !normalOn,
      '科学上网订阅已复制'
    ));
  }
  container.innerHTML = rows.join('');
}

import { iconSvg } from './icons.js';

function priorityBadgeHtml(user) {
  if (user.priority === 'vip') {
    return `<span class="badge prio-vip" title="高级优先级">${iconSvg('bolt', 12)}</span>`;
  }
  return '';
}

function speedBadgeHtml(user) {
  const down = Number(user.down_mbps || 0);
  const up = Number(user.up_mbps || 0);
  if (down <= 0 && up <= 0) return '';
  const parts = [];
  if (down > 0) parts.push(`↓${down}M`);
  if (up > 0) parts.push(`↑${up}M`);
  return `<span class="badge warn" title="网速上限（Mbps）">${parts.join(' ')}</span>`;
}

function ipBadgeHtml(user) {
  const ips = Array.isArray(user.assigned_ips) ? user.assigned_ips : [];
  if (!ips.length) return '';
  const title = escapeHtml(`已绑定 IP：${ips.join(', ')}`);
  return `<span class="badge accent" title="${title}">IP分配×${ips.length}</span>`;
}

export function renderIpPicker(container, selectedIps) {
  if (!container) return;
  const selectedSet = new Set(Array.isArray(selectedIps) ? selectedIps : []);
  const list = [];
  const seen = new Set();
  (state.availableIps || []).forEach(item => {
    if (item && item.ip && !seen.has(item.ip)) {
      seen.add(item.ip);
      list.push({ ip: item.ip, family: item.family === 'ipv6' ? 'ipv6' : 'ipv4' });
    }
  });
  selectedSet.forEach(ip => {
    if (!seen.has(ip)) {
      seen.add(ip);
      list.push({ ip, family: ip.includes(':') ? 'ipv6' : 'ipv4' });
    }
  });
  if (!list.length) {
    container.innerHTML = '<div class="ip-empty">未检测到可用公网 IP，将使用默认全部节点</div>';
    return;
  }
  container.innerHTML = list.map(item => {
    const checked = selectedSet.has(item.ip) ? ' checked' : '';
    const famClass = item.family === 'ipv6' ? 'ip-fam v6' : 'ip-fam';
    const famLabel = item.family === 'ipv6' ? 'IPv6' : 'IPv4';
    return `<label class="ip-pick-item"><input type="checkbox" value="${escapeHtml(item.ip)}"${checked}><span class="${famClass}">${famLabel}</span><span class="ip-addr">${escapeHtml(item.ip)}</span></label>`;
  }).join('');
}

export function readIpPicker(container) {
  if (!container) return [];
  return Array.from(container.querySelectorAll('input[type="checkbox"]:checked')).map(el => el.value);
}

function portsText(user) {
  const parts = [`Hy2 ${user.hysteria2_port}`];
  if (user.tuic_port) parts.push(`TUIC ${user.tuic_port}`);
  return parts.join(' · ');
}

function quotaParts(user) {
  const total = Number(user.display_total_bytes || 0);
  const used = Number(user.display_used_bytes || 0);
  const pct = total > 0 ? Math.min(100, (used / total) * 100) : 0;
  const level = pct >= 100 ? 'danger' : pct >= 80 ? 'warn' : '';
  return { total, used, pct, level };
}

export function updateNetBadge(container, user) {
  const el = container.querySelector('[data-field="net-badge"]');
  if (el) {
    const stack = user.access_stack || 'idle';
    const last = user.last_access_stack || '';
    const key = `${stack}:${last}`;
    if (el.dataset.netKey !== key) {
      el.dataset.netKey = key;
      if (stack === 'ipv6') {
        el.className = 'net-badge net-v6';
        el.textContent = 'IPv6';
        el.title = '当前通过 IPv6 接入';
      } else if (stack === 'ipv4') {
        el.className = 'net-badge net-v4';
        el.textContent = 'IPv4';
        el.title = '当前通过 IPv4 接入';
      } else if (stack === 'dual') {
        el.className = 'net-badge net-dual';
        el.textContent = '双栈 v4+v6';
        el.title = '当前同时存在 IPv4 与 IPv6 流量';
      } else {
        const lastMap = { ipv6: 'IPv6', ipv4: 'IPv4', dual: '双栈' };
        el.className = 'net-badge net-idle';
        el.textContent = '空闲';
        el.title = `超过 60 秒无流量 · 上次接入：${lastMap[last] || '暂无记录'}`;
      }
    }
  }
  const v4El = container.querySelector('[data-field="v4-ratio-badge"]');
  if (v4El) {
    const tV4 = Number(user.today_ipv4_bytes || 0);
    const tV6 = Number(user.today_ipv6_bytes || 0);
    const tDtV4 = Number(user.today_daytime_ipv4_bytes || 0);
    const ratio = Number(user.ipv4_ratio_percent || 0);
    const isLeak = Boolean(user.ipv4_leak_alert);
    const leakAt = user.last_ipv4_leak_at || '';
    const v4Key = `${tV4}:${tV6}:${tDtV4}:${isLeak}:${leakAt}`;
    if (v4El.dataset.v4Key !== v4Key) {
      v4El.dataset.v4Key = v4Key;
      if (isLeak) {
        v4El.className = 'badge danger';
        v4El.hidden = false;
        v4El.style.display = '';
        v4El.textContent = `白天IPv4 ${formatBytes(tDtV4)}`;
        v4El.title = `今日IPv4：${formatBytes(tV4)}（占${ratio}%）· 今日IPv6：${formatBytes(tV6)}${leakAt ? ` · 最近触发：${leakAt}` : ''}`;
      } else if (tV4 > 0 || tV6 > 0) {
        v4El.className = 'badge';
        v4El.hidden = false;
        v4El.style.display = '';
        v4El.textContent = `v4占比${ratio}%`;
        v4El.title = `今日IPv4：${formatBytes(tV4)}（白天计费时段：${formatBytes(tDtV4)}）· 今日IPv6：${formatBytes(tV6)}`;
      } else {
        v4El.hidden = true;
        v4El.style.display = 'none';
      }
    }
  }
}

function fmtShortDate(ymd) {
  if (!ymd) return '';
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(ymd));
  if (!m) return String(ymd);
  return `${Number(m[2])}/${Number(m[3])}`;
}

function usageLabels(user) {
  const hasExpiry = !user.is_admin && Boolean(user.expires_at);
  const isShared = Boolean(user.uses_server_quota);
  const resetSource = user.reset_source || (hasExpiry ? 'expires_at' : 'server');
  const nextReset = fmtShortDate(user.next_reset_date);
  const expShort = fmtShortDate(user.expires_at);
  const rem = formatBytes(user.display_remaining_bytes);

  if (!hasExpiry && isShared) {
    return {
      quotaLeft: nextReset
        ? `共享池本月已用（跟随服务器${nextReset}重置）`
        : '共享池本月已用',
      statLabel: '本月已用',
      tableSub: nextReset
        ? `共享服务器月流量 · ${nextReset}重置 · 可用 ${rem}`
        : `共享服务器月流量 · 可用 ${rem}`
    };
  }
  if (!hasExpiry && !isShared) {
    return {
      quotaLeft: nextReset ? `本月已用（${nextReset}重置）` : '本月已用',
      statLabel: '本月已用',
      tableSub: nextReset
        ? `个人限额 · ${nextReset}重置 · 可用 ${rem}`
        : `个人限额 · 可用 ${rem}`
    };
  }
  const expiryOnly = resetSource === 'expiry_only' || !nextReset;
  if (hasExpiry && !isShared) {
    const suffix = expiryOnly
      ? (expShort ? `${expShort}到期` : '到期前不重置')
      : `${nextReset}重置`;
    return {
      quotaLeft: `本期已用（${suffix}）`,
      statLabel: '本期已用',
      tableSub: expiryOnly
        ? `个人限额 · ${suffix} · 可用 ${rem}`
        : `个人限额 · 本期${nextReset}重置 · 可用 ${rem}`
    };
  }
  const suffix = expiryOnly
    ? (expShort ? `共享池 · ${expShort}到期` : '共享池')
    : `共享池 · ${nextReset}重置`;
  return {
    quotaLeft: `本期已用（${suffix}）`,
    statLabel: '本期已用',
    tableSub: expiryOnly
      ? `${suffix} · 可用 ${rem}`
      : `共享池 · 本期${nextReset}重置 · 可用 ${rem}`
  };
}

export function fillUserNode(container, user) {
  const q = quotaParts(user);
  const labels = usageLabels(user);
  const setTxt = (field, val) => {
    const el = container.querySelector(`[data-field="${field}"]`);
    if (el) el.textContent = val;
  };
  updateNetBadge(container, user);
  setTxt('speed', formatSpeed(user.speed_bps));
  setTxt('upload', formatBytes(user.upload_bytes));
  setTxt('download', formatBytes(user.download_bytes));
  setTxt('updown', `${formatBytes(user.upload_bytes)} / ${formatBytes(user.download_bytes)}`);
  setTxt('used', formatBytes(user.used_bytes));
  setTxt('used-label', labels.statLabel);
  setTxt('quota-left', `${labels.quotaLeft} ${formatBytes(q.used)}`);
  setTxt('quota-right', user.uses_server_quota
    ? `共享 ${formatBytes(q.total)} · 剩余 ${formatBytes(user.display_remaining_bytes)}`
    : `限额 ${formatBytes(q.total)} · 剩余 ${formatBytes(user.display_remaining_bytes)}`);
  setTxt('t-quota-used', formatBytes(q.used));
  setTxt('t-quota-total', formatBytes(q.total));
  setTxt('t-quota-sub', labels.tableSub);
  const bar = container.querySelector('[data-field="bar"]');
  if (bar) {
    bar.style.width = `${q.pct.toFixed(2)}%`;
    bar.className = `bar${q.level ? ' ' + q.level : ''}`;
  }
}

export function updateUserStatusSummary(allUsers) {
  const el = $('#user-status-summary');
  if (!el) return;
  const campusCount = allUsers.filter(u => getAllowedModes(u).includes('campus')).length;
  const normalCount = allUsers.filter(u => getAllowedModes(u).includes('normal')).length;
  const dualCount = allUsers.filter(u => getAllowedModes(u).length === 2).length;
  const enabledCount = allUsers.filter(u => u.enabled).length;
  const stackCounts = { dual: 0, ipv6: 0, ipv4: 0 };
  allUsers.forEach(u => {
    const st = String(u.access_stack || '').toLowerCase();
    if (st === 'dual') stackCounts.dual += 1;
    else if (st === 'ipv6') stackCounts.ipv6 += 1;
    else if (st === 'ipv4') stackCounts.ipv4 += 1;
  });
  const activeStacks = stackCounts.dual + stackCounts.ipv6 + stackCounts.ipv4;
  const parts = [
    `<span class="badge accent">免流 ${campusCount}</span>`,
    `<span class="badge">科学 ${normalCount}</span>`,
  ];
  if (dualCount > 0) parts.push(`<span class="badge mode-normal">双开 ${dualCount}</span>`);
  parts.push(`<span class="badge good">启用 ${enabledCount}/${allUsers.length}</span>`);
  parts.push(
    activeStacks > 0
      ? `<span class="badge">实时栈 双栈${stackCounts.dual} / v6 ${stackCounts.ipv6} / v4 ${stackCounts.ipv4}</span>`
      : `<span class="badge">实时栈 空闲</span>`
  );
  el.innerHTML = parts.join('');
}

export function renderUsers() {
  const adminZone = $('#admin-zone');
  const cardsBox = $('#cards-box');
  const tableBody = $('#table-body');
  const allUsers = state.users;
  updateUserStatusSummary(allUsers);
  const adminUser = allUsers.find(u => u.is_admin);
  if (adminUser) {
    const initial = escapeHtml((adminUser.username || '?').slice(0, 1).toUpperCase());
    const uname = escapeHtml(adminUser.username);
    const adminTitle = adminUser.note || '管理员';
    const primaryTitle = escapeHtml(adminTitle);
    const secondaryLine = `${uname} · ${escapeHtml(portsText(adminUser))}`;
    adminZone.style.display = 'block';
    adminZone.innerHTML = `<article class="admin-card" data-admin-user="${uname}">
      <div class="admin-card-head">
        <div class="admin-card-title"><span>管理员面板</span></div>
        <div class="u-badges">
          <span class="net-badge net-idle" data-field="net-badge">空闲</span>
          <span class="badge" data-field="v4-ratio-badge" style="display:none"></span>
          <span class="badge prio-admin" title="最高优先级">${iconSvg('crown', 12)}</span>
          ${modeBadgeHtml(adminUser)}
        </div>
      </div>
      <div class="admin-card-main">
        <div class="u-id">
          <div class="avatar adm">${initial}</div>
          <div style="min-width:0">
            <div class="u-name-row">
              <span class="u-name">${primaryTitle}</span>
            </div>
            <div class="u-ports">${secondaryLine}</div>
          </div>
        </div>
        <div class="admin-metrics">
          <div class="admin-stats">
            <div><span>实时速度</span><strong data-field="speed">—</strong></div>
            <div><span>上传</span><strong data-field="upload">—</strong></div>
            <div><span>下载</span><strong data-field="download">—</strong></div>
            <div><span data-field="used-label">本月已用</span><strong data-field="used">—</strong></div>
          </div>
          <div>
            <div class="v-label" style="font-size:11px">
              <span data-field="quota-left"></span>
              <span data-field="quota-right"></span>
            </div>
            <div class="track" style="margin:4px 0 0;height:5px"><div class="bar" data-field="bar" style="width:0%"></div></div>
          </div>
        </div>
        <div class="admin-actions">
          <button class="btn sm primary" type="button" data-action="manage" data-user="${uname}">管理员设置</button>
        </div>
      </div>
    </article>`;
  } else {
    adminZone.style.display = 'none';
    adminZone.innerHTML = '';
  }

  const normalUsers = allUsers
    .filter(u => !u.is_admin)
    .map((u, idx) => ({ u, idx }))
    .sort((a, b) => {
      const pa = a.u.priority === 'vip' ? 0 : 1;
      const pb = b.u.priority === 'vip' ? 0 : 1;
      return pa !== pb ? pa - pb : a.idx - b.idx;
    })
    .map(x => x.u);

  const filtered = state.priorityFilter === 'all'
    ? normalUsers
    : normalUsers.filter(u => (u.priority === 'vip' ? 'vip' : 'standard') === state.priorityFilter);

  $('#users-title').textContent = '用户面板';

  if (!normalUsers.length) {
    cardsBox.innerHTML = '<div class="empty-box" style="grid-column:1 / -1">暂无普通用户，点击右上角「＋ 新建用户」开始添加</div>';
    tableBody.innerHTML = '<tr><td colspan="9" style="text-align:center;color:var(--muted);padding:40px">暂无普通用户</td></tr>';
    return;
  }
  if (!filtered.length) {
    cardsBox.innerHTML = '<div class="empty-box" style="grid-column:1 / -1">当前优先级筛选条件下暂无用户</div>';
    tableBody.innerHTML = '<tr><td colspan="9" style="text-align:center;color:var(--muted);padding:40px">当前优先级筛选条件下暂无用户</td></tr>';
    return;
  }

  cardsBox.innerHTML = filtered.map(u => {
    const initial = escapeHtml((u.username || '?').slice(0, 1).toUpperCase());
    const uname = escapeHtml(u.username);
    const hasNote = Boolean(u.note);
    const primaryTitle = hasNote ? escapeHtml(u.note) : uname;
    const secondaryLine = hasNote
      ? `${uname} · ${escapeHtml(portsText(u))}`
      : escapeHtml(portsText(u));
    return `<article class="u-card${u.enabled ? '' : ' is-disabled'}" data-card-user="${uname}">
      <div class="u-top">
        <div class="u-id">
          <div class="avatar">${initial}</div>
          <div style="min-width:0">
            <div class="u-name-row">
              <span class="u-name">${primaryTitle}</span>
            </div>
            <div class="u-ports">${secondaryLine}</div>
          </div>
        </div>
        <div class="u-badges">
          <span class="net-badge net-idle" data-field="net-badge">空闲</span>
          <span class="badge" data-field="v4-ratio-badge" style="display:none"></span>
          ${priorityBadgeHtml(u)}
          ${statusBadgeHtml(u)}
          ${modeBadgeHtml(u)}
          ${speedBadgeHtml(u)}
          ${ipBadgeHtml(u)}
          ${expiryBadgeHtml(u)}
        </div>
      </div>

      <div>
        <div class="v-label">
          <span data-field="quota-left"></span>
          <span data-field="quota-right"></span>
        </div>
        <div class="track" style="margin:6px 0 0"><div class="bar" data-field="bar" style="width:0%"></div></div>
      </div>

      <div class="u-stats">
        <div><span>实时速度</span><strong data-field="speed">—</strong></div>
        <div><span>上传</span><strong data-field="upload">—</strong></div>
        <div><span>下载</span><strong data-field="download">—</strong></div>
        <div><span data-field="used-label">个人已用</span><strong data-field="used">—</strong></div>
      </div>

      <div class="u-foot">
        <button class="btn sm primary" type="button" data-action="manage" data-user="${uname}">管理</button>
      </div>
    </article>`;
  }).join('');

  tableBody.innerHTML = filtered.map(u => {
    const initial = escapeHtml((u.username || '?').slice(0, 1).toUpperCase());
    const uname = escapeHtml(u.username);
    const hasNote = Boolean(u.note);
    const primaryTitle = hasNote ? escapeHtml(u.note) : uname;
    const secondaryLine = hasNote
      ? `${uname} · ${escapeHtml(portsText(u))}`
      : escapeHtml(portsText(u));
    return `<tr data-row-user="${uname}">
      <td>
        <div class="t-user">
          <div class="avatar">${initial}</div>
          <div>
            <div style="font-weight:650">${primaryTitle}</div>
            <div class="v-sub" style="font-size:11px">${secondaryLine}</div>
          </div>
        </div>
      </td>
      <td>${statusBadgeHtml(u)}</td>
      <td><span class="net-badge net-idle" data-field="net-badge">空闲</span></td>
      <td>
        <div class="t-meta-col">
          <div style="display:flex;gap:5px;flex-wrap:wrap"><span class="badge" data-field="v4-ratio-badge" style="display:none"></span>${priorityBadgeHtml(u)}${modeBadgeHtml(u)}${speedBadgeHtml(u)}${ipBadgeHtml(u)}${expiryBadgeHtml(u)}</div>
        </div>
      </td>
      <td data-field="speed">—</td>
      <td data-field="updown">—</td>
      <td data-field="used">—</td>
      <td>
        <div class="t-quota">
          <div class="t-quota-top"><span data-field="t-quota-used">—</span><span data-field="t-quota-total">—</span></div>
          <div class="track" style="margin:5px 0 4px"><div class="bar" data-field="bar" style="width:0%"></div></div>
          <div class="v-sub" style="font-size:11px" data-field="t-quota-sub">—</div>
        </div>
      </td>
      <td>
        <div class="t-actions">
          <button class="btn sm primary" type="button" data-action="manage" data-user="${uname}">管理</button>
        </div>
      </td>
    </tr>`;
  }).join('');
}

function fillAllUserNodes() {
  const adminZone = $('#admin-zone');
  const cardsBox = $('#cards-box');
  const tableBody = $('#table-body');
  const showCards = state.viewMode !== 'table';
  state.users.forEach(u => {
    const escName = CSS.escape(u.username);
    if (u.is_admin) {
      const adminCard = adminZone.querySelector(`[data-admin-user="${escName}"]`);
      if (adminCard) fillUserNode(adminCard, u);
    } else if (showCards) {
      const card = cardsBox.querySelector(`[data-card-user="${escName}"]`);
      if (card) fillUserNode(card, u);
    } else {
      const row = tableBody.querySelector(`[data-row-user="${escName}"]`);
      if (row) fillUserNode(row, u);
    }
  });
}

export function render(data) {
  state.users = data.users || [];
  state.availableIps = Array.isArray(data.available_ips) ? data.available_ips : [];
  state.tcSupported = Boolean(data.tc_supported);
  state.todayCn = data.today_cn || '';

  const totals = data.totals || {};
  const enabledCount = state.users.filter(u => u.enabled).length;

  $('#admin-name').textContent = `管理员 ${data.admin || 'admin'}`;
  $('#updated').textContent = data.refreshed_at
    ? `更新于 ${new Date(data.refreshed_at).toLocaleTimeString()}`
    : '已连接';

  /* Top-left: live speed + waveform */
  const speedBps = Number(totals.speed_bps || 0);
  $('#live-speed').textContent = formatSpeed(totals.speed_bps);
  $('#active-users-badge').textContent = `启用 ${enabledCount} / ${totals.user_count ?? state.users.length} 人`;
  state.wave.shift();
  state.wave.push(Number.isFinite(speedBps) && speedBps >= 0 ? speedBps : 0);
  drawWave();

  /* Bottom-left: server monthly quota donut + 4-row KV */
  const srvTotal = Number(data.server_monthly_quota_bytes || 0);
  const srvUsed = Number(totals.used_bytes || 0);
  const srvRem = Number(data.server_monthly_remaining_bytes || 0);
  const srvPct = srvTotal > 0 ? Math.min(100, (srvUsed / srvTotal) * 100) : 0;

  const ringCirc = 2 * Math.PI * 48;
  const ringEl = $('#server-quota-ring');
  ringEl.setAttribute('stroke-dasharray', ringCirc.toFixed(2));
  if (srvPct <= 0) {
    ringEl.setAttribute('stroke-dashoffset', ringCirc.toFixed(2));
    ringEl.style.opacity = '0';
  } else {
    ringEl.setAttribute('stroke-dashoffset', (ringCirc * (1 - srvPct / 100)).toFixed(2));
    ringEl.style.opacity = '1';
  }
  ringEl.setAttribute('class', `donut-arc${srvPct >= 100 ? ' danger' : srvPct >= 80 ? ' warn' : ''}`);

  const srvPctRaw = srvTotal > 0 ? (srvUsed / srvTotal) * 100 : 0;
  $('#server-quota-pct').textContent = `${srvPctRaw.toFixed(1)}%`;
  $('#server-quota').textContent = formatBytes(srvTotal);
  $('#total-used').textContent = formatBytes(srvUsed);
  $('#server-updown').textContent = `${formatBytes(totals.upload_bytes)} / ${formatBytes(totals.download_bytes)}`;
  const remEl = $('#server-remaining');
  remEl.textContent = formatBytes(srvRem);
  remEl.className = srvRem <= 0 ? 'danger' : 'good';

  hydrateSettings(data);

  /* Users section */
  syncHistoryUserOptions();
  const sig = `${state.todayCn}::${state.priorityFilter}::` + state.users.map(u => [
    u.username, u.is_admin ? 1 : 0, u.enabled ? 1 : 0, u.disabled_reason || '',
    u.note || '', u.expires_at || '', u.reset_source || '', u.next_reset_date || '', u.sub_mode || 'campus', getAllowedModes(u).join(','),
    u.priority || 'standard',
    (u.assigned_ips || []).join(','), u.down_mbps || 0, u.up_mbps || 0,
    u.hysteria2_port, u.tuic_port || '', u.uses_server_quota ? 1 : 0
  ].join(':')).join('|');

  if (sig !== state.signature) {
    state.signature = sig;
    renderUsers();
  }

  fillAllUserNodes();

  const drSig = state.users.map(u => `${u.username}:${(u.direct_rule_groups || []).join(',')}`).join('|');
  if (drSig !== state.usersDirectSig) {
    state.usersDirectSig = drSig;
    if (state.activeTab === 'rules' && state.drLoaded) renderDirectRules();
  }
}

let _pollFailCount = 0;

export async function load(showError = true) {
  if (state.loading) return;
  state.loading = true;
  try {
    const data = await request('/users');
    _pollFailCount = 0;
    const dot = $('#conn-dot');
    if (dot) dot.classList.remove('is-error');
    setError('');
    render(data);
  } catch (err) {
    _pollFailCount += 1;
    const dot = $('#conn-dot');
    if (dot && (err.status === 401 || err.status === 403 || _pollFailCount >= 2)) {
      dot.classList.add('is-error');
    }
    if (err.status === 401 || err.status === 403) {
      setError('登录已失效，请在服务器运行 sb-user login-url 重新获取一次性登录链接。');
    } else if (showError || _pollFailCount >= 3) {
      setError(`与服务器断开连接（已连续失败${_pollFailCount}次）：${err.message}`);
    }
  } finally {
    state.loading = false;
  }
}

export function setViewMode(mode) {
  const cardsBox = $('#cards-box');
  const tableBox = $('#table-box');
  state.viewMode = mode;
  if (cardsBox) cardsBox.style.display = mode === 'card' ? 'grid' : 'none';
  if (tableBox) tableBox.style.display = mode === 'table' ? 'block' : 'none';
  $('#mode-card').classList.toggle('active', mode === 'card');
  $('#mode-table').classList.toggle('active', mode === 'table');
  fillAllUserNodes();
}

export function openDrawer(user) {
  const manageDialog = $('#manage-dialog');
  const isAdmin = Boolean(user.is_admin);
  const displayNote = user.note || (isAdmin ? '管理员' : '');
  const allowedModes = getAllowedModes(user);
  state.drawerUser = user.username;
  $('#manage-form').classList.toggle('is-admin', isAdmin);
  $('#d-grid').classList.toggle('is-single', isAdmin);
  $('#d-name').textContent = displayNote ? displayNote : user.username;
  $('#d-role').textContent = displayNote
    ? `${user.username} · ${isAdmin ? '管理员' : '普通用户'} · ${portsText(user)}`
    : `${isAdmin ? '管理员' : '普通用户'} · ${portsText(user)}`;
  $('#d-note').value = displayNote;
  setModeChecks($('#d-modes'), allowedModes);
  renderSubLinkCards($('#d-links-list'), {
    ...user,
    allowed_modes: allowedModes,
  });

  $('#d-admin-notice').style.display = isAdmin ? 'block' : 'none';
  $('#d-col-right').style.display = isAdmin ? 'none' : 'flex';
  $('#d-sec-quota').style.display = isAdmin ? 'none' : 'flex';
  $('#d-sec-network').style.display = isAdmin ? 'none' : 'flex';
  $('#d-quota-field').style.display = isAdmin ? 'none' : 'flex';
  $('#d-priority-field').style.display = isAdmin ? 'none' : 'flex';
  $('#d-exp-field').style.display = isAdmin ? 'none' : 'flex';
  $('#d-speed-field').style.display = isAdmin ? 'none' : 'flex';
  $('#d-ip-field').style.display = isAdmin ? 'none' : 'flex';
  $('#d-danger-zone').style.display = isAdmin ? 'none' : 'grid';
  $('#d-quota').required = !isAdmin;

  if (!isAdmin) {
    $('#d-quota').value = user.quota_gb ?? 0;
    $('#d-priority').value = user.priority === 'vip' ? 'vip' : 'standard';
    $('#d-exp').value = user.expires_at || '';
    $('#d-down-mbps').value = Number(user.down_mbps || 0);
    $('#d-up-mbps').value = Number(user.up_mbps || 0);
    $('#d-speed-help').textContent = state.tcSupported
      ? 'Hysteria2和TUIC下载均按上限限速。'
      : 'Hysteria2按上限限速；当前系统不支持tc，TUIC暂不限速。';
    renderIpPicker($('#d-ip-list'), user.assigned_ips || []);
    $('#d-toggle-btn').textContent = user.enabled ? '停用用户' : '启用用户';
  }

  if (!manageDialog.open) manageDialog.showModal();
}

export async function closeDrawer() {
  const manageDialog = $('#manage-dialog');
  closeDatePicker();
  state.drawerUser = null;
  if (manageDialog && manageDialog.open) {
    await smoothCloseDialog(manageDialog);
  }
}

export function handleUserAction(e) {
  const btn = e.target.closest('[data-action]');
  if (!btn) return;
  const user = state.users.find(u => u.username === btn.dataset.user);
  if (!user) return;
  if (btn.dataset.action === 'manage') {
    openDrawer(user);
  }
}

function parseMbpsInput(raw) {
  const s = String(raw ?? '').trim();
  if (!s) return 0;
  if (!/^\d+$/.test(s)) return null;
  const n = Number(s);
  if (!Number.isSafeInteger(n) || n < 0 || n > 100000) return null;
  return n;
}

export function initUsers() {
  const adminZone = $('#admin-zone');
  const cardsBox = $('#cards-box');
  const tableBody = $('#table-body');
  const manageDialog = $('#manage-dialog');
  const createDialog = $('#create-dialog');
  const resetDialog = $('#reset-dialog');
  const resetResultDialog = $('#reset-result-dialog');
  const deleteDialog = $('#delete-dialog');

  const bindModeGuard = container => {
    if (!container) return;
    container.addEventListener('change', e => {
      const input = e.target;
      if (!(input instanceof HTMLInputElement) || input.type !== 'checkbox') return;
      if (!readModeChecks(container).length) {
        input.checked = true;
        toast('至少保留1个订阅链接', true);
      }
      if (container.id === 'd-modes') {
        const user = state.users.find(u => u.username === state.drawerUser);
        if (user) {
          renderSubLinkCards($('#d-links-list'), {
            ...user,
            allowed_modes: readModeChecks(container),
          });
        }
      }
    });
  };
  bindModeGuard($('#d-modes'));
  bindModeGuard($('#c-modes'));

  const bindCopyDelegate = container => {
    if (!container) return;
    container.addEventListener('click', e => {
      const btn = e.target.closest('[data-copy-url]');
      if (!btn) return;
      copyText(btn.dataset.copyUrl || '', btn.dataset.copyLabel || '订阅地址已复制');
    });
  };
  bindCopyDelegate($('#d-links-list'));
  bindCopyDelegate($('#reset-result-links'));

  const openLinksResultDialog = (title, copy, res) => {
    state.resetResultUrl = res.subscription || '';
    $('#reset-result-title').textContent = title;
    $('#reset-result-copy').textContent = copy;
    renderSubLinkCards($('#reset-result-links'), res);
    resetResultDialog.showModal();
  };

  $('#mode-card').addEventListener('click', () => setViewMode('card'));
  $('#mode-table').addEventListener('click', () => setViewMode('table'));

  $('#prio-filter').addEventListener('click', e => {
    const btn = e.target.closest('button[data-prio]');
    if (!btn) return;
    state.priorityFilter = btn.dataset.prio || 'all';
    $$('#prio-filter button').forEach(b => b.classList.toggle('active', b === btn));
    state.signature = '';
    renderUsers();
    fillAllUserNodes();
  });

  createDialog.addEventListener('cancel', e => {
    if (state.busy) { e.preventDefault(); return; }
    if (isDatePickerOpen()) {
      e.preventDefault();
      closeDatePicker();
    }
  });
  [deleteDialog, resetDialog].forEach(dlg => {
    dlg.addEventListener('cancel', e => {
      if (state.busy) e.preventDefault();
    });
  });
  createDialog.addEventListener('close', closeDatePicker);

  manageDialog.addEventListener('cancel', e => {
    if (state.busy) { e.preventDefault(); return; }
    if (isDatePickerOpen()) {
      e.preventDefault();
      closeDatePicker();
      return;
    }
    e.preventDefault();
    closeDrawer();
  });
  manageDialog.addEventListener('close', () => {
    closeDatePicker();
    state.drawerUser = null;
  });
  manageDialog.addEventListener('click', e => {
    if (e.target === manageDialog && !state.busy) closeDrawer();
  });
  $('#d-close').addEventListener('click', () => { if (!state.busy) closeDrawer(); });
  $('#d-cancel').addEventListener('click', () => { if (!state.busy) closeDrawer(); });
  $('#d-exp-clear').addEventListener('click', () => { $('#d-exp').value = ''; closeDatePicker(); });

  $('#manage-form').addEventListener('submit', async e => {
    e.preventDefault();
    const user = state.users.find(u => u.username === state.drawerUser);
    if (!user) return;
    const allowedModes = readModeChecks($('#d-modes'));
    if (!allowedModes.length) {
      toast('至少保留1个订阅链接', true);
      return;
    }
    let payload;
    if (user.is_admin) {
      payload = {
        note: $('#d-note').value.trim(),
        allowed_modes: allowedModes,
        sub_mode: allowedModes[0]
      };
    } else {
      const expiresAt = $('#d-exp').value.trim();
      if (expiresAt && !/^\d{4}-\d{2}-\d{2}$/.test(expiresAt)) {
        toast('到期日期格式不正确，请输入4位年份（YYYY-MM-DD）', true);
        return;
      }
      const quotaGb = Number($('#d-quota').value);
      if (!Number.isFinite(quotaGb) || quotaGb < 0) {
        toast('流量限额必须为不小于0的数字', true);
        return;
      }
      const downMbps = parseMbpsInput($('#d-down-mbps').value);
      const upMbps = parseMbpsInput($('#d-up-mbps').value);
      if (downMbps === null || upMbps === null) {
        toast('网速上限请填写0–100000之间的整数（0表示不限速）', true);
        return;
      }
      payload = {
        quota_gb: quotaGb,
        note: $('#d-note').value.trim(),
        expires_at: expiresAt,
        allowed_modes: allowedModes,
        sub_mode: allowedModes[0],
        priority: $('#d-priority').value === 'vip' ? 'vip' : 'standard',
        down_mbps: downMbps,
        up_mbps: upMbps,
        assigned_ips: readIpPicker($('#d-ip-list'))
      };
    }
    await mutate(
      `/users/${encodeURIComponent(user.username)}/profile`,
      'PATCH',
      payload,
      `已保存${user.username}的设置`,
      {
        btn: $('#d-save'),
        overlayContainer: manageDialog,
        loadingTitle: '正在保存…',
        loadingSub: '更新数据库与用户订阅',
        successTitle: '已保存',
        onSuccess: () => closeDrawer()
      }
    );
  });

  $('#d-toggle-btn').addEventListener('click', async () => {
    const user = state.users.find(u => u.username === state.drawerUser);
    if (!user || user.is_admin) return;
    const nextEnabled = !user.enabled;
    const res = await mutate(
      `/users/${encodeURIComponent(user.username)}/status`,
      'PATCH',
      { enabled: nextEnabled },
      `用户${user.username}已${nextEnabled ? '启用' : '停用'}`,
      {
        btn: $('#d-toggle-btn')
      }
    );
    if (res) {
      const updated = state.users.find(u => u.username === user.username);
      if (updated) $('#d-toggle-btn').textContent = updated.enabled ? '停用用户' : '启用用户';
    }
  });

  $('#d-reset-btn').addEventListener('click', () => {
    const user = state.users.find(u => u.username === state.drawerUser);
    if (!user || user.is_admin) return;
    $('#reset-dialog-title').textContent = `重置${user.username}的订阅与密码？`;
    $('#reset-copy').textContent = '旧链接和密码立即失效，已连接设备会断网。';
    resetDialog.showModal();
  });

  $('#reset-confirm').addEventListener('click', async () => {
    const username = state.drawerUser;
    if (!username) return;
    await mutate(
      `/users/${encodeURIComponent(username)}/reset-credentials`,
      'POST',
      {},
      '',
      {
        btn: $('#reset-confirm'),
        overlayContainer: resetDialog,
        loadingTitle: '正在重置凭据…',
        loadingSub: '正在轮换订阅令牌与节点密码',
        successTitle: '凭据已重置',
        onSuccess: async res => {
          await smoothCloseDialog(resetDialog);
          openLinksResultDialog(
            '新订阅已生成',
            `旧链接与密码已失效，复制需要的链接发送给${username}。`,
            res
          );
          if (state.resetResultUrl) {
            const copied = await copyText(
              state.resetResultUrl,
              `${username}的主订阅已自动复制`,
              { silentFail: true }
            );
            if (!copied) toast(`${username}凭据已重置，请复制新链接`);
          } else {
            toast(`${username}的订阅与密码已重置`);
          }
        }
      }
    );
  });

  $('#d-delete-btn').addEventListener('click', () => {
    const user = state.users.find(u => u.username === state.drawerUser);
    if (!user || user.is_admin) return;
    $('#delete-copy').textContent = `删除 ${user.username} 后，其订阅地址和 Hysteria2 / TUIC 凭据将立即失效，此操作不可撤销。`;
    deleteDialog.showModal();
  });

  $('#delete-confirm').addEventListener('click', async () => {
    const username = state.drawerUser;
    if (!username) return;
    await mutate(
      `/users/${encodeURIComponent(username)}`,
      'DELETE',
      undefined,
      `用户${username}已删除`,
      {
        btn: $('#delete-confirm'),
        overlayContainer: deleteDialog,
        loadingTitle: `正在删除${username}…`,
        loadingSub: '正在清理数据库记录并回收端口',
        successTitle: '用户已删除',
        onSuccess: async () => {
          await smoothCloseDialog(deleteDialog);
          closeDrawer();
        }
      }
    );
  });

  adminZone.addEventListener('click', handleUserAction);
  cardsBox.addEventListener('click', handleUserAction);
  tableBody.addEventListener('click', handleUserAction);

  $$('.preset-row[data-speed-target]').forEach(row => {
    row.addEventListener('click', e => {
      const btn = e.target.closest('.preset-chip');
      if (!btn) return;
      const prefix = row.dataset.speedTarget;
      const downEl = $(`#${prefix}-down-mbps`);
      const upEl = $(`#${prefix}-up-mbps`);
      if (downEl) downEl.value = btn.dataset.down || '0';
      if (upEl) upEl.value = btn.dataset.up || '0';
    });
  });

  $('#add-user-btn').addEventListener('click', () => {
    $('#c-username').value = '';
    $('#c-quota').value = '100';
    $('#c-note').value = '';
    setModeChecks($('#c-modes'), ['campus']);
    $('#c-priority').value = 'standard';
    $('#c-exp').value = '';
    $('#c-down-mbps').value = '0';
    $('#c-up-mbps').value = '0';
    renderIpPicker($('#c-ip-list'), []);
    createDialog.showModal();
    $('#c-username').focus();
  });
  $('#c-exp-clear').addEventListener('click', () => { $('#c-exp').value = ''; closeDatePicker(); });
  $('#create-form').addEventListener('submit', async e => {
    e.preventDefault();
    const username = $('#c-username').value.trim();
    const allowedModes = readModeChecks($('#c-modes'));
    if (!allowedModes.length) {
      toast('至少保留1个订阅链接', true);
      return;
    }
    const expiresAt = $('#c-exp').value.trim();
    if (expiresAt && !/^\d{4}-\d{2}-\d{2}$/.test(expiresAt)) {
      toast('到期日期格式不正确，请输入4位年份（YYYY-MM-DD）', true);
      return;
    }
    const quotaGb = Number($('#c-quota').value);
    if (!Number.isFinite(quotaGb) || quotaGb < 0) {
      toast('流量限额必须为不小于0的数字', true);
      return;
    }
    const downMbps = parseMbpsInput($('#c-down-mbps').value);
    const upMbps = parseMbpsInput($('#c-up-mbps').value);
    if (downMbps === null || upMbps === null) {
      toast('网速上限请填写0–100000之间的整数（0表示不限速）', true);
      return;
    }
    const payload = {
      username,
      quota_gb: quotaGb,
      note: $('#c-note').value.trim(),
      expires_at: expiresAt,
      allowed_modes: allowedModes,
      sub_mode: allowedModes[0],
      priority: $('#c-priority').value === 'vip' ? 'vip' : 'standard',
      down_mbps: downMbps,
      up_mbps: upMbps,
      assigned_ips: readIpPicker($('#c-ip-list'))
    };
    await mutate(
      '/users',
      'POST',
      payload,
      '',
      {
        btn: $('#c-submit'),
        overlayContainer: createDialog,
        loadingTitle: `正在创建${username}…`,
        loadingSub: '分配端口与订阅链接',
        successTitle: '已创建',
        onSuccess: async res => {
          await smoothCloseDialog(createDialog);
          openLinksResultDialog(
            '用户已创建',
            `已为${username}生成订阅链接。`,
            res
          );
          if (state.resetResultUrl) {
            const copied = await copyText(
              state.resetResultUrl,
              `${username}的主订阅已自动复制`,
              { silentFail: true }
            );
            if (!copied) toast(`用户${username}已创建，请复制订阅链接`);
          } else {
            toast(`用户${username}已创建`);
          }
        }
      }
    );
  });
}
