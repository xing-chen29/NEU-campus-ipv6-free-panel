import { $, $$, QOS_PROFILES, formatBytes, getTodayCn, mutate, request, state, toast } from './api.js';
import { parseYmdParts } from './datepicker.js';
import { iconSvg } from './icons.js';
import { daysInMonth, fmtYmd } from './utils.js';

let settingsEditSeq = 0;
let qosEditSeq = 0;
let nightEditSeq = 0;

function syncDirtyDots() {
  const sf = $('#settings-form');
  const qf = $('#qos-form');
  const nf = $('#night-free-form');
  if (sf) sf.classList.toggle('is-dirty', Boolean(state.settingsDirty));
  if (qf) qf.classList.toggle('is-dirty', Boolean(state.qosDirty));
  if (nf) nf.classList.toggle('is-dirty', Boolean(state.nightFreeDirty));
}

function syncAutoDisableSwitch() {
  const sw = $('#set-auto-disable');
  if (!sw) return;
  sw.classList.toggle('on', state.autoDisable);
  sw.setAttribute('aria-checked', String(state.autoDisable));
}

function syncQosSwitch() {
  const sw = $('#set-qos-enabled');
  if (!sw) return;
  sw.classList.toggle('on', state.qosEnabled);
  sw.setAttribute('aria-checked', String(state.qosEnabled));
}

function syncQosProfileButtons() {
  $$('#qos-profiles button[data-qos-profile]').forEach(btn => {
    btn.classList.toggle('active', btn.dataset.qosProfile === state.qosProfile);
  });
}

function syncQosVisuals() {
  const badge = $('#qos-tc-badge');
  if (badge) {
    if (state.tcSupported) {
      badge.className = 'badge good';
      badge.textContent = '内核 tc 已就绪';
    } else {
      badge.className = 'badge warn';
      badge.textContent = '仅支持 Hy2 协议限速';
    }
  }
  const w = state.qosWeights || { admin: 45, vip: 35, standard: 20 };
  const a = Math.max(0, Number(w.admin || 45));
  const v = Math.max(0, Number(w.vip || 35));
  const s = Math.max(0, Number(w.standard || 20));
  const sum = Math.max(1, a + v + s);
  $('#qos-seg-admin').style.width = `${(a / sum * 100).toFixed(1)}%`;
  $('#qos-seg-vip').style.width = `${(v / sum * 100).toFixed(1)}%`;
  $('#qos-seg-std').style.width = `${(s / sum * 100).toFixed(1)}%`;
  $('#qos-lbl-admin').textContent = `管理员${a}%`;
  $('#qos-lbl-vip').textContent = `高级${v}%`;
  $('#qos-lbl-std').textContent = `普通${s}%`;
}

function normalizeHhmmInput(raw) {
  const cleaned = String(raw || '').trim().replace(/：/g, ':');
  const m = /^(\d{1,2}):([0-5]\d)$/.exec(cleaned);
  if (!m) return null;
  const h = Number(m[1]);
  const min = Number(m[2]);
  if (h === 24 && min === 0) return '00:00';
  if (h < 0 || h > 23) return null;
  return `${String(h).padStart(2, '0')}:${String(min).padStart(2, '0')}`;
}

