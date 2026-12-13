// Anomaly stats page. Reads status.json and draws plain SVG charts.
// Palette: validated categorical slots (dataviz skill, light surface #f5f7f3); low-contrast
// slots are always paired with direct labels and a table view.
const $ = (id) => document.getElementById(id);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const MIN = 60_000, HOUR = 3_600_000, DAY = 86_400_000;
const SERIES = ['#257de0', '#f47230', '#00b894'];
const INK = '#161b19', MUTED = '#56605b', RULE = '#c3cbc4', TRACK = '#dfe4de';

const ms = (iso) => (iso ? new Date(iso).getTime() : null);
const median = (a) => { if (!a.length) return null; const s = [...a].sort((x, y) => x - y); const m = s.length >> 1; return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2; };
function dur(msv) {
  if (msv == null) return '–';
  const m = Math.round(msv / MIN);
  if (m < 60) return `${m}m`;
  const h = Math.floor(m / 60), r = m % 60;
  return h < 24 ? `${h}h${r ? ` ${r}m` : ''}` : `${(msv / DAY).toFixed(1)}d`;
}
function ago(iso) {
  const s = Math.max(0, (Date.now() - new Date(iso)) / 1000);
  return s < 60 ? 'just now' : s < 3600 ? `${Math.floor(s / 60)}m ago` : s < 86400 ? `${Math.floor(s / 3600)}h ago` : `${Math.floor(s / 86400)}d ago`;
}
const clock = (t) => new Date(t).toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' });
const dateShort = (t) => new Date(t).toLocaleDateString(undefined, { day: 'numeric', month: 'short' });

// ---------- tooltip (one shared element, follows the pointer) ----------
const tip = $('tip');
function showTip(html, x, y) {
  tip.innerHTML = html; tip.hidden = false;
  const r = tip.getBoundingClientRect();
  const left = Math.min(window.innerWidth - r.width - 8, x + 14);
  const top = y - r.height - 12 < 8 ? y + 16 : y - r.height - 12;
  tip.style.left = `${left + window.scrollX}px`; tip.style.top = `${top + window.scrollY}px`;
}
const hideTip = () => { tip.hidden = true; };
document.addEventListener('pointermove', (e) => {
  const t = e.target.closest?.('[data-tip]');
  if (t) showTip(t.dataset.tip, e.clientX, e.clientY);
  else if (!e.target.closest?.('.burn-hit')) hideTip();
});
document.addEventListener('focusin', (e) => {
  const t = e.target.closest?.('[data-tip]');
  if (t) { const r = t.getBoundingClientRect(); showTip(t.dataset.tip, r.left + r.width / 2, r.top); }
});
document.addEventListener('focusout', hideTip);

// a chart = svg + legend (optional) + a table view
function figure(id, svg, { legend = '', table = '', caption = '' } = {}) {
  $(id).innerHTML = `${legend}${svg}${caption ? `<figcaption>${caption}</figcaption>` : ''}
    ${table ? `<details class="as-table"><summary>Show as table</summary>${table}</details>` : ''}`;
}
const table = (head, rows) => `<table><thead><tr>${head.map((h) => `<th>${esc(h)}</th>`).join('')}</tr></thead>
  <tbody>${rows.map((r) => `<tr>${r.map((c) => `<td>${esc(c)}</td>`).join('')}</tr>`).join('')}</tbody></table>`;
const legendHtml = (items) => `<ul class="legend">${items.map((i) => `<li><i style="background:${i.color}${i.dash ? ';height:2px;border-top:2px dashed ' + i.color + ';background:none' : ''}"></i>${esc(i.label)}</li>`).join('')}</ul>`;
const empty = (id, text) => { $(id).innerHTML = `<p class="empty">${esc(text)}</p>`; };

// ======================================================================
function render(d) {
  $('demo-flag').hidden = !d.demo;
  $('updated').textContent = `Updated ${ago(d.generated_at)}`;
  const det = d.details || {};
  const tasks = ['ready', 'claimed', 'review', 'blocked', 'done'].flatMap((k) => (d.columns[k] || []).map((t) => ({ ...t, k, tm: det[t.number]?.times || {}, d: det[t.number] || {} })));
  const done = tasks.filter((t) => t.k === 'done');
  const span = (a, b) => (t) => (ms(t.tm[a]) != null && ms(t.tm[b]) != null ? ms(t.tm[b]) - ms(t.tm[a]) : null);
  const waitQ = tasks.map(span('created', 'claimed')).filter((v) => v != null);
  const build = tasks.map(span('claimed', 'review')).filter((v) => v != null);
  const review = tasks.map(span('review', 'done')).filter((v) => v != null);
  const merged = tasks.filter((t) => t.d.pr?.state === 'merged');
  const firstTry = merged.filter((t) => !t.d.sent_back).length;
  const start = ms(d.jam?.start) || Math.min(...tasks.map((t) => ms(t.tm.created)).filter(Boolean), Date.now());
  const elapsed = Math.max(Date.now() - start, HOUR / 4);
  const perDay = done.length / (elapsed / DAY);

  const within = (iso, span) => iso && Date.now() - ms(iso) < span;
  const prs = (d.prs || []).map(([n, o, m, x]) => ({ n, o: ms(o), m: ms(m), x: ms(x) }));
  const openPrs = prs.filter((p) => !p.x).length;
  const batches = (d.runs || []).filter((r) => r.train && within(r.t, DAY));
  const done48 = done.filter((t) => within(t.tm.done, 2 * DAY));

  // ---- tiles ----
  const lead = done.map(span('created', 'done')).filter((v) => v != null);
  const sentBack = tasks.reduce((a, t) => a + (t.d.sent_back || 0), 0);
  const withProof = merged.filter((t) => t.d.result?.proof).length;
  const added = merged.reduce((a, t) => a + (t.d.pr?.additions || 0), 0);
  const removed = merged.reduce((a, t) => a + (t.d.pr?.deletions || 0), 0);
  const readyNow = tasks.filter((t) => t.k === 'ready' && !(t.d.waiting_on || []).length).length;
  const pct = (a, b) => (b ? `${Math.round((a / b) * 100)}%` : '–');
  const tiles = [
    ['Tasks finished', `${done.length}`, `of ${tasks.length} on the board`],
    ['Finished in 24 hours', `${done.filter((t) => within(t.tm.done, DAY)).length}`, `average so far: ${Math.round(perDay)} a day`],
    ['Merged in 24 hours', `${prs.filter((p) => p.m && Date.now() - p.m < DAY).length}`, `pull requests; ${prs.filter((p) => Date.now() - p.o < DAY).length} opened`],
    ['Waiting to merge', `${openPrs}`, 'pull requests open now'],
    ['Batches passed', batches.length ? `${Math.round((batches.filter((r) => r.ok).length / batches.length) * 100)}%` : '–', batches.length ? `${batches.filter((r) => r.ok).length} of ${batches.length} in 24 hours` : 'no batch in 24 hours'],
    ['Median lead time', dur(median(lead)), 'added to the board until merged'],
    ['Median build time', dur(median(build)), 'claim to pull request'],
    ['Median review wait', dur(median(review)), 'pull request to merge'],
    ['Accepted first try', pct(firstTry, merged.length), merged.length ? `${firstTry} of ${merged.length} merged tasks` : 'nothing merged yet'],
    ['Sent back', `${sentBack}`, `review${sentBack === 1 ? '' : 's'} that asked for changes`],
    ['Proof attached', pct(withProof, merged.length), 'of merged tasks have a proof image'],
    ['Lines merged', `+${added.toLocaleString()}`, `${removed.toLocaleString()} removed`],
    ['Ready to claim', `${readyNow}`, readyNow >= 8 ? 'at or above the 8-task target' : `below the 8-task target`],
    ['Automatic tests', d.content ? d.content.tests.toLocaleString() : '–', 'run on every batch'],
    ['Agents working', `${d.agents.filter((a) => a.state === 'working').length}`, `of ${d.agents.filter((a) => a.state !== 'offline').length} switched on`],
  ];
  $('tiles').innerHTML = tiles.map(([l, v, s], i) => `<div class="${l === 'Ready to claim' && readyNow < 8 ? 'warn' : ''}"><dt>${l}</dt><dd>${v}</dd><p>${s}</p></div>`).join('');

  whereTime(...[['created', 'claimed'], ['claimed', 'review'], ['review', 'done']].map(([a, b]) => done48.map(span(a, b)).filter((v) => v != null && v >= 0)));
  flow(prs);
  backlog(prs);
  trainRuns(d);
  burnUp(tasks, start);
  pace(done, start);
  activity(d, tasks);
  queue(tasks);
  crewNow(d);
  crew(d, tasks);
  kindCompare(d, tasks);
  lanes(d, tasks);
  types(tasks);
  quality(d, tasks);
  codeGrowth(merged, start);
  growth(d);
  decisions(d);
  visual(d, tasks);
  histogram('c-build', build, 'build');
  histogram('c-review', review, 'review');
}

