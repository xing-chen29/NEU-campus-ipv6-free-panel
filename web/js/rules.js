import { $, escapeHtml, mutate, reloadUsers, request, state, toast } from './api.js';
import { iconSvg } from './icons.js';
import { csvEscape, downloadBlob, parseCsvLine } from './utils.js';

let drSearchQuery = '';

const ALL_GROUPS_FALLBACK = ['cn_papers', 'en_papers', 'campus_common', 'custom', 'direct_ips', 'cn_ipv6', 'remote_apps'];

const MULTI_PART_SUFFIXES = new Set([
  'edu.cn', 'gov.cn', 'com.cn', 'net.cn', 'org.cn', 'ac.cn', 'mil.cn',
  'co.uk', 'ac.uk', 'org.uk', 'gov.uk',
  'co.jp', 'ac.jp', 'ne.jp', 'or.jp', 'go.jp',
  'com.hk', 'edu.hk', 'gov.hk', 'org.hk',
  'com.tw', 'edu.tw', 'gov.tw', 'org.tw',
  'com.au', 'edu.au', 'gov.au',
  'com.sg', 'edu.sg',
  'co.kr', 'ac.kr'
]);

const DR_IP_GROUP_ID = 'direct_ips';
const DR_CN_IPV6_GROUP_ID = 'cn_ipv6';
const DR_REMOTE_APPS_GROUP_ID = 'remote_apps';
const DR_GROUP_META = {
  cn_papers: { title: '中文论文库', desc: '知网 / 万方 / 维普 / 超星等（双栈直连，认证需要，可能产生校园网IPv4流量）' },
  en_papers: { title: '英文论文库', desc: 'IEEE / Elsevier / Springer / Nature 等（双栈直连，认证需要，可能产生校园网IPv4流量）' },
  campus_common: { title: '教育网 edu.cn', desc: '全国高校及科研院所域名（双栈直连，可能产生校园网IPv4流量）' },
  custom: { title: '自定义直连网站', desc: '支持在「双栈直连」与「纯IPv6直连」间切换；普通非认证站点建议优先用纯IPv6直连防扣费' },
  direct_ips: { title: 'IP直连', desc: '单个IPv4/IPv6或CIDR网段（自动附加no-resolve，不参与网页测速）' },
  cn_ipv6: { title: '国内IPv6直连', desc: '仅校园免流模式生效 · 强制纯IPv6直连（绝不走校园网付费IPv4），客户端可在「6️⃣ 国内IPv6直连」组一键切回节点' },
  remote_apps: { title: '远控软件进程', desc: '默认关闭 · 开启后按进程名直连（双栈直连，白天使用远控会产生校园网IPv4流量）' }
};

const GROUP_ALIAS_MAP = {
  cn_papers: 'cn_papers', '中文论文库': 'cn_papers', '中文论文': 'cn_papers',
  en_papers: 'en_papers', '英文论文库': 'en_papers', '英文论文': 'en_papers',
  campus_common: 'campus_common', '教育网 edu.cn': 'campus_common', '教育网edu.cn': 'campus_common', '教育网': 'campus_common', '校园网': 'campus_common',
  custom: 'custom', '自定义直连网站': 'custom', '自定义直连': 'custom', '自定义': 'custom',
  direct_ips: 'direct_ips', 'ip直连': 'direct_ips', 'ip': 'direct_ips', 'cidr': 'direct_ips',
  cn_ipv6: 'cn_ipv6', '国内ipv6直连': 'cn_ipv6', '国内ipv6': 'cn_ipv6', 'ipv6直连': 'cn_ipv6',
  remote_apps: 'remote_apps', '远控软件进程': 'remote_apps', '远控软件': 'remote_apps', '远控进程': 'remote_apps'
};

function isValidIpv4(ip) {
  const parts = ip.split('.');
  if (parts.length !== 4) return false;
  return parts.every(p => /^\d{1,3}$/.test(p) && Number(p) >= 0 && Number(p) <= 255 && (p.length === 1 || !p.startsWith('0')));
}

function isValidIpv6(ip) {
  if (!ip || !ip.includes(':') || ip.includes(':::')) return false;
  const halves = ip.split('::');
  if (halves.length > 2) return false;
  const parsePart = seg => {
    if (!seg) return [];
    const items = seg.split(':');
    for (let i = 0; i < items.length; i++) {
      const it = items[i];
      if (i === items.length - 1 && it.includes('.') && isValidIpv4(it)) {
        items[i] = '__v4__';
      } else if (!/^[0-9a-fA-F]{1,4}$/.test(it)) {
        return null;
      }
    }
    return items;
  };
  const left = parsePart(halves[0]);
  const right = halves.length === 2 ? parsePart(halves[1]) : [];
  if (left === null || right === null) return false;
  const countGroups = arr => arr.reduce((acc, it) => acc + (it === '__v4__' ? 2 : 1), 0);
  const total = countGroups(left) + countGroups(right);
  return halves.length === 2 ? total < 8 : total === 8;
}

