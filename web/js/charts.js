import { $, $$, escapeHtml, formatBytes, formatSpeed, request, state } from './api.js';

let histReqSeq = 0;

/* Render 60-second Waveform SVG */
export function drawWave() {
  const svg = $('#mini-wave');
  if (!svg) return;
  const w = 480, h = 58, padTop = 6, padBot = 4;
  const peak = Math.max(1024, ...state.wave);
  const pts = state.wave.map((v, i) => {
    const x = (i * w / (state.wave.length - 1)).toFixed(1);
    const y = (h - padBot - (Math.max(0, v) / peak) * (h - padTop - padBot)).toFixed(1);
    return [x, y];
  });
  const d = pts.map((p, i) => `${i ? 'L' : 'M'}${p[0]},${p[1]}`).join(' ');
  const area = `${d} L${w},${h} L0,${h} Z`;
  svg.innerHTML = `<path d="${area}" fill="var(--accent)" opacity="0.12"/><path d="${d}" fill="none" stroke="var(--accent)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>`;
  const maxObserved = Math.max(...state.wave);
  const metaEl = $('#wave-meta');
  if (metaEl) metaEl.textContent = `全体用户上传与下载合计 · 60秒峰值 ${formatSpeed(maxObserved)}`;
}

/* 30-day Daily Traffic History SVG Bar Chart (60s polling) */
export function syncHistoryUserOptions() {
  const select = $('#hist-user-select');
  if (!select) return;
  const sig = state.users.map(u => `${u.username}:${u.note || ''}`).join('|');
  if (sig === state.histUserSig) return;
  state.histUserSig = sig;
  const prev = state.histUser;
  const stillExists = !prev || state.users.some(u => u.username === prev);
  const nextVal = stillExists ? prev : '';
  select.innerHTML = '<option value="">全服总计</option>' + state.users.map(u => {
    const label = u.note ? `${u.username}（${u.note}）` : u.username;
    return `<option value="${escapeHtml(u.username)}">${escapeHtml(label)}</option>`;
  }).join('');
  state.histUser = nextVal;
  select.value = nextVal;
  if (!stillExists) loadHistory();
}

export function renderHistoryChart(data) {
  const series = Array.isArray(data.series) ? data.series : [];
  state.histSeries = series;
  $('#hist-total-badge').textContent = `合计 ${formatBytes(data.total_used_bytes || 0)}`;
  const svg = $('#hist-svg');
  const tip = $('#hist-tooltip');
  tip.classList.remove('show');

  const w = 480, h = 112, padL = 46, padR = 6, padT = 10, padB = 18;
  const plotW = w - padL - padR;
  const plotH = h - padT - padB;
  const baseY = padT + plotH;

  if (!series.length) {
    svg.innerHTML = `<line x1="${padL}" y1="${baseY}" x2="${w - padR}" y2="${baseY}" stroke="var(--line)" stroke-width="1"/>
      <text x="${padL + plotW / 2}" y="${padT + plotH / 2}" text-anchor="middle" fill="var(--muted)" font-size="11">近 30 天暂无流量记录</text>`;
    return;
  }

  const maxVal = Math.max(0, ...series.map(d => Number(d.used_bytes || 0)));
  const allZero = maxVal <= 0;
  const n = series.length;
  const slot = plotW / n;
  const barW = Math.max(5, Math.min(10, slot - 4));

  const guides = [
    `<line x1="${padL}" y1="${padT}" x2="${w - padR}" y2="${padT}" stroke="var(--line)" stroke-dasharray="3 3" stroke-width="1"/>`,
    `<line x1="${padL}" y1="${padT + plotH / 2}" x2="${w - padR}" y2="${padT + plotH / 2}" stroke="var(--line)" stroke-dasharray="3 3" stroke-width="1"/>`,
    `<line x1="${padL}" y1="${baseY}" x2="${w - padR}" y2="${baseY}" stroke="var(--line)" stroke-width="1"/>`
  ];

  const yLabels = allZero
    ? `<text x="${padL - 5}" y="${baseY + 3}" text-anchor="end" fill="var(--muted)" font-size="10">0 B</text>`
    : `<text x="${padL - 5}" y="${padT + 4}" text-anchor="end" fill="var(--muted)" font-size="10">${escapeHtml(formatBytes(maxVal))}</text>
       <text x="${padL - 5}" y="${padT + plotH / 2 + 3}" text-anchor="end" fill="var(--muted)" font-size="10">${escapeHtml(formatBytes(maxVal / 2))}</text>
       <text x="${padL - 5}" y="${baseY + 3}" text-anchor="end" fill="var(--muted)" font-size="10">0</text>`;

  const xIndices = Array.from(new Set([0, Math.floor((n - 1) / 2), n - 1]));
  const xLabels = xIndices.map(idx => {
    const cx = padL + idx * slot + slot / 2;
    const anchor = idx === 0 ? 'start' : idx === n - 1 ? 'end' : 'middle';
    const xPos = idx === 0 ? padL : idx === n - 1 ? (w - padR) : cx;
    const label = String(series[idx].day || '').slice(5);
    return `<text x="${xPos.toFixed(1)}" y="${h - 3}" text-anchor="${anchor}" fill="var(--muted)" font-size="10">${escapeHtml(label)}</text>`;
  }).join('');

  const bars = series.map((item, i) => {
    const val = Number(item.used_bytes || 0);
    const x = padL + i * slot + (slot - barW) / 2;
    const bh = allZero ? 2 : (val > 0 ? Math.max(3, (val / maxVal) * (plotH - 2)) : 2);
    const y = baseY - bh;
    const isZero = val <= 0;
    const rx = isZero ? 1 : 2.5;
    return `<rect class="hist-bar${isZero ? ' zero' : ''}" data-hist-bar="${i}" x="${x.toFixed(1)}" y="${y.toFixed(1)}" width="${barW.toFixed(1)}" height="${bh.toFixed(1)}" rx="${rx}"/>
      <rect class="hist-hit" data-hist-idx="${i}" x="${(padL + i * slot).toFixed(1)}" y="${padT}" width="${slot.toFixed(1)}" height="${plotH}"/>`;
  }).join('');

  const emptyHint = allZero
    ? `<text x="${padL + plotW / 2}" y="${padT + plotH / 2 - 2}" text-anchor="middle" fill="var(--muted)" font-size="11">近 30 天暂无流量记录</text>`
    : '';

  svg.innerHTML = `${guides.join('')}${yLabels}${xLabels}${bars}${emptyHint}`;
}

