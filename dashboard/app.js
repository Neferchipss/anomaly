// Anomaly build board. Renders status.json (built by scripts/build-status.mjs).
const COLS = [
  ['ready', 'Up next'], ['claimed', 'Being built'], ['review', 'In review'],
  ['blocked', 'Blocked'], ['done', 'Done'],
];
const STATE_NAME = { ready: 'Up next', claimed: 'Being built', review: 'In review', blocked: 'Blocked', done: 'Done' };
const MAX_DONE = 8, MAX_CARDS = 12;
const DAY = 86_400_000;
const $ = (id) => document.getElementById(id);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const link = (url, html) => (url && !url.startsWith('#demo') ? `<a href="${esc(url)}" target="_blank" rel="noopener">${html}</a>` : html);
const plural = (n, w) => `${n} ${w}${n === 1 ? '' : 's'}`;

function ago(iso) {
  if (!iso) return '';
  const s = Math.max(0, (Date.now() - new Date(iso)) / 1000);
  if (s < 60) return 'just now';
  if (s < 3600) return `${Math.floor(s / 60)}m ago`;
  if (s < 86400) return `${Math.floor(s / 3600)}h ago`;
  return `${Math.floor(s / 86400)}d ago`;
}
const fmtDate = (t) => new Date(t).toLocaleDateString(undefined, { day: 'numeric', month: 'short' });
function fmtEta(t) {
  const h = (t - Date.now()) / 3_600_000;
  if (h < 1) return 'within the hour';
  if (h < 20) return `in about ${Math.round(h)} hour${Math.round(h) === 1 ? '' : 's'}`;
  return `around ${fmtDate(t)}`;
}
const shortEta = (t) => {
  const h = (t - Date.now()) / 3_600_000;
  return h < 1 ? '<1h' : h < 20 ? `~${Math.round(h)}h` : `~${fmtDate(t)}`;
};

// an agent is "on" while its heartbeat is fresh (state 'offline' is computed from OFFLINE_AFTER_MIN in live.js / build-status.mjs)
const isOn = (a) => a.state !== 'offline';
// offline and holding no task: switched off on purpose (Nefer rests whole groups, e.g. the Gemini workers).
// An offline agent that still holds a task stays visible: that one is a problem.
const switchedOff = (a) => a.state === 'offline' && !a.task;

let DATA = null;
const allTasks = (d) => COLS.flatMap(([k]) => (d.columns[k] || []).map((t) => ({ ...t, k })));
const typeOf = (d, n) => d.details?.[n]?.result?.type || d.details?.[n]?.type || null;

function pace(d) {
  const doneN = (d.columns.done || []).length;
  const start = d.jam?.start ? new Date(d.jam.start).getTime() : Date.now();
  const perDay = doneN / Math.max((Date.now() - start) / DAY, 0.25);
  return { perDay, start, doneN };
}

// ======================================================================
function render(d) {
  DATA = d;
  $('demo-flag').hidden = !d.demo;
  $('paused').hidden = !d.paused;
  const pausedUntil = typeof LIVE !== 'undefined' && LIVE.paused > Date.now() ? LIVE.paused : 0;
  $('updated').textContent = pausedUntil ? `Live updates paused until ${fmtTime(new Date(pausedUntil).toISOString())} (GitHub limit)` : d.live_at ? `Live · checked ${ago(d.live_at)}` : `Updated ${ago(d.generated_at)}`;

  const tasks = allTasks(d);
  const { start, doneN } = pace(d);
  const remaining = tasks.length - doneN;
  const pct = tasks.length ? Math.round((doneN / tasks.length) * 100) : 0;
  $('overall-pct').textContent = `${pct}%`;

  const dayN = Math.floor((Date.now() - start) / DAY) + 1;
  const done24 = d.columns.done.filter((t) => Date.now() - new Date(t.updated) < DAY).length;
  const new24 = tasks.filter((t) => { const c = d.details?.[t.number]?.times?.created; return c && Date.now() - new Date(c) < DAY; }).length;
  const sentence0 = `Day ${dayN}. ${plural(remaining, 'task')} left on the board, ${doneN} finished.`;
  let sentence = doneN ? `${sentence0} In the last 24 hours ${done24} were finished and ${new24} added.` : `${sentence0} Nothing finished yet.`;
  // only agents that are on count: heartbeat under OFFLINE_AFTER_MIN old. Switched-off agents are at rest on purpose.
  const on = d.agents.filter(isOn);
  const lim = on.filter((a) => a.state === 'limited').length;
  const off = d.agents.filter((a) => a.state === 'offline' && !switchedOff(a)).length;
  if (lim || off) {
    const bits = [lim && `${lim} out of quota`, off && `${off} offline`].filter(Boolean).join(' and ');
    sentence += ` ${lim + off === 1 ? 'One agent is' : `${lim + off} agents are`} sitting out right now (${bits}), so this may slip.`;
  }
  $('hero-sentence').textContent = sentence;

  $('s-active').textContent = `${on.filter((a) => a.state === 'working').length} of ${on.length}`;
  $('s-progress').textContent = d.columns.claimed?.length || 0;
  $('s-review').textContent = d.columns.review?.length || 0;
  $('s-you').textContent = d.needs_you.length;
  $('s-you-wrap').classList.toggle('zero', !d.needs_you.length);

  const crew = d.agents.filter((a) => a.done_count || isOn(a)); // some listed agents never worked
  const people = new Set(crew.map((a) => a.person)).size;
  $('tagline').textContent = `The game, built live by ${plural(crew.length, 'agent')} and ${plural(people, 'person').replace('persons', 'people')}.`;
  renderRail(d);
  renderFacility(d);
  renderTrain(d);
  renderGame(d);
  renderTimeline(d);
  renderLooks(d);
  renderBuilt(d);
  renderSide(d);
  renderCouncil(d);
  renderCrew(d);
  renderBoard(d);
  renderChecklist(d);
}

// ---------- rail: pitch, build health, play ----------
function renderRail(d) {
  const g = d.game || {};
  const pitch = $('pitch');
  pitch.textContent = g.pitch || 'No pitch yet. Write one line in swarm/game.json so every agent builds toward the same game.';
  pitch.classList.toggle('missing', !g.pitch);
  const doc = $('design-doc');
  doc.hidden = !g.design_doc;
  if (g.design_doc) doc.href = g.design_doc;

  const b = d.build || { status: 'unknown' };
  const head = { passing: 'Game builds and runs', failing: 'Latest build is broken', running: 'Building now', unknown: 'No build yet' }[b.status];
  const sub = b.status === 'unknown' ? 'Appears after the first merge with game code'
    : `Checked ${ago(b.when)}${b.commit ? `, commit ${esc(b.commit)}` : ''}${b.message ? `: ${esc(clip(b.message, 40))}` : ''}`;
  $('build').className = `build ${b.status}`;
  $('build').innerHTML = `<span class="light" aria-hidden="true"></span><b>${b.url ? link(b.url, head) : head}</b><small>${sub}</small>`;

  const play = $('play');
  const can = Boolean(b.play_url) && b.status !== 'unknown';
  play.setAttribute('aria-disabled', String(!can));
  play.textContent = b.status === 'failing' ? 'Play the last working build' : can ? 'Play the latest build' : 'Nothing to play yet';
  if (b.play_url) play.href = b.play_url;
}