// ---------- where the time goes: one stacked bar of stage medians ----------
function whereTime(waitQ, build, review) {
  const stages = [
    { label: 'Waiting to be claimed', v: median(waitQ), n: waitQ.length },
    { label: 'Being built', v: median(build), n: build.length },
    { label: 'In review', v: median(review), n: review.length },
  ];
  if (stages.every((s) => s.v == null)) return empty('c-where', 'No finished stages yet.');
  const total = stages.reduce((a, s) => a + (s.v || 0), 0);
  const W = 1000, H = 64, GAP = 2;
  let x = 0;
  const longest = stages.reduce((a, s) => ((s.v || 0) > (a.v || 0) ? s : a));
  const segs = stages.map((s, i) => {
    const w = total ? ((s.v || 0) / total) * W : 0;
    const seg = `<rect class="hit" x="${x}" y="0" width="${Math.max(0, w - GAP)}" height="${H}" rx="4" fill="${SERIES[i]}" tabindex="0"
      data-tip="<b>${esc(s.label)}</b><br>Median ${dur(s.v)} across ${s.n} tasks"/>`;
    const label = w > 150 ? `<text x="${x + 12}" y="${H / 2 + 6}" class="seg-label">${esc(dur(s.v))}</text>` : '';
    x += w;
    return seg + label;
  }).join('');
  const svg = `<svg viewBox="0 0 ${W} ${H}" class="svg-where" role="img" aria-label="Median time per stage: ${stages.map((s) => `${s.label} ${dur(s.v)}`).join(', ')}">${segs}</svg>`;
  const leg = `<ul class="legend legend-where">${stages.map((s, i) => `<li><i style="background:${SERIES[i]}"></i>${esc(s.label)} <b>${dur(s.v)}</b></li>`).join('')}</ul>`;
  figure('c-where', svg, {
    legend: '',
    caption: `${leg}<p class="takeaway">The longest stage is <b>${esc(longest.label.toLowerCase())}</b> (${dur(longest.v)}, ${total ? Math.round(((longest.v || 0) / total) * 100) : 0}% of a task's life).</p>`,
    table: table(['Stage', 'Median', 'Tasks measured'], stages.map((s) => [s.label, dur(s.v), s.n])),
  });
}

// ---------- opened vs merged, per hour ----------
function flow(prs) {
  const N = 24, now = Date.now(), t0 = new Date(now).setMinutes(0, 0, 0) - (N - 1) * HOUR;
  const rows = Array.from({ length: N }, (_, i) => {
    const a = t0 + i * HOUR, hit = (v) => v && v >= a && v < a + HOUR;
    return { t: a, opened: prs.filter((p) => hit(p.o)).length, merged: prs.filter((p) => hit(p.m)).length };
  });
  if (!prs.length) return empty('c-flow', 'No pull requests yet.');
  const W = 1000, H = 280, padL = 40, padR = 10, padT = 16, padB = 30, GAP = 2;
  const maxY = niceMax(Math.max(...rows.flatMap((r) => [r.opened, r.merged]), 1));
  const bw = (W - padL - padR) / N, w = (bw - 10) / 2, Y = (v) => H - padB - (v / maxY) * (H - padB - padT);
  const bar = (x, v, color) => { if (!v) return ''; const h = H - padB - Y(v), r = Math.min(4, h / 2, w / 2); return `<path d="M${x},${H - padB} v${-(h - r)} q0,${-r} ${r},${-r} h${w - 2 * r} q${r},0 ${r},${r} v${h - r} z" fill="${color}"/>`; };
  const svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Pull requests opened and merged per hour over the last 24 hours">
    ${yAxis(maxY, H, padL, W - padR, padB, padT)}
    ${rows.map((r, i) => { const x = padL + i * bw + 4; return `${bar(x, r.opened, SERIES[1])}${bar(x + w + GAP, r.merged, SERIES[0])}
      <rect class="hit" x="${padL + i * bw}" y="${padT}" width="${bw}" height="${H - padT - padB}" fill="transparent" tabindex="0" data-tip="<b>${clock(r.t)}</b><br>${r.opened} opened<br>${r.merged} merged"/>
      ${i % 3 === 0 ? `<text x="${padL + i * bw + bw / 2}" y="${H - 8}" class="axis" text-anchor="middle">${clock(r.t)}</text>` : ''}`; }).join('')}</svg>`;
  const o = rows.reduce((a, r) => a + r.opened, 0), m = rows.reduce((a, r) => a + r.merged, 0);
  figure('c-flow', svg, {
    legend: legendHtml([{ label: 'Opened', color: SERIES[1] }, { label: 'Merged', color: SERIES[0] }]),
    caption: `<p class="takeaway">${m >= o ? `Merging kept up: <b>${m}</b> merged against <b>${o}</b> opened.` : `Merging is behind: <b>${m}</b> merged against <b>${o}</b> opened, so the pile grew by <b>${o - m}</b>.`}</p>`,
    table: table(['Hour starting', 'Opened', 'Merged'], rows.map((r) => [clock(r.t), r.opened, r.merged])),
  });
}

// ---------- pull requests open at any moment, last 3 days ----------
function backlog(prs) {
  const now = Date.now(), t0 = Math.max(now - 3 * DAY, Math.min(...prs.map((p) => p.o)));
  if (!prs.length) return empty('c-backlog', 'No pull requests yet.');
  const steps = 144, pts = Array.from({ length: steps + 1 }, (_, i) => { const t = t0 + ((now - t0) * i) / steps; return { t, v: prs.filter((p) => p.o <= t && (!p.x || p.x > t)).length }; });
  const W = 640, H = 280, padL = 40, padR = 60, padT = 16, padB = 30, maxY = niceMax(Math.max(...pts.map((p) => p.v), 1));
  const X = (t) => padL + ((t - t0) / (now - t0 || 1)) * (W - padL - padR), Y = (v) => H - padB - (v / maxY) * (H - padB - padT);
  const fmt = (t) => `${dateShort(t)}, ${clock(t)}`, bw = (W - padL - padR) / steps;
  const svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Open pull requests over the last three days; ${pts.at(-1).v} now">
    ${yAxis(maxY, H, padL, W - padR, padB, padT)}
    <path d="${pts.map((p, i) => `${i ? 'L' : 'M'}${X(p.t).toFixed(1)},${Y(p.v).toFixed(1)}`).join('')}" fill="none" stroke="${SERIES[0]}" stroke-width="2" stroke-linejoin="round"/>
    <circle cx="${X(now)}" cy="${Y(pts.at(-1).v)}" r="4.5" fill="${SERIES[0]}" stroke="#f5f7f3" stroke-width="2"/>
    <text x="${X(now) + 9}" y="${Y(pts.at(-1).v) + 4}" class="dlabel">${pts.at(-1).v} now</text>
    ${pts.map((p) => `<rect x="${X(p.t) - bw / 2}" y="${padT}" width="${bw}" height="${H - padT - padB}" fill="transparent" data-tip="<b>${fmt(p.t)}</b><br>${p.v} open"/>`).join('')}
    ${[0, 0.5, 1].map((f) => `<text x="${X(t0 + (now - t0) * f)}" y="${H - 8}" class="axis" text-anchor="${f === 0 ? 'start' : f === 1 ? 'end' : 'middle'}">${f === 1 ? 'now' : fmt(t0 + (now - t0) * f)}</text>`).join('')}</svg>`;
  figure('c-backlog', svg, { table: table(['Time', 'Open'], pts.filter((_, i) => i % 12 === 0).map((p) => [fmt(p.t), p.v])) });
}

