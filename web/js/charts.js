import { $, $$, escapeHtml, formatBytes, formatSpeed, request, state } from './api.js';

let histReqSeq = 0;
let waveHoverIdx = -1;
let resizeObserver = null;

function measureSvgBox(svg, fallbackW, fallbackH) {
  const rect = svg.getBoundingClientRect();
  const w = Math.max(200, Math.round(rect.width || fallbackW));
  const h = Math.max(54, Math.round(rect.height || fallbackH));
  return { w, h };
}

/* Crisp 1:1 60-second Waveform SVG (no preserveAspectRatio="none" distortion) */
export function drawWave() {
  const svg = $('#mini-wave');
  if (!svg) return;
  const { w, h } = measureSvgBox(svg, 480, 68);
  svg.setAttribute('viewBox', `0 0 ${w} ${h}`);
  const padL = 2, padR = 2, padTop = 10, padBot = 6;
  const plotW = w - padL - padR;
  const plotH = h - padTop - padBot;
  const data = state.wave;
  const peak = Math.max(1024, ...data);
  const maxObserved = Math.max(...data);

  const pts = data.map((v, i) => {
    const x = padL + (i * plotW / Math.max(1, data.length - 1));
    const y = h - padBot - (Math.max(0, v) / peak) * plotH;
    return [x, y];
  });
  const d = pts.map((p, i) => `${i ? 'L' : 'M'}${p[0].toFixed(1)},${p[1].toFixed(1)}`).join(' ');
  const area = `${d} L${(padL + plotW).toFixed(1)},${(h - padBot).toFixed(1)} L${padL},${(h - padBot).toFixed(1)} Z`;

  let markerHtml = '';
  if (waveHoverIdx >= 0 && waveHoverIdx < pts.length) {
    const [mx, my] = pts[waveHoverIdx];
    markerHtml = `<line x1="${mx.toFixed(1)}" y1="${padTop}" x2="${mx.toFixed(1)}" y2="${h - padBot}" stroke="var(--accent)" stroke-opacity="0.35" stroke-dasharray="2 2"/>
      <circle cx="${mx.toFixed(1)}" cy="${my.toFixed(1)}" r="3.5" fill="var(--surface)" stroke="var(--accent)" stroke-width="2"/>`;
  }

  svg.innerHTML = `
    <defs>
      <linearGradient id="waveGrad" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0%" stop-color="var(--accent)" stop-opacity="0.22"/>
        <stop offset="100%" stop-color="var(--accent)" stop-opacity="0.01"/>
      </linearGradient>
    </defs>
    <line x1="${padL}" y1="${padTop}" x2="${w - padR}" y2="${padTop}" stroke="var(--line)" stroke-dasharray="2 3"/>
    <text x="${padL + 2}" y="${padTop - 2}" fill="var(--muted)" font-size="10.5">${escapeHtml(formatSpeed(maxObserved))}</text>
    <path d="${area}" fill="url(#waveGrad)"/>
    <path d="${d}" fill="none" stroke="var(--accent)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
    ${markerHtml}`;

  const metaEl = $('#wave-meta');
  if (metaEl) metaEl.textContent = `近60秒合计 · 峰值${formatSpeed(maxObserved)}`;
}

/* 30-day Daily Traffic History SVG Bar Chart (crisp 1:1 ResizeObserver viewBox) */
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
  if (!stillExists) loadHistory(true);
}

let lastHistGeom = { padL: 52, plotW: 400, w: 480, n: 0 };

function showHistTooltip(idx) {
  const item = state.histSeries[idx];
  const tip = $('#hist-tooltip');
  const wrap = $('#hist-wrap');
  if (!item || !tip || !wrap) return;
  $$('#hist-svg .hist-bar.active').forEach(b => b.classList.remove('active'));
  const bar = $(`#hist-svg [data-hist-bar="${idx}"]`);
  if (bar) bar.classList.add('active');
  const hasFam = Number(item.ipv4_bytes || 0) > 0 || Number(item.ipv6_bytes || 0) > 0;
  const famHtml = hasFam
    ? `<div>IPv4：${escapeHtml(formatBytes(item.ipv4_bytes || 0))}（白天${escapeHtml(formatBytes(item.daytime_ipv4_bytes || 0))}）· IPv6：${escapeHtml(formatBytes(item.ipv6_bytes || 0))}</div>`
    : '';
  tip.innerHTML = `<strong>${escapeHtml(item.day)}</strong>
    <div>总计：${escapeHtml(formatBytes(item.used_bytes))}</div>
    <div>上传：${escapeHtml(formatBytes(item.upload_bytes))} · 下载：${escapeHtml(formatBytes(item.download_bytes))}</div>${famHtml}`;
  tip.classList.add('show');

  const wrapW = wrap.getBoundingClientRect().width || lastHistGeom.w;
  const scale = wrapW / Math.max(1, lastHistGeom.w);
  const ratio = (idx + 0.5) / Math.max(1, lastHistGeom.n);
  const centerX = (lastHistGeom.padL + ratio * lastHistGeom.plotW) * scale;
  const tipW = tip.offsetWidth || 168;
  const left = ratio > 0.55
    ? Math.max(4, centerX - tipW - 10)
    : Math.max(4, Math.min(wrapW - tipW - 4, centerX + 10));
  tip.style.left = `${Math.round(left)}px`;
}