// ---------- how it looks now: latest visual sweep with before/after ----------
function renderLooks(d) {
  const sw = d.sweep;
  if (!sw?.shots?.length) {
    $('looks-wrap').hidden = true;
    $('looks-lede').textContent = 'No visual sweep yet. The orchestrator captures the reference shots after visual changes start merging.';
    $('looks').innerHTML = '';
    return;
  }
  $('looks-wrap').hidden = false;
  const changed = sw.shots.filter((s) => s.change >= 0.02).length;
  $('looks-lede').textContent = `Sweep ${sw.number}, captured ${ago(sw.when)}${sw.commit ? ` from commit ${sw.commit}` : ''}. `
    + (changed ? `${plural(changed, 'shot')} changed since sweep ${sw.previous?.number ?? sw.number - 1}; drag the slider to compare.` : 'Nothing changed since the last sweep.');
  const notes = sw.notes || [];
  const order = [...sw.shots].sort((a, b) => (b.change >= 0.02) - (a.change >= 0.02));
  $('looks').innerHTML = order.map((s) => {
    const did = s.change >= 0.02;
    const note = notes.find((n) => n.shot === s.id);
    return `<figure class="shot ${did ? 'changed' : ''}">
      <div class="compare" style="--pos:50%">
        <img src="${esc(s.now)}" alt="${esc(s.about)}, now" loading="lazy">
        ${did && s.before ? `<img class="before" src="${esc(s.before)}" alt="${esc(s.about)}, previous sweep" loading="lazy">
        <span class="tag tag-before">Before</span><span class="tag tag-now">Now</span>
        <input type="range" min="0" max="100" value="50" aria-label="Compare ${esc(s.about)} before and now">` : ''}
      </div>
      <figcaption>
        <span class="shot-title">${esc(s.about)}</span>
        <span class="shot-meta">${did ? `<b>Changed ${Math.round(s.change * 100)}%</b>` : 'No change'}${s.fixes?.length ? `. Fix: ${s.fixes.map((n) => `<button type="button" class="plainbtn" data-task="${n}">#${n}</button>`).join(', ')}` : ''}</span>
        ${note ? `<span class="shot-note ${note.kind}">${note.kind === 'pending-ok' ? 'Waiting for your OK: ' : ''}${esc(note.text)}</span>` : ''}
      </figcaption>
    </figure>`;
  }).join('');
  document.querySelectorAll('#looks input[type=range]').forEach((r) =>
    r.addEventListener('input', () => r.closest('.compare').style.setProperty('--pos', `${r.value}%`)));
}

// ---------- timeline of proofs ----------
function renderTimeline(d) {
  const det = d.details || {};
  const items = (d.columns.done || []).filter((t) => det[t.number]?.result?.proof && typeOf(d, t.number) !== 'tech').slice(0, 60); // newest first; 800 pictures was too many
  $('timeline').innerHTML = items.map((t) => {
    const r = det[t.number].result;
    const tech = typeOf(d, t.number) === 'tech';
    return `<li class="${tech ? 'tech' : ''}"><button type="button" data-task="${t.number}">
      ${r.proof ? `<img src="${esc(r.proof)}" alt="" loading="lazy">` : '<span class="noimg"></span>'}
      <span class="t-when">${ago(t.updated)}, #${t.number}</span>
      <span class="t-what">${esc(r.in_game || t.title)}</span></button></li>`;
  }).join('') || '<li class="empty">Nothing merged yet.</li>';
}

// areas of the game = lanes (every task since M6 has a lane; most have no milestone)
const areas = (d) => (d.lanes || []).map((l) => {
  const mine = allTasks(d).filter((t) => t.lane === l.id);
  return { id: l.id, title: l.name, description: l.about, done: mine.filter((t) => t.k === 'done').length, total: mine.length };
});

// ---------- merge train ----------
const prInfo = (d, n) => ({ n, title: d.pr_titles?.[n] || `Pull request #${n}`, task: (d.open_prs || []).find((p) => p.number === n)?.task || null });
const prButton = (d, n, cls) => {
  const p = prInfo(d, n), url = `https://github.com/${d.repo}/pull/${n}`;
  const inner = `<b>#${p.task || n}</b> <span>${esc(p.title)}</span>`;
  return p.task ? `<button type="button" class="${cls}" data-task="${p.task}" title="${esc(p.title)}">${inner}</button>` : `<a class="${cls}" href="${esc(url)}" target="_blank" rel="noopener" title="${esc(p.title)}">${inner}</a>`;
};
const TRAIN_MAX = 20, CHANGEOVER = 2 * 60_000; // pull requests per train; time to build the next one
const hhmm = (t) => new Date(t).toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' });
const trainOpen = new Set(); // rows the reader opened stay open when the page refreshes itself
function trainPlan(d) {
  const t = d.train, recent = t.recent || [];
  const open = new Set((d.open_prs || []).map((p) => p.number));
  const riding = t.phase === 'testing' ? t.prs || [] : [], on = new Set(riding);
  const held = (t.held || []).filter((n) => open.has(n) && !on.has(n));
  const taken = new Set([...riding, ...held]);
  const take = (ns) => ns.filter((n) => open.has(n) && !taken.has(n) && taken.add(n));
  const next = (t.pending || []).map(take).filter((g) => g.length);
  const queue = take(t.queue || []);
  for (let i = 0; i < queue.length; i += TRAIN_MAX) next.push(queue.slice(i, i + TRAIN_MAX));
  const mins = (d.runs || []).filter((r) => r.train).sort((a, b) => b.t.localeCompare(a.t)).slice(0, 12).map((r) => r.min).sort((a, b) => a - b);
  const trip = ((mins[Math.floor(mins.length / 2)] || 10) + 1) * 60_000; // tests plus the minute before they start
  const no = (k) => (t.total ? `Train ${t.total + k}` : k === 0 ? 'Last train' : k === 1 && riding.length ? 'This train' : 'Next train');
  const started = t.started ? new Date(t.started).getTime() : null;
  return { t, recent, riding, held, next, trip, no, started, first: riding.length ? 2 : 1 };
}
// when each coming train should arrive: one train runs at a time
function trainTimes(p) {
  const now = Date.now(), due = p.riding.length ? p.started + p.trip : null;
  let free = due ? Math.max(due, now + 60_000) : now;
  return { due, late: due != null && now > due + 2 * 60_000, next: p.next.map(() => { const at = free + CHANGEOVER + p.trip; free = at; return at; }) };
}
const trainCars = (d, ns) => ns.map((n) => prButton(d, n, 'car')).join('');

