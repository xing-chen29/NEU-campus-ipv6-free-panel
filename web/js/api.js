export const $ = sel => document.querySelector(sel);
export const $$ = sel => document.querySelectorAll(sel);

export const QOS_PROFILES = {
  balanced: { label: '均衡', admin: 45, vip: 35, standard: 20 },
  admin_first: { label: '管理员优先', admin: 60, vip: 25, standard: 15 },
  dual_high: { label: '高优双保', admin: 40, vip: 45, standard: 15 },
  fair: { label: '多人平分', admin: 34, vip: 33, standard: 33 }
};

export const state = {
  users: [],
  availableIps: [],
  tcSupported: false,
  todayCn: '',
  activeTab: 'main',
  viewMode: 'card',
  priorityFilter: 'all',
  drawerUser: null,
  resetResultUrl: '',
  busy: false,
  loading: false,
  sysLoading: false,
  signature: '',
  usersDirectSig: '',
  settingsHydrated: false,
  settingsDirty: false,
  autoDisable: false,
  ipv4LeakAlertMb: 10,
  qosEnabled: true,
  qosTotalMbps: 500,
  qosProfile: 'balanced',
  qosWeights: { admin: 45, vip: 35, standard: 20 },
  qosDirty: false,
  nightFreeEnabled: false,
  nightFreeStart: '00:00',
  nightFreeEnd: '05:00',
  nightFreeStartDelayMin: 2,
  nightFreeEndLeadMin: 5,
  nightFreeEffectiveStart: '00:02',
  nightFreeEffectiveEnd: '04:55',
  nightFreeActiveNow: false,
  nightFreeDirty: false,
  wave: Array(60).fill(0),
  histUser: '',
  histUserSig: '',
  histLoading: false,
  histSeries: [],
  drLoaded: false,
  drLoading: false,
  drSaving: false,
  drChecking: false,
  drChecks: {},
  drActiveCat: 'cn_papers',
  drData: {
    presets: {},
    enabled_groups: ['custom'],
    disabled_domains: [],
    custom_entries: [],
    all_groups: ['cn_papers', 'en_papers', 'campus_common', 'custom', 'direct_ips', 'cn_ipv6', 'remote_apps']
  }
};

const appHooks = {
  reloadUsers: null,
  onTabChange: null
};

export function registerAppHooks(hooks = {}) {
  if (typeof hooks.reloadUsers === 'function') appHooks.reloadUsers = hooks.reloadUsers;
  if (typeof hooks.onTabChange === 'function') appHooks.onTabChange = hooks.onTabChange;
}

export async function reloadUsers(showError = true) {
  if (typeof appHooks.reloadUsers === 'function') {
    return appHooks.reloadUsers(showError);
  }
  return undefined;
}

let toastTimer = null;

export function applyTheme(theme) {
  const isDark = theme === 'dark';
  if (isDark) document.documentElement.setAttribute('data-theme', 'dark');
  else document.documentElement.removeAttribute('data-theme');
  const themeBtn = $('#theme-btn');
  if (themeBtn) themeBtn.textContent = isDark ? '浅色' : '深色';
  try { localStorage.setItem('sb_admin_theme', isDark ? 'dark' : 'light'); } catch (_) {}
}

export function switchTab(tabId) {
  state.activeTab = tabId;
  $$('.pill-tab').forEach(btn => btn.classList.toggle('active', btn.dataset.tab === tabId));
  $$('.view').forEach(view => view.classList.toggle('active', view.id === `tab-${tabId}`));
  if (typeof appHooks.onTabChange === 'function') {
    appHooks.onTabChange(tabId);
  }
}