function hideHistTooltip() {
  const tip = $('#hist-tooltip');
  if (tip) tip.classList.remove('show');
  $$('#hist-svg .hist-bar.active').forEach(b => b.classList.remove('active'));
}

export function renderHistoryChart(data) {
  if (data) {
    state.histSeries = Array.isArray(data.series) ? data.series : [];
    const badge = $('#hist-total-badge');
    if (badge) badge.textContent = `合计 ${formatBytes(data.total_used_bytes || 0)}`;
  }
  const series = state.histSeries;
  const svg = $('#hist-svg');
  if (!svg) return;
  hideHistTooltip();

  const { w, h } = measureSvgBox(svg, 480, 124);
  svg.setAttribute('viewBox', `0 0 ${w} ${h}`);
  const padL = 54, padR = 6, padT = 12, padB = 22;
  const plotW = Math.max(60, w - padL - padR);
  const plotH = Math.max(40, h - padT - padB);
  const baseY = padT + plotH;
  lastHistGeom = { padL, plotW, w, n: series.length };

  if (!series.length) {
    svg.innerHTML = `<line x1="${padL}" y1="${baseY}" x2="${w - padR}" y2="${baseY}" stroke="var(--line)" stroke-width="1"/>
      <text x="${padL + plotW / 2}" y="${padT + plotH / 2}" text-anchor="middle" fill="var(--muted)" font-size="12">近30天暂无流量记录</text>`;
    return;
  }

  const maxVal = Math.max(0, ...series.map(d => Number(d.used_bytes || 0)));
  const allZero = maxVal <= 0;
  const n = series.length;
  const slot = plotW / n;
  const barW = Math.max(3, Math.min(12, slot - 3));

  const guides = [
    `<line x1="${padL}" y1="${padT}" x2="${w - padR}" y2="${padT}" stroke="var(--line)" stroke-dasharray="3 3" stroke-width="1"/>`,
    `<line x1="${padL}" y1="${padT + plotH / 2}" x2="${w - padR}" y2="${padT + plotH / 2}" stroke="var(--line)" stroke-dasharray="3 3" stroke-width="1"/>`,
    `<line x1="${padL}" y1="${baseY}" x2="${w - padR}" y2="${baseY}" stroke="var(--line-strong)" stroke-width="1"/>`
  ];

  const yLabels = allZero
    ? `<text x="${padL - 7}" y="${baseY + 4}" text-anchor="end" fill="var(--muted)" font-size="11">0 B</text>`
    : `<text x="${padL - 7}" y="${padT + 4}" text-anchor="end" fill="var(--muted)" font-size="11">${escapeHtml(formatBytes(maxVal))}</text>
       <text x="${padL - 7}" y="${padT + plotH / 2 + 4}" text-anchor="end" fill="var(--muted)" font-size="11">${escapeHtml(formatBytes(maxVal / 2))}</text>
       <text x="${padL - 7}" y="${baseY + 4}" text-anchor="end" fill="var(--muted)" font-size="11">0</text>`;

  const xIndices = Array.from(new Set([0, Math.floor((n - 1) / 2), n - 1]));
  const xLabels = xIndices.map(idx => {
    const cx = padL + idx * slot + slot / 2;
    const anchor = idx === 0 ? 'start' : idx === n - 1 ? 'end' : 'middle';
    const xPos = idx === 0 ? padL : idx === n - 1 ? (w - padR) : cx;
    const label = String(series[idx].day || '').slice(5);
    return `<text x="${xPos.toFixed(1)}" y="${h - 4}" text-anchor="${anchor}" fill="var(--muted)" font-size="11">${escapeHtml(label)}</text>`;
  }).join('');

  const bars = series.map((item, i) => {
    const val = Number(item.used_bytes || 0);
    const x = padL + i * slot + (slot - barW) / 2;
    const bh = allZero ? 2 : (val > 0 ? Math.max(3, (val / maxVal) * (plotH - 2)) : 2);
    const y = baseY - bh;
    const isZero = val <= 0;
    const rx = isZero ? 1 : Math.min(3, barW / 2);
    return `<rect class="hist-bar${isZero ? ' zero' : ''}" data-hist-bar="${i}" x="${x.toFixed(1)}" y="${y.toFixed(1)}" width="${barW.toFixed(1)}" height="${bh.toFixed(1)}" rx="${rx}"/>
      <rect class="hist-hit" tabindex="0" role="button" aria-label="${escapeHtml(item.day)} ${escapeHtml(formatBytes(val))}" data-hist-idx="${i}" x="${(padL + i * slot).toFixed(1)}" y="${padT}" width="${slot.toFixed(1)}" height="${plotH}"/>`;
  }).join('');

  const emptyHint = allZero
    ? `<text x="${padL + plotW / 2}" y="${padT + plotH / 2 - 2}" text-anchor="middle" fill="var(--muted)" font-size="12">近30天暂无流量记录</text>`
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

  const waveWrap = $('#wave-wrap');
  const waveTip = $('#wave-tip');
  if (waveWrap && waveTip) {
    const handleWaveMove = clientX => {
      const rect = waveWrap.getBoundingClientRect();
      const rel = Math.max(0, Math.min(1, (clientX - rect.left) / Math.max(1, rect.width)));
      const idx = Math.round(rel * Math.max(0, state.wave.length - 1));
      waveHoverIdx = idx;
      drawWave();
      waveTip.textContent = formatSpeed(state.wave[idx] || 0);
      waveTip.classList.add('show');
      const tipW = waveTip.offsetWidth || 80;
      const left = Math.max(2, Math.min(rect.width - tipW - 2, rel * rect.width - tipW / 2));
      waveTip.style.left = `${Math.round(left)}px`;
    };
    waveWrap.addEventListener('pointermove', e => handleWaveMove(e.clientX));
    waveWrap.addEventListener('pointerleave', () => {
      waveHoverIdx = -1;
      waveTip.classList.remove('show');
      drawWave();
    });
  }

  const histSvg = $('#hist-svg');
  if (histSvg) {
    histSvg.addEventListener('pointermove', e => {
      const hit = e.target.closest('[data-hist-idx]');
      if (!hit) { hideHistTooltip(); return; }
      showHistTooltip(Number(hit.dataset.histIdx));
    });
    histSvg.addEventListener('click', e => {
      const hit = e.target.closest('[data-hist-idx]');
      if (hit) showHistTooltip(Number(hit.dataset.histIdx));
    });
    histSvg.addEventListener('focusin', e => {
      const hit = e.target.closest('[data-hist-idx]');
      if (hit) showHistTooltip(Number(hit.dataset.histIdx));
    });
    histSvg.addEventListener('keydown', e => {
      const hit = e.target.closest('[data-hist-idx]');
      if (!hit) return;
      const idx = Number(hit.dataset.histIdx);
      if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
        e.preventDefault();
        const nextIdx = e.key === 'ArrowRight'
          ? Math.min(state.histSeries.length - 1, idx + 1)
          : Math.max(0, idx - 1);
        const nextEl = histSvg.querySelector(`[data-hist-idx="${nextIdx}"]`);
        if (nextEl) nextEl.focus();
      } else if (e.key === 'Escape') {
        hideHistTooltip();
      }
    });
    histSvg.addEventListener('pointerleave', hideHistTooltip);
    histSvg.addEventListener('focusout', e => {
      if (!histSvg.contains(e.relatedTarget)) hideHistTooltip();
    });
  }

  if (typeof ResizeObserver !== 'undefined') {
    resizeObserver = new ResizeObserver(() => {
      drawWave();
      if (state.histSeries.length) renderHistoryChart(null);
    });
    if ($('#wave-wrap')) resizeObserver.observe($('#wave-wrap'));
    if ($('#hist-wrap')) resizeObserver.observe($('#hist-wrap'));
  }

  drawWave();
}
