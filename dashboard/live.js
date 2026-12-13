// Live layer: between status.json rebuilds (a workflow, plus up to 10 min of GitHub Pages caching), the page asks
// GitHub's public API every 3 min (only while the tab is visible) for the issues and the heartbeat comments and recomputes the board columns and each
// worker's state with the same rules as scripts/build-status.mjs. Conditional requests (ETag) that come back
// "304 Not Modified" don't count against the 60-per-hour anonymous limit; when the limit runs low it backs off and
// the page simply shows status.json. Workers that send heartbeats but aren't in the roster yet still appear.
const LIVE = { etags: {}, bodies: {}, every: 180_000, until: 0, paused: 0, at: null, requests: 0, hb: null };
const OFFLINE_AFTER_MIN = 20, STALE_MIN = 90;

async function ghGet(path) {
  const url = `https://api.github.com/repos/${LIVE.repo}${path}`;
  const headers = { Accept: 'application/vnd.github+json' };
  if (LIVE.etags[url]) headers['If-None-Match'] = LIVE.etags[url];
  LIVE.requests++;
  const r = await fetch(url, { headers, cache: 'no-cache' }); // no-cache revalidates, so our If-None-Match gets its 304
  const left = Number(r.headers.get('x-ratelimit-remaining'));
  if (r.status === 304) return LIVE.bodies[url];
  if ((r.status === 403 || r.status === 429) && left === 0) { // rate-limited: stop until the reset and say so
    LIVE.paused = Number(r.headers.get('x-ratelimit-reset')) * 1000 || Date.now() + 3_600_000;
    throw Object.assign(new Error('GitHub rate limit'), { limited: true });
  }
  if (!r.ok) throw Object.assign(new Error(`GitHub ${r.status}`), { reset: Number(r.headers.get('x-ratelimit-reset')) * 1000 });
  if (Number.isFinite(left) && left < 8) LIVE.until = Number(r.headers.get('x-ratelimit-reset')) * 1000; // save the rest for later
  LIVE.etags[url] = r.headers.get('etag');
  return (LIVE.bodies[url] = await r.json());
}

const lbl = (i) => (i.labels || []).map((l) => (typeof l === 'string' ? l : l.name));
const pickL = (i, p) => lbl(i).find((l) => l.startsWith(p))?.slice(p.length);
const KIND = (model) => (/claude|opus|sonnet|haiku/i.test(model || '') ? 'claude' : /gemini|neon|hydrogen|carbon/i.test(model || '') ? 'gemini' : 'other');