function renderTrain(d) {
  if (!d.train) { $('train').innerHTML = '<p class="empty">The orchestrator has not reported the train yet.</p>'; return; }
  const p = trainPlan(d), tm = trainTimes(p), last = p.recent[0], up = p.next[0];
  const list = (ns) => `<ul>${ns.map((n) => `<li>${prButton(d, n, 'tr-pr')}</li>`).join('')}</ul>`;
  const track = (cls, name, status, ns, where) => `
    <div class="track ${cls}">
      <div class="tk-sign"><b>${name}</b><span>${status}</span></div>
      <div class="tk-rail"${where}>${ns.length ? `<div class="consist" style="--n:${ns.length}">${trainCars(d, ns)}<i class="loco" aria-hidden="true"></i></div>` : '<span class="tk-empty">No train</span>'}</div>
    </div>`;
  const row = (key, r) => `<li class="${r.cls || ''}"><details data-row="${key}"${trainOpen.has(key) ? ' open' : ''}><summary>
      <time>${r.time}</time><b>${r.name}</b><span class="bd-n">${plural(r.ns.length, 'pull request')}</span><span class="bd-s">${r.status}</span></summary>${list(r.ns)}${r.foot || ''}</details></li>`;
  const runUrl = (r) => `https://github.com/${esc(d.repo)}/actions/runs/${r.run}`;
  const day = p.recent.filter((r) => Date.now() - new Date(r.t) < DAY);
  const total = p.next.reduce((a, g) => a + g.length, 0);

  $('train').innerHTML = `
    <div class="station">
      <div class="st-stops" aria-hidden="true"><span></span><div><span>Loading</span><span>Full test</span><span>In the game</span></div></div>
      ${last ? track(last.ok ? 'prev ok' : 'prev bad', `Previous: ${p.no(0)}`, last.ok ? `✓ Arrived ${hhmm(last.t)}` : `✕ Turned back ${hhmm(last.t)}`, last.prs, ` style="--p:${last.ok ? 1 : 0}"`) : ''}
      ${p.riding.length ? track('now', `Now: ${p.no(1)}`, '<span id="tr-due"></span>', p.riding, ' id="tr-now"') : track('now none', 'Now', up ? 'Boarding the next train' : 'Nothing to merge', [], '')}
      ${up ? track('next', `Next: ${p.no(p.first)}`, `<span id="tr-next"></span>`, up, ' style="--p:0"') : track('next none', 'Next', 'The queue is empty', [], '')}
    </div>
    <div class="boards">
      <div class="board-t"><h3>Departures <small>${plural(total, 'pull request')} waiting</small></h3><ol>
        ${p.riding.length ? row('now', { cls: 'now', time: tm.due ? hhmm(tm.due) : '', name: p.no(1), ns: p.riding, status: tm.late ? 'Running late' : 'On its way' }) : ''}
        ${p.next.map((g, i) => row(`n${i}`, { time: `~${hhmm(tm.next[i])}`, name: p.no(p.first + i), ns: g, status: i || p.riding.length ? 'Waiting' : 'Boarding' })).join('')}
        ${p.held.length ? row('held', { time: '', name: 'Held', ns: p.held, status: 'Changed test: needs a check' }) : ''}
        ${p.riding.length || p.next.length || p.held.length ? '' : '<li class="empty">No trains planned.</li>'}</ol></div>
      <div class="board-t"><h3>Arrivals <small>${day.length ? `${day.filter((r) => r.ok).length} of ${day.length} made it in 24 hours` : ''}</small></h3><ol>
        ${p.recent.slice(0, 7).map((r, i) => row(`r${r.run}`, { cls: r.ok ? 'ok' : 'bad', time: hhmm(r.t), name: p.t.total ? `Train ${p.t.total - i}` : 'Train', ns: r.prs, status: r.ok ? '✓ Arrived' : '✕ Turned back', foot: `<p class="more"><a href="${runUrl(r)}" target="_blank" rel="noopener">Test results</a></p>` })).join('')}</ol></div>
    </div>`;
  $('train').querySelectorAll('details').forEach((el) => el.addEventListener('toggle', () => trainOpen[el.open ? 'add' : 'delete'](el.dataset.row)));
  moveTrain(d);
}
// the running train creeps along its track between refreshes
function moveTrain(d = DATA) {
  if (!d?.train) return;
  const p = trainPlan(d), tm = trainTimes(p), now = $('tr-now');
  if (now && tm.due) {
    const left = Math.round((tm.due - Date.now()) / 60_000);
    now.style.setProperty('--p', Math.min(0.94, Math.max(0.04, (Date.now() - p.started) / p.trip)).toFixed(3));
    $('tr-due').textContent = tm.late ? `Running late, was due ${hhmm(tm.due)}` : `Due ${hhmm(tm.due)}, ${left > 0 ? `in ${left} min` : 'any moment'}`;
  }
  if ($('tr-next')) $('tr-next').textContent = `${p.riding.length ? 'Due' : 'Boarding, due'} about ${hhmm(tm.next[0])}`;
}
setInterval(() => moveTrain(), 15_000);

// ---------- the game so far: levels, features, counts ----------
function renderGame(d) {
  const g = d.game || {}, tasks = allTasks(d);
  const hits = (m) => { const re = new RegExp(m, 'i'); return tasks.filter((t) => re.test(t.title)); };
  const when = (a, b) => b.updated.localeCompare(a.updated);
  $('stages').innerHTML = (g.stages || []).map((s) => {
    const mine = hits(s.match), left = mine.filter((t) => t.k !== 'done');
    return `<article class="stage"><img src="${esc(s.shot)}" alt="${esc(s.name)}, ${esc(s.place)}, in the game" loading="lazy">
      <div class="st-body"><h3>${esc(s.name)} <small>${esc(s.place)}</small></h3>
      <p class="st-parts">${s.parts.map(esc).join(' → ')}</p>
      <p class="st-left"><b>${mine.length - left.length}</b> tasks finished, <b>${left.length}</b> left</p>
      ${left.length ? `<ul>${left.sort((a, b) => (b.k === 'claimed') - (a.k === 'claimed')).slice(0, 3).map((t) => `<li><button type="button" class="plainbtn" data-task="${t.number}">${esc(t.title)}</button> <span class="st-state ${t.k}">${STATE_NAME[t.k]}</span></li>`).join('')}</ul>` : ''}</div></article>`;
  }).join('');
  const c = d.content;
  const num = (v) => Number(v).toLocaleString();
  $('content').innerHTML = c ? [[c.enemies, `enemies, ${c.animated} with animated models`], [c.skills, 'skills'], [c.remnants, 'Remnants to find'], [c.models, '3D model files'], [c.sounds, 'sound files'], [c.tests, 'automatic tests']]
    .map(([v, l]) => `<div><dd>${num(v)}</dd><dt>${esc(l)}</dt></div>`).join('') : '';
  $('features').innerHTML = (g.features || []).map((f) => {
    const done = hits(f.match).filter((t) => t.k === 'done' && ['feature', 'art', 'audio', 'fix', 'balance'].includes(typeOf(d, t.number)) && !/\btests?\b/i.test(t.title)).sort(when);
    return `<article class="feat"><img src="${esc(f.shot)}" alt="${esc(f.name)} in the game" loading="lazy"><h3>${esc(f.name)}</h3><p>${esc(f.text)}</p>
      ${done[0] ? `<p class="ft-new">Newest, ${ago(done[0].updated)}: <button type="button" class="plainbtn" data-task="${done[0].number}">${esc(done[0].title)}</button></p>` : ''}</article>`;
  }).join('');
}

// ---------- the facility map: rooms = areas of the game (snake layout), dots = agents ----------
const svgEl = (tag, attrs, inner = '') => `<${tag} ${Object.entries(attrs).map(([k, v]) => `${k}="${esc(v)}"`).join(' ')}>${inner}</${tag}>`;
const clip = (s, n) => (s.length > n ? s.slice(0, n - 1).trimEnd() + '…' : s);

