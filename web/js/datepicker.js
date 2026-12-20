import { $, getTodayCn } from './api.js';

/* Custom 3-Step Calendar Picker (Year 2025-9999 -> Month -> Day) */
export const DP_MIN_YEAR = 2025;
export const DP_MAX_YEAR = 9999;

const dpMask = document.createElement('div');
dpMask.className = 'dp-mask';
const dpEl = document.createElement('div');
dpEl.className = 'dp-popover';
dpEl.setAttribute('role', 'dialog');
dpEl.setAttribute('aria-label', '选择到期日期');
const dp = { open: false, target: null, mode: 'day', viewYear: 2025, viewMonth: 1, yearPageStart: 2025 };

export function parseYmdParts(str) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(str || '');
  if (!m) return null;
  return [Number(m[1]), Number(m[2]), Number(m[3])];
}

export function fmtYmd(y, m, d) {
  return `${String(y).padStart(4, '0')}-${String(m).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
}

export function daysInMonth(y, m) {
  return new Date(Date.UTC(y, m, 0)).getUTCDate();
}

export function isDatePickerOpen() {
  return dp.open;
}

function addDaysClamped(ymd, deltaDays) {
  const parts = parseYmdParts(ymd);
  if (!parts) return ymd;
  const dt = new Date(Date.UTC(parts[0], parts[1] - 1, parts[2] + deltaDays));
  if (dt.getUTCFullYear() > DP_MAX_YEAR) return '9999-12-31';
  return fmtYmd(dt.getUTCFullYear(), dt.getUTCMonth() + 1, dt.getUTCDate());
}

function addYearsClamped(ymd, deltaYears) {
  const parts = parseYmdParts(ymd);
  if (!parts) return ymd;
  const ny = parts[0] + deltaYears;
  if (ny > DP_MAX_YEAR) return '9999-12-31';
  const nd = Math.min(parts[2], daysInMonth(ny, parts[1]));
  return fmtYmd(ny, parts[1], nd);
}

function yearPageStartFor(year) {
  const clamped = Math.max(DP_MIN_YEAR, Math.min(DP_MAX_YEAR, year));
  const start = DP_MIN_YEAR + Math.floor((clamped - DP_MIN_YEAR) / 12) * 12;
  return Math.min(DP_MAX_YEAR - 11, start);
}

function positionDatePicker() {
  if (!dp.open || !dp.target) return;
  const rect = dp.target.getBoundingClientRect();
  const pw = 296;
  const ph = dpEl.offsetHeight || 320;
  const left = Math.max(12, Math.min(window.innerWidth - pw - 12, rect.left));
  const spaceBelow = window.innerHeight - rect.bottom;
  const top = spaceBelow >= ph + 10
    ? rect.bottom + 6
    : Math.max(12, rect.top - ph - 6);
  dpEl.style.left = `${Math.round(left)}px`;
  dpEl.style.top = `${Math.round(top)}px`;
}

function renderDatePicker() {
  const todayCn = getTodayCn();
  const tParts = parseYmdParts(todayCn) || [2025, 1, 1];
  const [tY, tM] = tParts;
  const minActiveYear = Math.max(DP_MIN_YEAR, tY);
  const selVal = dp.target ? dp.target.value.trim() : '';
  const selParts = parseYmdParts(selVal);
  let headHtml = '';
  let bodyHtml = '';

  if (dp.mode === 'year') {
    const start = Math.max(DP_MIN_YEAR, Math.min(DP_MAX_YEAR - 11, dp.yearPageStart));
    dp.yearPageStart = start;
    const end = start + 11;
    headHtml = `
      <div class="dp-nav-group">
        <button class="dp-icon-btn" type="button" data-dp="y-100" title="前 100 年" ${start <= DP_MIN_YEAR ? 'disabled' : ''}>«</button>
        <button class="dp-icon-btn" type="button" data-dp="y-12" title="上一页" ${start <= DP_MIN_YEAR ? 'disabled' : ''}>‹</button>
      </div>
      <span class="dp-range-label">${start}–${end}</span>
      <div class="dp-nav-group">
        <button class="dp-icon-btn" type="button" data-dp="y+12" title="下一页" ${end >= DP_MAX_YEAR ? 'disabled' : ''}>›</button>
        <button class="dp-icon-btn" type="button" data-dp="y+100" title="后 100 年" ${end >= DP_MAX_YEAR ? 'disabled' : ''}>»</button>
      </div>`;
    const cells = [];
    for (let y = start; y <= end; y++) {
      const disabled = y < tY;
      const isSel = selParts && selParts[0] === y;
      const isToday = y === tY;
      cells.push(`<button class="dp-cell${isToday ? ' is-today' : ''}${isSel ? ' is-selected' : ''}" type="button" data-dp-year="${y}" ${disabled ? 'disabled' : ''}>${y}</button>`);
    }
    bodyHtml = `<div class="dp-grid-4x3">${cells.join('')}</div>`;
  } else if (dp.mode === 'month') {
    const canPrevYear = dp.viewYear > minActiveYear;
    const canNextYear = dp.viewYear < DP_MAX_YEAR;
    headHtml = `
      <button class="dp-icon-btn" type="button" data-dp="my-prev" title="上一年" ${canPrevYear ? '' : 'disabled'}>‹</button>
      <button class="dp-title-btn" type="button" data-dp="to-year" title="选择年份">${dp.viewYear}年</button>
      <button class="dp-icon-btn" type="button" data-dp="my-next" title="下一年" ${canNextYear ? '' : 'disabled'}>›</button>`;
    const cells = [];
    for (let m = 1; m <= 12; m++) {
      const disabled = dp.viewYear < tY || (dp.viewYear === tY && m < tM);
      const isSel = selParts && selParts[0] === dp.viewYear && selParts[1] === m;
      const isToday = dp.viewYear === tY && m === tM;
      cells.push(`<button class="dp-cell${isToday ? ' is-today' : ''}${isSel ? ' is-selected' : ''}" type="button" data-dp-month="${m}" ${disabled ? 'disabled' : ''}>${m}月</button>`);
    }
    bodyHtml = `<div class="dp-grid-4x3">${cells.join('')}</div>`;
  } else {
    const atMinMonth = dp.viewYear < tY || (dp.viewYear === tY && dp.viewMonth <= tM) || (dp.viewYear <= DP_MIN_YEAR && dp.viewMonth <= 1);
    const atMaxMonth = dp.viewYear >= DP_MAX_YEAR && dp.viewMonth >= 12;
    headHtml = `
      <button class="dp-icon-btn" type="button" data-dp="m-prev" title="上个月" ${atMinMonth ? 'disabled' : ''}>‹</button>
      <div class="dp-title-group">
        <button class="dp-title-btn" type="button" data-dp="to-year" title="选择年份">${dp.viewYear}年</button>
        <button class="dp-title-btn" type="button" data-dp="to-month" title="选择月份">${dp.viewMonth}月</button>
      </div>
      <button class="dp-icon-btn" type="button" data-dp="m-next" title="下个月" ${atMaxMonth ? 'disabled' : ''}>›</button>`;
    const firstDay = new Date(Date.UTC(dp.viewYear, dp.viewMonth - 1, 1)).getUTCDay();
    const totalDays = daysInMonth(dp.viewYear, dp.viewMonth);
    const cells = [];
    for (let i = 0; i < firstDay; i++) cells.push('<span></span>');
    for (let d = 1; d <= totalDays; d++) {
      const ymd = fmtYmd(dp.viewYear, dp.viewMonth, d);
      const disabled = ymd < todayCn;
      const isToday = ymd === todayCn;
      const isSel = ymd === selVal;
      cells.push(`<button class="dp-cell${isToday ? ' is-today' : ''}${isSel ? ' is-selected' : ''}" type="button" data-dp-day="${ymd}" ${disabled ? 'disabled' : ''}>${d}</button>`);
    }
    bodyHtml = `
      <div class="dp-weekdays"><span>日</span><span>一</span><span>二</span><span>三</span><span>四</span><span>五</span><span>六</span></div>
      <div class="dp-days">${cells.join('')}</div>`;
  }

  dpEl.innerHTML = `
    <div class="dp-head">${headHtml}</div>
    ${bodyHtml}
    <div class="dp-foot">
      <div class="dp-quick-group">
        <button class="dp-quick-btn" type="button" data-dp-quick="30">+30天</button>
        <button class="dp-quick-btn" type="button" data-dp-quick="90">+90天</button>
        <button class="dp-quick-btn" type="button" data-dp-quick="1y">+1年</button>
      </div>
      <button class="dp-quick-btn clear" type="button" data-dp-quick="clear">永不过期</button>
    </div>`;
  positionDatePicker();
}

export function openDatePicker(inputEl) {
  const todayParts = parseYmdParts(getTodayCn()) || [2025, 1, 1];
  const selParts = parseYmdParts(inputEl.value.trim());
  const base = selParts || todayParts;
  dp.target = inputEl;
  dp.viewYear = Math.max(DP_MIN_YEAR, Math.min(DP_MAX_YEAR, base[0]));
  dp.viewMonth = Math.max(1, Math.min(12, base[1]));
  dp.yearPageStart = yearPageStartFor(dp.viewYear);
  dp.mode = 'day';
  dp.open = true;

  const host = inputEl.closest('dialog') || document.body;
  if (dpMask.parentNode !== host) host.appendChild(dpMask);
  if (dpEl.parentNode !== host) host.appendChild(dpEl);
  dpMask.classList.add('open');
  dpEl.classList.add('open');
  renderDatePicker();
}

export function closeDatePicker() {
  if (!dp.open) return;
  dp.open = false;
  dp.target = null;
  dpMask.classList.remove('open');
  dpEl.classList.remove('open');
}

export function initDatePicker() {
  dpMask.addEventListener('click', closeDatePicker);
  window.addEventListener('resize', positionDatePicker);
  dpEl.addEventListener('click', e => {
    const btn = e.target.closest('button');
    if (!btn || btn.disabled) return;
    if (btn.dataset.dp) {
      const act = btn.dataset.dp;
      if (act === 'to-year') { dp.yearPageStart = yearPageStartFor(dp.viewYear); dp.mode = 'year'; }
      else if (act === 'to-month') { dp.mode = 'month'; }
      else if (act === 'y-100') { dp.yearPageStart = Math.max(DP_MIN_YEAR, dp.yearPageStart - 100); }
      else if (act === 'y-12') { dp.yearPageStart = Math.max(DP_MIN_YEAR, dp.yearPageStart - 12); }
      else if (act === 'y+12') { dp.yearPageStart = Math.min(DP_MAX_YEAR - 11, dp.yearPageStart + 12); }
      else if (act === 'y+100') { dp.yearPageStart = Math.min(DP_MAX_YEAR - 11, dp.yearPageStart + 100); }
      else if (act === 'my-prev') { dp.viewYear = Math.max(DP_MIN_YEAR, dp.viewYear - 1); }
      else if (act === 'my-next') { dp.viewYear = Math.min(DP_MAX_YEAR, dp.viewYear + 1); }
      else if (act === 'm-prev') {
        if (dp.viewMonth === 1) { dp.viewYear = Math.max(DP_MIN_YEAR, dp.viewYear - 1); dp.viewMonth = 12; }
        else dp.viewMonth -= 1;
      } else if (act === 'm-next') {
        if (dp.viewMonth === 12) { dp.viewYear = Math.min(DP_MAX_YEAR, dp.viewYear + 1); dp.viewMonth = 1; }
        else dp.viewMonth += 1;
      }
      renderDatePicker();
      return;
    }
    if (btn.dataset.dpYear) {
      dp.viewYear = Number(btn.dataset.dpYear);
      dp.mode = 'month';
      renderDatePicker();
      return;
    }
    if (btn.dataset.dpMonth) {
      dp.viewMonth = Number(btn.dataset.dpMonth);
      dp.mode = 'day';
      renderDatePicker();
      return;
    }
    if (btn.dataset.dpDay) {
      if (dp.target) dp.target.value = btn.dataset.dpDay;
      closeDatePicker();
      return;
    }
    if (btn.dataset.dpQuick) {
      const q = btn.dataset.dpQuick;
      const todayCn = getTodayCn();
      if (dp.target) {
        if (q === 'clear') dp.target.value = '';
        else if (q === '30') dp.target.value = addDaysClamped(todayCn, 30);
        else if (q === '90') dp.target.value = addDaysClamped(todayCn, 90);
        else if (q === '1y') dp.target.value = addYearsClamped(todayCn, 1);
      }
      closeDatePicker();
    }
  });

  ['#d-exp', '#c-exp'].forEach(sel => {
    const el = $(sel);
    if (!el) return;
    el.addEventListener('click', () => openDatePicker(el));
    el.addEventListener('keydown', e => {
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault();
        openDatePicker(el);
      }
    });
  });
}