function normalizeDirectIpInput(raw) {
  let s = String(raw || '').trim();
  if (!s) return { value: '', error: '' };
  s = s.replace(/^-\s*/, '').trim();
  const ruleMatch = /^IP-CIDR6?\s*,\s*([^,\s#]+)/i.exec(s);
  if (ruleMatch) s = ruleMatch[1].trim();
  s = s.replace(/^['"]|['"]$/g, '').trim();
  if (s.startsWith('[')) {
    const endIdx = s.indexOf(']');
    if (endIdx > 1) {
      const tail = s.slice(endIdx + 1).trim();
      s = tail.startsWith('/') ? (s.slice(1, endIdx) + tail) : s.slice(1, endIdx);
    }
  }
  let addr = s;
  let prefix = null;
  if (s.includes('/')) {
    const slashParts = s.split('/');
    if (slashParts.length !== 2 || !/^\d{1,3}$/.test(slashParts[1])) {
      return { value: '', error: 'CIDR掩码格式无效' };
    }
    addr = slashParts[0].trim();
    prefix = Number(slashParts[1]);
  }
  if (isValidIpv4(addr)) {
    const p = prefix === null ? 32 : prefix;
    if (p === 0) return { value: '', error: '禁止添加0.0.0.0/0全网段规则' };
    if (p < 1 || p > 32) return { value: '', error: 'IPv4掩码必须在1–32之间' };
    return { value: `${addr}/${p}`, family: 'v4', rule: `IP-CIDR,${addr}/${p},DIRECT,no-resolve`, error: '' };
  }
  if (isValidIpv6(addr)) {
    const p = prefix === null ? 128 : prefix;
    if (p === 0) return { value: '', error: '禁止添加::/0全网段规则' };
    if (p < 1 || p > 128) return { value: '', error: 'IPv6掩码必须在1–128之间' };
    const norm = addr.toLowerCase();
    return { value: `${norm}/${p}`, family: 'v6', rule: `IP-CIDR6,${norm}/${p},DIRECT,no-resolve`, error: '' };
  }
  return { value: '', error: '请输入有效的IPv4/IPv6地址或CIDR网段' };
}

function formatDirectRuleDisplay(gid, value, mode = 'dual_stack') {
  if (gid === DR_IP_GROUP_ID) {
    const isV6 = String(value || '').includes(':');
    return `${isV6 ? 'IP-CIDR6' : 'IP-CIDR'},${value},DIRECT,no-resolve`;
  }
  if (gid === DR_REMOTE_APPS_GROUP_ID) {
    return `PROCESS-NAME,${value},DIRECT`;
  }
  if (gid === DR_CN_IPV6_GROUP_ID || (gid === 'custom' && mode === 'pure_ipv6')) {
    return `DOMAIN-SUFFIX,${value} → 纯IPv6直连`;
  }
  return `DOMAIN-SUFFIX,${value}`;
}

function normalizeRootDomain(raw) {
  let s = String(raw || '').trim();
  if (!s) return '';
  s = s.replace(/^-\s*/, '').trim();
  const ruleMatch = /^DOMAIN(?:-SUFFIX)?\s*,\s*([^,\s#]+)/i.exec(s);
  if (ruleMatch) s = ruleMatch[1].trim();
  s = s.replace(/^[a-zA-Z][a-zA-Z0-9+.-]*:\/\//, '');
  s = s.split(/[/?#]/)[0];
  if (s.includes('@')) s = s.split('@').pop();
  if (s.startsWith('[')) return '';
  s = s.split(':')[0].toLowerCase().replace(/^\.+|\.+$/g, '');
  if (!s || s.length > 253 || !s.includes('.')) return '';
  if (/^\d+(?:\.\d+){3}$/.test(s)) return '';
  const labels = s.split('.');
  for (const lbl of labels) {
    if (!/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/.test(lbl)) return '';
  }
  if (!/[a-z]/.test(labels[labels.length - 1])) return '';
  if (MULTI_PART_SUFFIXES.has(s)) return s;
  if (labels.length >= 3 && MULTI_PART_SUFFIXES.has(labels.slice(-2).join('.'))) {
    return labels.slice(-3).join('.');
  }
  return labels.slice(-2).join('.');
}

function getGroupIds() {
  return Array.isArray(state.drData.all_groups) && state.drData.all_groups.length
    ? state.drData.all_groups
    : ALL_GROUPS_FALLBACK;
}

function getPresetInfo(gid) {
  const presets = state.drData.presets || {};
  let entry = null;
  if (Array.isArray(presets)) {
    entry = presets.find(p => p && p.id === gid) || null;
  } else if (presets && typeof presets === 'object') {
    entry = presets[gid] || null;
  }
  const fallback = DR_GROUP_META[gid] || { title: gid, desc: '' };
  let rawDomains = [];
  if (Array.isArray(entry)) rawDomains = entry;
  else if (entry && typeof entry === 'object') rawDomains = entry.domains || entry.sites || [];
  const domains = rawDomains.map(item => {
    if (typeof item === 'string') return { domain: item, label: item };
    return { domain: String(item.domain || ''), label: String(item.label || item.name || item.domain || '') };
  }).filter(item => item.domain);
  return {
    id: gid,
    title: (entry && !Array.isArray(entry) && (entry.title || entry.name)) || fallback.title,
    desc: (entry && !Array.isArray(entry) && entry.desc) || fallback.desc,
    domains
  };
}

export async function loadDirectRules() {
  if (state.drLoading) return;
  state.drLoading = true;
  const rulesNav = $('#rules-nav');
  try {
    const data = await request('/direct-rules');
    state.drData = {
      presets: data.presets || {},
      enabled_groups: Array.isArray(data.enabled_groups) ? data.enabled_groups : ['custom'],
      disabled_domains: Array.isArray(data.disabled_domains) ? data.disabled_domains : [],
      custom_entries: Array.isArray(data.custom_entries) ? data.custom_entries : [],
      all_groups: Array.isArray(data.all_groups) && data.all_groups.length
        ? data.all_groups
        : [...ALL_GROUPS_FALLBACK]
    };
    state.drLoaded = true;
    renderDirectRules();
  } catch (err) {
    if (rulesNav) {
      rulesNav.innerHTML = `<div class="v-sub" style="padding:12px;color:var(--danger)">加载失败：${escapeHtml(err.message)}</div>`;
    }
  } finally {
    state.drLoading = false;
  }
}

export async function saveDirectRules(nextPayload, successMsg) {
  if (state.drSaving) return false;
  state.drSaving = true;
  const addBtn = $('#dr-add-btn');
  if (addBtn) addBtn.disabled = true;
  try {
    const data = await request('/direct-rules', {
      method: 'PUT',
      body: JSON.stringify({
        enabled_groups: nextPayload.enabled_groups,
        disabled_domains: nextPayload.disabled_domains,
        custom_entries: nextPayload.custom_entries
      })
    });
    state.drData = {
      presets: data.presets || state.drData.presets,
      enabled_groups: Array.isArray(data.enabled_groups) ? data.enabled_groups : nextPayload.enabled_groups,
      disabled_domains: Array.isArray(data.disabled_domains) ? data.disabled_domains : nextPayload.disabled_domains,
      custom_entries: Array.isArray(data.custom_entries) ? data.custom_entries : nextPayload.custom_entries,
      all_groups: Array.isArray(data.all_groups) && data.all_groups.length ? data.all_groups : state.drData.all_groups
    };
    state.drLoaded = true;
    renderDirectRules();
    if (successMsg) toast(successMsg);
    return true;
  } catch (err) {
    toast(err.message, true);
    return false;
  } finally {
    state.drSaving = false;
    const btnAfter = $('#dr-add-btn');
    if (btnAfter) btnAfter.disabled = false;
  }
}

function latencyClass(ms) {
  if (ms === null || ms === undefined) return 'fast';
  if (ms < 150) return 'fast';
  if (ms <= 400) return 'mid';
  return 'slow';
}

function renderDomainCheckBadge(domain) {
  const res = state.drChecks[domain];
  if (!res) return '';
  if (res.ok) {
    const latHtml = res.status === 'suffix'
      ? '<span class="dr-lat fast">后缀</span>'
      : (typeof res.latency_ms === 'number'
        ? `<span class="dr-lat ${latencyClass(res.latency_ms)}">${res.latency_ms}ms</span>`
        : '');
    return `<span class="dr-status" title="${escapeHtml(res.message || '可正常连接')}"><span class="dr-mark-ok">✓</span>${latHtml}</span>`;
  }
  return `<span class="dr-status" title="${escapeHtml(res.message || '无法连接')}"><span class="dr-mark-fail">✕</span></span>`;
}

function collectGroupDomains(gid) {
  if (gid === DR_IP_GROUP_ID || gid === DR_REMOTE_APPS_GROUP_ID) return [];
  const info = getPresetInfo(gid);
  const list = info.domains.map(d => d.domain);
  (state.drData.custom_entries || []).forEach(e => {
    if (e.group === gid && !list.includes(e.domain)) list.push(e.domain);
  });
  return list;
}

function collectAllDirectDomains() {
  const all = [];
  const seen = new Set();
  getGroupIds().forEach(gid => {
    if (gid === DR_IP_GROUP_ID || gid === DR_REMOTE_APPS_GROUP_ID) return;
    collectGroupDomains(gid).forEach(d => {
      if (!seen.has(d)) { seen.add(d); all.push(d); }
    });
  });
  return all;
}

export async function runAllDirectDomainChecks() {
  if (state.drChecking) return;
  const normalDomains = [];
  const normalSeen = new Set();
  getGroupIds().forEach(gid => {
    if (gid === DR_IP_GROUP_ID || gid === DR_CN_IPV6_GROUP_ID || gid === DR_REMOTE_APPS_GROUP_ID) return;
    collectGroupDomains(gid).forEach(d => {
      if (!normalSeen.has(d)) { normalSeen.add(d); normalDomains.push(d); }
    });
  });
  const v6Domains = collectGroupDomains(DR_CN_IPV6_GROUP_ID);
  if (!normalDomains.length && !v6Domains.length) {
    toast('当前没有可检测的网站', true);
    return;
  }
  state.drChecking = true;
  renderDirectRules();
  try {
    const tasks = [];
    if (normalDomains.length) {
      tasks.push(request('/direct-rules/check', {
        method: 'POST',
        body: JSON.stringify({ domains: normalDomains, ipv6_only: false })
      }));
    }
    if (v6Domains.length) {
      tasks.push(request('/direct-rules/check', {
        method: 'POST',
        body: JSON.stringify({ domains: v6Domains, ipv6_only: true })
      }));
    }
    const responses = await Promise.all(tasks);
    let okTotal = 0;
    let failTotal = 0;
    responses.forEach(data => {
      (data.results || []).forEach(item => {
        if (item && item.domain) state.drChecks[item.domain] = item;
      });
      const s = data.summary || { ok: 0, fail: 0 };
      okTotal += Number(s.ok || 0);
      failTotal += Number(s.fail || 0);
    });
    toast(`全部网站检测完成：连通 ${okTotal}，失败 ${failTotal}`);
  } catch (err) {
    toast(err.message, true);
  } finally {
    state.drChecking = false;
    renderDirectRules();
  }
}

function summarizeChecks(domains) {
  let checked = 0, ok = 0, fail = 0;
  const lats = [];
  domains.forEach(d => {
    const r = state.drChecks[d];
    if (!r) return;
    checked += 1;
    if (r.ok) {
      ok += 1;
      if (typeof r.latency_ms === 'number') lats.push(r.latency_ms);
    } else {
      fail += 1;
    }
  });
  const avg = lats.length ? Math.round(lats.reduce((a, b) => a + b, 0) / lats.length) : null;
  return { total: domains.length, checked, ok, fail, avg };
}

export async function runDirectDomainCheck(domains, label, ipv6Only = false) {
  if (state.drChecking) return;
  if (!domains.length) {
    toast('当前没有可检测的网站', true);
    return;
  }
  state.drChecking = true;
  renderDirectRules();
  try {
    const data = await request('/direct-rules/check', {
      method: 'POST',
      body: JSON.stringify({ domains, ipv6_only: Boolean(ipv6Only) })
    });
    (data.results || []).forEach(item => {
      if (item && item.domain) state.drChecks[item.domain] = item;
    });
    const s = data.summary || { ok: 0, fail: 0 };
    toast(`${label}完成：连通 ${s.ok}，失败 ${s.fail}`);
  } catch (err) {
    toast(err.message, true);
  } finally {
    state.drChecking = false;
    renderDirectRules();
  }
}

export function renderDirectRules() {
  const rulesNav = $('#rules-nav');
  const rulesDetail = $('#rules-detail');
  if (!rulesNav || !rulesDetail) return;

  const groupIds = getGroupIds();
  const enabledSet = new Set(state.drData.enabled_groups || []);
  const disabledSet = new Set(state.drData.disabled_domains || []);
  const customEntries = state.drData.custom_entries || [];
  const activeCat = state.drActiveCat;

  const configuredUsers = state.users.filter(u => Array.isArray(u.direct_rule_groups) && u.direct_rule_groups.length > 0).length;
  const globalSummary = summarizeChecks(collectAllDirectDomains());
  const globalAvgHtml = globalSummary.avg !== null
    ? `<span class="dr-lat ${latencyClass(globalSummary.avg)}">均 ${globalSummary.avg}ms</span>`
    : '';
  const globalStatusHtml = state.drChecking
    ? '<span class="dr-mini-spin"></span><span class="v-sub" style="margin:0">检测中…</span>'
    : (globalSummary.checked
      ? `<span class="dr-stat-ok">✓ ${globalSummary.ok}</span><span class="dr-stat-fail">✕ ${globalSummary.fail}</span>${globalAvgHtml}`
      : `<span class="v-sub" style="margin:0">共 ${globalSummary.total} 站 · 未检测</span>`);

  rulesNav.innerHTML = groupIds.map(gid => {
    const info = getPresetInfo(gid);
    const isGroupOn = enabledSet.has(gid);
    const customInGroup = customEntries.filter(e => e.group === gid);
    const totalCount = info.domains.length + customInGroup.length;
    const onCount = info.domains.filter(d => !disabledSet.has(d.domain)).length
      + customInGroup.filter(e => e.enabled !== false).length;
    return `<div class="rule-cat-row${activeCat === gid ? ' active' : ''}">
      <button class="rule-cat${activeCat === gid ? ' active' : ''}" type="button" data-dr-cat="${escapeHtml(gid)}">
        <span class="u-minw0">
          <span class="rule-cat-title" style="display:block">${escapeHtml(info.title)}</span>
          <span class="rule-cat-sub" style="display:block">${isGroupOn ? `${onCount}/${totalCount} 生效` : '已关闭'}</span>
        </span>
      </button>
      <button class="switch${isGroupOn ? ' on' : ''}" type="button" role="switch" aria-checked="${isGroupOn}" data-dr-toggle-group="${escapeHtml(gid)}" aria-label="切换${escapeHtml(info.title)}全局开关"></button>
    </div>`;
  }).join('') + `
    <div class="rules-divider"></div>
    <div class="dr-global-check">
      <div class="dr-global-row">
        <div class="rule-cat-title">全局连通性</div>
        <button class="btn sm" type="button" data-dr-check-all="1" ${state.drChecking ? 'disabled' : ''}>${state.drChecking ? '检测中…' : '全部检测'}</button>
      </div>
      <div class="dr-global-stats">${globalStatusHtml}</div>
    </div>
    <div class="rule-cat-row${activeCat === 'users' ? ' active' : ''}">
      <button class="rule-cat${activeCat === 'users' ? ' active' : ''}" type="button" data-dr-cat="users">
        <span class="u-minw0">
          <span class="rule-cat-title" style="display:block">生效用户</span>
          <span class="rule-cat-sub" style="display:block">${configuredUsers}/${state.users.length} 人</span>
        </span>
        <span class="badge${configuredUsers ? ' good' : ''}">${configuredUsers}人</span>
      </button>
    </div>`;

  if (activeCat === 'users') {
    const userRows = state.users.map(u => {
      const uGroups = Array.isArray(u.direct_rule_groups) ? u.direct_rule_groups : [];
      const uname = escapeHtml(u.username);
      const allOn = groupIds.every(gid => uGroups.includes(gid));
      const pills = groupIds.map(gid => {
        const info = getPresetInfo(gid);
        const checked = uGroups.includes(gid);
        const gOff = !enabledSet.has(gid);
        return `<button class="grp-pill${checked ? ' on' : ''}${gOff ? ' global-off' : ''}" type="button"
          title="${gOff ? '该分组在左侧全局已关闭（取交集暂不生效）' : '点击切换该用户是否启用此分组'}"
          data-dr-user-pill="${uname}" data-dr-gid="${escapeHtml(gid)}">${checked ? '✓ ' : ''}${escapeHtml(info.title)}${gOff ? '（全局关）' : ''}</button>`;
      }).join('');
      return `<div class="site-item" style="flex-direction:column;align-items:stretch;gap:6px">
        <div style="display:flex;align-items:center;justify-content:space-between;gap:10px">
          <div style="display:flex;align-items:center;gap:10px;min-width:0">
            <div class="avatar${u.is_admin ? ' adm' : ''}" style="width:30px;height:30px;font-size:12px;border-radius:8px">${escapeHtml((u.username || '?').slice(0, 1).toUpperCase())}</div>
            <div style="min-width:0">
              <div class="site-name">${uname}${u.note ? ` <span class="v-sub" style="font-weight:400">· ${escapeHtml(u.note)}</span>` : ''}</div>
              <div class="v-sub" style="font-size:11px">${u.sub_mode === 'normal' ? '科学上网' : '校园免流'} · 已选 ${uGroups.length}/${groupIds.length} 组</div>
            </div>
          </div>
          <button class="btn sm" type="button" data-dr-user-all="${uname}">${allOn ? '清空' : '全选'}</button>
        </div>
        <div class="grp-pills">${pills}</div>
      </div>`;
    }).join('');

    rulesDetail.innerHTML = `
      <div class="rules-detail-head">
        <div>
          <strong style="font-size:16px">生效用户与分组配置</strong>
          <div class="v-sub">按用户勾选要启用的直连分组；与左侧分组的全局开关取交集生效</div>
        </div>
        <div style="display:flex;gap:8px">
          <button class="btn sm" type="button" data-dr-bulk-users="all">全员全选</button>
          <button class="btn sm" type="button" data-dr-bulk-users="none">全员清空</button>
        </div>
      </div>
      <div style="display:grid;gap:10px">${userRows || '<div class="v-sub">暂无用户</div>'}</div>`;
    return;
  }

  // Avoid destroying active typing focus when background polls update usersDirectSig.
  const activeEl = document.activeElement;
  if (activeEl && rulesDetail.contains(activeEl) && (activeEl.id === 'dr-new-domain' || activeEl.id === 'dr-new-label' || activeEl.id === 'dr-search-input')) {
    return;
  }

  const info = getPresetInfo(activeCat);
  const isGroupOn = enabledSet.has(activeCat);
  const isIpGroup = activeCat === DR_IP_GROUP_ID;
  const isCnV6Group = activeCat === DR_CN_IPV6_GROUP_ID;
  const isRemoteGroup = activeCat === DR_REMOTE_APPS_GROUP_ID;
  const isCustomGroup = activeCat === 'custom';
  const q = drSearchQuery.trim().toLowerCase();
  const matchesQ = (domain, label) => !q || String(domain || '').toLowerCase().includes(q) || String(label || '').toLowerCase().includes(q);
  const customInGroup = customEntries
    .map((entry, idx) => ({ entry, idx }))
    .filter(item => item.entry.group === activeCat && matchesQ(item.entry.domain, item.entry.label));

  const customCards = customInGroup.map(({ entry, idx }) => {
    const isOn = entry.enabled !== false;
    const isV6 = String(entry.domain || '').includes(':');
    const isPureV6 = isCnV6Group || (isCustomGroup && entry.mode === 'pure_ipv6');
    const tagHtml = isIpGroup
      ? `<span class="ip-fam${isV6 ? ' v6' : ''}" style="margin-left:5px">${isV6 ? 'IPv6' : 'IPv4'}</span>`
      : (isRemoteGroup
        ? '<span class="badge warn" style="font-size:10px;padding:1px 6px;margin-left:5px">双栈进程</span>'
        : (isPureV6
          ? '<span class="ip-fam v6" style="margin-left:5px">纯IPv6</span><span class="badge accent" style="font-size:10px;padding:1px 6px;margin-left:4px">新增</span>'
          : '<span class="badge warn" style="font-size:10px;padding:1px 6px;margin-left:5px">双栈</span><span class="badge accent" style="font-size:10px;padding:1px 6px;margin-left:4px">新增</span>'));
    const checkHtml = (isIpGroup || isRemoteGroup) ? '' : renderDomainCheckBadge(entry.domain);
    const modeToggleHtml = isCustomGroup
      ? `<button class="btn sm" type="button" data-dr-toggle-mode="${idx}" title="切换纯IPv6直连或双栈直连">${entry.mode === 'pure_ipv6' ? '切双栈' : '切纯v6'}</button>`
      : '';
    const ruleDisp = formatDirectRuleDisplay(activeCat, entry.domain, entry.mode || 'dual_stack');
    return `<div class="site-item${!isGroupOn || !isOn ? ' off' : ''}">
      <div style="min-width:0">
        <div class="site-name">${escapeHtml(entry.label || entry.domain)}${tagHtml}</div>
        <div class="site-domain">${escapeHtml(ruleDisp)}</div>
      </div>
      <div style="display:flex;align-items:center;gap:6px;flex:0 0 auto">
        ${checkHtml}
        ${modeToggleHtml}
        <button class="switch${isOn ? ' on' : ''}" type="button" role="switch" aria-checked="${isOn}" data-dr-toggle-custom="${idx}" aria-label="开关 ${escapeHtml(entry.domain)}"></button>
        <button class="btn sm danger" type="button" data-dr-del-custom="${idx}">删</button>
      </div>
    </div>`;
  }).join('');

  const presetCards = info.domains.filter(item => matchesQ(item.domain, item.label)).map(item => {
    const isOn = !disabledSet.has(item.domain);
    const v6Badge = isCnV6Group
      ? '<span class="ip-fam v6" style="margin-left:5px">纯IPv6</span>'
      : (isRemoteGroup ? '<span class="badge warn" style="font-size:10px;padding:1px 6px;margin-left:5px">双栈</span>' : '');
    const presetDisp = isRemoteGroup ? `PROCESS-NAME,${item.domain},DIRECT` : `DOMAIN-SUFFIX,${item.domain}`;
    return `<div class="site-item${!isGroupOn || !isOn ? ' off' : ''}">
      <div style="min-width:0">
        <div class="site-name">${escapeHtml(item.label || item.domain)}${v6Badge}</div>
        <div class="site-domain">${escapeHtml(presetDisp)}</div>
      </div>
      <div style="display:flex;align-items:center;gap:6px;flex:0 0 auto">
        ${isRemoteGroup ? '' : renderDomainCheckBadge(item.domain)}
        <button class="switch${isOn ? ' on' : ''}" type="button" role="switch" aria-checked="${isOn}" data-dr-toggle-preset="${escapeHtml(item.domain)}" aria-label="开关 ${escapeHtml(item.domain)}"></button>
      </div>
    </div>`;
  }).join('');

  let quickV6Html = '';
  if (isIpGroup) {
    const existingIps = new Set(customInGroup.map(item => String(item.entry.domain || '').toLowerCase()));
    const serverV6s = [];
    const seenV6 = new Set();
    (state.availableIps || []).forEach(item => {
      const ip = typeof item === 'string' ? item : (item && item.ip ? String(item.ip) : '');
      if (ip && ip.includes(':') && !seenV6.has(ip.toLowerCase())) {
        seenV6.add(ip.toLowerCase());
        serverV6s.push(ip);
      }
    });
    if (serverV6s.length) {
      const chips = serverV6s.map(ip => {
        const cidr = `${ip.toLowerCase()}/128`;
        const added = existingIps.has(cidr);
        return `<button class="preset-chip" type="button" data-dr-quick-v6="${escapeHtml(ip)}" ${added ? 'disabled' : ''}>${added ? '✓ 已添加 ' : '＋ 本机IPv6 '}${escapeHtml(ip)}</button>`;
      }).join('');
      quickV6Html = `<div class="preset-row" style="align-items:center"><span class="v-sub" style="font-size:11px;margin-right:2px">快捷填入本机公网IPv6（放行SSH与后台）：</span>${chips}</div>`;
    }
  }

  let batchBarHtml = '';
  if (!isIpGroup && !isRemoteGroup) {
    const groupDomains = collectGroupDomains(activeCat);
    const groupSummary = summarizeChecks(groupDomains);
    const groupAvgHtml = groupSummary.avg !== null
      ? `<span class="dr-lat ${latencyClass(groupSummary.avg)}">平均 ${groupSummary.avg}ms</span>`
      : '';
    const batchSummaryHtml = state.drChecking
      ? `<span class="dr-mini-spin"></span><span>${isCnV6Group ? '正在检测IPv6(AAAA)连通性与延迟…' : '正在检测网站连通性与延迟…'}</span>`
      : (groupSummary.checked
        ? `<span class="dr-stat-ok">✓ 连通 ${groupSummary.ok}</span><span class="dr-stat-fail">✕ 失败 ${groupSummary.fail}</span>${groupAvgHtml}`
        : `<span class="v-sub" style="margin:0">${isCnV6Group ? `本组共 ${groupSummary.total} 个网站 · 点击右侧按钮专门检测IPv6(AAAA)可用性（防止加入纯IPv4站）` : `本组共 ${groupSummary.total} 个网站 · 点击右侧按钮批量检测连通性与延迟`}</span>`);
    batchBarHtml = `<div class="dr-batch-bar">
      <div class="dr-batch-stats">${batchSummaryHtml}</div>
      <button class="btn sm" type="button" id="dr-check-group-btn" ${state.drChecking || !groupDomains.length ? 'disabled' : ''}>${state.drChecking ? '检测中…' : (isCnV6Group ? '批量检测本组IPv6' : '批量检测本组')}</button>
    </div>`;
  }

  const inputPlaceholder = isIpGroup
    ? '输入IPv4/IPv6地址或CIDR网段，如 2607:xxxx::1 或 202.118.0.0/19'
    : (isRemoteGroup
      ? '输入进程名，如 ToDesk.exe 或 GameViewer.exe'
      : `粘贴网址或域名添加到「${escapeHtml(info.title)}」，如 https://lib.neu.edu.cn/path`);
  const defaultPreview = isIpGroup
    ? '支持单个IPv4/IPv6（自动补/32或/128）、CIDR网段或Clash规则行，自动附加no-resolve并禁止0.0.0.0/0与::/0'
    : (isRemoteGroup
      ? '默认关闭；按进程名直连可能产生校园网IPv4流量，仅在明确需要时开启'
      : '自动提取根域名（如 lib.neu.edu.cn → neu.edu.cn，edu.cn 保持不变）');
  const emptyHint = isIpGroup
    ? '暂无IP直连规则，在上方输入IP/网段或点击本机IPv6快捷按钮即可添加'
    : (isRemoteGroup ? '暂无自定义远控进程' : '暂无网站，在上方输入网址或域名即可添加');

  rulesDetail.innerHTML = `
    <div class="rules-detail-head">
      <div>
        <strong style="font-size:16px">${escapeHtml(info.title)}</strong>
        <div class="v-sub">${escapeHtml(info.desc)}${isIpGroup ? '' : ' · 可单独开关任意网站，或直接向本组新增网站'}</div>
      </div>
      <span class="badge${isGroupOn ? ' good' : ''}">${isGroupOn ? '本组生效中' : '本组已关闭'}</span>
    </div>
    <div class="add-bar">
      <input class="input" id="dr-new-domain" aria-label="直连域名或IP地址" placeholder="${inputPlaceholder}" autocomplete="off">
      <input class="input" id="dr-new-label" aria-label="备注名（可选）" maxlength="64" placeholder="备注名（可选）" autocomplete="off">
      <button class="btn primary" type="button" id="dr-add-btn">＋ 添加到此分组</button>
    </div>
    <div class="add-preview" id="dr-add-preview">${defaultPreview}</div>
    ${quickV6Html}
    ${batchBarHtml}
    <div class="dr-search-row">
      ${iconSvg('search', 14)}
      <input class="input dr-search-input" id="dr-search-input" type="search" value="${escapeHtml(drSearchQuery)}" placeholder="搜索当前分组内的域名、IP、进程名或备注" aria-label="搜索规则">
    </div>
    <div class="site-list">${customCards}${presetCards || (!customCards ? `<div class="v-sub u-span-all">${q ? '未找到匹配规则' : emptyHint}</div>` : '')}</div>`;
}

export async function addDirectRuleFromBar() {
  const domainInput = $('#dr-new-domain');
  const labelInput = $('#dr-new-label');
  if (!domainInput) return;
  const gid = state.drActiveCat;
  const isIpGroup = gid === DR_IP_GROUP_ID;
  const isRemoteGroup = gid === DR_REMOTE_APPS_GROUP_ID;
  let value = '';
  if (isIpGroup) {
    const parsed = normalizeDirectIpInput(domainInput.value);
    if (!parsed.value) {
      toast(parsed.error || '请输入有效的IPv4/IPv6地址或CIDR网段', true);
      domainInput.focus();
      return;
    }
    value = parsed.value;
  } else if (isRemoteGroup) {
    const rawProc = domainInput.value.trim().replace(/^-\s*/, '').replace(/^PROCESS-NAME,/i, '').split(',')[0].trim();
    if (!/^[A-Za-z0-9][A-Za-z0-9._\-]{0,127}$/.test(rawProc)) {
      toast('请输入合法进程名（如 ToDesk.exe）', true);
      domainInput.focus();
      return;
    }
    value = rawProc;
  } else {
    value = normalizeRootDomain(domainInput.value);
    if (!value) {
      toast('请输入有效的域名或网址', true);
      domainInput.focus();
      return;
    }
  }
  const info = getPresetInfo(gid);
  if (info.domains.some(d => d.domain === value)) {
    toast(`${value} 已在本组内置名单中`, true);
    return;
  }
  if ((state.drData.custom_entries || []).some(e => e.group === gid && e.domain.toLowerCase() === value.toLowerCase())) {
    toast(`${value} 已存在于本组`, true);
    return;
  }
  const label = (labelInput ? labelInput.value.trim() : '') || value;
  const nextEntries = [{ group: gid, domain: value, label, enabled: true }, ...(state.drData.custom_entries || [])];
  const ok = await saveDirectRules({
    enabled_groups: state.drData.enabled_groups,
    disabled_domains: state.drData.disabled_domains,
    custom_entries: nextEntries
  }, `已添加 ${formatDirectRuleDisplay(gid, value)}`);
  if (ok && $('#dr-new-domain')) {
    $('#dr-new-domain').value = '';
    if ($('#dr-new-label')) $('#dr-new-label').value = '';
  }
}

export async function patchUserDirectGroups(username, groups, msg) {
  const res = await mutate(
    `/users/${encodeURIComponent(username)}/direct-rules`,
    'PATCH',
    { groups },
    msg
  );
  if (res) renderDirectRules();
}

function resolveGroupId(raw) {
  const key = String(raw || '').trim().toLowerCase();
  return GROUP_ALIAS_MAP[key] || '';
}

function parseEnabledFlag(val, fallback = true) {
  if (val === undefined || val === null || val === '') return fallback;
  if (typeof val === 'boolean') return val;
  const s = String(val).trim().toLowerCase();
  if (['0', 'false', 'no', 'off', 'n', '停用', '关闭', '关'].includes(s)) return false;
  if (['1', 'true', 'yes', 'on', 'y', '启用', '开启', '开'].includes(s)) return true;
  return fallback;
}

function normalizeProcessInput(raw) {
  let s = String(raw || '').trim();
  if (!s) return '';
  s = s.replace(/^-\s*/, '').trim();
  const m = /^PROCESS-NAME\s*,\s*([^,\s#]+)/i.exec(s);
  if (m) s = m[1].trim();
  if (!/^[A-Za-z0-9._\-]{1,128}$/.test(s)) return '';
  if (s.includes('/') || s.includes('\\') || s.startsWith('.') || s.endsWith('.')) return '';
  return s;
}

function normalizeRuleValueForGroup(gid, raw) {
  if (gid === DR_IP_GROUP_ID) return normalizeDirectIpInput(raw).value;
  if (gid === DR_REMOTE_APPS_GROUP_ID) return normalizeProcessInput(raw);
  return normalizeRootDomain(raw);
}

function normalizeDirectMode(gid, rawMode) {
  if (gid === DR_CN_IPV6_GROUP_ID) return 'pure_ipv6';
  if (gid === 'custom' && String(rawMode || '').trim() === 'pure_ipv6') return 'pure_ipv6';
  return 'dual_stack';
}

function collectAllDirectRuleItems() {
  const groupIds = getGroupIds();
  const disabledSet = new Set(state.drData.disabled_domains || []);
  const customEntries = state.drData.custom_entries || [];
  const items = [];
  for (const gid of groupIds) {
    const info = getPresetInfo(gid);
    for (const d of info.domains) {
      items.push({
        group: gid,
        groupTitle: info.title,
        domain: d.domain,
        label: d.label || d.domain,
        enabled: !disabledSet.has(d.domain),
        mode: normalizeDirectMode(gid, gid === DR_CN_IPV6_GROUP_ID ? 'pure_ipv6' : 'dual_stack')
      });
    }
    for (const c of customEntries) {
      if (c.group !== gid) continue;
      items.push({
        group: gid,
        groupTitle: info.title,
        domain: c.domain,
        label: c.label || c.domain,
        enabled: c.enabled !== false,
        mode: normalizeDirectMode(gid, c.mode)
      });
    }
  }
  return items;
}

export function initRules() {
  const rulesNav = $('#rules-nav');
  const rulesDetail = $('#rules-detail');
  const importDialog = $('#import-dialog');

  if (rulesNav) {
    rulesNav.addEventListener('click', async e => {
      const checkAllBtn = e.target.closest('[data-dr-check-all]');
      if (checkAllBtn) {
        e.stopPropagation();
        await runAllDirectDomainChecks();
        return;
      }
      const sw = e.target.closest('[data-dr-toggle-group]');
      if (sw) {
        e.stopPropagation();
        const gid = sw.dataset.drToggleGroup;
        const set = new Set(state.drData.enabled_groups || []);
        const turningOn = !set.has(gid);
        if (turningOn) set.add(gid); else set.delete(gid);
        const info = getPresetInfo(gid);
        await saveDirectRules({
          enabled_groups: Array.from(set),
          disabled_domains: state.drData.disabled_domains,
          custom_entries: state.drData.custom_entries
        }, `已${turningOn ? '开启' : '关闭'}「${info.title}」`);
        return;
      }
      const cat = e.target.closest('[data-dr-cat]');
      if (cat) {
        state.drActiveCat = cat.dataset.drCat;
        renderDirectRules();
      }
    });
  }

  if (rulesDetail) {
    rulesDetail.addEventListener('input', e => {
      if (e.target.id === 'dr-search-input') {
        drSearchQuery = e.target.value;
        const pos = e.target.selectionStart;
        const listEl = rulesDetail.querySelector('.site-list');
        if (listEl) {
          const q = drSearchQuery.trim().toLowerCase();
          const match = (d, l) => !q || String(d || '').toLowerCase().includes(q) || String(l || '').toLowerCase().includes(q);
          listEl.querySelectorAll('.site-item').forEach(card => {
            const title = (card.querySelector('.site-name') || {}).textContent || '';
            const dom = (card.querySelector('.site-domain') || {}).textContent || '';
            card.style.display = match(dom, title) ? '' : 'none';
          });
        }
        if (typeof pos === 'number') {
          try { e.target.setSelectionRange(pos, pos); } catch (_) {}
        }
        return;
      }
      if (e.target.id !== 'dr-new-domain') return;
      const preview = $('#dr-add-preview');
      if (!preview) return;
      const raw = e.target.value.trim();
      const isIpGroup = state.drActiveCat === DR_IP_GROUP_ID;
      const isRemoteGroup = state.drActiveCat === DR_REMOTE_APPS_GROUP_ID;
      if (!raw) {
        preview.className = 'add-preview';
        preview.textContent = isIpGroup
          ? '支持单个IPv4/IPv6（自动补/32或/128）、CIDR网段或Clash规则行，自动附加no-resolve并禁止0.0.0.0/0与::/0'
          : (isRemoteGroup
            ? '默认关闭；按进程名直连可能产生校园网IPv4流量，仅在明确需要时开启'
            : '自动提取根域名（如 lib.neu.edu.cn → neu.edu.cn，edu.cn 保持不变）');
        return;
      }
      if (isIpGroup) {
        const parsed = normalizeDirectIpInput(raw);
        if (parsed.value) {
          preview.className = 'add-preview ok';
          preview.textContent = `将添加：${parsed.rule}`;
        } else {
          preview.className = 'add-preview err';
          preview.textContent = parsed.error || '请输入有效的IPv4/IPv6地址或CIDR网段';
        }
        return;
      }
      if (state.drActiveCat === DR_REMOTE_APPS_GROUP_ID) {
        const rawProc = raw.replace(/^-\s*/, '').replace(/^PROCESS-NAME,/i, '').split(',')[0].trim();
        if (/^[A-Za-z0-9][A-Za-z0-9._\-]{0,127}$/.test(rawProc)) {
          preview.className = 'add-preview ok';
          preview.textContent = `将添加：PROCESS-NAME,${rawProc},DIRECT`;
        } else {
          preview.className = 'add-preview err';
          preview.textContent = '请输入合法进程名（如 ToDesk.exe）';
        }
        return;
      }
      const dom = normalizeRootDomain(raw);
      if (dom) {
        preview.className = 'add-preview ok';
        preview.textContent = `将添加：DOMAIN-SUFFIX,${dom}`;
      } else {
        preview.className = 'add-preview err';
        preview.textContent = '请输入有效域名或网址（不支持纯 IP 或非法字符）';
      }
    });

    rulesDetail.addEventListener('keydown', e => {
      if (e.key === 'Enter' && (e.target.id === 'dr-new-domain' || e.target.id === 'dr-new-label')) {
        e.preventDefault();
        addDirectRuleFromBar();
      }
    });

    rulesDetail.addEventListener('click', async e => {
      const btn = e.target.closest('button');
      if (!btn) return;
      if (btn.id === 'dr-add-btn') {
        await addDirectRuleFromBar();
        return;
      }
      if (btn.dataset.drQuickV6) {
        const rawIp = btn.dataset.drQuickV6;
        const parsed = normalizeDirectIpInput(rawIp);
        if (!parsed.value) {
          toast(parsed.error || '无效的IPv6地址', true);
          return;
        }
        if ((state.drData.custom_entries || []).some(item => item.group === DR_IP_GROUP_ID && item.domain.toLowerCase() === parsed.value.toLowerCase())) {
          toast(`${parsed.value} 已存在于IP直连分组`, true);
          return;
        }
        const nextEntries = [
          { group: DR_IP_GROUP_ID, domain: parsed.value, label: '本机服务器IPv6', enabled: true },
          ...(state.drData.custom_entries || [])
        ];
        await saveDirectRules({
          enabled_groups: state.drData.enabled_groups,
          disabled_domains: state.drData.disabled_domains,
          custom_entries: nextEntries
        }, `已添加 ${parsed.rule}`);
        return;
      }
      if (btn.id === 'dr-check-group-btn') {
        const info = getPresetInfo(state.drActiveCat);
        const ipv6Only = state.drActiveCat === DR_CN_IPV6_GROUP_ID;
        await runDirectDomainCheck(
          collectGroupDomains(state.drActiveCat),
          `「${info.title}」${ipv6Only ? 'IPv6检测' : '检测'}`,
          ipv6Only
        );
        return;
      }
      if (btn.dataset.drTogglePreset) {
        const dom = btn.dataset.drTogglePreset;
        const set = new Set(state.drData.disabled_domains || []);
        const turningOn = set.has(dom);
        if (turningOn) set.delete(dom); else set.add(dom);
        await saveDirectRules({
          enabled_groups: state.drData.enabled_groups,
          disabled_domains: Array.from(set),
          custom_entries: state.drData.custom_entries
        }, `${dom} 已${turningOn ? '启用' : '停用'}`);
        return;
      }
      if (btn.dataset.drToggleMode !== undefined) {
        const idx = Number(btn.dataset.drToggleMode);
        const next = (state.drData.custom_entries || []).map((item, i) => {
          if (i !== idx) return item;
          const nextMode = item.mode === 'pure_ipv6' ? 'dual_stack' : 'pure_ipv6';
          return { ...item, mode: nextMode };
        });
        const target = next[idx];
        await saveDirectRules({
          enabled_groups: state.drData.enabled_groups,
          disabled_domains: state.drData.disabled_domains,
          custom_entries: next
        }, target ? `${target.domain} 已切换为${target.mode === 'pure_ipv6' ? '纯IPv6直连' : '双栈直连'}` : '已更新');
        return;
      }
      if (btn.dataset.drToggleCustom !== undefined) {
        const idx = Number(btn.dataset.drToggleCustom);
        const next = (state.drData.custom_entries || []).map((item, i) => (
          i === idx ? { ...item, enabled: item.enabled === false } : item
        ));
        const target = next[idx];
        await saveDirectRules({
          enabled_groups: state.drData.enabled_groups,
          disabled_domains: state.drData.disabled_domains,
          custom_entries: next
        }, target ? `${target.domain} 已${target.enabled ? '启用' : '停用'}` : '已更新');
        return;
      }
      if (btn.dataset.drDelCustom !== undefined) {
        const idx = Number(btn.dataset.drDelCustom);
        const removed = (state.drData.custom_entries || [])[idx];
        const next = (state.drData.custom_entries || []).filter((_, i) => i !== idx);
        const ok = await saveDirectRules({
          enabled_groups: state.drData.enabled_groups,
          disabled_domains: state.drData.disabled_domains,
          custom_entries: next
        });
        if (ok && removed) {
          toast(`已删除 ${removed.domain}`, false, {
            label: '撤销',
            onClick: async () => {
              const restored = [...(state.drData.custom_entries || [])];
              restored.splice(Math.min(idx, restored.length), 0, removed);
              await saveDirectRules({
                enabled_groups: state.drData.enabled_groups,
                disabled_domains: state.drData.disabled_domains,
                custom_entries: restored
              }, `已恢复 ${removed.domain}`);
            }
          });
        }
        return;
      }
      if (btn.dataset.drUserPill) {
        const uname = btn.dataset.drUserPill;
        const gid = btn.dataset.drGid;
        const user = state.users.find(u => u.username === uname);
        if (!user) return;
        const set = new Set(Array.isArray(user.direct_rule_groups) ? user.direct_rule_groups : []);
        if (set.has(gid)) set.delete(gid); else set.add(gid);
        await patchUserDirectGroups(uname, Array.from(set), `已更新 ${uname} 的直连分组`);
        return;
      }
      if (btn.dataset.drUserAll) {
        const uname = btn.dataset.drUserAll;
        const user = state.users.find(u => u.username === uname);
        if (!user) return;
        const allIds = getGroupIds();
        const cur = Array.isArray(user.direct_rule_groups) ? user.direct_rule_groups : [];
        const next = allIds.every(id => cur.includes(id)) ? [] : [...allIds];
        await patchUserDirectGroups(uname, next, `已${next.length ? '全选' : '清空'} ${uname} 的直连分组`);
        return;
      }
      if (btn.dataset.drBulkUsers) {
        const selectAll = btn.dataset.drBulkUsers === 'all';
        const targetGroups = selectAll ? [...getGroupIds()] : [];
        if (state.busy) return;
        state.busy = true;
        const bulkBtns = rulesDetail.querySelectorAll('[data-dr-bulk-users]');
        bulkBtns.forEach(b => { b.disabled = true; });
        let failCount = 0;
        try {
          for (const u of state.users) {
            try {
              await request(`/users/${encodeURIComponent(u.username)}/direct-rules`, {
                method: 'PATCH',
                body: JSON.stringify({ groups: targetGroups })
              });
            } catch (_) {
              failCount += 1;
            }
          }
          if (failCount === 0) {
            toast(selectAll ? '已为全部用户全选直连分组' : '已为全部用户清空直连分组');
          } else {
            toast(`批量更新完成，${failCount}人失败`, true);
          }
        } finally {
          state.busy = false;
          bulkBtns.forEach(b => { b.disabled = false; });
          await reloadUsers(true);
          renderDirectRules();
        }
      }
    });
  }

  const importBtn = $('#dr-import-btn');
  if (importBtn && importDialog) {
    importBtn.addEventListener('click', () => {
      const fallbackGid = state.drActiveCat === 'users' ? 'custom' : state.drActiveCat;
      const info = getPresetInfo(fallbackGid);
      const gCount = getGroupIds().length;
      $('#imp-title').textContent = '导入直连规则';
      $('#imp-desc').textContent = `支持一次导入全部${gCount}个分组，自动去重并保留进程名大小写；省略分组列时默认归入「${info.title}」。`;
      $('#imp-overwrite').checked = false;
      importDialog.showModal();
    });
  }

  const csvTplBtn = $('#imp-csv-tpl-btn');
  if (csvTplBtn) {
    csvTplBtn.addEventListener('click', () => {
      const lines = [
        'group,domain,label,enabled',
        '中文论文库,https://www.cnki.net,中国知网,1',
        '英文论文库,https://ieeexplore.ieee.org/document/123,IEEE Xplore,1',
        '教育网 edu.cn,edu.cn,中国教育科研网,1',
        '自定义直连网站,https://lib.neu.edu.cn,东北大学图书馆,1',
        'IP直连,202.118.0.0/19,东北大学校园网段,1'
      ];
      const csv = '\uFEFF' + lines.join('\r\n') + '\r\n';
      downloadBlob(csv, 'direct-rules-template.csv', 'text/csv;charset=utf-8');
    });
  }

  const pickFileBtn = $('#imp-pick-file-btn');
  if (pickFileBtn && importDialog) {
    pickFileBtn.addEventListener('click', () => {
      importDialog.close();
      $('#dr-file-input').click();
    });
  }

  const fileInput = $('#dr-file-input');
  if (fileInput) {
    fileInput.addEventListener('change', e => {
      const input = e.target;
      const file = input.files && input.files[0];
      if (!file) return;
      const overwrite = Boolean($('#imp-overwrite') && $('#imp-overwrite').checked);
      const reader = new FileReader();
      reader.onload = async () => {
        const text = String(reader.result || '');
        const fallbackGid = state.drActiveCat === 'users' ? 'custom' : state.drActiveCat;
        const groupIds = getGroupIds();
        const validGroupSet = new Set(groupIds);

        const rawRecords = [];
        let fileEnabledGroups = null;
        let fileDisabledDomains = null;

        const fname = file.name.toLowerCase();
        if (fname.endsWith('.json')) {
          try {
            const obj = JSON.parse(text);
            if (obj && !Array.isArray(obj)) {
              if (Array.isArray(obj.enabled_groups)) {
                fileEnabledGroups = obj.enabled_groups.map(resolveGroupId).filter(g => validGroupSet.has(g));
              }
              if (Array.isArray(obj.disabled_domains)) {
                fileDisabledDomains = obj.disabled_domains
                  .map(raw => (raw && typeof raw === 'string' && /\.exe$/i.test(raw.trim()))
                    ? normalizeProcessInput(raw)
                    : (normalizeRootDomain(raw) || normalizeProcessInput(raw)))
                  .filter(Boolean);
              }
            }
            const list = Array.isArray(obj)
              ? obj
              : (Array.isArray(obj.items) ? obj.items : (obj.custom_entries || obj.sites || obj.domains || []));
            list.forEach(item => {
              if (typeof item === 'string') {
                rawRecords.push({ group: fallbackGid, domain: item, label: '', enabled: true, mode: '' });
              } else if (item && typeof item === 'object') {
                const g = resolveGroupId(item.group) || fallbackGid;
                rawRecords.push({
                  group: g,
                  domain: item.domain,
                  label: item.label || item.name || '',
                  enabled: parseEnabledFlag(item.enabled, true),
                  mode: item.mode || ''
                });
              }
            });
          } catch (_) {
            toast('JSON文件解析失败', true);
            input.value = '';
            return;
          }
        } else if (fname.endsWith('.csv')) {
          text.replace(/^\uFEFF/, '').split(/\r?\n/).forEach(line => {
            const trimmed = line.trim();
            if (!trimmed) return;
            const cols = parseCsvLine(trimmed);
            if (!cols.length || !cols[0]) return;
            if (/^(group|分组|组|domain|域名|网站)$/i.test(cols[0]) && (!cols[1] || /^(domain|域名|网站|label|备注)$/i.test(cols[1]))) {
              return;
            }
            if (cols.length >= 5) {
              const g = resolveGroupId(cols[0]) || fallbackGid;
              rawRecords.push({ group: g, domain: cols[1], label: cols[2] || '', enabled: parseEnabledFlag(cols[3], true), mode: cols[4] || '' });
            } else if (cols.length === 4) {
              const g = resolveGroupId(cols[0]) || fallbackGid;
              rawRecords.push({ group: g, domain: cols[1], label: cols[2] || '', enabled: parseEnabledFlag(cols[3], true), mode: '' });
            } else if (cols.length === 3) {
              const g0 = resolveGroupId(cols[0]);
              if (g0) {
                rawRecords.push({ group: g0, domain: cols[1], label: cols[2] || '', enabled: true, mode: '' });
              } else {
                rawRecords.push({ group: fallbackGid, domain: cols[0], label: cols[1] || '', enabled: parseEnabledFlag(cols[2], true), mode: '' });
              }
            } else if (cols.length === 2) {
              const g0 = resolveGroupId(cols[0]);
              const validCol1 = g0 ? Boolean(normalizeRuleValueForGroup(g0, cols[1])) : false;
              if (g0 && validCol1) {
                rawRecords.push({ group: g0, domain: cols[1], label: '', enabled: true, mode: '' });
              } else {
                rawRecords.push({ group: fallbackGid, domain: cols[0], label: cols[1] || '', enabled: true, mode: '' });
              }
            } else {
              rawRecords.push({ group: fallbackGid, domain: cols[0], label: '', enabled: true, mode: '' });
            }
          });
        } else {
          text.split(/\r?\n/).forEach(line => {
            const trimmed = line.trim();
            if (!trimmed || trimmed.startsWith('#') || /^payload\s*:/i.test(trimmed)) return;
            const ipm = /IP-CIDR6?\s*,\s*([^,\s#]+)/i.exec(trimmed);
            if (ipm) {
              rawRecords.push({ group: DR_IP_GROUP_ID, domain: ipm[1], label: '', enabled: true, mode: 'dual_stack' });
              return;
            }
            const pm = /PROCESS-NAME\s*,\s*([^,\s#]+)/i.exec(trimmed);
            if (pm) {
              rawRecords.push({ group: DR_REMOTE_APPS_GROUP_ID, domain: pm[1], label: '', enabled: true, mode: 'dual_stack' });
              return;
            }
            const m = /DOMAIN(?:-SUFFIX)?\s*,\s*([^,\s#]+)/i.exec(trimmed);
            rawRecords.push({ group: fallbackGid, domain: m ? m[1] : trimmed, label: '', enabled: true, mode: '' });
          });
        }

        input.value = '';

        const presetMap = {};
        for (const gid of groupIds) {
          presetMap[gid] = new Set(getPresetInfo(gid).domains.map(d => gid === DR_REMOTE_APPS_GROUP_ID ? d.domain.toLowerCase() : d.domain.toLowerCase()));
        }
        const presetCanonical = {};
        for (const gid of groupIds) {
          presetCanonical[gid] = new Map(getPresetInfo(gid).domains.map(d => [d.domain.toLowerCase(), d.domain]));
        }

        const nextEnabledGroups = (overwrite && fileEnabledGroups !== null)
          ? fileEnabledGroups
          : [...(state.drData.enabled_groups || [])];
        const nextDisabledSet = new Set((overwrite && fileDisabledDomains !== null)
          ? fileDisabledDomains
          : (state.drData.disabled_domains || []));

        const customMap = new Map();
        const entryKey = (g, d) => `${g}::${g === DR_REMOTE_APPS_GROUP_ID ? String(d).toLowerCase() : d}`;
        if (!overwrite) {
          for (const c of (state.drData.custom_entries || [])) {
            customMap.set(entryKey(c.group, c.domain), { ...c, mode: normalizeDirectMode(c.group, c.mode) });
          }
        }

        let addedCount = 0;
        let updatedCount = 0;
        let skippedCount = 0;
        const touchedGroups = new Set();

        for (const rec of rawRecords) {
          const gid = validGroupSet.has(rec.group) ? rec.group : fallbackGid;
          const dom = normalizeRuleValueForGroup(gid, rec.domain);
          if (!dom) { skippedCount++; continue; }
          touchedGroups.add(gid);
          const lookupDom = dom.toLowerCase();
          if (presetMap[gid] && presetMap[gid].has(lookupDom)) {
            const canonical = presetCanonical[gid].get(lookupDom) || dom;
            const wasDisabled = nextDisabledSet.has(canonical);
            if (rec.enabled) nextDisabledSet.delete(canonical);
            else nextDisabledSet.add(canonical);
            if (wasDisabled === rec.enabled) updatedCount++;
            continue;
          }
          const key = entryKey(gid, dom);
          const label = String(rec.label || '').trim();
          if (customMap.has(key)) {
            const prev = customMap.get(key);
            const nextLabel = label || prev.label || dom;
            const nextEnabled = rec.enabled !== false;
            const nextMode = rec.mode ? normalizeDirectMode(gid, rec.mode) : normalizeDirectMode(gid, prev.mode);
            if (prev.label !== nextLabel || (prev.enabled !== false) !== nextEnabled || normalizeDirectMode(gid, prev.mode) !== nextMode) {
              customMap.set(key, { group: gid, domain: dom, label: nextLabel, enabled: nextEnabled, mode: nextMode });
              updatedCount++;
            }
          } else {
            customMap.set(key, { group: gid, domain: dom, label: label || dom, enabled: rec.enabled !== false, mode: normalizeDirectMode(gid, rec.mode) });
            addedCount++;
          }
        }

        if (!overwrite && addedCount === 0 && updatedCount === 0) {
          toast(`未发现可新增或更新的有效规则${skippedCount ? `（跳过 ${skippedCount} 条无效）` : ''}`, true);
          return;
        }

        const summary = overwrite
          ? `已整机还原：新增 ${addedCount} 条、更新 ${updatedCount} 条（涉及 ${touchedGroups.size} 个分组）`
          : `已导入：新增 ${addedCount} 条、更新 ${updatedCount} 条（涉及 ${touchedGroups.size} 个分组）`;
        await saveDirectRules({
          enabled_groups: nextEnabledGroups,
          disabled_domains: Array.from(nextDisabledSet),
          custom_entries: Array.from(customMap.values())
        }, skippedCount ? `${summary}，跳过 ${skippedCount} 条无效` : summary);
      };
      reader.readAsText(file);
    });
  }

  const exportCsvBtn = $('#dr-export-csv-btn');
  if (exportCsvBtn) {
    exportCsvBtn.addEventListener('click', () => {
      const items = collectAllDirectRuleItems();
      const rows = ['group,domain,label,enabled,mode'];
      for (const it of items) {
        rows.push([
          csvEscape(it.groupTitle),
          csvEscape(it.domain),
          csvEscape(it.label),
          it.enabled ? '1' : '0',
          csvEscape(it.mode || 'dual_stack')
        ].join(','));
      }
      const csv = '\uFEFF' + rows.join('\r\n') + '\r\n';
      downloadBlob(csv, 'direct-rules-all.csv', 'text/csv;charset=utf-8');
      toast(`已导出全部${getGroupIds().length}个分组共${items.length}条规则（CSV）`);
    });
  }

  const exportJsonBtn = $('#dr-export-json-btn');
  if (exportJsonBtn) {
    exportJsonBtn.addEventListener('click', () => {
      const items = collectAllDirectRuleItems();
      const payload = {
        version: 2,
        exported_at: new Date().toISOString(),
        enabled_groups: state.drData.enabled_groups || [],
        disabled_domains: state.drData.disabled_domains || [],
        custom_entries: state.drData.custom_entries || [],
        items: items.map(({ group, domain, label, enabled, mode }) => ({ group, domain, label, enabled, mode }))
      };
      downloadBlob(JSON.stringify(payload, null, 2), 'direct-rules-backup.json', 'application/json');
      toast(`已导出全部${getGroupIds().length}个分组共${items.length}条规则（JSON）`);
    });
  }
}