function renderFacility(d) {
  const ms = areas(d);
  const PER_ROW = 4, BAY_W = 110, X0 = 136, RW = 236, GAP = 22, RH = 160, RGAP = 54, Y0 = 6;
  const rows = Math.max(1, Math.ceil(ms.length / PER_ROW));
  const W = X0 + PER_ROW * RW + (PER_ROW - 1) * GAP;
  const H = Y0 * 2 + rows * RH + (rows - 1) * RGAP;
  const pos = ms.map((_, i) => {
    const r = Math.floor(i / PER_ROW), c = i % PER_ROW;
    const col = r % 2 === 0 ? c : PER_ROW - 1 - c;
    return { x: X0 + col * (RW + GAP), y: Y0 + r * (RH + RGAP) };
  });

  // corridor through room centres, starting at the standby bay
  const pts = [[BAY_W / 2, Y0 + RH / 2], ...pos.map((p) => [p.x + RW / 2, p.y + RH / 2])];
  const corridor = svgEl('polyline', { class: 'f-corridor', points: pts.map((p) => p.join(',')).join(' ') });

  // agents grouped by the area of their current task
  const tasks = allTasks(d);
  const areaOf = (n) => tasks.find((t) => t.number === n)?.lane;
  const inRoom = new Map(), idle = [];
  for (const a of d.agents) {
    const ar = a.task ? areaOf(a.task.number) : null;
    const idx = ar ? ms.findIndex((m) => m.id === ar) : -1;
    if (idx < 0) { if (!switchedOff(a)) idle.push(a); continue; }
    if (!inRoom.has(idx)) inRoom.set(idx, []);
    inRoom.get(idx).push(a);
  }
  const blip = (a, x, y) => {
    const word = { limited: 'out of quota', offline: 'offline', stale: 'no recent update' }[a.state] || a.state;
    const label = a.task ? `${a.id}, ${word}, on #${a.task.number} ${a.task.title}` : `${a.id}, ${word}`;
    const attrs = { class: `f-blip ${a.kind} fam-${['claude', 'gemini'].includes(a.kind) ? a.kind : 'other'} ${a.state}`, tabindex: 0, role: 'button', 'aria-label': label };
    if (a.task) attrs['data-task'] = a.task.number;
    return svgEl('g', attrs,
      `<title>${esc(a.now ? `${a.id}: ${a.now}` : label)}</title>` +
      svgEl('circle', { class: 'ring', cx: x, cy: y, r: 7 }) +
      svgEl('circle', { class: 'dot', cx: x, cy: y, r: 7 }) +
      svgEl('text', { x: x + 13, y: y + 4 }, esc(a.id.replace(/^nefer-/, ''))));
  };

  const rooms = ms.map((m, i) => {
    const { x, y } = pos[i];
    const left = m.total - m.done;
    const p = m.total ? m.done / m.total : 0;
    const cls = !m.total ? 'planned' : inRoom.has(i) ? 'active' : left === 0 ? 'done' : '';
    const foot = !m.total ? 'No tasks yet' : left === 0 ? `All ${m.total} done` : `${m.done} of ${m.total} done, ${left} left`;
    const agents = (inRoom.get(i) || []).map((a, j) => blip(a, x + 24 + (j % 2) * 108, y + 84 + Math.floor(j / 2) * 22)).join('');
    return svgEl('g', { class: `f-room ${cls}`, 'data-phase': m.title, tabindex: 0, role: 'button', 'aria-label': `${m.title}: ${foot}` },
      svgEl('rect', { class: 'wall', x, y, width: RW, height: RH, rx: 3 }) +
      (p > 0 ? svgEl('rect', { class: 'fill', x: x + 1.5, y: y + 1.5, width: Math.max(0, p * RW - 3), height: RH - 3 }) : '') +
      svgEl('text', { class: 'r-name', x: x + 16, y: y + 36 }, esc(m.title)) +
      svgEl('text', { class: 'r-desc', x: x + 16, y: y + 58 }, esc(clip(m.description || '', 30))) +
      svgEl('text', { class: 'r-foot', x: x + 16, y: y + RH - 14 }, esc(foot)) + agents);
  }).join('');

  const bay = svgEl('g', { class: 'f-bay' },
    svgEl('rect', { x: 2, y: Y0, width: BAY_W - 4, height: RH, rx: 3 }) +
    svgEl('text', { x: 14, y: Y0 + 24 }, 'Standby'));
  const idleBlips = idle.map((a, j) => blip(a, 18, Y0 + 52 + j * 24)).join('');

  $('facility').innerHTML = `<svg viewBox="0 0 ${W} ${H}" role="group" aria-label="Facility map: areas of the game and where each agent is working">
    <defs>
      <pattern id="hatch" width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="8" height="8" fill="#22332f"/><line x1="0" y1="0" x2="0" y2="8" stroke="#6fbf98" stroke-width="2" stroke-opacity=".22"/></pattern>
      <pattern id="hatch-done" width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="8" height="8" fill="#1f3a30"/><line x1="0" y1="0" x2="0" y2="8" stroke="#6fbf98" stroke-width="2" stroke-opacity=".3"/></pattern>
    </defs>
    ${corridor}${bay}${rooms}${idleBlips}
  </svg>`;
}

// ---------- what the game can do now ----------
const expandedBuilt = new Set(), openBuilt = new Set(); // survive the 30 s re-render
document.addEventListener('toggle', (e) => {
  const el = e.target;
  if (!el.matches?.('details.done-group') || el.open === openBuilt.has(el.dataset.g)) return;
  el.open ? openBuilt.add(el.dataset.g) : openBuilt.delete(el.dataset.g);
  if (DATA) renderBuilt(DATA); // folded groups are drawn empty: 700 rows with pictures made the page slow
}, true);
function renderBuilt(d) {
  const det = d.details || {};
  const items = allTasks(d).filter((t) => (t.k === 'done' || t.k === 'review') && det[t.number]?.result?.in_game);
  const isTech = (t) => ['tech', 'tool', 'council', 'research'].includes(typeOf(d, t.number)) || ['tool', 'council', 'research'].includes(det[t.number]?.type) || !t.lane || /^nothing changes/i.test(det[t.number].result.in_game); // not something a player sees
  const player = items.filter((t) => !isTech(t));
  const done = player.filter((t) => t.k === 'done').sort((a, b) => b.updated.localeCompare(a.updated));
  const pending = player.filter((t) => t.k === 'review').sort((a, b) => b.updated.localeCompare(a.updated));
  $('built-count').textContent = done.length
    ? `${plural(done.length, 'change')} a player would notice so far${pending.length ? `, with ${pending.length} more in review` : ''}. Newest first; click one to see the proof.`
    : 'Nothing a player would notice has been merged yet.';

  // one group per day, newest first (phases stopped being used after M6, which buried everything newer under "Other")
  const dayKey = (t) => new Date(t.updated).toLocaleDateString('en-CA');
  const today = new Date().toLocaleDateString('en-CA'), yesterday = new Date(Date.now() - DAY).toLocaleDateString('en-CA');
  const dayName = (k) => (k === today ? 'Today' : k === yesterday ? 'Yesterday' : new Date(`${k}T12:00`).toLocaleDateString(undefined, { weekday: 'long', day: 'numeric', month: 'long' }));
  const groups = new Map();
  for (const t of done) { const k = dayKey(t); if (!groups.has(k)) groups.set(k, []); groups.get(k).push(t); }

  const row = (t) => {
    const r = det[t.number].result;
    const type = typeOf(d, t.number) || 'feature';
    return `<li class="${t.k === 'review' ? 'pending' : ''}"><button type="button" class="built-row" data-task="${t.number}">
      ${r.proof ? `<img class="thumb" src="${esc(r.proof)}" alt="" loading="lazy">` : ''}
      <span class="txt"><span class="sentence">${esc(clip(r.in_game, 220))}</span>
      <span class="by"><span class="type">${esc(type[0].toUpperCase() + type.slice(1))}</span>, ${esc(laneName(d, t.lane))}, task #${t.number} by ${esc(t.agent || 'the orchestrator')}${t.k === 'review' ? ' <em>In review</em>' : `, ${ago(t.updated)}`}</span></span>
    </button></li>`;
  };
  const body = (key, list, n) => {
    const all = expandedBuilt.has(key);
    return `<ul>${(all ? list : list.slice(0, n)).map(row).join('')}</ul>`
      + (list.length > n ? `<button type="button" class="show-all" data-showall="${esc(key)}" aria-expanded="${all}">${all ? 'Show fewer' : `Show all ${list.length}`}</button>` : '');
  };
  const html = [...groups].map(([k, list], i) => (i < 2
    ? `<div class="built-group"><h3>${dayName(k)}: ${plural(list.length, 'change')}</h3>${body(k, list, 8)}</div>`
    : `<details class="built-group done-group" data-g="${k}"${openBuilt.has(k) ? ' open' : ''}><summary><span>${dayName(k)}</span><span class="c">${plural(list.length, 'change')}</span></summary>${openBuilt.has(k) ? body(k, list, 8) : ''}</details>`)).join('');
  const review = pending.length ? `<details class="built-group done-group" data-g="review"${openBuilt.has('review') ? ' open' : ''}><summary><span>In review now</span><span class="c">${plural(pending.length, 'change')}</span></summary>${openBuilt.has('review') ? body('review', pending, 8) : ''}</details>` : '';
  const tech = items.filter(isTech);
  const techHtml = tech.length ? `<details class="under built-tech done-group" data-g="tech"${openBuilt.has('tech') ? ' open' : ''}><summary>Behind the scenes: ${plural(tech.length, 'technical task')} that make the rest possible</summary>${openBuilt.has('tech') ? body('tech', tech.sort((a, b) => b.updated.localeCompare(a.updated)), 12) : ''}</details>` : '';
  $('built').innerHTML = review + html + techHtml;
}