export async function loadHistory(force = false) {
  if (state.histLoading && !force) return;
  const seq = ++histReqSeq;
  state.histLoading = true;
  try {
    const q = state.histUser ? `&username=${encodeURIComponent(state.histUser)}` : '';
    const data = await request(`/history?days=30${q}`);
    if (seq === histReqSeq) renderHistoryChart(data);
  } catch (_) {
    if (seq === histReqSeq) $('#hist-total-badge').textContent = '加载失败';
  } finally {
    if (seq === histReqSeq) state.histLoading = false;
  }
}

export function initCharts() {
  const select = $('#hist-user-select');
  if (select) {
    select.addEventListener('change', e => {
      state.histUser = e.target.value;
      loadHistory(true);
    });
  }

  const histSvg = $('#hist-svg');
  if (histSvg) {
    histSvg.addEventListener('mousemove', e => {
      const hit = e.target.closest('[data-hist-idx]');
      const tip = $('#hist-tooltip');
      if (!hit) {
        tip.classList.remove('show');
        $$('#hist-svg .hist-bar.active').forEach(b => b.classList.remove('active'));
        return;
      }
      const idx = Number(hit.dataset.histIdx);
      const item = state.histSeries[idx];
      if (!item) return;
      $$('#hist-svg .hist-bar.active').forEach(b => b.classList.remove('active'));
      const bar = $(`#hist-svg [data-hist-bar="${idx}"]`);
      if (bar) bar.classList.add('active');
      const hasFam = Number(item.ipv4_bytes || 0) > 0 || Number(item.ipv6_bytes || 0) > 0;
      const famHtml = hasFam
        ? `<div>IPv4：${escapeHtml(formatBytes(item.ipv4_bytes || 0))}（白天${escapeHtml(formatBytes(item.daytime_ipv4_bytes || 0))}）· IPv6：${escapeHtml(formatBytes(item.ipv6_bytes || 0))}</div>`
        : '';
      tip.innerHTML = `<div style="font-weight:700;margin-bottom:2px">${escapeHtml(item.day)}</div>
        <div>总计：${escapeHtml(formatBytes(item.used_bytes))}</div>
        <div>上传：${escapeHtml(formatBytes(item.upload_bytes))} · 下载：${escapeHtml(formatBytes(item.download_bytes))}</div>${famHtml}`;
      tip.classList.add('show');
      const wrapRect = $('#hist-wrap').getBoundingClientRect();
      const tipW = tip.offsetWidth || 160;
      const ratio = (idx + 0.5) / Math.max(1, state.histSeries.length);
      const approxX = 46 + ratio * (wrapRect.width - 52);
      const left = ratio > 0.55
        ? Math.max(4, approxX - tipW - 10)
        : Math.max(4, Math.min(wrapRect.width - tipW - 4, approxX + 10));
      tip.style.left = `${Math.round(left)}px`;
    });

    histSvg.addEventListener('mouseleave', () => {
      $('#hist-tooltip').classList.remove('show');
      $$('#hist-svg .hist-bar.active').forEach(b => b.classList.remove('active'));
    });
  }

  drawWave();
}