export const escapeHtml = val => String(val ?? '').replace(/[&<>"']/g, ch => (
  { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[ch]
));

export function formatBytes(val) {
  const bytes = Number(val || 0);
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  if (!Number.isFinite(bytes) || bytes <= 0) return '0 B';
  const idx = Math.min(Math.floor(Math.log(bytes) / Math.log(1024)), units.length - 1);
  return `${(bytes / (1024 ** idx)).toFixed(idx < 3 ? 1 : 2)} ${units[idx]}`;
}

export function formatSpeed(val) {
  if (val === null || val === undefined) return '—';
  const bps = Number(val);
  if (!Number.isFinite(bps) || bps < 0) return '—';
  if (bps < 1024) return `${Math.round(bps)} B/s`;
  return `${formatBytes(bps)}/s`;
}

export function getTodayCn() {
  if (state.todayCn && /^\d{4}-\d{2}-\d{2}$/.test(state.todayCn)) return state.todayCn;
  return new Date(Date.now() + 8 * 3600 * 1000).toISOString().slice(0, 10);
}

export function parseYmdUtc(str) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(str || '');
  if (!m) return null;
  return Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]));
}

export function toast(msg, isError = false, action = null) {
  const el = $('#toast');
  if (!el) return;
  el.textContent = '';
  const span = document.createElement('span');
  span.textContent = msg;
  el.appendChild(span);
  if (action && action.label && typeof action.onClick === 'function') {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'toast-action';
    btn.textContent = action.label;
    btn.addEventListener('click', () => {
      el.className = 'toast';
      clearTimeout(toastTimer);
      action.onClick();
    });
    el.appendChild(btn);
  }
  el.className = `toast show${isError ? ' error' : ''}`;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { el.className = 'toast'; }, action ? 5200 : 2800);
}

export function setError(msg = '') {
  const panel = $('#error-panel');
  const dot = $('#conn-dot');
  if (panel) {
    panel.textContent = msg;
    panel.style.display = msg ? 'block' : 'none';
  }
  if (dot) dot.classList.toggle('error', Boolean(msg));
}

export async function copyText(text, successMsg, { silentFail = false } = {}) {
  const value = String(text ?? '');
  if (!value) {
    if (!silentFail) toast('没有可复制的内容', true);
    return false;
  }
  try {
    if (window.isSecureContext && navigator.clipboard && navigator.clipboard.writeText) {
      await navigator.clipboard.writeText(value);
      if (successMsg) toast(successMsg);
      return true;
    }
  } catch (_) {
    // Fall through to execCommand fallback
  }
  const openDialogs = document.querySelectorAll('dialog[open]');
  const activeModal = openDialogs.length ? openDialogs[openDialogs.length - 1] : null;
  const host = activeModal || document.body;
  const prevFocus = document.activeElement;
  const area = document.createElement('textarea');
  let ok = false;
  try {
    area.value = value;
    area.setAttribute('readonly', '');
    area.style.position = 'fixed';
    area.style.top = '0';
    area.style.left = '0';
    area.style.width = '1px';
    area.style.height = '1px';
    area.style.padding = '0';
    area.style.border = '0';
    area.style.opacity = '0';
    host.appendChild(area);
    area.focus({ preventScroll: true });
    area.select();
    area.setSelectionRange(0, value.length);
    ok = Boolean(document.execCommand('copy'));
  } catch (_) {
    ok = false;
  } finally {
    area.remove();
    if (prevFocus && typeof prevFocus.focus === 'function' && host.contains(prevFocus)) {
      try { prevFocus.focus({ preventScroll: true }); } catch (_) {}
    }
  }
  if (ok) {
    if (successMsg) toast(successMsg);
    return true;
  }
  if (!silentFail) toast('复制失败，请手动选中复制', true);
  return false;
}

export async function request(path, options = {}) {
  const headers = { Accept: 'application/json', ...(options.headers || {}) };
  if (options.method && options.method !== 'GET') {
    headers['X-SB-Admin'] = '1';
    headers['Content-Type'] = 'application/json';
  }
  const resp = await fetch(`/admin/api${path}`, {
    cache: 'no-store',
    credentials: 'same-origin',
    ...options,
    headers
  });
  let data = {};
  try { data = await resp.json(); } catch (_) {}
  const err = new Error(data.error || `请求失败（${resp.status}）`);
  err.status = resp.status;
  if (!resp.ok) throw err;
  return data;
}

