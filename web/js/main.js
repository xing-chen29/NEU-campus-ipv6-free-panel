import { $, $$, applyTheme, registerAppHooks, request, state, switchTab, toast } from './api.js';
import { initCharts, loadHistory } from './charts.js';
import { initDatePicker } from './datepicker.js';
import { initRules, loadDirectRules, renderDirectRules } from './rules.js';
import { initSettings, loadSystem } from './settings.js';
import { initUsers, load } from './users.js';

try {
  applyTheme(localStorage.getItem('sb_admin_theme') === 'dark' ? 'dark' : 'light');
} catch (_) {
  applyTheme('light');
}

$('#theme-btn').addEventListener('click', () => {
  const isDark = document.documentElement.getAttribute('data-theme') === 'dark';
  applyTheme(isDark ? 'light' : 'dark');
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
    if (dlg && dlg.open) dlg.close();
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

/* Initial Load & Independent Polling (1s users, 5s system health, 60s history) */
load(true);
loadSystem();
loadHistory();
loadDirectRules();

const createDialog = $('#create-dialog');
const resetDialog = $('#reset-dialog');
const resetResultDialog = $('#reset-result-dialog');
const deleteDialog = $('#delete-dialog');
const importDialog = $('#import-dialog');

setInterval(() => {
  const modalOpen = state.drawerUser !== null
    || Boolean(createDialog && createDialog.open)
    || Boolean(resetDialog && resetDialog.open)
    || Boolean(resetResultDialog && resetResultDialog.open)
    || Boolean(deleteDialog && deleteDialog.open)
    || Boolean(importDialog && importDialog.open);
  if (!state.busy && !modalOpen) load(false);
}, 1000);

setInterval(() => { loadSystem(); }, 5000);
setInterval(() => { loadHistory(); }, 60000);