// ---------- side: needs you + feed ----------
const VERB = { claimed: 'Started', review: 'Sent for review', blocked: 'Blocked on', merged: 'Merged', done: 'Finished' };
function renderSide(d) {
  $('needs').innerHTML = d.needs_you.map((n) => {
    const num = /^#(\d+)/.exec(n.title)?.[1];
    const inner = `${esc(n.title)}<span class="why">${n.reason === 'decision' ? 'Needs a decision from you' : n.reason === 'playtest' ? 'Needs you to playtest it' : esc(n.reason)}</span>`;
    return `<li>${num ? `<button type="button" data-task="${num}">${inner}</button>` : n.url && !n.url.startsWith('#demo') ? link(n.url, inner) : `<span class="needs-static">${inner}</span>`}</li>`;
  }).join('') || '<li class="calm">Nothing right now. The crew can keep going without you.</li>';

  $('feed').innerHTML = d.feed.slice(0, 12).map((f) => {
    const num = /^#(\d+)/.exec(f.text)?.[1];
    const text = `<span class="verb ${f.kind}">${VERB[f.kind] || f.kind}</span> ${esc(f.text)}`;
    return `<li><span class="when">${ago(f.t)}</span><span>${num ? `<button type="button" class="plainbtn" data-task="${num}">${text}</button>` : text}</span></li>`;
  }).join('') || '<li class="empty">Nothing has happened yet.</li>';
}

// ---------- council: design decisions voted by agents (swarm/COUNCIL.md) ----------
const STAGE_WORD = {
  brief: 'Waiting to start', research: 'Researching', proposals: 'Writing sealed proposals', voting: 'Voting',
  decided: 'Decided', 'no-winner': 'No winner: round 2', escalated: 'Deadlocked: needs Nefer',
};
const NEFER_WORD = { 'pending-ok': 'Nefer can still veto. Work has started on the winner.', final: 'Nefer approved.', overruled: 'Nefer overruled the council.' };
const kindOfAgent = (d, id) => (d.agents || []).find((a) => a.id === id)?.kind || null;
function seatChip(d, s, label) {
  const k = s?.agent ? kindOfAgent(d, s.agent) : null;
  const st = s?.state || 'ready';
  const who = s?.agent ? esc(s.agent) : 'Open seat';
  const inner = `${label ? `<b>${esc(label)}</b>` : ''}<span>${who}</span>`;
  const cls = `seat ${k ? `${k} fam-${['claude', 'gemini'].includes(k) ? k : 'other'}` : 'empty'} s-${st}`;
  const title = { done: 'Done', claimed: 'Working on it', review: 'Submitted, waiting to merge', ready: 'Nobody has taken this seat yet', blocked: 'Blocked' }[st] || st;
  return s?.number ? `<button type="button" class="${cls}" data-task="${s.number}" title="${title}">${inner}</button>` : `<span class="${cls}" title="${title}">${inner}</span>`;
}
function scoreBars(r, compact) {
  if (!r) return '';
  return `<div class="bars${compact ? ' compact' : ''}" role="img" aria-label="Scores out of 100: ${r.scores.map((s) => `${s.p} ${Math.round(s.score)}`).join(', ')}. ${r.pass_score} needed to win.">
    ${r.scores.map((s) => `<div class="bar-row${s.p === r.winner ? ' win' : ''}">
      <span class="bar-l">${esc(s.p)}</span>
      <span class="bar-track"><span class="bar-fill" style="width:${Math.max(0, Math.min(100, s.score))}%"></span><span class="bar-pass" style="left:${r.pass_score}%"></span></span>
      <span class="bar-n">${Math.round(s.score)}</span></div>`).join('')}
    <p class="bars-key"><i></i>${r.pass_score} needed to win</p>
  </div>`;
}
function renderCouncil(d) {
  const list = [...(d.councils || [])].sort((a, b) => (a.stage === 'decided') - (b.stage === 'decided') || a.id.localeCompare(b.id));
  if (!list.length) {
    $('council').innerHTML = '<p class="empty">No council sitting yet. The first one (the enemy roster) opens when the swarm starts.</p>';
    return;
  }
  $('council').innerHTML = list.map((c) => {
    const r = c.result;
    const win = r?.winner ? c.proposals.find((p) => p.letter === r.winner) : null;
    const passed = (r?.amendments || []).filter((a) => a.passed);
    const doneBallots = c.ballots.filter((b) => b.state === 'done').length;
    const ballots = [...c.ballots, ...Array(Math.max(0, c.ballots_needed - c.ballots.length)).fill(null)];
    // decided councils fold to one line (the page was mostly finished votes); open ones stay full size
    const fold = c.stage === 'decided';
    const foldLine = fold ? `<summary class="ch-fold"><span class="ch-id">${esc(c.id)}</span> <b>${esc(c.topic)}</b> <span>${win ? `Proposal ${esc(win.letter)} won: ${esc(win.summary || '')}` : 'Decided'}</span></summary>` : '';
    return `${fold ? `<details class="chamber-fold" data-c="${esc(c.id)}"${openCouncils.has(c.id) ? ' open' : ''}>${foldLine}` : ''}<article class="chamber st-${c.stage}">
      <header class="ch-head">
        <span class="ch-id">${esc(c.id)}${c.round > 1 ? ` · round ${c.round}` : ''}</span>
        <h3><button type="button" class="plainbtn" data-council="${esc(c.id)}">${esc(c.topic)}</button></h3>
        <span class="ch-stage">${STAGE_WORD[c.stage] || esc(c.stage)}</span>
      </header>
      <p class="ch-q">${esc(c.question)}</p>
      <ol class="track" aria-label="Stages">${c.steps.map((s) => `<li class="${s.state}"><span>${esc(s.label)}</span></li>`).join('')}</ol>
      <div class="ch-body">
        <div class="ch-seats">
          <div class="seat-row"><span class="seat-h">Research</span>${seatChip(d, c.research)}</div>
          <div class="seat-row props"><span class="seat-h">Proposals</span>
            <ul class="props-list">${[...c.proposals, ...['A', 'B', 'C'].slice(c.proposals.length).map((letter) => ({ letter }))].map((p) => `<li class="${r?.winner === p.letter ? 'win' : ''}">${seatChip(d, p, p.letter)}<span class="p-sum">${p.summary ? esc(p.summary) : p.agent ? '<i>Sealed until all three are in</i>' : '<i>Seat open</i>'}</span></li>`).join('')}</ul>
          </div>
          <div class="seat-row"><span class="seat-h">Votes ${doneBallots}/${c.ballots_needed}</span><span class="seats">${ballots.map((b) => seatChip(d, b)).join('')}</span></div>
        </div>
        <div class="ch-verdict">
          ${r ? `${scoreBars(r)}
            ${win ? `<p class="verdict"><b>Proposal ${esc(win.letter)} won.</b> ${esc(win.summary || '')}</p>` : `<p class="verdict fail"><b>No proposal reached ${r.pass_score}.</b> ${c.stage === 'escalated' ? 'Two rounds without a winner: Nefer picks.' : 'The brief gets rewritten from the critiques.'}</p>`}
            ${passed.length ? `<p class="amend">Amended: ${passed.map((a) => esc(a.change)).join('; ')}</p>` : ''}
            ${r.quorum !== 'full' ? '<p class="amend warn">Quorum was degraded: not every council seat voted.</p>' : ''}
            ${c.nefer ? `<p class="nefer ${esc(c.nefer)}">${NEFER_WORD[c.nefer] || ''}</p>` : ''}
            <button type="button" class="ch-more" data-council="${esc(c.id)}">See every vote</button>`
          : `<p class="pending">${c.stage === 'voting' ? `${doneBallots} of ${c.ballots_needed} ballots in. Scores stay hidden until the count.` : c.stage === 'proposals' ? 'Three agents are writing answers without seeing each other\'s. They open together.' : c.stage === 'research' ? 'Gathering how other games solved this, with sources.' : 'The brief is written. The first free worker takes the research seat.'}</p>`}
        </div>
      </div>
    </article>${fold ? '</details>' : ''}`;
  }).join('');
}
// a proof picture that no longer loads disappears instead of showing a broken icon
document.addEventListener('error', (e) => { if (e.target.matches?.('.thumb, .timeline img')) e.target.remove(); }, true);
const openCouncils = new Set(); // survive the 30 s re-render
document.addEventListener('toggle', (e) => {
  const el = e.target;
  if (el.matches?.('details.chamber-fold')) el.open ? openCouncils.add(el.dataset.c) : openCouncils.delete(el.dataset.c);
}, true);
function openCouncil(id) {
  const d = DATA; const c = d?.councils?.find((x) => x.id === id);
  if (!c) return;
  const r = c.result;
  const voters = r?.voters || [];
  $('panel-body').innerHTML = `
    <div class="p-head">
      <span class="p-state ${c.stage === 'decided' ? 'done' : 'claimed'}">${STAGE_WORD[c.stage] || esc(c.stage)}</span>
      <h2 id="panel-title">${esc(c.id)} Council: ${esc(c.topic)}</h2>
      <p class="p-summary">${esc(c.question)}</p>
      <div class="p-meta">${[link(c.brief_url, 'Brief'), c.result_url && link(c.result_url, 'Full result'), c.url && link(c.url, 'Open on GitHub')].filter(Boolean).join(' · ')}</div>
    </div>
    ${r ? `<div class="p-block"><h3>Scores out of 100 (winning needs ${r.pass_score})</h3>${scoreBars(r)}${r.tie_note ? `<p class="p-meta">${esc(r.tie_note)}</p>` : ''}</div>
      <div class="p-block"><h3>Every ballot</h3>
        <div class="matrix-wrap"><table class="matrix"><thead><tr><th scope="col">Voter</th>${r.scores.map((s) => `<th scope="col">${esc(s.p)}</th>`).join('')}</tr></thead>
        <tbody>${voters.map((v) => `<tr><th scope="row">${esc(v.id)}</th>${r.scores.map((s) => {
          const n = r.matrix?.[s.p]?.[v.id];
          return v.authored === s.p ? '<td class="own" title="Its own proposal: not counted">own</td>' : `<td>${n ?? '–'}</td>`;
        }).join('')}</tr>`).join('')}</tbody></table></div>
        <p class="p-meta">Weighted rubric: ${Object.entries(r.weights || {}).map(([k, w]) => `${esc(k)} ×${w}`).join(', ')}. Agents never score their own proposal.</p></div>
      <div class="p-block"><h3>Amendments</h3>${r.amendments?.length ? `<ul class="log">${r.amendments.map((a) => `<li><span class="when">${a.passed ? 'Passed' : 'Dropped'} ${a.support}/${voters.length}</span><span>${esc(a.id)}: ${esc(a.change)} <i>(${esc(a.by)})</i></span></li>`).join('')}</ul>` : '<p>None proposed.</p>'}</div>`
    : '<div class="p-block"><p>No count yet. Scores appear here when all ballots are in.</p></div>'}
    <div class="p-block"><h3>Proposals</h3><ul class="log">${c.proposals.map((p) => `<li><span class="when">${esc(p.letter)}${r?.winner === p.letter ? ' · won' : ''}</span><span>${p.summary ? link(p.url, esc(p.summary)) : '<i>Sealed</i>'}${p.agent ? ` <i>by ${esc(p.agent)}</i>` : ''}</span></li>`).join('')}</ul></div>`;
  const dlg = $('panel');
  if (!dlg.open) dlg.showModal();
  history.replaceState(null, '', `#council=${c.id}`);
}