// returns a copy of the status.json data with the live parts replaced; the input is never modified
async function withLive(base) {
  if (!base || base.demo || !base.repo || Date.now() < LIVE.until || Date.now() < LIVE.paused) return base;
  LIVE.repo = base.repo;
  const all = (await ghGet('/issues?state=all&per_page=100&sort=updated&direction=desc')) || [];
  const issues = all.filter((i) => !i.pull_request);
  const hbIssue = issues.find((i) => i.state === 'open' && lbl(i).includes('swarm:heartbeat'));
  // heartbeat comments: refetched when the heartbeat issue changed, plus every ~6 min because editing a comment
  // doesn't always bump the issue's updated_at
  let comments = [];
  if (hbIssue) {
    const hb = LIVE.hb;
    if (hb && hb.number === hbIssue.number && hb.updated === hbIssue.updated_at && Date.now() - hb.at < 360_000) comments = hb.comments;
    else {
      comments = (await ghGet(`/issues/${hbIssue.number}/comments?per_page=100`)) || [];
      LIVE.hb = { number: hbIssue.number, updated: hbIssue.updated_at, at: Date.now(), comments };
    }
  }
  const d = structuredClone(base);
  const tasks = issues.filter((i) => !lbl(i).some((l) => l.startsWith('swarm:')));

  // board columns: live state for the 100 most recently updated issues, older finished ones kept from status.json
  const seen = new Set(tasks.map((i) => i.number));
  const columns = { ready: [], claimed: [], review: [], blocked: [], done: [] };
  for (const i of tasks) {
    const col = i.state === 'closed' ? 'done' : pickL(i, 'status:') || 'ready';
    (columns[col] || columns.ready).push({ number: i.number, title: i.title, url: i.html_url, agent: pickL(i, 'agent:') || null,
      milestone: i.milestone?.title || null, lane: pickL(i, 'lane:') || null, updated: i.closed_at || i.updated_at });
  }
  for (const [col, list] of Object.entries(base.columns || {})) for (const t of list) if (!seen.has(t.number) && columns[col]) columns[col].push(t);
  columns.done.sort((a, b) => b.updated.localeCompare(a.updated));
  d.columns = columns;

  // heartbeats: one comment per worker (<!-- swarm:heartbeat id=... -->), its edit time is the last sign of life
  const beats = {};
  let orch = null;
  for (const c of comments) {
    const id = /<!-- swarm:heartbeat id=([\w-]+) -->/.exec(c.body || '')?.[1];
    if (!id) continue;
    if (id === 'orchestrator') { // not a worker: shown on its own card, never counted as an agent
      // each orchestrator restart may post a fresh comment: the most recently edited one is the live one
      if (orch && orch.last_seen >= c.updated_at) continue;
      const q = /quota:\s*limited until\s*(\S+)/i.exec(c.body)?.[1] || null;
      orch = { last_seen: c.updated_at, model: /^model:\s*(.+)$/m.exec(c.body)?.[1]?.trim() || null,
        train: (() => { try { return JSON.parse(/^train: (\{.*\})\s*$/m.exec(c.body)[1]); } catch { return null; } })(),
        cycle: /^cycle:\s*(.+)$/m.exec(c.body)?.[1]?.trim() || null,
        limited: Boolean(q && new Date(q) > Date.now()), quota_until: q };
      continue;
    }
    const until = /quota:\s*limited until\s*(\S+)/i.exec(c.body)?.[1] || null;
    beats[id] = { last_seen: c.updated_at, model: /^model:\s*(.+)$/m.exec(c.body)?.[1]?.trim() || null,
      limited: Boolean(until && new Date(until) > Date.now()), quota_until: until };
  }
  if (orch) d.orchestrator = orch;
  if (orch?.train) d.train = { ...orch.train, seen: orch.last_seen };
  // pull requests: the 100 most recently updated issues include them
  const pulls = new Map((base.open_prs || []).map((p) => [p.number, p]));
  d.pr_titles = { ...(base.pr_titles || {}) };
  for (const p of all.filter((i) => i.pull_request)) {
    const title = p.title.replace(/^#\d+\s*/, '');
    d.pr_titles[p.number] = title;
    if (p.state !== 'open') { pulls.delete(p.number); continue; }
    const task = Number(/(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\s+#(\d+)/i.exec(p.body || '')?.[1]) || null;
    pulls.set(p.number, { number: p.number, title, url: p.html_url, task, labels: lbl(p).filter((l) => /^(guard|needs)/.test(l)) });
  }
  d.open_prs = [...pulls.values()];
  const agents = [...(d.agents || [])];
  for (const [id, b] of Object.entries(beats)) {
    if (!agents.some((a) => a.id === id)) agents.push({ id, person: id.split('-')[0].toUpperCase(), kind: KIND(b.model), model_label: b.model, merged: 0, first_try: 0, done_count: 0, unlisted: true });
  }
  d.agents = agents.map((a) => {
    const mine = tasks.filter((i) => pickL(i, 'agent:') === a.id);
    const open = mine.find((i) => i.state === 'open' && ['claimed', 'blocked'].includes(pickL(i, 'status:')));
    let state = 'idle';
    if (open) state = pickL(open, 'status:') === 'blocked' ? 'blocked' : Date.now() - new Date(open.updated_at) > STALE_MIN * 60_000 ? 'stale' : 'working';
    const hb = beats[a.id];
    if (!hb || Date.now() - new Date(hb.last_seen) > OFFLINE_AFTER_MIN * 60_000) state = 'offline';
    else if (hb.limited) state = 'limited';
    return { ...a, state, last_seen: hb?.last_seen || a.last_seen || null, quota_until: hb?.limited ? hb.quota_until : null,
      model_label: hb?.model || a.model_label,
      task: open ? { number: open.number, title: open.title, url: open.html_url, since: open.updated_at } : null,
      now: open ? (d.details?.[open.number]?.blocked || d.details?.[open.number]?.now || null) : null,
      done_count: Math.max(a.done_count || 0, mine.filter((i) => i.state === 'closed').length) };
  });
  LIVE.at = new Date().toISOString();
  d.live_at = LIVE.at;
  return d;
}