// ---------- merge train batches: how long each full test took, passed or failed ----------
const PASS = '#2c7a57', FAIL = '#c9261e';
function trainRuns(d) {
  const list = (d.runs || []).filter((r) => r.train).sort((a, b) => a.t.localeCompare(b.t)).slice(-30);
  if (!list.length) return empty('c-train', 'No batch has finished yet.');
  const W = 640, H = 280, padL = 40, padR = 10, padT = 22, padB = 30, GAP = 2;
  const maxY = niceMax(Math.max(...list.map((r) => r.min), 1)), bw = (W - padL - padR) / list.length;
  const Y = (v) => H - padB - (v / maxY) * (H - padB - padT);
  const bars = list.map((r, i) => {
    const x = padL + i * bw, h = Math.max(2, H - padB - Y(r.min)), q = Math.min(4, h / 2, (bw - GAP) / 2);
    return `<path d="M${x + GAP / 2},${H - padB} v${-(h - q)} q0,${-q} ${q},${-q} h${bw - GAP - 2 * q} q${q},0 ${q},${q} v${h - q} z" fill="${r.ok ? PASS : FAIL}"/>
      ${r.ok ? '' : `<text x="${x + bw / 2}" y="${Y(r.min) - 5}" class="axis" text-anchor="middle">✕</text>`}
      <rect class="hit" x="${x}" y="${padT}" width="${bw}" height="${H - padT - padB}" fill="transparent" tabindex="0" data-tip="<b>${dateShort(r.t)}, ${clock(r.t)}</b><br>${r.ok ? 'Passed' : 'Failed'} after ${r.min} min"/>`;
  }).join('');
  const med = median(list.map((r) => r.min)), ok = list.filter((r) => r.ok).length;
  const svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Last ${list.length} batches: ${ok} passed, median ${med} minutes">${yAxis(maxY, H, padL, W - padR, padB, padT)}${bars}
    <text x="${padL}" y="${H - 8}" class="axis">${dateShort(list[0].t)}, ${clock(list[0].t)}</text><text x="${W - padR}" y="${H - 8}" class="axis" text-anchor="end">latest</text></svg>`;
  figure('c-train', svg, {
    legend: legendHtml([{ label: 'Passed', color: PASS }, { label: 'Failed (✕)', color: FAIL }]),
    caption: `<p class="takeaway"><b>${ok} of the last ${list.length}</b> batches passed. A batch takes about <b>${Math.round(med)} minutes</b> to test.</p>`,
    table: table(['Started', 'Result', 'Minutes'], list.map((r) => [`${dateShort(r.t)}, ${clock(r.t)}`, r.ok ? 'Passed' : 'Failed', r.min])),
  });
}

// ---------- axes helpers ----------
// counts are whole numbers: pick an integer step (1, 2, 5, 10, 20, 50...) and a max that's a multiple of it
function niceStep(v) { const raw = Math.max(1, v / 5); const p = 10 ** Math.floor(Math.log10(raw)); return [1, 2, 5, 10].map((m) => m * p).find((s) => s >= raw); }
function niceMax(v) { const st = niceStep(Math.max(1, v)); return Math.max(st, Math.ceil(v / st) * st); }
function yAxis(max, H, padL, W, padB, padT) {
  const st = niceStep(max);
  let g = '';
  for (let v = 0; v <= max + 1e-9; v += st) {
    const y = H - padB - (v / max) * (H - padB - padT);
    g += `<line x1="${padL}" x2="${W}" y1="${y}" y2="${y}" class="grid"/><text x="${padL - 8}" y="${y + 4}" class="axis" text-anchor="end">${v}</text>`;
  }
  return g;
}

// ---------- burn-up: done vs scope over time, crosshair tooltip ----------
function burnUp(tasks, start) {
  const now = Date.now();
  const W = 640, H = 300, padL = 40, padR = 70, padT = 16, padB = 30;
  const steps = 60;
  const t0 = start, t1 = now;
  const at = (t) => ({
    t,
    scope: tasks.filter((x) => ms(x.tm.created) != null && ms(x.tm.created) <= t).length,
    done: tasks.filter((x) => ms(x.tm.done) != null && ms(x.tm.done) <= t).length,
  });
  const pts = Array.from({ length: steps + 1 }, (_, i) => at(t0 + ((t1 - t0) * i) / steps));
  const maxY = niceMax(Math.max(...pts.map((p) => p.scope), 1));
  const X = (t) => padL + ((t - t0) / (t1 - t0 || 1)) * (W - padL - padR);
  const Y = (v) => H - padB - (v / maxY) * (H - padB - padT);
  const path = (key) => pts.map((p, i) => `${i ? 'L' : 'M'}${X(p.t).toFixed(1)},${Y(p[key]).toFixed(1)}`).join('');
  const last = pts[pts.length - 1];
  const xt = [0, 0.5, 1].map((f) => t0 + (t1 - t0) * f);
  const fmt = t1 - t0 > 2 * DAY ? dateShort : clock;
  const svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Burn-up: ${last.done} of ${last.scope} tasks finished">
    ${yAxis(maxY, H, padL, W - padR, padB, padT)}
    ${xt.map((t) => `<text x="${X(t)}" y="${H - 8}" class="axis" text-anchor="middle">${fmt(t)}</text>`).join('')}
    <path d="${path('scope')}" fill="none" stroke="${MUTED}" stroke-width="2" stroke-dasharray="6 4"/>
    <path d="${path('done')}" fill="none" stroke="${SERIES[0]}" stroke-width="2"/>
    <circle cx="${X(last.t)}" cy="${Y(last.done)}" r="4.5" fill="${SERIES[0]}" stroke="#f5f7f3" stroke-width="2"/>
    <text x="${X(last.t) + 8}" y="${Y(last.scope) + 4}" class="dlabel">${last.scope} on board</text>
    <text x="${X(last.t) + 8}" y="${Y(last.done) + 4}" class="dlabel">${last.done} done</text>
    <line class="cross" x1="0" x2="0" y1="${padT}" y2="${H - padB}" visibility="hidden"/>
    <rect class="burn-hit" x="${padL}" y="${padT}" width="${W - padL - padR}" height="${H - padT - padB}" fill="transparent"/>
  </svg>`;
  figure('c-burn', svg, {
    legend: legendHtml([{ label: 'Finished', color: SERIES[0] }, { label: 'On the board', color: MUTED, dash: true }]),
    table: table(['Time', 'Finished', 'On the board'], pts.filter((_, i) => i % 10 === 0 || i === steps).map((p) => [fmt(p.t), p.done, p.scope])),
  });
  const svgEl = $('c-burn').querySelector('svg'), hit = svgEl.querySelector('.burn-hit'), cross = svgEl.querySelector('.cross');
  hit.addEventListener('pointermove', (e) => {
    const r = svgEl.getBoundingClientRect();
    const sx = ((e.clientX - r.left) / r.width) * W;
    const t = t0 + ((sx - padL) / (W - padL - padR)) * (t1 - t0);
    const p = at(Math.max(t0, Math.min(t1, t)));
    cross.setAttribute('x1', X(p.t)); cross.setAttribute('x2', X(p.t)); cross.setAttribute('visibility', 'visible');
    showTip(`<b>${fmt(p.t)}</b><br>${p.done} finished<br>${p.scope} on the board`, e.clientX, e.clientY);
  });
  hit.addEventListener('pointerleave', () => { cross.setAttribute('visibility', 'hidden'); hideTip(); });
}