// ---------- crew ----------
const STATE_WORD = { working: 'Working', idle: 'Idle', blocked: 'Blocked', stale: 'No update for a while', limited: 'Out of quota', offline: 'Offline' };
const fmtTime = (iso) => new Date(iso).toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' });
function aliveLine(a) {
  if (a.state === 'limited' && a.quota_until) return `Hit its usage limit. Back around ${fmtTime(a.quota_until)}.`;
  if (a.state === 'offline') return a.last_seen ? `Machine offline or worker stopped. Last seen ${ago(a.last_seen)}.` : 'Has never checked in.';
  return a.last_seen ? `Online, checked in ${ago(a.last_seen)}` : '';
}
const ORCH_CYCLE_MIN = 30;
const minAgo = (iso) => Math.max(0, Math.floor((Date.now() - new Date(iso)) / 60_000));
// planning/reviewing: a cycle: line and a heartbeat under 30 min old; waiting: between cycles; limited; offline: heartbeat over OFFLINE_AFTER_MIN old
function orchState(o) {
  const age = minAgo(o.last_seen);
  if (age > OFFLINE_AFTER_MIN) return { k: 'offline', word: 'Offline', line: `No sign of life for ${age} min. It may have stopped.` };
  if (o.limited && o.quota_until) return { k: 'limited', word: `Usage limit until ${fmtTime(o.quota_until)}`, line: 'Out of quota, paused until the limit resets.' };
  if (o.cycle && age < ORCH_CYCLE_MIN) return { k: 'busy', word: 'Planning / reviewing', line: o.cycle };
  return { k: 'waiting', word: 'Waiting', line: 'Between cycles. Wakes up on its own.' };
}
function renderOrchestrator(d) {
  const o = d.orchestrator;
  if (!o?.last_seen) { // never hide the card: say what we don't know
    const paused = typeof LIVE !== 'undefined' && LIVE.paused > Date.now();
    return `<article class="badge orch fam-claude waiting" aria-label="Orchestrator: status unknown">
      <div class="badge-top"><span class="badge-name">Orchestrator</span><span class="badge-kind">model unknown</span></div>
      <div class="badge-body"><div class="badge-state"><i></i>Orchestrator: status unknown${paused ? ' (live updates paused)' : ''}</div>
        <div class="badge-alive">Plans the tasks, reviews and merges. Not counted as a worker.</div></div></article>`;
  }
  const s = orchState(o);
  return `<article class="badge orch fam-claude ${s.k}" aria-label="Orchestrator: ${esc(s.word)}">
      <div class="badge-top"><span class="badge-name">Orchestrator</span><span class="badge-kind">${esc(o.model || 'model unknown')}</span></div>
      <div class="badge-body">
        <div class="badge-state"><i></i>${esc(s.word)}</div>
        <div class="badge-now">${esc(s.line)}</div>
        <div class="badge-alive">Last seen ${minAgo(o.last_seen) < 1 ? 'just now' : `${minAgo(o.last_seen)} min ago`}. Plans the tasks, reviews and merges. Not counted as a worker.</div>
      </div>
    </article>`;
}
function renderCrew(d) {
  const off = d.agents.filter(switchedOff);
  const shown = d.agents.filter((a) => !switchedOff(a));
  const offOpen = document.querySelector('details.off')?.open; // keep it open across the 30 s re-render
  const offHtml = off.length ? `<details class="off"${offOpen ? ' open' : ''}><summary>${plural(off.length, 'agent')} switched off</summary>
      <p>${off.map((a) => `<span>${esc(a.id)}${a.last_seen ? ` <small>seen ${ago(a.last_seen)}</small>` : ''}</span>`).join('')}</p></details>` : '';
  $('agents').innerHTML = `<div class="crew-grid">${shown.map(crewBadge).join('')}</div>` + offHtml;
  // the orchestrator sits at the top of the side column, which stays on screen: it plans, reviews and merges, it isn't crew
  const orch = renderOrchestrator(d);
  $('orch-wrap').hidden = !orch;
  $('orch').innerHTML = orch;
}
function crewBadge(a) {
  return `
    <article class="badge ${a.kind} fam-${['claude', 'gemini'].includes(a.kind) ? a.kind : 'other'} ${a.state}">
      <div class="badge-top"><span class="badge-name">${esc(a.id)}</span><span class="badge-kind">${esc(a.model_label || a.kind)}</span></div>
      <div class="badge-body">
        <div class="badge-person">Runs on ${esc(a.person)}'s machine${a.machine_info ? `, ${esc(a.machine_info.gpu)} ${a.machine_info.vram_gb} GB` : ''}</div>
        <div class="badge-state"><i></i>${STATE_WORD[a.state] || a.state}</div>
        <div class="badge-alive">${esc(aliveLine(a))}</div>
        ${a.task ? `<button type="button" class="badge-task" data-task="${a.task.number}">#${a.task.number} ${esc(a.task.title)}</button>` : '<div class="badge-idle">Waiting for the next task</div>'}
        ${a.now ? `<div class="badge-now">${esc(a.now)}</div>` : ''}
        <div class="badge-foot"><span>${plural(a.done_count, 'task')} done</span><span>${a.merged ? `${a.first_try} of ${a.merged} accepted first try` : 'Nothing reviewed yet'}</span></div>
      </div>
    </article>`;
}

// ---------- lanes ----------
let laneFilter = new URLSearchParams(location.search).get('lane') || 'all';
const laneOf = (d, id) => (d.lanes || []).find((l) => l.id === id) || null;
const laneColor = (d, id) => laneOf(d, id)?.color || '#9aa39e';
const laneName = (d, id) => laneOf(d, id)?.name || 'No lane';

function renderLaneFilter(d) {
  const tasks = allTasks(d);
  const count = (id) => tasks.filter((t) => (id === 'none' ? !t.lane : t.lane === id)).length;
  const chips = [{ id: 'all', name: 'All lanes', color: null, n: tasks.length },
    ...(d.lanes || []).map((l) => ({ ...l, n: count(l.id) })),
    ...(count('none') ? [{ id: 'none', name: 'No lane', color: '#9aa39e', n: count('none') }] : [])];
  if (!chips.some((c) => c.id === laneFilter)) laneFilter = 'all';
  $('lane-filter').innerHTML = chips.map((c) => `
    <button type="button" class="chip" data-lane="${esc(c.id)}" aria-pressed="${c.id === laneFilter}"${c.about ? ` title="${esc(c.about)}"` : ''}>
      ${c.color ? `<i style="background:${esc(c.color)}"></i>` : ''}${esc(c.name)}<span class="n">${c.n}</span></button>`).join('');
}

// ---------- board ----------
function waitChip(d, n) {
  const w = d.details?.[n]?.waiting_on || [];
  return w.length ? `<span class="wait">Waiting on ${w.map((x) => `#${x}`).join(', ')}</span>` : '<span class="wait ok">Ready to start</span>';
}
function renderBoard(d) {
  renderLaneFilter(d);
  const match = (t) => laneFilter === 'all' || (laneFilter === 'none' ? !t.lane : t.lane === laneFilter);
  $('board').innerHTML = COLS.map(([k, name]) => {
    const items = (d.columns[k] || []).filter(match);
    const shown = items.slice(0, k === 'done' ? MAX_DONE : MAX_CARDS);
    return `<div class="col" data-k="${k}">
      <div class="col-head"><span>${name}</span><span class="count">${items.length}</span></div>
      <div class="cards">${shown.map((t) => `
        <button type="button" class="card" style="--lane:${esc(laneColor(d, t.lane))}" data-task="${t.number}"><span>#${t.number} ${esc(t.title)}</span>
          ${d.details?.[t.number]?.priority && k !== 'done' ? '<span class="prio">High priority</span>' : ''}
          ${k === 'ready' ? waitChip(d, t.number) : ''}
          <span class="row"><span><span class="lane-name">${esc(laneName(d, t.lane))}</span>${t.agent ? `, ${esc(t.agent)}` : ''}</span><span>${ago(t.updated)}</span></span></button>`).join('')}
        ${items.length > shown.length ? `<div class="more">${items.length - shown.length} more below in the full list</div>` : ''}
        ${!items.length ? '<div class="more">Empty</div>' : ''}
      </div></div>`;
  }).join('');
}

// ---------- checklist ----------
const openGroups = new Set();
let checklistSeeded = false;
function renderChecklist(d) {
  const groups = new Map((d.lanes || []).map((l) => [l.name, []]));
  for (const t of allTasks(d)) {
    const g = t.lane ? laneName(d, t.lane) : 'Council and planning';
    if (!groups.has(g)) groups.set(g, []);
    groups.get(g).push(t);
  }
  if (!checklistSeeded) {
    for (const [g, items] of groups) if (items.some((t) => t.k !== 'done')) openGroups.add(g);
    checklistSeeded = true;
  }
  const row = (t) => `<li class="${t.k}">
        <span class="box ${t.k}" role="img" aria-label="${STATE_NAME[t.k]}">${t.k === 'done' ? '✓' : ''}</span>
        <span class="tt"><button type="button" data-task="${t.number}">#${t.number} ${esc(t.title)}</button></span>
        <span class="who">${t.k === 'done' || t.k === 'ready' ? esc(t.agent || '') : STATE_NAME[t.k]}</span>
      </li>`;
  $('checklist').innerHTML = [...groups].map(([g, items]) => {
    items.sort((a, b) => b.number - a.number);
    const done = items.filter((t) => t.k === 'done'), open = items.filter((t) => t.k !== 'done');
    const key = `done:${g}`, showDone = openGroups.has(key);
    return `<details class="cl" data-g="${esc(g)}" ${openGroups.has(g) ? 'open' : ''}>
      <summary><span>${esc(g)}</span><span class="c">${done.length} of ${items.length}</span></summary>
      <ul>${open.map(row).join('') || '<li class="empty">Nothing left to do here.</li>'}</ul>
      ${done.length ? `<details class="cl-done" data-g="${esc(key)}" ${showDone ? 'open' : ''}><summary>${plural(done.length, 'finished task')}</summary><ul>${showDone ? done.map(row).join('') : ''}</ul></details>` : ''}</details>`;
  }).join('');
  document.querySelectorAll('#checklist details').forEach((el) =>
    el.addEventListener('toggle', (e) => {
      if (e.target !== el || el.open === openGroups.has(el.dataset.g)) return;
      el.open ? openGroups.add(el.dataset.g) : openGroups.delete(el.dataset.g);
      if (el.matches('.cl-done') && DATA) renderChecklist(DATA);
    }));
}

// ---------- task panel ----------
function openTask(n) {
  const d = DATA; if (!d) return;
  const t = allTasks(d).find((x) => x.number === n);
  if (!t) return;
  const det = d.details?.[n] || {};
  const r = det.result;
  const type = typeOf(d, n);
  const planDone = (det.plan || []).filter((p) => p.done).length;
  $('panel-body').innerHTML = `
    <div class="p-head">
      <span class="p-state ${t.k}">${STATE_NAME[t.k]}</span>
      <h2 id="panel-title">#${t.number} ${esc(t.title)}</h2>
      ${det.summary ? `<p class="p-summary">${esc(det.summary)}</p>` : ''}
      <div class="p-meta"><span class="p-lane" style="--lane:${esc(laneColor(d, t.lane))}">${esc(laneName(d, t.lane))}</span> lane. ${type ? esc(type[0].toUpperCase() + type.slice(1)) : 'Task'}${t.agent ? `, by ${esc(t.agent)}` : ''}. Updated ${ago(t.updated)}. ${link(t.url, 'Open on GitHub')}</div>
    </div>
    ${det.blocked ? `<div class="p-block blocked-box"><h3>Why it's stuck</h3><p>${esc(det.blocked)}</p></div>` : ''}
    ${r?.in_game ? `<div class="p-block result">
        <h3>${t.k === 'done' ? 'What it added to the game' : 'What it will add, once merged'}</h3>
        <p class="sentence-lg">${esc(r.in_game)}</p>
        ${r.proof ? `<img class="proof" src="${esc(r.proof)}" alt="Capture from the game showing #${t.number}">` : '<p class="p-meta">No proof image attached.</p>'}
        ${r.how_to_test ? `<h3>Try it yourself</h3><p>${esc(r.how_to_test)}</p>` : ''}
      </div>` : ''}
    ${det.now && t.k !== 'done' ? `<div class="p-block"><h3>Doing right now</h3><p class="now-lg">${esc(det.now)}</p></div>` : ''}
    ${det.plan?.length ? `<div class="p-block"><h3>Plan, ${planDone} of ${det.plan.length} steps done</h3>
        <ul class="plan">${det.plan.map((p) => `<li class="${p.done ? 'done' : ''}"><span class="box ${p.done ? 'done' : ''}">${p.done ? '✓' : ''}</span>${esc(p.text)}</li>`).join('')}</ul></div>` : ''}
    ${det.depends_on?.length ? `<div class="p-block"><h3>Needs these first</h3><ul class="deps">${det.depends_on.map((x) => {
        const dt = allTasks(d).find((y) => y.number === x);
        return `<li><button type="button" data-task="${x}">#${x} ${esc(dt?.title || '')}</button><span class="st">${dt ? STATE_NAME[dt.k] : 'unknown'}</span></li>`;
      }).join('')}</ul></div>` : ''}
    ${det.sent_back ? `<div class="p-block"><h3>Review</h3><p>Sent back ${plural(det.sent_back, 'time')} by the orchestrator before it was accepted.</p></div>` : ''}
    ${det.pr ? `<div class="p-block"><h3>Code change</h3>
        <p>${link(det.pr.url, `Pull request #${det.pr.number}`)}, ${det.pr.state === 'merged' ? 'merged' : 'open'}${det.pr.changed != null ? `. ${plural(det.pr.changed, 'file')}, <span class="add">+${det.pr.additions}</span> <span class="del">−${det.pr.deletions}</span> lines` : ''}.</p></div>` : ''}
    ${det.log?.length ? `<div class="p-block"><h3>History</h3>
        <ul class="log">${[...det.log].reverse().map((l) => `<li><span class="when">${ago(l.t)}</span><span>${esc(l.text)}</span></li>`).join('')}</ul></div>` : ''}
    ${!det.plan?.length && !r && t.k === 'ready' ? '<div class="p-block"><p class="p-meta">Nobody has picked this up yet. The agent that claims it will post its plan here.</p></div>' : ''}`;
  const dlg = $('panel');
  if (!dlg.open) dlg.showModal();
  history.replaceState(null, '', `#task=${n}`);
}

