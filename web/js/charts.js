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

const KB = 1024;
const MB = 1024 * 1024;
const GB = 1024 * 1024 * 1024;
const SPEED_STEPS = [
  100 * KB, 250 * KB, 500 * KB,
  1 * MB, 2 * MB, 5 * MB, 10 * MB, 20 * MB, 50 * MB, 100 * MB, 200 * MB, 500 * MB,
  1 * GB,
];

function niceSpeedScale(maxVal) {
  const target = Math.max(0, maxVal) * 1.15;
  for (const step of SPEED_STEPS) {
    if (target <= step) return step;
  }
  const unit = 256 * MB;
  return Math.ceil(target / unit) * unit;
}

function formatAxisSpeed(bps) {
  if (bps >= GB) return `${Number((bps / GB).toFixed(1))} GB/s`;
  if (bps >= MB) return `${Number((bps / MB).toFixed(1))} MB/s`;
  return `${Math.round(bps / KB)} KB/s`;
}

/* Monotone cubic Hermite spline (Fritsch-Carlson): smooth without undershooting below 0 */
function monotoneCubicPath(pts) {
  const n = pts.length;
  if (n < 2) return pts.length ? `M${pts[0][0].toFixed(1)},${pts[0][1].toFixed(1)}` : '';
  const dx = [];
  const dy = [];
  const m = [];
  for (let i = 0; i < n - 1; i++) {
    dx.push(pts[i + 1][0] - pts[i][0]);
    dy.push(pts[i + 1][1] - pts[i][1]);
    m.push(dx[i] > 0 ? dy[i] / dx[i] : 0);
  }
  const tangents = new Array(n).fill(0);
  tangents[0] = m[0];
  tangents[n - 1] = m[n - 2];
  for (let i = 1; i < n - 1; i++) {
    if (m[i - 1] * m[i] <= 0) {
      tangents[i] = 0;
    } else {
      tangents[i] = (m[i - 1] + m[i]) / 2;
    }
  }
  for (let i = 0; i < n - 1; i++) {
    if (Math.abs(m[i]) < 1e-6) {
      tangents[i] = 0;
      tangents[i + 1] = 0;
    } else {
      const a = tangents[i] / m[i];
      const b = tangents[i + 1] / m[i];
      const s = a * a + b * b;
      if (s > 9) {
        const t = 3 / Math.sqrt(s);
        tangents[i] = t * a * m[i];
        tangents[i + 1] = t * b * m[i];
      }
    }
  }
  let d = `M${pts[0][0].toFixed(1)},${pts[0][1].toFixed(1)}`;
  for (let i = 0; i < n - 1; i++) {
    const h = dx[i] / 3;
    const x1 = pts[i][0] + h;
    const y1 = pts[i][1] + tangents[i] * h;
    const x2 = pts[i + 1][0] - h;
    const y2 = pts[i + 1][1] - tangents[i + 1] * h;
    d += ` C${x1.toFixed(1)},${y1.toFixed(1)} ${x2.toFixed(1)},${y2.toFixed(1)} ${pts[i + 1][0].toFixed(1)},${pts[i + 1][1].toFixed(1)}`;
  }
  return d;
}

/* Crisp 1:1 60-second Smooth Area Curve SVG (Beszel/Vercel style) */
export function drawWave() {
  const svg = $('#mini-wave');
  if (!svg) return;
  const { w, h } = measureSvgBox(svg, 480, 76);
  svg.setAttribute('viewBox', `0 0 ${w} ${h}`);
  const padL = 2, padR = 6, padTop = 14, padBot = 6;
  const plotW = Math.max(40, w - padL - padR);
  const plotH = Math.max(24, h - padTop - padBot);
  const data = state.wave;
  const maxObserved = Math.max(0, ...data);
  const scale = niceSpeedScale(maxObserved);
  const baseY = h - padBot;
  const midY = padTop + plotH / 2;

  const pts = data.map((v, i) => {
    const clamped = Math.max(0, Math.min(scale, Number(v) || 0));
    const x = padL + (i * plotW / Math.max(1, data.length - 1));
    const y = baseY - (clamped / scale) * plotH;
    return [x, y];
  });
  const d = monotoneCubicPath(pts);
  const area = `${d} L${(padL + plotW).toFixed(1)},${baseY.toFixed(1)} L${padL},${baseY.toFixed(1)} Z`;

  let markerHtml = '';
  if (waveHoverIdx >= 0 && waveHoverIdx < pts.length) {
    const [mx, my] = pts[waveHoverIdx];
    markerHtml = `<line x1="${mx.toFixed(1)}" y1="${padTop}" x2="${mx.toFixed(1)}" y2="${baseY}" stroke="var(--accent)" stroke-opacity="0.35" stroke-dasharray="2 2"/>
      <circle cx="${mx.toFixed(1)}" cy="${my.toFixed(1)}" r="4" fill="var(--surface)" stroke="var(--accent)" stroke-width="2"/>`;
  } else if (pts.length) {
    const [lx, ly] = pts[pts.length - 1];
    markerHtml = `<circle cx="${lx.toFixed(1)}" cy="${ly.toFixed(1)}" r="6" fill="var(--accent)" fill-opacity="0.18"/>
      <circle cx="${lx.toFixed(1)}" cy="${ly.toFixed(1)}" r="3" fill="var(--accent)" stroke="var(--surface)" stroke-width="1.5"/>`;
  }

  svg.innerHTML = `
    <defs>
      <linearGradient id="waveGrad" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0%" stop-color="var(--accent)" stop-opacity="0.18"/>
        <stop offset="100%" stop-color="var(--accent)" stop-opacity="0"/>
      </linearGradient>
    </defs>
    <line x1="${padL}" y1="${padTop}" x2="${w - padR}" y2="${padTop}" stroke="var(--line)" stroke-dasharray="3 3"/>
    <line x1="${padL}" y1="${midY.toFixed(1)}" x2="${w - padR}" y2="${midY.toFixed(1)}" stroke="var(--line)" stroke-dasharray="3 3"/>
    <line x1="${padL}" y1="${baseY}" x2="${w - padR}" y2="${baseY}" stroke="var(--line)"/>
    <text x="${padL + 2}" y="${padTop - 4}" fill="var(--muted)" font-size="10.5" opacity="0.8">${escapeHtml(formatAxisSpeed(scale))}</text>
    <text x="${padL + 2}" y="${(midY - 3).toFixed(1)}" fill="var(--muted)" font-size="10" opacity="0.7">${escapeHtml(formatAxisSpeed(scale / 2))}</text>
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
      const padL = 2, padR = 6;
      const plotW = Math.max(1, rect.width - padL - padR);
      const rel = Math.max(0, Math.min(1, (clientX - rect.left - padL) / plotW));
      const lastIdx = Math.max(0, state.wave.length - 1);
      const idx = Math.round(rel * lastIdx);
      const secAgo = lastIdx - idx;
      waveHoverIdx = idx;
      drawWave();
      const timeLabel = secAgo === 0 ? '当前' : `${secAgo}秒前`;
      waveTip.textContent = `${timeLabel} · ${formatSpeed(state.wave[idx] || 0)}`;
      waveTip.classList.add('show');
      const tipW = waveTip.offsetWidth || 104;
      const pointX = padL + (idx / Math.max(1, lastIdx)) * plotW;
      const left = Math.max(2, Math.min(rect.width - tipW - 2, pointX - tipW / 2));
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