// ---------- tasks finished per hour/day ----------
function pace(done, start) {
  if (!done.length) return empty('c-pace', 'Nothing finished yet.');
  const now = Date.now();
  const unit = now - start > 2 * DAY ? DAY : HOUR;
  $('pace-unit').textContent = unit === DAY ? 'day' : 'hour';
  const n = Math.max(1, Math.ceil((now - start) / unit));
  const buckets = Array.from({ length: n }, (_, i) => ({ t: start + i * unit, c: 0 }));
  for (const t of done) { const i = Math.min(n - 1, Math.floor((ms(t.tm.done) - start) / unit)); if (i >= 0) buckets[i].c++; }
  const W = 640, H = 300, padL = 40, padR = 10, padT = 16, padB = 30, GAP = 2;
  const maxY = niceMax(Math.max(...buckets.map((b) => b.c), 1));
  const bw = (W - padL - padR) / n;
  const Y = (v) => H - padB - (v / maxY) * (H - padB - padT);
  const fmt = unit === DAY ? dateShort : clock;
  const bars = buckets.map((b, i) => {
    const x = padL + i * bw, h = H - padB - Y(b.c);
    const r = Math.min(4, h / 2, (bw - GAP) / 2);
    const bar = b.c ? `<path d="M${x + GAP / 2},${H - padB} v${-(h - r)} q0,${-r} ${r},${-r} h${bw - GAP - 2 * r} q${r},0 ${r},${r} v${h - r} z" fill="${SERIES[0]}"/>` : '';
    return `${bar}<rect class="hit" x="${x}" y="${padT}" width="${bw}" height="${H - padT - padB}" fill="transparent" tabindex="0" data-tip="<b>${fmt(b.t)}</b><br>${b.c} finished"/>`;
  }).join('');
  const every = Math.ceil(n / 6);
  const xl = buckets.map((b, i) => (i % every === 0 ? `<text x="${padL + i * bw + bw / 2}" y="${H - 8}" class="axis" text-anchor="middle">${fmt(b.t)}</text>` : '')).join('');
  const peak = buckets.reduce((a, b) => (b.c > a.c ? b : a));
  const svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Tasks finished per ${unit === DAY ? 'day' : 'hour'}; busiest ${fmt(peak.t)} with ${peak.c}">
    ${yAxis(maxY, H, padL, W - padR, padB, padT)}${bars}${xl}</svg>`;
  figure('c-pace', svg, { table: table([unit === DAY ? 'Day' : 'Hour starting', 'Finished'], buckets.map((b) => [fmt(b.t), b.c])) });
}

// ---------- crew output: bars of tasks done + first-try label ----------
function crew(d, tasks) {
  const rows = d.agents.map((a) => {
    const mine = tasks.filter((t) => t.agent === a.id);
    const b = mine.map((t) => (ms(t.tm.claimed) && ms(t.tm.review) ? ms(t.tm.review) - ms(t.tm.claimed) : null)).filter((v) => v != null);
    return { id: a.id, kind: a.kind, model: a.model_label, done: a.done_count, merged: a.merged || 0, first: a.first_try || 0, build: median(b) };
  }).filter((r) => r.done).sort((a, b) => b.done - a.done);
  const max = Math.max(...rows.map((r) => r.done), 1);
  const html = `<div class="hbars">${rows.map((r) => `
    <div class="hrow" tabindex="0" data-tip="<b>${esc(r.id)}</b><br>${r.done} finished<br>${r.merged ? `${r.first} of ${r.merged} accepted first try` : 'nothing reviewed yet'}<br>median build ${dur(r.build)}">
      <span class="hname">${esc(r.id)} <small>${esc(r.model || r.kind)}</small></span>
      <span class="htrack"><span class="hbar" style="width:${(r.done / max) * 100}%;background:${INK}"></span></span>
      <span class="hval"><b>${r.done}</b> finished${r.merged ? `, ${Math.round((r.first / r.merged) * 100)}% first try` : ''}${r.build != null ? `, median build ${dur(r.build)}` : ''}</span>
    </div>`).join('')}</div>`;
  figure('c-crew', html, { table: table(['Agent', 'Finished', 'Merged', 'Accepted first try', 'Median build'], rows.map((r) => [r.id, r.done, r.merged, r.merged ? `${r.first} of ${r.merged}` : '–', dur(r.build)])) });
}

// ---------- progress by lane ----------
function lanes(d, tasks) {
  const list = (d.lanes || []).map((l) => {
    const mine = tasks.filter((t) => t.lane === l.id);
    return { ...l, total: mine.length, done: mine.filter((t) => t.k === 'done').length, active: mine.filter((t) => t.k === 'claimed' || t.k === 'review').length };
  });
  const max = Math.max(...list.map((l) => l.total), 1);
  const html = `<div class="hbars">${list.map((l) => `
    <div class="hrow compact" tabindex="0" data-tip="<b>${esc(l.name)}</b><br>${l.done} of ${l.total} finished<br>${l.active} being built or in review">
      <span class="hname"><i class="sw" style="background:${l.color}"></i>${esc(l.name)}</span>
      <span class="htrack" style="width:${(l.total / max) * 100}%"><span class="hbar" style="width:${l.total ? (l.done / l.total) * 100 : 0}%;background:${l.color}"></span></span>
      <span class="hval">${l.total ? `<b>${l.done}</b> of ${l.total} finished` : 'No tasks yet'}</span>
    </div>`).join('')}</div>`;
  figure('c-lanes', html, {
    caption: 'Bar length is the lane\'s total tasks; the filled part is what\'s finished.',
    table: table(['Lane', 'Finished', 'Being built or in review', 'Total'], list.map((l) => [l.name, l.done, l.active, l.total])),
  });
}

// ---------- duration histograms ----------
function histogram(id, values, what) {
  if (!values.length) return empty(id, what === 'build' ? 'No task has reached review yet.' : 'No review has finished yet.');
  const maxV = Math.min(Math.max(...values), [...values].sort((a, b) => a - b)[Math.floor(values.length * 0.95)] * 1.15); // a few stuck tasks stretched the axis to days
  const binMin = maxV <= 2 * HOUR ? 15 : maxV <= 8 * HOUR ? 30 : 120;
  const bin = binMin * MIN;
  const n = Math.max(1, Math.ceil((maxV + 1) / bin));
  const counts = Array.from({ length: n }, () => 0);
  for (const v of values) counts[Math.min(n - 1, Math.floor(v / bin))]++;
  const W = 640, H = 260, padL = 40, padR = 10, padT = 16, padB = 30, GAP = 2;
  const maxY = niceMax(Math.max(...counts));
  const bw = (W - padL - padR) / n;
  const Y = (v) => H - padB - (v / maxY) * (H - padB - padT);
  const lbl = (i) => (i === n - 1 && Math.max(...values) > n * bin ? `${dur(i * bin)} or more` : `${dur(i * bin)}–${dur((i + 1) * bin)}`);
  const bars = counts.map((c, i) => {
    const x = padL + i * bw, h = H - padB - Y(c), r = Math.min(4, h / 2, (bw - GAP) / 2);
    const bar = c ? `<path d="M${x + GAP / 2},${H - padB} v${-(h - r)} q0,${-r} ${r},${-r} h${bw - GAP - 2 * r} q${r},0 ${r},${r} v${h - r} z" fill="${what === 'build' ? SERIES[1] : SERIES[2]}"/>` : '';
    return `${bar}<rect class="hit" x="${x}" y="${padT}" width="${bw}" height="${H - padT - padB}" fill="transparent" tabindex="0" data-tip="<b>${lbl(i)}</b><br>${c} task${c === 1 ? '' : 's'}"/>`;
  }).join('');
  const every = Math.ceil(n / 5);
  const xl = counts.map((_, i) => (i % every === 0 ? `<text x="${padL + i * bw}" y="${H - 8}" class="axis">${dur(i * bin)}</text>` : '')).join('');
  const med = median(values);
  const mx = padL + (med / (n * bin)) * (W - padL - padR);
  const svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${values.length} tasks; median ${dur(med)}">
    ${yAxis(maxY, H, padL, W - padR, padB, padT)}${bars}${xl}
    <line x1="${mx}" x2="${mx}" y1="${padT}" y2="${H - padB}" stroke="${INK}" stroke-width="1.5" stroke-dasharray="3 3"/>
    <text x="${mx + 6}" y="${padT + 12}" class="dlabel">median ${dur(med)}</text></svg>`;
  figure(id, svg, { table: table(['Duration', 'Tasks'], counts.map((c, i) => [lbl(i), c])) });
}