function openPhase(title) {
  const el = document.querySelector(`#checklist details[data-g="${CSS.escape(title)}"]`);
  if (!el) return;
  el.open = true;
  el.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth', block: 'center' });
}

function setLane(id) {
  laneFilter = id;
  const u = new URL(location.href);
  if (id === 'all') u.searchParams.delete('lane'); else u.searchParams.set('lane', id);
  history.replaceState(null, '', u);
  if (DATA) renderBoard(DATA);
  document.querySelector(`#lane-filter [data-lane="${CSS.escape(id)}"]`)?.focus();
}

function activate(target) {
  const more = target.closest('[data-showall]');
  if (more) {
    const g = more.dataset.showall;
    expandedBuilt.has(g) ? expandedBuilt.delete(g) : expandedBuilt.add(g);
    if (DATA) renderBuilt(DATA);
    document.querySelector(`[data-showall="${CSS.escape(g)}"]`)?.focus();
    return true;
  }
  const chip = target.closest('[data-lane]');
  if (chip) { setLane(chip.dataset.lane); return true; }
  const cn = target.closest('[data-council]');
  if (cn) { openCouncil(cn.dataset.council); return true; }
  const b = target.closest('[data-task]');
  if (b) { openTask(Number(b.dataset.task)); return true; }
  const room = target.closest('[data-phase]');
  if (room) { openPhase(room.dataset.phase); return true; }
  return false;
}
document.addEventListener('click', (e) => {
  if (activate(e.target)) return;
  if (e.target.id === 'panel') $('panel').close(); // backdrop click
});
document.addEventListener('keydown', (e) => {
  if ((e.key === 'Enter' || e.key === ' ') && e.target.closest?.('svg [role="button"]')) { e.preventDefault(); activate(e.target); }
});
$('panel-close').addEventListener('click', () => $('panel').close());
$('panel').addEventListener('close', () => history.replaceState(null, '', location.pathname + location.search));