export const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));

export async function smoothCloseDialog(dlg) {
  if (!dlg || !dlg.open) return;
  dlg.classList.add('dlg-closing');
  await sleep(190);
  dlg.classList.remove('dlg-closing');
  if (dlg.open) dlg.close();
}

export function showAsyncOverlay(container, title = '处理中…', sub = '') {
  if (!container) return null;
  const old = container.querySelector(':scope > .async-overlay');
  if (old) old.remove();
  const el = document.createElement('div');
  el.className = 'async-overlay';
  el.setAttribute('aria-live', 'polite');
  el.setAttribute('aria-busy', 'true');
  el.innerHTML = `<div class="async-spinner" aria-label="${escapeHtml(title)}"></div>`
    + (title ? `<div class="async-title">${escapeHtml(title)}</div>` : '')
    + (sub ? `<div class="async-sub">${escapeHtml(sub)}</div>` : '');
  if (container.scrollHeight > container.clientHeight) {
    el.style.top = `${container.scrollTop}px`;
    el.style.height = `${container.clientHeight}px`;
    el.style.bottom = 'auto';
    container.dataset.prevOverflowY = container.style.overflowY || '';
    container.style.overflowY = 'hidden';
  }
  container.appendChild(el);
  requestAnimationFrame(() => el.classList.add('show'));
  return el;
}

export function markOverlaySuccess(overlayEl, title = '已完成', sub = '') {
  if (!overlayEl) return;
  overlayEl.setAttribute('aria-busy', 'false');
  overlayEl.innerHTML = '<div class="async-check" aria-label="已完成"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="M5 13l4 4L19 7"/></svg></div>'
    + (title ? `<div class="async-title">${escapeHtml(title)}</div>` : '')
    + (sub ? `<div class="async-sub">${escapeHtml(sub)}</div>` : '');
}

export function removeAsyncOverlay(overlayEl, container, shake = false) {
  if (overlayEl) overlayEl.remove();
  if (container && 'prevOverflowY' in container.dataset) {
    container.style.overflowY = container.dataset.prevOverflowY;
    delete container.dataset.prevOverflowY;
  }
  if (shake && container) {
    container.classList.remove('dlg-shake');
    void container.offsetWidth;
    container.classList.add('dlg-shake');
    setTimeout(() => container.classList.remove('dlg-shake'), 350);
  }
}

export async function mutate(path, method, body, successMsg, opts = {}) {
  if (state.busy) return null;
  state.busy = true;
  const btn = opts.btn || null;
  const prevText = btn ? btn.textContent : '';
  if (btn) {
    btn.disabled = true;
  }
  const overlay = opts.overlayContainer
    ? showAsyncOverlay(opts.overlayContainer, opts.loadingTitle || opts.loadingText || '处理中…', opts.loadingSub || '')
    : null;
  try {
    const res = await request(path, {
      method,
      body: body === undefined ? undefined : JSON.stringify(body)
    });
    const result = res || { ok: true };
    if (overlay) {
      markOverlaySuccess(overlay, opts.successTitle || '操作完成', opts.successSub || '');
      await sleep(450);
    }
    if (typeof opts.onSuccess === 'function') {
      await opts.onSuccess(result);
    }
    removeAsyncOverlay(overlay, opts.overlayContainer, false);
    if (successMsg) toast(successMsg);
    await reloadUsers(true);
    return result;
  } catch (err) {
    removeAsyncOverlay(overlay, opts.overlayContainer, true);
    toast(err.message, true);
    return null;
  } finally {
    state.busy = false;
    if (btn) {
      btn.disabled = false;
      btn.textContent = prevText;
    }
  }
}