function computeNightPreview(startStr, endStr, delayMin = state.nightFreeStartDelayMin, leadMin = state.nightFreeEndLeadMin) {
  const s = normalizeHhmmInput(startStr);
  const e = normalizeHhmmInput(endStr);
  if (!s || !e) return null;
  const [sh, sm] = s.split(':').map(Number);
  const [eh, em] = e.split(':').map(Number);
  const sMin = sh * 60 + sm;
  const eMin = eh * 60 + em;
  if (sMin === eMin) return null;
  const dur = (eMin - sMin + 1440) % 1440;
  if (dur < 10 || dur > 1430) return null;
  const d = Math.max(0, Math.min(30, Number.isFinite(Number(delayMin)) ? Number(delayMin) : 2));
  const l = Math.max(0, Math.min(30, Number.isFinite(Number(leadMin)) ? Number(leadMin) : 5));
  if (d + l >= dur) return null;
  const effS = (sMin + d) % 1440;
  const effE = (eMin - l + 1440) % 1440;
  const fmt = m => `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
  return { start: s, end: e, effStart: fmt(effS), effEnd: fmt(effE), delayMin: d, leadMin: l };
}

function syncNightFreeSwitch() {
  const sw = $('#set-night-enabled');
  if (!sw) return;
  sw.classList.toggle('on', state.nightFreeEnabled);
  sw.setAttribute('aria-checked', String(state.nightFreeEnabled));
}

function syncNightFreeVisuals() {
  const badge = $('#night-free-badge');
  const helpEl = $('#night-free-help');
  const startEl = $('#set-night-start');
  const endEl = $('#set-night-end');
  const delayEl = $('#set-night-delay');
  const leadEl = $('#set-night-lead');
  const delayVal = delayEl ? Number(delayEl.value) : state.nightFreeStartDelayMin;
  const leadVal = leadEl ? Number(leadEl.value) : state.nightFreeEndLeadMin;
  const preview = computeNightPreview(startEl ? startEl.value : '', endEl ? endEl.value : '', delayVal, leadVal);
  const effStart = preview ? preview.effStart : (state.nightFreeEffectiveStart || '00:02');
  const effEnd = preview ? preview.effEnd : (state.nightFreeEffectiveEnd || '04:55');
  const showDelay = preview ? preview.delayMin : state.nightFreeStartDelayMin;
  const showLead = preview ? preview.leadMin : state.nightFreeEndLeadMin;
  if (badge) {
    if (!state.nightFreeEnabled) {
      badge.className = 'badge';
      badge.textContent = '已关闭';
    } else if (state.nightFreeActiveNow && !state.nightFreeDirty) {
      badge.className = 'badge good';
      badge.innerHTML = `${iconSvg('moon', 12)}<span>生效中（${effStart}–${effEnd}）</span>`;
    } else {
      badge.className = 'badge warn';
      badge.textContent = `待命中（${effStart}–${effEnd}生效）`;
    }
  }
  if (helpEl) {
    helpEl.textContent = `实际生效为${effStart}–${effEnd}（延后${showDelay}分钟开启、提前${showLead}分钟切回免流）。若电脑在免费时段睡眠且醒来后断网，客户端可能暂时保留旧缓存，唤醒后请手动刷新一次订阅。`;
  }
}

export function hydrateSettings(data) {
  const resetDay = Math.max(1, Math.min(31, Number(data.billing_reset_day || 1)));
  const trafficMonth = data.traffic_month || '—';

  const todayParts = parseYmdParts(getTodayCn());
  let daysToReset = null;
  let nextResetStr = '';
  if (todayParts) {
    const [ty, tm, td] = todayParts;
    const curReset = Math.min(resetDay, daysInMonth(ty, tm));
    let ry = ty, rm = tm, rd = curReset;
    if (td >= curReset) {
      if (tm === 12) { ry = ty + 1; rm = 1; } else { rm = tm + 1; }
      rd = Math.min(resetDay, daysInMonth(ry, rm));
    }
    daysToReset = Math.round((Date.UTC(ry, rm - 1, rd) - Date.UTC(ty, tm - 1, td)) / 86400000);
    nextResetStr = fmtYmd(ry, rm, rd);
  }

  const resetBtn = $('#goto-settings-btn');
  if (resetBtn) {
    resetBtn.textContent = daysToReset !== null ? `剩余 ${daysToReset} 天重置` : '账单与设置';
    resetBtn.title = nextResetStr
      ? `下次重置：${nextResetStr}（UTC+8，每月 ${resetDay} 日）· 当前周期：${trafficMonth} · 点击前往账单与设置`
      : `每月 ${resetDay} 日（UTC+8）重置 · 点击前往账单与设置`;
  }

  /* Settings & QoS tab hydration (only when not dirty) */
  const cycleNote = $('#settings-cycle-note');
  if (cycleNote) cycleNote.textContent = `当前周期：${trafficMonth}（UTC+8）`;

  if (!state.settingsDirty) {
    $('#set-quota-tb').value = data.server_monthly_quota_tb ?? 4;
    $('#set-reset-day').value = resetDay;
    const leakEl = $('#set-leak-alert-mb');
    state.ipv4LeakAlertMb = data.ipv4_leak_alert_mb !== undefined ? Number(data.ipv4_leak_alert_mb) : 10;
    if (leakEl) leakEl.value = state.ipv4LeakAlertMb;
    state.autoDisable = Boolean(data.auto_disable_over_quota);
    syncAutoDisableSwitch();
    state.settingsHydrated = true;
  }
  if (!state.qosDirty) {
    if (data.qos_enabled !== undefined) state.qosEnabled = Boolean(data.qos_enabled);
    if (data.qos_total_mbps !== undefined) state.qosTotalMbps = Number(data.qos_total_mbps) || 500;
    if (data.qos_profile && QOS_PROFILES[data.qos_profile]) {
      state.qosProfile = data.qos_profile;
    }
    if (data.qos_weights && typeof data.qos_weights === 'object') {
      state.qosWeights = {
        admin: Number(data.qos_weights.admin || 45),
        vip: Number(data.qos_weights.vip || 35),
        standard: Number(data.qos_weights.standard || 20)
      };
    } else {
      const p = QOS_PROFILES[state.qosProfile] || QOS_PROFILES.balanced;
      state.qosWeights = { admin: p.admin, vip: p.vip, standard: p.standard };
    }
    $('#set-qos-mbps').value = state.qosTotalMbps;
    syncQosSwitch();
    syncQosProfileButtons();
  }
  syncQosVisuals();

  const nf = (data.night_free && typeof data.night_free === 'object') ? data.night_free : null;
  if (nf) {
    state.nightFreeActiveNow = Boolean(nf.active_now);
    state.nightFreeEffectiveStart = nf.effective_start || '00:02';
    state.nightFreeEffectiveEnd = nf.effective_end || '04:55';
    if (!state.nightFreeDirty) {
      state.nightFreeEnabled = Boolean(nf.enabled);
      state.nightFreeStart = nf.start_time || '00:00';
      state.nightFreeEnd = nf.end_time || '05:00';
      state.nightFreeStartDelayMin = nf.start_delay_minutes !== undefined ? Number(nf.start_delay_minutes) : 2;
      state.nightFreeEndLeadMin = nf.end_lead_minutes !== undefined ? Number(nf.end_lead_minutes) : 5;
      $('#set-night-start').value = state.nightFreeStart;
      $('#set-night-end').value = state.nightFreeEnd;
      if ($('#set-night-delay')) $('#set-night-delay').value = state.nightFreeStartDelayMin;
      if ($('#set-night-lead')) $('#set-night-lead').value = state.nightFreeEndLeadMin;
      syncNightFreeSwitch();
    }
  }
  syncNightFreeVisuals();
  syncDirtyDots();
}

/* Server Health (5s independent polling via GET api/system) */
function formatUptime(sec) {
  if (sec === null || sec === undefined || !Number.isFinite(Number(sec)) || Number(sec) < 0) return '—';
  const total = Math.floor(Number(sec));
  const d = Math.floor(total / 86400);
  const h = Math.floor((total % 86400) / 3600);
  const m = Math.floor((total % 3600) / 60);
  const s = total % 60;
  if (d > 0) return `已运行 ${d}天 ${h}小时 ${m}分`;
  if (h > 0) return `已运行 ${h}小时 ${m}分`;
  if (m > 0) return `已运行 ${m}分 ${s}秒`;
  return `已运行 ${s}秒`;
}

function setSysBar(valId, barId, pct) {
  const valEl = $(valId);
  const barEl = $(barId);
  if (!valEl || !barEl) return;
  if (pct === null || pct === undefined || !Number.isFinite(Number(pct))) {
    valEl.textContent = '—';
    barEl.style.width = '0%';
    barEl.className = '';
    return;
  }
  const n = Math.max(0, Math.min(100, Number(pct)));
  valEl.textContent = `${n.toFixed(1)}%`;
  barEl.style.width = `${n.toFixed(1)}%`;
  barEl.className = n >= 90 ? 'danger' : n >= 75 ? 'warn' : '';
}

export function renderSystem(data) {
  const sb = data.sing_box || {};
  const badge = $('#sys-status-badge');
  const st = String(sb.active_state || 'unknown');
  if (badge) {
    if (st === 'active') {
      badge.className = 'badge good';
      badge.textContent = '运行中';
    } else if (st === 'dry-run') {
      badge.className = 'badge accent';
      badge.textContent = '沙盒预览';
    } else if (st === 'inactive' || st === 'failed' || st === 'deactivating') {
      badge.className = 'badge danger';
      badge.textContent = '已停止';
    } else {
      badge.className = 'badge';
      badge.textContent = st === 'unknown' ? '状态未知' : st;
    }
  }
  $('#sys-uptime').textContent = formatUptime(sb.uptime_seconds);
  setSysBar('#sys-cpu-val', '#sys-cpu-bar', data.cpu_percent);
  setSysBar('#sys-mem-val', '#sys-mem-bar', data.memory ? data.memory.percent : null);
  setSysBar('#sys-disk-val', '#sys-disk-bar', data.disk ? data.disk.percent : null);

  const parts = [];
  if (data.memory && data.memory.total_bytes) {
    parts.push(`内存 ${formatBytes(data.memory.used_bytes)} / ${formatBytes(data.memory.total_bytes)}`);
  }
  if (data.disk && data.disk.total_bytes) {
    parts.push(`磁盘 ${formatBytes(data.disk.used_bytes)} / ${formatBytes(data.disk.total_bytes)}`);
  }
  $('#sys-detail').textContent = parts.length
    ? `${parts.join(' · ')} · 每 5 秒刷新`
    : (st === 'dry-run' ? '沙盒预览模式（无宿主机资源数据）' : '当前环境暂不支持主机资源采集');

  const colBadge = $('#sys-collector-badge');
  const colDetail = $('#sys-collector-detail');
  if (colBadge && colDetail) {
    const col = data.collector || {};
    const colState = String(col.state || 'stopped');
    if (colState === 'running') {
      colBadge.className = 'badge good';
      colBadge.textContent = '采集器运行中';
    } else if (colState === 'dry-run') {
      colBadge.className = 'badge accent';
      colBadge.textContent = '采集器沙盒';
    } else if (colState === 'error') {
      colBadge.className = 'badge danger';
      colBadge.textContent = '采集器异常';
    } else {
      colBadge.className = 'badge';
      colBadge.textContent = '采集器未启动';
    }
    const colParts = [];
    if (col.sample_count !== null && col.sample_count !== undefined && Number.isFinite(Number(col.sample_count))) {
      colParts.push(`采样 ${Number(col.sample_count)}`);
    }
    if (col.flush_count !== null && col.flush_count !== undefined && Number.isFinite(Number(col.flush_count))) {
      colParts.push(`落盘 ${Number(col.flush_count)}`);
    }
    if (col.last_flush_ago_seconds !== null && col.last_flush_ago_seconds !== undefined) {
      colParts.push(`${Math.round(Number(col.last_flush_ago_seconds))}s前`);
    }
    if (col.last_error) colParts.push(`错误: ${String(col.last_error)}`);
    colDetail.textContent = colParts.length ? colParts.join(' · ') : '暂无采样数据';
  }
}

export async function loadSystem() {
  if (state.sysLoading) return;
  state.sysLoading = true;
  try {
    const data = await request('/system');
    renderSystem(data);
  } catch (_) {
    $('#sys-detail').textContent = '健康监控暂时不可用，将自动重试…';
  } finally {
    state.sysLoading = false;
  }
}

export function initSettings() {
  $('#set-auto-disable').addEventListener('click', () => {
    state.autoDisable = !state.autoDisable;
    state.settingsDirty = true;
    settingsEditSeq += 1;
    syncAutoDisableSwitch();
    syncDirtyDots();
  });
  $('#set-quota-tb').addEventListener('input', () => { state.settingsDirty = true; settingsEditSeq += 1; syncDirtyDots(); });
  $('#set-reset-day').addEventListener('input', () => { state.settingsDirty = true; settingsEditSeq += 1; syncDirtyDots(); });

  $('#settings-form').addEventListener('submit', async e => {
    e.preventDefault();
    const quotaTb = Number($('#set-quota-tb').value);
    const resetDayRaw = $('#set-reset-day').value.trim();
    const resetDay = /^\d+$/.test(resetDayRaw) ? Number(resetDayRaw) : NaN;
    if (!Number.isFinite(quotaTb) || quotaTb <= 0) {
      toast('服务器月流量上限必须大于 0', true);
      return;
    }
    if (!Number.isInteger(resetDay) || resetDay < 1 || resetDay > 31) {
      toast('账单重置日必须为1–31之间的整数', true);
      return;
    }
    const leakRaw = $('#set-leak-alert-mb') ? $('#set-leak-alert-mb').value.trim() : '10';
    const leakMb = /^\d+$/.test(leakRaw) ? Number(leakRaw) : NaN;
    if (!Number.isInteger(leakMb) || leakMb < 0 || leakMb > 102400) {
      toast('白天IPv4告警阈值必须为0–102400之间的整数（MB）', true);
      return;
    }
    const submitSeq = settingsEditSeq;
    const res = await mutate(
      '/server-quota',
      'PATCH',
      {
        quota_tb: quotaTb,
        billing_reset_day: resetDay,
        auto_disable_over_quota: state.autoDisable,
        ipv4_leak_alert_mb: leakMb
      },
      '账单与配额设置已保存',
      {
        btn: $('#settings-submit')
      }
    );
    if (res && submitSeq === settingsEditSeq) {
      state.settingsDirty = false;
      syncDirtyDots();
    }
  });

  $('#set-qos-enabled').addEventListener('click', () => {
    state.qosEnabled = !state.qosEnabled;
    state.qosDirty = true;
    qosEditSeq += 1;
    syncQosSwitch();
    syncDirtyDots();
  });
  $('#set-qos-mbps').addEventListener('input', () => { state.qosDirty = true; qosEditSeq += 1; syncDirtyDots(); });
  $('#qos-presets').addEventListener('click', e => {
    const btn = e.target.closest('button[data-qos-mbps]');
    if (!btn) return;
    $('#set-qos-mbps').value = btn.dataset.qosMbps;
    state.qosDirty = true;
    qosEditSeq += 1;
    syncDirtyDots();
  });
  $('#qos-profiles').addEventListener('click', e => {
    const btn = e.target.closest('button[data-qos-profile]');
    if (!btn) return;
    const prof = btn.dataset.qosProfile;
    if (!QOS_PROFILES[prof]) return;
    state.qosProfile = prof;
    state.qosWeights = {
      admin: QOS_PROFILES[prof].admin,
      vip: QOS_PROFILES[prof].vip,
      standard: QOS_PROFILES[prof].standard
    };
    state.qosDirty = true;
    qosEditSeq += 1;
    syncQosProfileButtons();
    syncQosVisuals();
    syncDirtyDots();
  });
  $('#qos-form').addEventListener('submit', async e => {
    e.preventDefault();
    const raw = $('#set-qos-mbps').value.trim();
    const qosMbps = /^\d+$/.test(raw) ? Number(raw) : NaN;
    if (!Number.isInteger(qosMbps) || qosMbps < 10 || qosMbps > 10000) {
      toast('服务器出站总带宽基准必须为10–10000之间的整数（Mbps）', true);
      return;
    }
    const submitSeq = qosEditSeq;
    const res = await mutate(
      '/server-quota',
      'PATCH',
      {
        qos_enabled: state.qosEnabled,
        qos_total_mbps: qosMbps,
        qos_profile: state.qosProfile
      },
      'QoS流量分级设置已保存',
      {
        btn: $('#qos-submit')
      }
    );
    if (res && submitSeq === qosEditSeq) {
      state.qosDirty = false;
      syncDirtyDots();
    }
  });

  $('#set-night-enabled').addEventListener('click', () => {
    state.nightFreeEnabled = !state.nightFreeEnabled;
    state.nightFreeDirty = true;
    nightEditSeq += 1;
    syncNightFreeSwitch();
    syncNightFreeVisuals();
    syncDirtyDots();
  });
  $('#set-night-start').addEventListener('input', () => {
    state.nightFreeDirty = true;
    nightEditSeq += 1;
    syncNightFreeVisuals();
    syncDirtyDots();
  });
  if ($('#set-leak-alert-mb')) {
    $('#set-leak-alert-mb').addEventListener('input', () => { state.settingsDirty = true; settingsEditSeq += 1; syncDirtyDots(); });
  }
  if ($('#set-night-delay')) {
    $('#set-night-delay').addEventListener('input', () => {
      state.nightFreeDirty = true;
      nightEditSeq += 1;
      syncNightFreeVisuals();
      syncDirtyDots();
    });
  }
  if ($('#set-night-lead')) {
    $('#set-night-lead').addEventListener('input', () => {
      state.nightFreeDirty = true;
      nightEditSeq += 1;
      syncNightFreeVisuals();
      syncDirtyDots();
    });
  }
  $('#set-night-end').addEventListener('input', () => {
    state.nightFreeDirty = true;
    nightEditSeq += 1;
    syncNightFreeVisuals();
    syncDirtyDots();
  });
  $('#night-presets').addEventListener('click', e => {
    const btn = e.target.closest('button[data-night-start]');
    if (!btn) return;
    $('#set-night-start').value = btn.dataset.nightStart;
    $('#set-night-end').value = btn.dataset.nightEnd;
    state.nightFreeDirty = true;
    nightEditSeq += 1;
    syncNightFreeVisuals();
    syncDirtyDots();
  });
  $('#night-free-form').addEventListener('submit', async e => {
    e.preventDefault();
    const s = normalizeHhmmInput($('#set-night-start').value);
    const endVal = normalizeHhmmInput($('#set-night-end').value);
    if (!s || !endVal) {
      toast('请按24小时制HH:MM填写起止时间（例如00:00与05:00）', true);
      return;
    }
    const delayRaw = $('#set-night-delay') ? $('#set-night-delay').value.trim() : String(state.nightFreeStartDelayMin);
    const leadRaw = $('#set-night-lead') ? $('#set-night-lead').value.trim() : String(state.nightFreeEndLeadMin);
    const delayMin = /^\d+$/.test(delayRaw) ? Number(delayRaw) : NaN;
    const leadMin = /^\d+$/.test(leadRaw) ? Number(leadRaw) : NaN;
    if (!Number.isInteger(delayMin) || delayMin < 0 || delayMin > 30 || !Number.isInteger(leadMin) || leadMin < 0 || leadMin > 30) {
      toast('防计费缓冲分钟数必须为0–30之间的整数', true);
      return;
    }
    const preview = computeNightPreview(s, endVal, delayMin, leadMin);
    if (!preview) {
      toast('免费时段总时长需大于缓冲分钟数且在10分钟至23小时50分钟之间', true);
      return;
    }
    $('#set-night-start').value = s;
    $('#set-night-end').value = endVal;
    const submitSeq = nightEditSeq;
    const res = await mutate(
      '/server-quota',
      'PATCH',
      {
        night_free_enabled: state.nightFreeEnabled,
        night_free_start: s,
        night_free_end: endVal,
        night_free_start_delay_min: delayMin,
        night_free_end_lead_min: leadMin
      },
      state.nightFreeEnabled
        ? `夜间免费直连已开启（实际生效窗口${preview.effStart}–${preview.effEnd}）`
        : '夜间免费直连设置已保存（当前关闭）',
      {
        btn: $('#night-submit')
      }
    );
    if (res && submitSeq === nightEditSeq) {
      state.nightFreeDirty = false;
      syncDirtyDots();
      syncNightFreeVisuals();
    }
  });
}