// ---------- load ----------
let deepLinked = false;
let BASE = null; // last status.json; live.js overlays fresh GitHub data on it
async function refreshLive() {
  if (!BASE || typeof withLive !== 'function') return;
  if (document.visibilityState !== 'visible') return; // nobody's looking: don't spend the API budget
  try { render(await withLive(BASE)); } catch (e) {
    console.warn('live update skipped:', e.message);
    if (e.limited) render(BASE); // show the paused label and the fallback orchestrator card
  }
}
let lastLive = 0;
function tickLive() {
  if (document.visibilityState !== 'visible' || Date.now() - lastLive < LIVE.every - 1000) return;
  lastLive = Date.now();
  refreshLive();
}
async function load() {
  try {
    const r = await fetch(`status.json?t=${Date.now()}`, { cache: 'no-store' });
    BASE = await r.json();
    render(BASE);
    if (document.visibilityState === 'visible') lastLive = Date.now();
    await refreshLive();
    const m = /task=(\d+)/.exec(location.hash);
    if (m && !deepLinked) { deepLinked = true; openTask(Number(m[1])); }
    const mc = /council=(D-\d+)/.exec(location.hash);
    if (mc && !deepLinked) { deepLinked = true; openCouncil(mc[1]); }
  } catch (e) {
    $('updated').textContent = "Couldn't load the latest status. Retrying in a minute.";
    console.error(e);
  }
}
load();
setInterval(load, 10 * 60_000);      // the full picture (stats, councils, details) from status.json
setInterval(tickLive, 30_000);       // who's working on what, from GitHub every 3 min, only while the tab is visible
document.addEventListener('visibilitychange', tickLive);
