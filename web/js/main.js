import { $, $$, applyTheme, registerAppHooks, request, smoothCloseDialog, state, switchTab, toast } from './api.js';
import { initCharts, loadHistory } from './charts.js';
import { initDatePicker, isDatePickerOpen } from './datepicker.js';
import { iconSvg } from './icons.js';
import { initRules, loadDirectRules, renderDirectRules } from './rules.js';
import { initSettings, loadSystem } from './settings.js';
import { initUsers, load } from './users.js';

function syncThemeButton() {
  const btn = $('#theme-btn');
  if (!btn) return;
  const isDark = document.documentElement.getAttribute('data-theme') === 'dark';
  btn.innerHTML = `${iconSvg(isDark ? 'sun' : 'moon', 14)}<span>${isDark ? '浅色' : '深色'}</span>`;
  btn.setAttribute('aria-label', isDark ? '切换为浅色主题' : '切换为深色主题');
}

const logoutBtn = $('#logout-btn');
if (logoutBtn) {
  logoutBtn.innerHTML = `${iconSvg('logout', 14)}<span>退出</span>`;
}
syncThemeButton();

$('#theme-btn').addEventListener('click', () => {
  const isDark = document.documentElement.getAttribute('data-theme') === 'dark';
  applyTheme(isDark ? 'light' : 'dark');
  syncThemeButton();
});

$('#logout-btn').addEventListener('click', async () => {
  try {
    await request('/logout', { method: 'POST', body: '{}' });
    toast('已退出当前浏览器会话');
    setTimeout(() => location.reload(), 400);
  } catch (err) {
    toast(err.message, true);
  }
});

$$('.pill-tab').forEach(btn => btn.addEventListener('click', () => switchTab(btn.dataset.tab)));
$('#goto-settings-btn').addEventListener('click', () => switchTab('settings'));

$$('[data-close]').forEach(btn => {
  btn.addEventListener('click', () => {
    if (state.busy) return;
    const dlg = $(`#${btn.dataset.close}`);
    if (dlg && dlg.open) smoothCloseDialog(dlg);
  });
});

// Close any open dialog smoothly on backdrop click (ignore inner content clicks)
$$('dialog').forEach(dlg => {
  dlg.addEventListener('click', e => {
    if (state.busy || isDatePickerOpen()) return;
    if (e.target === dlg) {
      const r = dlg.getBoundingClientRect();
      const inside = e.clientX >= r.left && e.clientX <= r.right && e.clientY >= r.top && e.clientY <= r.bottom;
      if (!inside) smoothCloseDialog(dlg);
    }
  });
});

registerAppHooks({
  reloadUsers: load,
  onTabChange: tabId => {
    if (tabId === 'rules') {
      if (!state.drLoaded) loadDirectRules();
      else renderDirectRules();
    }
  }
});

initCharts();
initDatePicker();
initSettings();
initRules();
initUsers();

/* Initial load (rules lazy-loads on Tab 2 click) */
load(true);
loadSystem();
loadHistory();

const manageDialog = $('#manage-dialog');
const createDialog = $('#create-dialog');
const resetDialog = $('#reset-dialog');
const resetResultDialog = $('#reset-result-dialog');
const deleteDialog = $('#delete-dialog');
const importDialog = $('#import-dialog');

function isAnyModalOpen() {
  return state.drawerUser !== null
    || Boolean(manageDialog && manageDialog.open)
    || Boolean(createDialog && createDialog.open)
    || Boolean(resetDialog && resetDialog.open)
    || Boolean(resetResultDialog && resetResultDialog.open)
    || Boolean(deleteDialog && deleteDialog.open)
    || Boolean(importDialog && importDialog.open);
}

let usersTimer = null;
let systemTimer = null;
let historyTimer = null;

function stopPolling() {
  if (usersTimer) { clearInterval(usersTimer); usersTimer = null; }
  if (systemTimer) { clearInterval(systemTimer); systemTimer = null; }
  if (historyTimer) { clearInterval(historyTimer); historyTimer = null; }
}

function startPolling() {
  stopPolling();
  usersTimer = setInterval(() => {
    if (!document.hidden && !state.busy && !isAnyModalOpen()) load(false);
  }, 1000);
  systemTimer = setInterval(() => {
    if (!document.hidden) loadSystem();
  }, 5000);
  historyTimer = setInterval(() => {
    if (!document.hidden) loadHistory();
  }, 60000);
}

document.addEventListener('visibilitychange', () => {
  if (document.hidden) {
    stopPolling();
  } else {
    if (!state.busy && !isAnyModalOpen()) load(false);
    loadSystem();
    loadHistory();
    startPolling();
  }
});

startPolling();