// ---------- who worked on what, when: swimlanes ----------
function activity(d, allTasks) {
  const now = Date.now(), start = now - DAY;
  const tasks = allTasks.filter((t) => t.agent && ms(t.tm.claimed) && (ms(t.tm.done) || now) > start);
  d = { ...d, agents: d.agents.filter((a) => tasks.some((t) => t.agent === a.id)) };
  if (!d.agents.length) return empty('c-activity', 'Nobody has worked in the last 24 hours.');
  const laneOf = (id) => (d.lanes || []).find((l) => l.id === id);
  const W = 1000, rowH = 34, padL = 130, padR = 10, padT = 8, padB = 28;
  const H = padT + d.agents.length * rowH + padB;
  const X = (t) => padL + ((t - start) / (now - start || 1)) * (W - padL - padR);
  const rows = d.agents.map((a, i) => {
    const y = padT + i * rowH;
    const mine = tasks.filter((t) => t.agent === a.id && ms(t.tm.claimed));
    const bars = mine.map((t) => {
      const c0 = ms(t.tm.claimed), e = ms(t.tm.done) || now, r0 = ms(t.tm.review);
      const c = Math.max(c0, start), r = r0 ? Math.max(r0, start) : null;
      const col = laneOf(t.lane)?.color || MUTED;
      const lname = laneOf(t.lane)?.name || 'No lane';
      const buildEnd = r || e;
      const tipTxt = `<b>#${t.number} ${esc(t.title)}</b><br>${esc(lname)}<br>built ${dur((r0 || e) - c0)}${r ? `, in review ${dur(e - r0)}` : ''}${t.k === 'done' ? '' : '<br>still open'}`;
      const b1 = `<rect x="${X(c)}" y="${y + 5}" width="${Math.max(2, X(buildEnd) - X(c) - 1)}" height="${rowH - 17}" rx="3" fill="${col}"/>`;
      const b2 = r ? `<rect x="${X(r)}" y="${y + rowH - 9}" width="${Math.max(2, X(e) - X(r) - 1)}" height="5" rx="2" fill="${col}" fill-opacity=".55"/>` : '';
      const hit = `<rect class="hit" x="${X(c)}" y="${y + 2}" width="${Math.max(8, X(e) - X(c))}" height="${rowH - 4}" fill="transparent" tabindex="0" data-tip="${tipTxt}"/>`;
      return b1 + b2 + hit;
    }).join('');
    return `<line x1="${padL}" x2="${W - padR}" y1="${y + rowH}" y2="${y + rowH}" class="grid"/>
      <text x="0" y="${y + rowH / 2 + 5}" class="rowlabel">${esc(a.id)}</text>${bars}`;
  }).join('');
  const fmt = now - start > 2 * DAY ? dateShort : clock;
  const xt = [0, 0.25, 0.5, 0.75, 1].map((f) => start + (now - start) * f);
  const svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Timeline of tasks per agent">${rows}
    ${xt.map((t, i) => `<text x="${X(t)}" y="${H - 8}" class="axis" text-anchor="${i === 0 ? 'start' : i === 4 ? 'end' : 'middle'}">${i === 4 ? 'now' : fmt(t)}</text>`).join('')}</svg>`;
  const used = [...new Set(tasks.filter((t) => t.agent && ms(t.tm.claimed)).map((t) => t.lane))].map(laneOf).filter(Boolean);
  const busy = d.agents.map((a) => {
    const iv = tasks.filter((t) => t.agent === a.id && ms(t.tm.claimed)).map((t) => [Math.max(start, ms(t.tm.claimed)), ms(t.tm.review) || ms(t.tm.done) || now]).filter(([x, y]) => y > x);
    const sum = iv.reduce((acc, [x, y]) => acc + (y - x), 0);
    return [a.id, `${Math.min(100, Math.round((sum / (now - start)) * 100))}%`];
  });
  figure('c-activity', svg, {
    legend: legendHtml(used.map((l) => ({ label: l.name, color: l.color }))),
    caption: 'Thick bar = being built. Thin line underneath = waiting in review, so an agent can be building its next task while the last one is reviewed. Hover for details.',
    table: table(['Agent', 'Share of the last 24 hours spent building'], busy),
  });
}

// ---------- queue health ----------
function queue(tasks) {
  const open = tasks.filter((t) => t.k !== 'done');
  const ready = open.filter((t) => t.k === 'ready');
  const unblocked = ready.filter((t) => !(t.d.waiting_on || []).length);
  const waiting = ready.length - unblocked.length;
  const blocked = open.filter((t) => t.k === 'blocked').length;
  // longest chain of open tasks linked by "Depends on"
  const byN = new Map(tasks.map((t) => [t.number, t]));
  const memo = new Map();
  const chain = (n, seen = new Set()) => {
    if (memo.has(n)) return memo.get(n);
    const t = byN.get(n);
    if (!t || t.k === 'done' || seen.has(n)) return [];
    seen.add(n);
    let best = [];
    for (const dep of t.d.depends_on || []) { const c = chain(dep, seen); if (c.length > best.length) best = c; }
    const res = [...best, n];
    memo.set(n, res);
    return res;
  };
  let crit = [];
  for (const t of open) { const c = chain(t.number); if (c.length > crit.length) crit = c; }
  const target = 8, pctv = Math.min(100, (unblocked.length / target) * 100);
  const html = `<div class="queue">
    <div class="meter-row"><span class="big">${unblocked.length}</span><span>ready to claim now, target ${target}</span></div>
    <div class="meter" role="img" aria-label="${unblocked.length} of ${target} target"><span style="width:${pctv}%" class="${unblocked.length < target ? 'low' : ''}"></span><i style="left:100%"></i></div>
    <dl class="qstats">
      <div><dt>Waiting on another task</dt><dd>${waiting}</dd></div>
      <div><dt>Blocked</dt><dd>${blocked}</dd></div>
      <div><dt>Being built</dt><dd>${open.filter((t) => t.k === 'claimed').length}</dd></div>
      <div><dt>In review</dt><dd>${open.filter((t) => t.k === 'review').length}</dd></div>
    </dl>
    <p class="crit"><b>Longest chain still open:</b> ${crit.length > 1 ? crit.map((n) => `<span tabindex="0" data-tip="${esc(byN.get(n)?.title || '')}">#${n}</span>`).join(' → ') + `, ${crit.length} tasks that must happen one after another.` : 'no dependency chains right now.'}</p>
  </div>`;
  figure('c-queue', html);
}

// ---------- crew right now: one bar split by state ----------
const STATE = [
  ['working', 'Working', '#2c7a57'], ['blocked', 'Blocked', '#c9261e'], ['stale', 'No recent update', '#f0b323'],
  ['limited', 'Out of quota', '#8c74c9'], ['offline', 'Offline', '#56605b'], ['idle', 'Idle', '#c3cbc4'],
];
function crewNow(d) {
  const n = d.agents.length || 1;
  const parts = STATE.map(([k, label, color]) => ({ k, label, color, who: d.agents.filter((a) => a.state === k).map((a) => a.id) })).filter((p) => p.who.length);
  const bar = `<div class="statebar">${parts.map((p) => `<span tabindex="0" style="flex:${p.who.length};background:${p.color}" data-tip="<b>${p.label}</b><br>${p.who.map(esc).join('<br>')}"></span>`).join('')}</div>`;
  const list = `<ul class="statelist">${parts.map((p) => `<li><i style="background:${p.color}"></i><b>${p.who.length}</b> ${p.label.toLowerCase()}<span>${p.k === 'offline' && p.who.length > 8 ? 'switched off' : p.who.map(esc).join(', ')}</span></li>`).join('')}</ul>`;
  figure('c-now', bar + list, { table: table(['Agent', 'State'], d.agents.map((a) => [a.id, (STATE.find((s) => s[0] === a.state) || [, a.state])[1]])) });
}

// ---------- models compared (any number; colour follows the model's fixed slot, never its rank) ----------
const MODEL_SLOTS = ['#257de0', '#f47230', '#00b894', '#f2a600', '#ee7fac', '#008a17', '#6a4ce2'];
function kindCompare(d, tasks) {
  const order = d.model_order || [];
  const present = [...new Set(d.agents.filter((a) => a.done_count).map((a) => a.model || a.kind))].sort((a, b) => (order.indexOf(a) + 99) % 99 - (order.indexOf(b) + 99) % 99);
  const kinds = present.map((m) => [m, d.agents.find((a) => (a.model || a.kind) === m)?.model_label || m, MODEL_SLOTS[Math.max(0, order.indexOf(m)) % MODEL_SLOTS.length]]);
  const stat = (kind) => {
    const ids = new Set(d.agents.filter((a) => (a.model || a.kind) === kind).map((a) => a.id));
    const mine = tasks.filter((t) => ids.has(t.agent));
    const fin = mine.filter((t) => t.k === 'done');
    const mg = mine.filter((t) => t.d.pr?.state === 'merged');
    const b = mine.map((t) => (ms(t.tm.claimed) && ms(t.tm.review) ? ms(t.tm.review) - ms(t.tm.claimed) : null)).filter((v) => v != null);
    return { done: fin.length, first: mg.length ? mg.filter((t) => !t.d.sent_back).length / mg.length : null, build: median(b), lines: mg.reduce((a, t) => a + (t.d.pr?.additions || 0), 0) };
  };
  const S = Object.fromEntries(kinds.map(([k]) => [k, stat(k)]));
  const measures = [
    ['Tasks finished', (s) => s.done, (v) => `${v}`],
    ['Accepted first try', (s) => s.first, (v) => (v == null ? '–' : `${Math.round(v * 100)}%`)],
    ['Median build time', (s) => s.build, (v) => dur(v)],
    ['Lines merged', (s) => s.lines, (v) => `+${(v || 0).toLocaleString()}`],
  ];
  const html = `<div class="kinds">${measures.map(([label, get, f]) => {
    const vals = kinds.map(([k]) => get(S[k]) ?? 0);
    const max = Math.max(...vals, 1e-9);
    return `<div class="kgroup"><div class="klabel">${label}</div>${kinds.map(([k, name, color], i) => `
      <div class="krow" tabindex="0" data-tip="<b>${name}</b>: ${f(get(S[k]))}"><span class="kname">${name}</span>
        <span class="htrack"><span class="hbar" style="width:${(vals[i] / max) * 100}%;background:${color}"></span></span><span class="kval">${f(get(S[k]))}</span></div>`).join('')}</div>`;
  }).join('')}</div>`;
  figure('c-kind', html, {
    caption: 'Each measure has its own scale; compare bars within a group, not across groups.',
    legend: legendHtml(kinds.map(([, name, color]) => ({ label: `${name} (${d.agents.filter((a) => (a.model_label || a.kind) === name).length})`, color }))),
    table: table(['Measure', ...kinds.map(([, n]) => n)], measures.map(([l, get, f]) => [l, ...kinds.map(([k]) => f(get(S[k])))])),
  });
}

// ---------- work by type ----------
function types(tasks) {
  const order = ['feature', 'fix', 'art', 'audio', 'tech', 'tool', 'balance', 'council', 'research'];
  const names = { feature: 'Features', fix: 'Fixes', art: 'Art', audio: 'Audio', tech: 'Tech', tool: 'Tools', balance: 'Balance', council: 'Council votes', research: 'Research' };
  const list = order.map((k) => {
    const mine = tasks.filter((t) => (t.d.result?.type || t.d.type) === k);
    return { k, name: names[k], total: mine.length, done: mine.filter((t) => t.k === 'done').length };
  }).filter((r) => r.total);
  const max = Math.max(...list.map((r) => r.total), 1);
  const html = `<div class="hbars">${list.map((r) => `
    <div class="hrow compact" tabindex="0" data-tip="<b>${r.name}</b><br>${r.done} of ${r.total} finished">
      <span class="hname">${r.name}</span>
      <span class="htrack" style="width:${(r.total / max) * 100}%"><span class="hbar" style="width:${(r.done / r.total) * 100}%;background:${INK}"></span></span>
      <span class="hval"><b>${r.done}</b> of ${r.total}</span></div>`).join('')}</div>`;
  figure('c-types', html, { table: table(['Type', 'Finished', 'Total'], list.map((r) => [r.name, r.done, r.total])) });
}

// ---------- quality by lane ----------
function quality(d, tasks) {
  const list = (d.lanes || []).map((l) => {
    const mg = tasks.filter((t) => t.lane === l.id && t.d.pr?.state === 'merged');
    return { ...l, merged: mg.length, first: mg.filter((t) => !t.d.sent_back).length, proof: mg.filter((t) => t.d.result?.proof).length };
  }).filter((l) => l.merged);
  if (!list.length) return empty('c-quality', 'Nothing merged yet.');
  const html = `<div class="hbars">${list.map((l) => `
    <div class="hrow compact" tabindex="0" data-tip="<b>${esc(l.name)}</b><br>${l.first} of ${l.merged} accepted first try<br>${l.proof} of ${l.merged} with proof">
      <span class="hname"><i class="sw" style="background:${l.color}"></i>${esc(l.name)}</span>
      <span class="htrack"><span class="hbar" style="width:${(l.first / l.merged) * 100}%;background:${l.color}"></span></span>
      <span class="hval"><b>${Math.round((l.first / l.merged) * 100)}%</b> first try, ${Math.round((l.proof / l.merged) * 100)}% with proof</span></div>`).join('')}</div>`;
  figure('c-quality', html, {
    caption: 'Bar = share accepted first try. Lanes with nothing merged yet are left out.',
    table: table(['Lane', 'Merged', 'Accepted first try', 'With proof'], list.map((l) => [l.name, l.merged, l.first, l.proof])),
  });
}

// ---------- code growth: cumulative lines ----------
function codeGrowth(merged, start) {
  const ev = merged.filter((t) => ms(t.tm.done)).sort((a, b) => ms(a.tm.done) - ms(b.tm.done));
  if (!ev.length) return empty('c-code', 'Nothing merged yet.');
  const now = Date.now();
  let a = 0, r = 0;
  const pts = [{ t: start, a: 0, r: 0 }, ...ev.map((t) => ({ t: ms(t.tm.done), a: (a += t.d.pr?.additions || 0), r: (r += t.d.pr?.deletions || 0), n: t.number, title: t.title })), { t: now, a, r }];
  const W = 640, H = 260, padL = 52, padR = 90, padT = 16, padB = 30;
  const maxY = niceMax(a);
  const X = (t) => padL + ((t - start) / (now - start || 1)) * (W - padL - padR);
  const Y = (v) => H - padB - (v / maxY) * (H - padB - padT);
  const step = (key) => pts.map((p, i) => (i ? `H${X(p.t).toFixed(1)}V${Y(p[key]).toFixed(1)}` : `M${X(p.t).toFixed(1)},${Y(p[key]).toFixed(1)}`)).join('');
  const fmt = now - start > 2 * DAY ? dateShort : clock;
  const lastOfDay = new Map(pts.filter((p) => p.n).map((p) => [new Date(p.t).toDateString(), p]));
  const dots = [...lastOfDay.values()].map((p) => `<circle cx="${X(p.t)}" cy="${Y(p.a)}" r="4" fill="${SERIES[0]}" stroke="#f5f7f3" stroke-width="2"/>
    <circle class="hit" cx="${X(p.t)}" cy="${Y(p.a)}" r="12" fill="transparent" tabindex="0" data-tip="<b>${fmt(p.t)}</b><br>total +${p.a.toLocaleString()} / −${p.r.toLocaleString()}"/>`).join('');
  const svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Lines merged over time: ${a} added, ${r} removed">
    ${yAxis(maxY, H, padL, W - padR, padB, padT)}
    <path d="${step('r')}" fill="none" stroke="${SERIES[1]}" stroke-width="2"/>
    <path d="${step('a')}" fill="none" stroke="${SERIES[0]}" stroke-width="2"/>${dots}
    <text x="${X(now) + 8}" y="${Y(a) + 4}" class="dlabel">+${a.toLocaleString()} added</text>
    <text x="${X(now) + 8}" y="${Y(r) + 4}" class="dlabel">−${r.toLocaleString()} removed</text>
    <text x="${padL}" y="${H - 8}" class="axis">${fmt(start)}</text><text x="${X(now)}" y="${H - 8}" class="axis" text-anchor="end">now</text></svg>`;
  figure('c-code', svg, {
    legend: legendHtml([{ label: 'Lines added', color: SERIES[0] }, { label: 'Lines removed', color: SERIES[1] }]),
    table: table(['Day', 'Total added', 'Total removed'], [...lastOfDay.values()].map((p) => [fmt(p.t), p.a, p.r])),
  });
}

// ---------- getting better (swarm/GROWTH.md) ----------
function weekLine(id, L, key, { max, fmt, label, demo }) {
  const pts = L.weekly.filter((w) => w[key] != null);
  if (pts.length < 2) return empty(id, pts.length ? `One point so far (${fmt(pts[0][key])}). The trend appears after the second.` : 'No finished tasks yet.');
  const W = 640, H = 260, padL = 44, padR = 64, padT = 20, padB = 30;
  const X = (i) => padL + (i / (pts.length - 1)) * (W - padL - padR);
  const Y = (v) => H - padB - (v / max) * (H - padB - padT);
  let grid = '';
  for (let k = 0; k <= 4; k++) { const v = (max / 4) * k, y = Y(v); grid += `<line x1="${padL}" x2="${W - padR}" y1="${y}" y2="${y}" class="grid"/><text x="${padL - 8}" y="${y + 4}" class="axis" text-anchor="end">${fmt(v)}</text>`; }
  const path = pts.map((p, i) => `${i ? 'L' : 'M'}${X(i).toFixed(1)},${Y(p[key]).toFixed(1)}`).join('');
  const last = pts[pts.length - 1], first = pts[0];
  const dots = pts.map((p, i) => `<circle cx="${X(i)}" cy="${Y(p[key])}" r="4" fill="${SERIES[0]}" stroke="#f5f7f3" stroke-width="2"/>
    <rect x="${X(i) - 24}" y="${padT}" width="48" height="${H - padT - padB}" fill="transparent" tabindex="0" data-tip="<b>${esc(p.week)}</b><br>${label}: ${fmt(p[key])}<br>${p.finished} tasks finished"/>`).join('');
  const xl = pts.map((p, i) => `<text x="${X(i)}" y="${H - 8}" class="axis" text-anchor="middle">${esc(/^\d{4}-\d\d-\d\d$/.test(p.week) ? dateShort(`${p.week}T12:00`) : p.week.slice(5))}</text>`).join('');
  const svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${label} over time: ${fmt(first[key])} in ${first.week}, ${fmt(last[key])} in ${last.week}">
    ${grid}<path d="${path}" fill="none" stroke="${SERIES[0]}" stroke-width="2"/>${dots}${xl}
    <text x="${X(pts.length - 1) + 10}" y="${Y(last[key]) + 4}" class="dlabel">${fmt(last[key])}</text></svg>`;
  figure(id, `<h3 class="fig-h">${label}</h3>${svg}`, {
    caption: demo ? 'Demo data: this trend is simulated.' : '',
    table: table(['Period', label, 'Tasks finished'], pts.map((p) => [p.week, fmt(p[key]), p.finished])),
  });
}
function growth(d) {
  const L = d.learning;
  if (!L) { ['c-firsttry', 'c-minutes', 'c-reasons', 'c-routing'].forEach((id) => empty(id, 'No learning data yet.')); $('c-tools').innerHTML = ''; return; }
  const pctF = (v) => `${Math.round(v * 100)}%`;
  weekLine('c-firsttry', L, 'first_try_rate', { max: 1, fmt: pctF, label: 'Accepted first try', demo: d.demo });
  const maxM = niceMax(Math.max(...L.weekly.map((w) => w.median_minutes || 0), 10));
  weekLine('c-minutes', L, 'median_minutes', { max: maxM, fmt: (v) => `${Math.round(v)} min`, label: 'Minutes per finished task (median)', demo: d.demo });

  const reasons = Object.entries(L.reasons || {}).filter(([, n]) => n).sort((a, b) => b[1] - a[1]);
  const rmax = Math.max(1, ...reasons.map(([, n]) => n));
  const RN = { proof: 'Proof missing or wrong', 'done-when': 'A "Done when" line not met', rules: 'Broke the code or art rules', scope: 'Outside the task or lane', visual: "Doesn't match the art bible", reference: 'Built without references or below them', standard: "Misses one of NEFER's standards", 'quality-gate': 'Failed the quality gate', broken: 'Broke the build or the game', 'tests-weakened': 'Made a test easier to pass', conflict: 'Clashed with newer work', integration: 'Not wired into the game', other: 'Other' };
  figure('c-reasons', reasons.some(([, n]) => n) ? `<div class="hbars">${reasons.map(([k, n]) => `
    <div class="hrow" tabindex="0" data-tip="<b>${esc(RN[k] || k)}</b><br>${n} send-back${n === 1 ? '' : 's'}">
      <span class="hname">${esc(RN[k] || k)}</span>
      <span class="htrack"><span class="hbar" style="width:${(n / rmax) * 100}%;background:${INK}"></span></span>
      <span class="hval"><b>${n}</b></span></div>`).join('')}</div>` : '<p class="empty">Nothing sent back yet.</p>',
    { table: table(['Reason', 'Send-backs'], reasons.map(([k, n]) => [RN[k] || k, n])) });

  const tools = L.tools || [], trials = L.trials || [];
  $('c-tools').innerHTML = `
    <h3 class="fig-h">Tools and kits</h3>
    ${tools.length ? `<p class="tool-foot">${tools.filter((t) => t.done).length} in use. The newest:</p><ul class="tool-list">${tools.slice(0, 8).map((t) => `<li class="${t.done ? 'done' : ''}"><span class="tl-state">${t.done ? 'In use' : 'Building'}</span><span>#${t.number} ${esc(t.title)}${t.saved ? `<small>Saves ${esc(t.saved)}</small>` : ''}</span></li>`).join('')}</ul>` : '<p class="empty">None yet. The first retro runs after 20 merged tasks.</p>'}
    <h3 class="fig-h">Rule trials</h3>
    ${trials.length ? `<ul class="tool-list">${trials.map((t) => `<li class="trial ${esc(t.status)}"><span class="tl-state">${t.status === 'kept' ? '✓ Kept' : t.status === 'reverted' ? '✕ Reverted' : 'Running'}</span><span>${esc(t.change)} <small>${esc(t.metric)} in ${esc(t.lane)}: ${t.metric.includes('rate') ? pctF(t.before) : t.before} → ${t.after == null ? '…' : t.metric.includes('rate') ? pctF(t.after) : t.after}</small></span></li>`).join('')}</ul>` : '<p class="empty">No rule changes tried yet.</p>'}
    <p class="tool-foot">Growth work in the last 24 h: <b>${pctF(L.growth_share_24h || 0)}</b> of claimed tasks (limit 20%). Tasks proven impossible and re-planned: <b>${L.infeasible || 0}</b>.</p>`;

  const lanesAll = (d.lanes || []).map((l) => l.id);
  const rows = (d.agents || []).filter((a) => Object.keys(L.routing?.[a.id] || {}).length).map((a) => {
    const r = L.routing?.[a.id] || {};
    const cells = lanesAll.map((ln) => {
      const s = r[ln];
      if (!s) return '<td class="rt-none">–</td>';
      const cls = s.score >= 1.2 ? 'rt-up' : s.score <= 0.6 ? 'rt-down' : '';
      const mark = s.score >= 1.2 ? '▲ ' : s.score <= 0.6 ? '▼ ' : '';
      return `<td class="${cls}" tabindex="0" data-tip="<b>${esc(a.id)} in ${esc(ln)}</b><br>score ${s.score}<br>${s.n} task${s.n === 1 ? '' : 's'}, ${pctF(s.first_try)} first try<br>median ${s.median_minutes ?? '–'} min">${mark}${s.score.toFixed(2)}</td>`;
    }).join('');
    return `<tr><th scope="row">${esc(a.id)}</th>${cells}<td class="rt-pref">${(L.prefer?.[a.id] || []).map(esc).join(' → ') || '–'}</td></tr>`;
  }).join('');
  $('c-routing').innerHTML = `<div class="rt-wrap"><table class="routing"><thead><tr><th scope="col">Agent</th>${lanesAll.map((l) => `<th scope="col">${esc((d.lanes.find((x) => x.id === l) || {}).name || l)}</th>`).join('')}<th scope="col">Claims first</th></tr></thead><tbody>${rows}</tbody></table></div>
    <p class="tool-foot">▲ added to its preferences · ▼ dropped · – no finished tasks there yet</p>`;
}

// ---------- decisions ----------
function decisions(d) {
  const list = d.decisions || [];
  if (!list.length) return empty('c-decisions', 'No decisions logged yet.');
  const groups = [['final', 'Settled', '#2c7a57'], ['pending-ok', 'Waiting for your OK', '#f0b323'], ['overruled', 'Overruled by you', '#c9261e']];
  const counts = `<dl class="qstats three">${groups.map(([k, label, c]) => `<div><dt><i class="sw" style="background:${c}"></i>${label}</dt><dd>${list.filter((x) => x.status === k).length}</dd></div>`).join('')}</dl>`;
  const recent = [...list].sort((a, b) => b.when.localeCompare(a.when)).slice(0, 5);
  const rows = `<ul class="declist">${recent.map((x) => {
    const g = groups.find((gg) => gg[0] === x.status) || [x.status, x.status, MUTED];
    return `<li><span class="dstatus" style="--c:${g[2]}">${g[1]}</span><span class="dq">${esc(x.q)}</span><span class="dd">${esc(x.decided)}</span><span class="dwhen">${ago(x.when)}${x.affects ? `, affects ${esc(x.affects)}` : ''}</span></li>`;
  }).join('')}</ul>`;
  figure('c-decisions', counts + rows, { table: table(['ID', 'Status', 'Question', 'Decided', 'Affects'], list.map((x) => [x.id, x.status, x.q, x.decided, x.affects])) });
}

// ---------- visual direction ----------
function visual(d, tasks) {
  const sw = d.sweep;
  const fixes = tasks.filter((t) => t.d.from_sweep);
  if (!sw && !fixes.length) return empty('c-visual', 'No visual sweep has run yet.');
  const changed = (sw?.shots || []).filter((s) => s.change >= 0.02).length;
  const pend = (sw?.notes || []).filter((n) => n.kind === 'pending-ok').length;
  const html = `<dl class="qstats">
      <div><dt>Sweeps run</dt><dd>${sw?.number ?? 0}</dd></div>
      <div><dt>Shots changed last sweep</dt><dd>${changed}<small> of ${(sw?.shots || []).length}</small></dd></div>
      <div><dt>Fixes filed from sweeps</dt><dd>${fixes.length}</dd></div>
      <div><dt>Of those, finished</dt><dd>${fixes.filter((t) => t.k === 'done').length}</dd></div>
    </dl>
    <p class="crit">${sw ? `Latest sweep ${ago(sw.when)}. ` : ''}${pend ? `${pend} visual taste call${pend === 1 ? '' : 's'} waiting for your OK. ` : ''}<a href="./#h-looks">See the shots on the overview</a>.</p>`;
  figure('c-visual', html);
}

async function load() {
  try {
    const r = await fetch(`status.json?t=${Date.now()}`, { cache: 'no-store' });
    render(await r.json());
  } catch (e) {
    $('updated').textContent = "Couldn't load the latest status. Retrying in a minute.";
    console.error(e);
  }
}
load();
setInterval(load, 60_000);
