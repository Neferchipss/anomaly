#!/usr/bin/env node
// Builds dashboard/status.json from the GitHub blackboard.
//
// Blackboard conventions (labels on issues):
//   status:ready | status:claimed | status:review | status:blocked   (closed issue = done)
//   agent:<worker-id>        which worker holds it (see swarm/agents.json)
//   needs:nefer              surfaces in "Waiting on you"
//   type:feature|fix|art|audio|tech
// Milestones = GitHub milestones (creation order = phase order).
// Worker status comment on the issue (edited in place, see swarm/PROTOCOL.md):
//   <!-- swarm:status -->  with **Plan** checklist, **Now:** line, **Blocked:** line, **Log** list
// PRs link to issues with "Closes #N" and fill .github/pull_request_template.md
//   (### In the game / ### Type / ### Proof / ### How to test).
// Task dependencies: a line "Depends on #9, #12" in the issue body.
// Heartbeats: one open issue labeled swarm:heartbeat; each worker edits its own comment:
//   <!-- swarm:heartbeat id=<worker-id> -->  plus a line "quota: ok" or "quota: limited until <ISO time>"
// Build health: latest run of .github/workflows/game-build.yml on main; its web export is served at play/.
// Quality: "changes requested" reviews on a task's PR count as a send-back.
//
// Usage:
//   GITHUB_TOKEN=... GITHUB_REPOSITORY=owner/repo node scripts/build-status.mjs
//   node scripts/build-status.mjs --demo        (fake data, timestamps relative to now)
//   node scripts/build-status.mjs --councils    (print what it reads from design/decisions/, no GitHub)
import { readFileSync, writeFileSync, existsSync, readdirSync, mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { councilSeats, modelLabel, modelFromLabel, modelFromId, tiersOf } from './roster.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const roster = JSON.parse(readFileSync(join(root, 'swarm/agents.json'), 'utf8'));
const jam = JSON.parse(readFileSync(join(root, 'swarm/jam.json'), 'utf8'));
const game = JSON.parse(readFileSync(join(root, 'swarm/game.json'), 'utf8'));
const lanes = JSON.parse(readFileSync(join(root, 'swarm/lanes.json'), 'utf8')).lanes
  .map(({ id, name, about, color }) => ({ id, name, about, color }));
const OFFLINE_AFTER_MIN = roster.offline_after_minutes || 20;
for (const w of roster.workers) {
  const m = roster.machines?.[w.machine];
  if (m) w.machine_info = { gpu: m.gpu, vram_gb: m.vram_gb };
  w.model_label = modelLabel(w.model);
}
const OUT = process.env.STATUS_OUT || join(root, 'dashboard/status.json');

const write = (data) => {
  writeFileSync(OUT, JSON.stringify(data)); // not indented: the page downloads this file every 10 min
  console.log(`wrote ${OUT}`);
};

// ---------- live mode ----------
async function gh(path, { onePage = false } = {}) {
  const out = [];
  let url = `https://api.github.com/repos/${process.env.GITHUB_REPOSITORY}${path}`;
  while (url) {
    const r = await fetch(url, {
      headers: {
        Authorization: `Bearer ${process.env.GITHUB_TOKEN}`,
        Accept: 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
      },
    });
    if (!r.ok) throw new Error(`${r.status} ${url}: ${await r.text()}`);
    const page = await r.json();
    out.push(...(Array.isArray(page) ? page : [page]));
    url = onePage ? null : /<([^>]+)>;\s*rel="next"/.exec(r.headers.get('link') || '')?.[1];
  }
  return out;
}

// ---------- raw data cache ----------
// One full read of the blackboard was about 3,000 requests (264 pages of events, 59 of comments, two per pull request, one per build) and
// the workflow's token gets 1,000 an hour, so the board kept failing to publish (2026-12-13). The raw rows are kept in
// STATUS_CACHE (the workflow saves it between runs) and each run asks only for what changed since the last one.
const CACHE = process.env.STATUS_CACHE || join(root, '.swarm/status-cache.json');
const CACHE_V = 1;
async function gql(query, variables) {
  const r = await fetch('https://api.github.com/graphql', {
    method: 'POST', headers: { Authorization: `Bearer ${process.env.GITHUB_TOKEN}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ query, variables }),
  });
  const j = await r.json();
  if (!r.ok || j.errors) throw new Error(`GraphQL ${r.status}: ${JSON.stringify(j.errors || j).slice(0, 400)}`);
  return j.data;
}
const slimIssue = (i) => ({
  number: i.number, title: i.title, html_url: i.html_url, state: i.state, labels: i.labels.map((l) => l.name), body: i.body || '',
  created_at: i.created_at, updated_at: i.updated_at, closed_at: i.closed_at, milestone: i.milestone ? { title: i.milestone.title } : null,
  pull_request: i.pull_request ? { merged_at: i.pull_request.merged_at || null } : undefined,
});
const KEEP_EVENT = (e) => e.event === 'merged' || e.event === 'closed' || (e.event === 'labeled' && /^status:(claimed|review|blocked)$/.test(e.label?.name || ''));
async function readBoard() {
  let c = { v: CACHE_V, repo: process.env.GITHUB_REPOSITORY, since: null, issues: {}, comments: {}, events: [], last_event: 0, pulls: {} };
  try {
    const old = JSON.parse(readFileSync(CACHE, 'utf8'));
    if (old.v === CACHE_V && old.repo === c.repo) c = old;
  } catch { /* first run: read everything */ }
  const startedAt = new Date(Date.now() - 2 * 60_000).toISOString(); // two minutes of overlap
  const since = c.since ? `&since=${c.since}` : '';
  const [issues, comments] = await Promise.all([
    gh(`/issues?state=all&per_page=100&sort=updated&direction=asc${since}`),
    gh(`/issues/comments?per_page=100&sort=updated&direction=asc${since}`),
  ]);
  for (const i of issues) c.issues[i.number] = slimIssue(i);
  for (const m of comments) {
    if (!m.body?.includes('<!-- swarm:') && !SENT_BACK.test(m.body || '')) continue; // only the comments the board reads
    c.comments[m.id] = { id: m.id, issue_url: m.issue_url, body: m.body, created_at: m.created_at, updated_at: m.updated_at };
  }
  // events come newest first: stop at the first one already stored
  const fresh = [];
  let newest = c.last_event;
  for (let page = 1; ; page++) {
    const rows = await gh(`/issues/events?per_page=100&page=${page}`, { onePage: true });
    const unseen = rows.filter((e) => e.id > c.last_event);
    for (const e of unseen) {
      newest = Math.max(newest, e.id);
      if (KEEP_EVENT(e) && e.issue) fresh.push({ id: e.id, event: e.event, created_at: e.created_at, label: e.label ? { name: e.label.name } : undefined, n: e.issue.number });
    }
    if (rows.length < 100 || unseen.length < rows.length) break;
  }
  const have = new Set(c.events.map((e) => e.id)); // rows shift between pages while new events arrive
  for (const e of fresh) if (!have.has(e.id)) { have.add(e.id); c.events.push(e); }
  c.last_event = newest;
  // pull requests with their size and reviews, 100 per request instead of two requests each
  for (let after = null; ;) {
    const d = await gql(`query($owner:String!,$name:String!,$after:String){repository(owner:$owner,name:$name){pullRequests(first:100,after:$after,orderBy:{field:UPDATED_AT,direction:DESC}){
      pageInfo{hasNextPage endCursor} nodes{number updatedAt additions deletions changedFiles}}}}`,
    { owner: c.repo.split('/')[0], name: c.repo.split('/')[1], after });
    const p = d.repository.pullRequests;
    for (const n of p.nodes) {
      c.pulls[n.number] = { changed: n.changedFiles, additions: n.additions, deletions: n.deletions };
    }
    if (!p.pageInfo.hasNextPage || (c.since && p.nodes.at(-1).updatedAt < c.since)) break;
    after = p.pageInfo.endCursor;
  }
  c.since = startedAt;
  mkdirSync(dirname(CACHE), { recursive: true });
  writeFileSync(CACHE, JSON.stringify(c));
  const back = {};
  for (const m of Object.values(c.comments)) {
    const tag = SENT_BACK.exec(m.body)?.[1]?.toLowerCase();
    if (tag != null) (back[m.issue_url.split('/').pop()] ||= []).push(SENDBACK_TAGS.includes(TAG_ALIAS[tag] || tag) ? TAG_ALIAS[tag] || tag : 'other');
  }
  const byNew = (a, b) => b.updated_at.localeCompare(a.updated_at);
  return {
    pulls: c.pulls, back,
    issuesAll: Object.values(c.issues).sort((a, b) => b.number - a.number),
    comments: Object.values(c.comments).sort(byNew),
    events: c.events.map((e) => ({ ...e, issue: c.issues[e.n] })).filter((e) => e.issue),
  };
}

// ---------- what the game holds now, counted from the files on main ----------
function countContent() {
  const files = [];
  const walk = (dir) => {
    for (const f of readdirSync(dir, { withFileTypes: true })) {
      if (f.name === '.godot' || f.name === 'addons') continue;
      const p = `${dir}/${f.name}`;
      if (f.isDirectory()) walk(p); else files.push(p);
    }
  };
  try { walk(join(root, 'game')); } catch { return null; }
  const rel = files.map((f) => f.slice(root.length + 1).replace(/\\/g, '/'));
  const read = (p) => { try { return readFileSync(join(root, p), 'utf8'); } catch { return ''; } };
  const tests = rel.filter((f) => /^game\/tests\/test_.*\.gd$/.test(f));
  const ENEMIES = ['jackal_claw', 'jackal_pouncer', 'scrap_kite', 'brute', 'herald'];
  return {
    tests: tests.reduce((n, f) => n + (read(f).match(/^func test_/gm) || []).length, 0),
    scripts: rel.filter((f) => f.endsWith('.gd') && !f.startsWith('game/tests/')).length,
    models: rel.filter((f) => f.endsWith('.glb')).length,
    sounds: rel.filter((f) => /\.(wav|ogg|mp3)$/.test(f)).length,
    skills: (read('game/core/skill_tree.gd').match(/"id":/g) || []).length,
    remnants: (read('game/pickups/remnant/remnant_catalog.gd').match(/"mesh_id":/g) || []).length,
    enemies: ENEMIES.filter((e) => rel.some((f) => f.startsWith(`game/enemies/${e}/`))).length,
    animated: ENEMIES.filter((e) => rel.includes(`game/art/enemies/${e}/${e}_rigged_runtime.glb`)).length,
  };
}

// ---------- merge train: the orchestrator writes a "train: {json}" line in its heartbeat comment ----------
function readTrain(comments) {
  const c = comments.find((x) => x.body.startsWith('<!-- swarm:heartbeat id=orchestrator -->') && /^train: \{/m.test(x.body));
  try { return c ? { ...JSON.parse(/^train: (\{.*\})\s*$/m.exec(c.body)[1]), seen: c.updated_at } : null; } catch { return null; }
}

const labels = (i) => i.labels.map((l) => (typeof l === 'string' ? l : l.name));
const pick = (i, prefix) => labels(i).find((l) => l.startsWith(prefix))?.slice(prefix.length);

// --- parsers for the worker status comment and the PR template ---
function parseStatus(body = '') {
  const plan = [...body.matchAll(/^\s*[-*] \[( |x|X)\] (.+)$/gm)].map((m) => ({ done: m[1] !== ' ', text: m[2].trim() }));
  const now = /\*\*Now:\*\*\s*(.+)/.exec(body)?.[1]?.trim() || null;
  const blocked = /\*\*Blocked:\*\*\s*(.+)/.exec(body)?.[1]?.trim() || null;
  const logPart = body.split(/\*\*Log\*\*/)[1] || '';
  const log = [...logPart.matchAll(/^\s*[-*] (\d{4}-\d\d-\d\dT[\d:]+Z?)\s+(.+)$/gm)].map((m) => ({ t: m[1], text: m[2].trim() }));
  return { plan, now, blocked, log };
}
function section(body, name) {
  const m = new RegExp(`###\\s*${name}[ \\t]*\\n([\\s\\S]*?)(?=\\n###|$)`, 'i').exec((body || '').replace(/\r\n/g, '\n'));
  return m ? m[1].replace(/<!--[\s\S]*?-->/g, '').trim() : '';
}
function parsePR(body = '') {
  const proofRaw = section(body, 'Proof');
  return {
    in_game: section(body, 'In the game') || null,
    type: (section(body, 'Type').match(/feature|fix|art|audio|tech/i)?.[0] || '').toLowerCase() || null,
    proof: /!\[[^\]]*\]\(([^)\s]+)\)/.exec(proofRaw)?.[1] || /<img[^>]+src="([^"]+)"/.exec(proofRaw)?.[1] || null,
    how_to_test: section(body, 'How to test') || null,
  };
}

// --- growth (swarm/GROWTH.md): what the swarm learns from its own results ---
const SENDBACK_TAGS = ['proof', 'done-when', 'rules', 'scope', 'visual', 'reference', 'standard', 'quality-gate', 'broken', 'tests-weakened', 'conflict', 'integration'];
const SENT_BACK = /^\W*Request changes\W*(?:reason\W+)?([\w-]*)/i; // reviews are comments: one GitHub account can't request changes on its own pull request
const TAG_ALIAS = { tests: 'broken', 'tests-red': 'broken', regression: 'broken', 'no-proof': 'proof', 'missing-proof': 'proof', 'out-of-lane': 'scope', 'not-wired': 'integration', 'missing-in-the-game': 'integration', colours: 'visual', 'reserved-colour': 'visual', 'done-when-missing': 'done-when', 'test-steps-around': 'tests-weakened' };
const med = (a) => { if (!a.length) return null; const s = [...a].sort((x, y) => x - y), m = s.length >> 1; return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2; };
const pctl = (a, p) => { if (!a.length) return null; const s = [...a].sort((x, y) => x - y); return s[Math.min(s.length - 1, Math.floor(p * s.length))]; };
const isoWeek = (t) => {
  const d = new Date(t); d.setUTCHours(0, 0, 0, 0); d.setUTCDate(d.getUTCDate() + 3 - ((d.getUTCDay() + 6) % 7));
  const w1 = new Date(Date.UTC(d.getUTCFullYear(), 0, 4));
  return `${d.getUTCFullYear()}-W${String(1 + Math.round(((d - w1) / 86_400_000 - 3 + ((w1.getUTCDay() + 6) % 7)) / 7)).padStart(2, '0')}`;
};
// tasks: [{ number, title, lane, type, agent, state ('done'|...), labels, d (details) }]
function computeLearning(tasks, workers) {
  const minutesOf = (t) => {
    const m = (t.d.metrics || []).reduce((a, x) => a + (x.minutes || 0), 0);
    if (m) return m;
    const c = t.d.times?.claimed, r = t.d.times?.review;
    return c && r ? (new Date(r) - new Date(c)) / 60_000 : null;
  };
  const finished = tasks.filter((t) => t.state === 'done' && (t.d.pr?.state === 'merged' || t.d.outcome === 'infeasible'))
    .map((t) => ({ ...t, minutes: minutesOf(t), firstTry: !t.d.sent_back, when: t.d.times?.done || t.d.times?.review }));

  // trend: one point per day for the first three weeks, then per week
  const weeks = {}, firstDay = Math.min(...finished.filter((t) => t.when).map((t) => new Date(t.when).getTime()));
  const daily = Date.now() - firstDay < 21 * 86_400_000;
  for (const t of finished) if (t.when) (weeks[daily ? new Date(t.when).toISOString().slice(0, 10) : isoWeek(t.when)] ||= []).push(t);
  const weekly = Object.entries(weeks).sort(([a], [b]) => a.localeCompare(b)).map(([week, ts]) => ({
    week, finished: ts.length,
    first_try_rate: Math.round((ts.filter((t) => t.firstTry).length / ts.length) * 100) / 100,
    median_minutes: Math.round(med(ts.map((t) => t.minutes).filter((v) => v != null)) ?? 0) || null,
  }));

  // estimates per lane × type, and per lane
  const groupStats = (keyFn) => {
    const g = {};
    for (const t of finished) if (t.minutes != null) (g[keyFn(t)] ||= []).push(t.minutes);
    return Object.fromEntries(Object.entries(g).map(([k, v]) => [k, { median: Math.round(med(v)), p80: Math.round(pctl(v, 0.8)), n: v.length }]));
  };
  const estimates = groupStats((t) => `${t.lane || 'none'}|${t.type || 'any'}`);
  const byLane = groupStats((t) => t.lane || 'none');

  // routing: worker × lane score over its last 15 finished tasks there (GROWTH 4)
  const routing = {}, prefer = {};
  for (const w of workers) {
    routing[w.id] = {};
    for (const lane of new Set(finished.map((t) => t.lane).filter(Boolean))) {
      const mine = finished.filter((t) => t.agent === w.id && t.lane === lane).sort((a, b) => (b.when || '').localeCompare(a.when || '')).slice(0, 15);
      if (!mine.length) continue;
      const ftr = mine.filter((t) => t.firstTry).length / mine.length;
      const myMed = med(mine.map((t) => t.minutes).filter((v) => v != null));
      const laneMed = byLane[lane]?.median;
      const raw = ftr * (myMed && laneMed ? laneMed / myMed : 1);
      const k = Math.min(1, mine.length / 5); // shrink toward 1.0 below 5 tasks
      routing[w.id][lane] = { score: Math.round((1 + k * (raw - 1)) * 100) / 100, n: mine.length, first_try: Math.round(ftr * 100) / 100, median_minutes: myMed ? Math.round(myMed) : null };
    }
    const r = routing[w.id];
    let list = [...(w.prefer_lanes || [])];
    for (const [lane, s] of Object.entries(r)) {
      if (s.score >= 1.2 && !list.includes(lane)) list.push(lane);
      if (s.score <= 0.6 && s.n >= 5) list = list.filter((l) => l !== lane);
    }
    prefer[w.id] = list.sort((a, b) => (r[b]?.score ?? 1) - (r[a]?.score ?? 1));
  }

  const reasons = Object.fromEntries(SENDBACK_TAGS.map((tag) => [tag, 0]));
  for (const t of tasks) for (const r of t.d.sendback_reasons || []) reasons[r] = (reasons[r] || 0) + 1;
  const tools = tasks.filter((t) => t.type === 'tool').map((t) => ({ number: t.number, title: t.title, done: t.state === 'done', url: t.url || null }));
  const dayAgo = Date.now() - 86_400_000;
  const claimed24 = tasks.filter((t) => t.d.times?.claimed && new Date(t.d.times.claimed) > dayAgo);
  const growth24 = claimed24.filter((t) => t.type === 'tool' || (t.labels || []).some((l) => l === 'rule-trial' || l === 'source:retro'));
  return {
    weekly, estimates, by_lane: byLane, routing, prefer, reasons, tools,
    infeasible: finished.filter((t) => t.d.outcome === 'infeasible').length,
    growth_share_24h: claimed24.length ? Math.round((growth24.length / claimed24.length) * 100) / 100 : 0,
  };
}

// --- council decisions (swarm/COUNCIL.md): design/decisions/D-*/ folders + type:council issues ---
const STEP_LABELS = [['brief', 'Brief'], ['research', 'Research'], ['proposals', 'Proposals'], ['vote', 'Vote'], ['decided', 'Decided']];
function councilSteps(c) {
  const done = {
    brief: true,
    research: c.research?.state === 'done',
    proposals: c.proposals.length >= 3 && c.proposals.every((p) => p.state === 'done'),
    vote: Boolean(c.result) || (c.ballots.filter((b) => b.state === 'done').length >= c.ballots_needed),
    decided: c.result?.outcome === 'winner',
  };
  let activeSet = false;
  return STEP_LABELS.map(([key, label]) => {
    let state = done[key] ? 'done' : activeSet ? 'waiting' : 'active';
    if (state === 'active') activeSet = true;
    if (key === 'decided' && c.result && c.result.outcome !== 'winner') state = 'failed';
    return { key, label, state };
  });
}
function councilStage(c, steps) {
  if (c.result?.outcome === 'winner') return 'decided';
  if (c.result) return c.round >= 2 ? 'escalated' : 'no-winner';
  const a = steps.find((s) => s.state === 'active')?.key;
  if (a === 'research' && !c.research) return 'brief'; // nobody has picked it up yet
  return { research: 'research', proposals: 'proposals', vote: 'voting' }[a] || 'brief';
}
function readCouncils({ issues = [], decisions = [], repo = null, liveModels = {} }) {
  const base = join(root, 'design/decisions');
  if (!existsSync(base)) return [];
  const blob = (p) => (repo ? `https://github.com/${repo}/blob/main/${p}` : null);
  const taskState = (i) => (i.state === 'closed' ? 'done' : pick(i, 'status:') || 'ready');
  const out = [];
  for (const folder of readdirSync(base).filter((f) => /^D-\d+/.test(f)).sort()) {
    const dir = join(base, folder), id = /^D-\d+/.exec(folder)[0];
    const brief = existsSync(join(dir, 'brief.md')) ? readFileSync(join(dir, 'brief.md'), 'utf8').replace(/\r\n/g, '\n') : '';
    const topic = /^#\s*D-\d+\s*Brief:\s*(.+)$/m.exec(brief)?.[1]?.trim() || folder.replace(/^D-\d+-?/, '').replace(/-/g, ' ');
    const question = (/## The question\n+([\s\S]*?)(?:\n\n|\n##|$)/.exec(brief)?.[1]?.trim() || '').replace(/\*\*|__|`/g, '');
    const round = Number(/^Round:\s*(\d+)/m.exec(brief)?.[1] || 1);
    const mine = issues.filter((i) => (labels(i).includes('type:council') || labels(i).includes('type:research')) && i.title.startsWith(`${id} `));
    const asTask = (i) => (i ? { number: i.number, url: i.html_url, agent: pick(i, 'agent:') || null, state: taskState(i) } : null);
    const tracking = mine.find((i) => /^D-\d+ Council:/.test(i.title));
    const resIssue = mine.find((i) => /^D-\d+ Research:/.test(i.title));
    const research = existsSync(join(dir, 'research.md'))
      ? { ...(asTask(resIssue) || {}), state: 'done' } : asTask(resIssue);
    const propDir = join(dir, 'proposals');
    const files = existsSync(propDir) ? readdirSync(propDir).filter((f) => /^[A-Z]\.md$/.test(f)) : [];
    const letters = [...new Set([...files.map((f) => f[0]), ...mine.map((i) => /^D-\d+ Proposal ([A-Z]):/.exec(i.title)?.[1]).filter(Boolean)])].sort();
    const proposals = letters.map((L) => {
      const f = join(propDir, `${L}.md`);
      const summary = existsSync(f) ? /^#\s*Proposal [A-Z]:\s*(.+)$/m.exec(readFileSync(f, 'utf8'))?.[1]?.trim() || null : null;
      const t = asTask(mine.find((i) => i.title.startsWith(`${id} Proposal ${L}:`)));
      return { letter: L, summary, ...(t || {}), state: summary ? 'done' : t?.state || 'ready', url: summary ? blob(`design/decisions/${folder}/proposals/${L}.md`) : t?.url || null };
    });
    const ballotDir = join(dir, 'ballots');
    const ballotFiles = existsSync(ballotDir) ? readdirSync(ballotDir).filter((f) => f.endsWith('.md')).map((f) => f.slice(0, -3)) : [];
    const ballots = mine.filter((i) => /^D-\d+ Ballot:/.test(i.title)).map(asTask)
      .map((b) => (b.agent && ballotFiles.includes(b.agent) ? { ...b, state: 'done' } : b));
    for (const v of ballotFiles) if (!ballots.some((b) => b.agent === v)) ballots.push({ agent: v, state: 'done' });
    const result = existsSync(join(dir, 'result.json')) ? JSON.parse(readFileSync(join(dir, 'result.json'), 'utf8')) : null;
    const dec = decisions.find((d) => d.id === id);
    const c = {
      id, topic, question, round, url: tracking?.html_url || null,
      brief_url: blob(`design/decisions/${folder}/brief.md`),
      result_url: result ? blob(`design/decisions/${folder}/result.md`) : null,
      research, proposals, ballots, ballots_needed: Math.max(roster.council?.ballots || councilSeats(liveModels).length, ballots.length), result,
      nefer: dec?.status || null, updated: tracking?.updated_at || null,
    };
    c.steps = councilSteps(c);
    c.stage = councilStage(c, c.steps);
    out.push(c);
  }
  return out;
}

async function live() {
  const [{ issuesAll, comments, events, pulls, back }, milestones] = await Promise.all([readBoard(), gh('/milestones?state=all&per_page=100')]);
  const issues = issuesAll.filter((i) => !i.pull_request);
  const prs = issuesAll.filter((i) => i.pull_request);

  // per-task detail: status comment + linked PR
  const details = {};
  for (const c of comments) {
    if (!c.body?.includes('<!-- swarm:status -->')) continue;
    const n = Number(c.issue_url.split('/').pop());
    if (!details[n]) details[n] = parseStatus(c.body);
  }
  // runner metrics: one comment per attempt (swarm/GROWTH.md 1)
  const metrics = {};
  for (const c of comments) {
    const m = /<!-- swarm:metrics ([^>]*?)-->/.exec(c.body || '');
    if (!m) continue;
    const kv = Object.fromEntries([...m[1].matchAll(/(\w+)=(\S+)/g)].map((x) => [x[1], x[2]]));
    (metrics[Number(c.issue_url.split('/').pop())] ||= []).push({
      worker: kv.worker, attempt: Number(kv.attempt) || 1, minutes: Number(kv.minutes) || 0, outcome: kv.outcome, quota_hits: Number(kv.quota_hits) || 0, t: c.created_at,
    });
  }
  for (const p of prs) {
    for (const m of (p.body || '').matchAll(/(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\s+#(\d+)/gi)) {
      const n = Number(m[1]);
      const d = (details[n] ||= { plan: [], now: null, blocked: null, log: [] });
      if (d.pr && d.pr.number > p.number) continue; // keep the latest PR
      const merged = Boolean(p.pull_request?.merged_at);
      const full = pulls[p.number];
      const files = full ? { changed: full.changed, additions: full.additions, deletions: full.deletions } : null;
      d.sendback_reasons = back[p.number] || [];
      d.sent_back = d.sendback_reasons.length;
      d.pr = { number: p.number, url: p.html_url, state: merged ? 'merged' : p.state, ...files };
      d.result = parsePR(p.body);
    }
  }
  for (const i of issues) {
    const d = (details[i.number] ||= { plan: [], now: null, blocked: null, log: [] });
    d.type = d.result?.type || pick(i, 'type:') || null;
    d.priority = labels(i).includes('priority:high');
    d.from_sweep = labels(i).includes('source:sweep');
    d.metrics = metrics[i.number] || [];
    if (labels(i).includes('outcome:infeasible')) d.outcome = 'infeasible';
    // summary: first paragraph of the issue body that isn't a dependency line, comment or heading
    d.summary = (i.body || '').replace(/\r\n/g, '\n').replace(/<!--[\s\S]*?-->/g, '').split(/\n\s*\n/)
      .map((para) => para.trim()).find((para) => para && !/^(#|depends on)/i.test(para))?.slice(0, 400) || null;
    const dep = /depends on\s*:?\s*((?:#\d+[\s,and]*)+)/i.exec(i.body || '');
    d.depends_on = dep ? [...dep[1].matchAll(/#(\d+)/g)].map((m) => Number(m[1])) : [];
  }
  const closed = new Set(issues.filter((i) => i.state === 'closed').map((i) => i.number));
  for (const d of Object.values(details)) d.waiting_on = (d.depends_on || []).filter((n) => !closed.has(n));

  // timing history per task (stats page): created -> claimed -> review -> done
  const evByIssue = {};
  for (const e of [...events].sort((a, b) => a.created_at.localeCompare(b.created_at))) {
    if (e.event !== 'labeled' || !e.issue) continue;
    const n = e.issue.number, l = e.label?.name;
    const tm = (evByIssue[n] ||= {});
    if (l === 'status:claimed' && !tm.claimed) tm.claimed = e.created_at;
    if (l === 'status:review') tm.review = e.created_at;
  }
  for (const i of issues) {
    const d = details[i.number];
    d.times = { created: i.created_at, claimed: evByIssue[i.number]?.claimed || null, review: evByIssue[i.number]?.review || null, done: i.closed_at || null };
  }

  // decisions thread: one comment per decision
  const decIssue = issues.find((i) => labels(i).includes('swarm:decisions'));
  const decisions = [];
  if (decIssue) {
    for (const c of comments) {
      if (!c.issue_url.endsWith(`/${decIssue.number}`)) continue;
      const m = /<!-- swarm:decision id=(\S+) status=(\S+) -->/.exec(c.body || '');
      if (!m) continue;
      const field = (name) => new RegExp(`\\*\\*${name}:\\*\\*\\s*(.+)`).exec(c.body)?.[1]?.trim() || '';
      decisions.push({ id: m[1], status: m[2], q: field('Q'), decided: field('Decided'), affects: field('Affects'), when: c.updated_at });
    }
  }

  // latest visual sweep, published by the orchestrator as a release asset
  let sweep = null;
  try {
    const r = await fetch(`https://github.com/${process.env.GITHUB_REPOSITORY}/releases/download/proofs/sweep-latest.json`);
    if (r.ok) sweep = await r.json();
  } catch { /* no sweep yet */ }

  // heartbeats
  const hbIssue = issues.find((i) => i.state === 'open' && labels(i).includes('swarm:heartbeat'));
  const beats = {};
  if (hbIssue) {
    for (const c of comments) {
      if (!c.issue_url.endsWith(`/${hbIssue.number}`)) continue;
      const id = /<!-- swarm:heartbeat id=([\w-]+) -->/.exec(c.body || '')?.[1];
      if (!id || beats[id]) continue;
      const until = /quota:\s*limited until\s*(\S+)/i.exec(c.body)?.[1] || null;
      const mid = /^model_id:\s*(\S+)/m.exec(c.body)?.[1];
      beats[id] = { model: modelFromId(mid) || modelFromLabel(/^model:\s*(.+)$/m.exec(c.body)?.[1]), model_id: mid && mid !== 'unknown' ? mid : null, model_mismatch: /^model_mismatch:\s*(.+)$/m.exec(c.body)?.[1] || null, last_seen: c.updated_at, quota: until && new Date(until) > Date.now() ? 'limited' : 'ok', quota_until: until };
    }
  }

  // the model each worker actually runs, from its heartbeat ("model: Gemini Neon"); models change
  const liveModels = Object.fromEntries(Object.entries(beats).map(([id, b]) => [id, b.model]).filter(([, m]) => m));
  for (const w of roster.workers) if (liveModels[w.id]) { w.model = liveModels[w.id]; w.model_label = modelLabel(w.model); }
  const councils = readCouncils({ issues, decisions, repo: process.env.GITHUB_REPOSITORY, liveModels });
  const learning = computeLearning(issues.map((i) => ({
    number: i.number, title: i.title, url: i.html_url, lane: pick(i, 'lane:') || null, type: pick(i, 'type:') || null,
    agent: pick(i, 'agent:') || null, state: i.state === 'closed' ? 'done' : pick(i, 'status:') || 'ready', labels: labels(i), d: details[i.number] || {},
  })), roster.workers);

  // build health
  let build = { status: 'unknown', play_url: null };
  try {
    const [runs] = await gh('/actions/workflows/game-build.yml/runs?branch=main&per_page=1', { onePage: true }); // without onePage it walked every run ever, 800+ requests
    const run = runs.workflow_runs?.[0];
    if (run) {
      build = {
        status: run.status !== 'completed' ? 'running' : run.conclusion === 'success' ? 'passing' : 'failing',
        when: run.updated_at, url: run.html_url, commit: run.head_sha.slice(0, 7),
        message: run.head_commit?.message?.split('\n')[0] || '',
        play_url: 'play/',
      };
    }
  } catch { /* no build workflow yet */ }

  const columns = { ready: [], claimed: [], review: [], blocked: [], done: [] };
  for (const i of issues) {
    if (labels(i).some((l) => l.startsWith('swarm:'))) continue; // heartbeat, decisions, contracts, inbox: not tasks
    const col = i.state === 'closed' ? 'done' : pick(i, 'status:') || 'ready';
    (columns[col] || columns.ready).push({
      number: i.number, title: i.title, url: i.html_url,
      agent: pick(i, 'agent:') || null, milestone: i.milestone?.title || null, lane: pick(i, 'lane:') || null,
      updated: i.closed_at || i.updated_at,
    });
  }
  columns.done.sort((a, b) => b.updated.localeCompare(a.updated));

  const staleMs = (roster.stale_after_minutes || 90) * 60_000;
  const agents = roster.workers.map((w) => {
    const mine = issues.filter((i) => pick(i, 'agent:') === w.id);
    const open = mine.find((i) => i.state === 'open' && ['claimed', 'blocked'].includes(pick(i, 'status:')));
    let state = 'idle';
    if (open) {
      state = pick(open, 'status:') === 'blocked' ? 'blocked'
        : Date.now() - new Date(open.updated_at) > staleMs ? 'stale' : 'working';
    }
    const hb = beats[w.id] || null;
    if (!hb || Date.now() - new Date(hb.last_seen) > OFFLINE_AFTER_MIN * 60_000) state = 'offline';
    else if (hb.quota === 'limited') state = 'limited';
    const prsMerged = mine.map((i) => details[i.number]).filter((d) => d?.pr?.state === 'merged');
    return {
      ...w, state, last_seen: hb?.last_seen || null, quota_until: hb?.quota === 'limited' ? hb.quota_until : null,
      merged: prsMerged.length, first_try: prsMerged.filter((d) => !d.sent_back).length,
      task: open ? { number: open.number, title: open.title, url: open.html_url, since: open.updated_at } : null,
      now: open ? (details[open.number]?.blocked || details[open.number]?.now || null) : null,
      done_count: mine.filter((i) => i.state === 'closed').length,
    };
  });

  const needs_you = [
    ...issues.filter((i) => i.state === 'open' && labels(i).includes('needs:nefer'))
      .map((i) => ({ title: `#${i.number} ${i.title}`, url: i.html_url, reason: 'decision' })),
    ...councils.filter((c) => c.stage === 'escalated')
      .map((c) => ({ title: `${c.id} Council: ${c.topic}`, url: c.url, reason: "The council couldn't agree after two rounds: pick between the top two" })),
    ...prs.filter((p) => p.state === 'open' && labels(p).includes('needs:nefer'))
      .map((p) => ({ title: `PR #${p.number} ${p.title}`, url: p.html_url, reason: 'playtest / approve' })),
  ];

  const feed = events.flatMap((e) => {
    const n = e.issue ? `#${e.issue.number} ${e.issue.title}` : '';
    const url = e.issue?.html_url;
    if (e.event === 'labeled' && e.label?.name === 'status:claimed') return [{ t: e.created_at, kind: 'claimed', text: n, url }];
    if (e.event === 'labeled' && e.label?.name === 'status:review') return [{ t: e.created_at, kind: 'review', text: n, url }];
    if (e.event === 'labeled' && e.label?.name === 'status:blocked') return [{ t: e.created_at, kind: 'blocked', text: n, url }];
    if (e.event === 'merged') return [{ t: e.created_at, kind: 'merged', text: n, url }];
    if (e.event === 'closed' && !e.issue?.pull_request) return [{ t: e.created_at, kind: 'done', text: n, url }];
    return [];
  }).sort((a, b) => b.t.localeCompare(a.t)).slice(0, 100);

  // full test runs on main and on the merge train (a pull request's own check runs only its related tests)
  let runs = [];
  try {
    const got = await Promise.all(['main', 'orch/train'].map((b) => gh(`/actions/workflows/game-build.yml/runs?branch=${encodeURIComponent(b)}&status=completed&per_page=100`, { onePage: true })));
    runs = got.flatMap(([r]) => r.workflow_runs || []).filter((r) => ['success', 'failure'].includes(r.conclusion)).map((r) => ({
      train: r.head_branch !== 'main', ok: r.conclusion === 'success', t: r.run_started_at, min: Math.round((new Date(r.updated_at) - new Date(r.run_started_at)) / 60_000), url: r.html_url,
    }));
  } catch { /* stats are optional */ }
  const taskOf = (p) => Number(/(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\s+#(\d+)/i.exec(p.body || '')?.[1]) || null;
  const open_prs = prs.filter((p) => p.state === 'open').map((p) => ({ number: p.number, title: p.title.replace(/^#\d+\s*/, ''), url: p.html_url, task: taskOf(p), labels: labels(p).filter((l) => /^(guard|needs)/.test(l)) }));
  const train = readTrain(comments);
  // titles for the pull requests named in recent batches, which are merged by now
  const pr_titles = Object.fromEntries(prs.filter((p) => p.state === 'open' || train?.recent?.some((r) => r.prs.includes(p.number))).map((p) => [p.number, p.title.replace(/^#\d+\s*/, '')]));

  write({
    generated_at: new Date().toISOString(), repo: process.env.GITHUB_REPOSITORY, demo: false,
    jam, game, build, lanes,
    paused: Boolean(hbIssue && labels(hbIssue).includes('swarm:paused')),
    sweep, decisions, councils, learning, model_order: Object.keys(roster.models || {}),
    milestones: milestones
      .map((m) => ({
        number: m.number, title: m.title, url: m.html_url, due: m.due_on, description: m.description || '',
        done: m.closed_issues, total: m.open_issues + m.closed_issues,
      }))
      .sort((a, b) => a.number - b.number), // creation order = phase order
    agents, columns, details, needs_you, feed,
    content: countContent(), train, runs, open_prs, pr_titles,
    prs: prs.map((p) => [p.number, p.created_at, p.pull_request.merged_at, p.closed_at]).sort((a, b) => a[0] - b[0]),
  });
}

// ---------- demo mode ----------
function demo() {
  const t = (min) => new Date(Date.now() - min * 60_000).toISOString();
  const u = (n) => `#demo-${n}`;
  const LANE = { 20: 'levels', 21: 'art', 1: 'core', 2: 'core', 3: 'core', 4: 'systems', 5: 'systems', 6: 'systems', 7: 'ui', 8: 'systems', 9: 'enemies', 10: 'feel', 11: 'feel', 12: 'feel', 14: 'enemies', 15: 'systems', 16: 'levels', 17: 'levels', 18: 'ui', 19: 'ui' };
  const task = (number, title, milestone, agent, min) => ({ number, title, url: u(number), agent, milestone, lane: LANE[number] || null, updated: t(min) });
  const columns = {
    ready: [
      task(20, 'Fix: corridor ceiling panels read too cold', 'Level 1', null, 34),
      task(21, 'Fix: gun emissive strip competes with the crosshair', 'Core loop', null, 34),
      task(14, 'Enemy spawner waves', 'Core loop', null, 40),
      task(15, 'Ammo pickup + HUD counter', 'Core loop', null, 38),
      task(18, 'Main menu scene', 'Shell', null, 30),
      task(19, 'Settings: sensitivity + volume', 'Shell', null, 30),
    ],
    claimed: [
      task(9, 'Fodder enemy: chase + melee AI', 'Core loop', 'nefer-claude', 22),
      task(11, 'Weapon recoil + hit feedback', 'Core loop', 'fury-claude', 9),
      task(12, 'Muzzle flash + impact VFX', 'Core loop', 'fury-gemini', 14),
      task(16, 'Level greybox: lab corridor', 'Level 1', 'legion-claude', 130),
    ],
    review: [
      task(8, 'Health + damage component', 'Core loop', 'legion-gemini', 64),
      task(10, 'Footstep + gun SFX hookup', 'Core loop', 'nefer-gemini', 3),
    ],
    blocked: [task(17, 'Anomaly door puzzle', 'Level 1', 'legion-gemini', 55)],
    done: [
      task(7, 'Pause menu', 'Shell', 'fury-gemini', 70),
      task(6, 'Hitscan weapon base', 'Core loop', 'fury-claude', 95),
      task(5, 'Input map + mouselook', 'Foundation', 'nefer-claude', 150),
      task(4, 'Player controller: walk, sprint, jump', 'Foundation', 'nefer-claude', 200),
      task(3, 'Scene loader + game state', 'Foundation', 'legion-claude', 230),
      task(2, 'Project skeleton + autoloads', 'Foundation', 'nefer-claude', 300),
      task(1, 'CI: headless Godot import check', 'Foundation', 'fury-claude', 320),
    ],
  };
  // ---- per-task detail (status comment + PR) ----
  const P = (n) => `demo/proof-${n}.svg`;
  const plan = (doneCount, ...steps) => steps.map((text, i) => ({ done: i < doneCount, text }));
  const log = (...rows) => rows.map(([min, text]) => ({ t: t(min), text }));
  const pr = (n, state, changed, additions, deletions) => ({ number: n, url: u(n), state, changed, additions, deletions });
  const res = (in_game, type, proof, how_to_test) => ({ in_game, type, proof, how_to_test });
  const D = (type, o = {}) => ({ type, plan: [], now: null, blocked: null, log: [], ...o });
  const details = {
    1: D('tech', { plan: plan(2, 'GitHub Action with Godot 4.6 headless', 'Fail PR if import or script errors'), log: log([330, 'claimed'], [322, 'action green on test PR']),
      pr: pr(20, 'merged', 2, 48, 0), result: res('Every PR is now checked automatically: broken scripts can\'t be merged.', 'tech', P(1), 'Open any PR and look for the "godot-import" check.') }),
    2: D('tech', { plan: plan(3, 'Folder layout + naming rules', 'Autoloads: Game, Events, Audio', 'README for agents'), log: log([310, 'claimed'], [302, 'autoloads in']),
      pr: pr(22, 'merged', 14, 310, 2), result: res('The project has a fixed structure every agent builds into (events bus, game state, audio).', 'tech', P(2), 'Open project.godot → Autoload tab.') }),
    3: D('tech', { plan: plan(2, 'SceneLoader.load(name) with fade', 'Game state enum: menu / playing / paused'), log: log([245, 'claimed'], [232, 'loader + fade done']),
      pr: pr(23, 'merged', 4, 126, 8), result: res('Levels and menus can be switched by name with a fade, needed for menus and level transitions.', 'tech', P(3), 'Run Main.tscn, press F2 to jump to Level1.') }),
    4: D('feature', { plan: plan(3, 'CharacterBody3D with accel/friction', 'Sprint + jump with coyote time', 'Tune against ref FPS feel'), log: log([215, 'claimed'], [205, 'movement in'], [201, 'tuned']),
      pr: pr(24, 'merged', 3, 182, 0), result: res('You can walk, sprint and jump around: movement feels snappy, with a short grace window on jumps.', 'feature', P(4), 'Run TestRoom.tscn: WASD, Shift to sprint, Space to jump.') }),
    5: D('feature', { plan: plan(2, 'Input map for KB/M + gamepad', 'Mouselook with sensitivity in settings'), log: log([165, 'claimed'], [151, 'done']),
      pr: pr(25, 'merged', 3, 74, 6), result: res('You can look around with the mouse or a gamepad.', 'feature', P(5), 'Run TestRoom.tscn and move the mouse; plug in a pad.') }),
    6: D('feature', { sent_back: 1, plan: plan(3, 'Weapon resource: damage, range, rate', 'Hitscan ray + hit signal', 'Placeholder gun model'), log: log([120, 'claimed'], [100, 'firing works']),
      pr: pr(26, 'merged', 6, 240, 4), result: res('You can shoot: the gun fires a hitscan shot that damages whatever it hits.', 'feature', P(6), 'TestRoom: click to fire at the dummy target.') }),
    7: D('feature', { plan: plan(2, 'Pause overlay on Esc', 'Resume / settings / quit buttons'), log: log([85, 'claimed'], [71, 'done']),
      pr: pr(27, 'merged', 3, 96, 0), result: res('Esc pauses the game with resume, settings and quit options.', 'feature', P(7), 'Press Esc in any level.') }),
    8: D('feature', { plan: plan(3, 'Health component (signals: damaged, died)', 'Hook into hitscan', 'Unit test in headless run'), log: log([40, 'claimed'], [12, 'tests pass'], [6, 'PR opened']),
      pr: pr(28, 'open', 5, 158, 3), result: res('Things you shoot now lose health and die; the player can take damage too.', 'feature', P(8), 'TestRoom: shoot the dummy 5 times; it falls over.') }),
    9: D('feature', { plan: plan(1, 'EnemyFodder scene with NavigationAgent3D', 'Chase state: repath every 0.25 s', 'Melee lunge + damage within 1.6 m', 'Headless capture for proof'),
      now: 'wiring chase state into NavigationAgent3D (step 2/4)', log: log([22, 'claimed'], [15, 'scene + nav agent added']) }),
    10: D('audio', { plan: plan(3, 'Audio bus layout', 'Footsteps tied to move speed', 'Gunshot + reload SFX (CC0)'), log: log([50, 'claimed'], [3, 'PR opened']),
      pr: pr(29, 'open', 7, 112, 0), result: res('You hear your footsteps (faster when sprinting) and the gun now has shot and reload sounds.', 'audio', P(10), 'TestRoom with sound on: walk, sprint, fire, press R.') }),
    11: D('feature', { plan: plan(1, 'Camera kick + recovery curve', 'Spread bloom on sustained fire', 'Hit marker + hit sound'), now: 'tuning recoil recovery curve (step 2/3)', log: log([9, 'claimed'], [4, 'camera kick in']) }),
    12: D('art', { plan: plan(2, 'Muzzle flash sprite + light', 'Impact decal + sparks', 'Pool particles'), now: 'impact sparks GPUParticles3D (step 3/3)', log: log([14, 'claimed'], [10, 'flash done'], [6, 'decals done']) }),
    16: D('art', { plan: plan(1, 'Blockout corridor from layout sketch', 'Collision + nav mesh', 'Lighting pass'), now: 'baking navmesh for corridor (step 2/3)', log: log([130, 'claimed'], [118, 'blockout done']) }),
    17: D('feature', { plan: plan(0, 'Door reacts to anomaly state', 'Trigger rule', 'Proof capture'), blocked: 'needs Nefer: should the door open on looking away, or on a sound cue?', log: log([60, 'claimed'], [55, 'blocked: design decision']) }),
    20: D('fix', { depends_on: [], waiting_on: [], priority: true, from_sweep: true }),
    21: D('fix', { depends_on: [], waiting_on: [], priority: true, from_sweep: true }),
    14: D('feature', { depends_on: [9], waiting_on: [9] }),
    15: D('feature', { depends_on: [6, 8], waiting_on: [8] }),
    18: D('feature', { depends_on: [3], waiting_on: [] }),
    19: D('feature', { depends_on: [18], waiting_on: [18] }),
  };

  const SUMMARY = {
    1: 'Set up an automatic check that opens the project in Godot on every pull request, so broken scripts are caught before they reach main.',
    2: 'Create the folder layout, naming rules and global managers (game state, event bus, audio) that every other task builds on.',
    3: 'Add one function to switch between levels and menus by name, with a fade, and track whether the game is in the menu, playing or paused.',
    4: 'Make the player character move: walking, sprinting and jumping, tuned to feel quick and responsive like a modern FPS.',
    5: 'Map keyboard, mouse and gamepad controls, and let the player look around with adjustable sensitivity.',
    6: 'Build the first gun: a hitscan weapon whose damage, range and fire rate come from a data file, with a placeholder model.',
    7: 'Pressing Esc freezes the game and shows a menu to resume, open settings or quit.',
    8: 'Give the player and enemies health, so getting shot lowers it and reaching zero kills them.',
    9: 'The basic enemy. It finds a path to the player, chases them through the level, and lunges for a melee hit at close range.',
    10: 'Add footsteps that speed up when sprinting, plus gunshot and reload sounds, using free CC0 audio.',
    11: 'Make shooting feel punchy: the camera kicks on each shot, aim spreads during sustained fire, and hits show a marker with a sound.',
    12: 'Add a muzzle flash when firing, and sparks plus a bullet mark where shots land.',
    14: 'Spawn fodder enemies in growing waves so the player has to keep fighting to survive.',
    15: 'Drop ammo pickups in the level and show the current ammo count on screen.',
    16: 'Block out the first level, a lab corridor, with walls, collision and navigation so enemies can move through it.',
    17: 'A door that only opens when the room is in its anomaly state. How the player triggers that is still undecided.',
    18: 'The title screen: start the game, open settings, or quit.',
    19: 'A settings screen for mouse sensitivity and volume, saved between sessions.',
    20: 'Visual sweep 4 found the corridor ceiling panels now read colder than the art bible palette. Warm them toward the palette and recapture shot s01.',
    21: 'Visual sweep 4 found the new emissive strip on the gun pulls the eye away from the crosshair. Dim it or move it so the crosshair stays the brightest thing in shot s05.',
  };
  for (const [n, text] of Object.entries(SUMMARY)) if (details[n]) details[n].summary = text;

  // timing history (stats page): created -> claimed -> review -> done, deterministic per task
  const iso = (ms) => new Date(ms).toISOString();
  const startMs = Date.now() - 380 * 60_000;
  for (const [k, list] of Object.entries(columns)) {
    for (const tk of list) {
      const n = tk.number, j = (n * 37) % 11;
      const upd = new Date(tk.updated).getTime();
      const tm = { created: iso(startMs + (n % 6) * 8 * 60_000), claimed: null, review: null, done: null };
      if (k === 'done') { tm.done = iso(upd); tm.review = iso(upd - (8 + j * 2) * 60_000); tm.claimed = iso(upd - (40 + j * 7) * 60_000); }
      if (k === 'review') { tm.review = iso(upd); tm.claimed = iso(upd - (30 + j * 4) * 60_000); }
      if (k === 'claimed' || k === 'blocked') tm.claimed = iso(upd);
      if (new Date(tm.claimed || tm.review || tm.done || 0) < new Date(tm.created) && (tm.claimed)) tm.created = iso(new Date(tm.claimed).getTime() - 12 * 60_000);
      if (details[n]) details[n].times = tm;
    }
  }

  // visual sweep: latest captures vs the previous sweep
  const sw = (id, about, change, fixes = []) => ({ id, about, now: `demo/sweep/${id}-now.svg`, before: `demo/sweep/${id}-before.svg`, change, fixes });
  const sweep = {
    number: 4, when: t(35), commit: 'a41c9e2', previous: { number: 3, when: t(190) },
    shots: [
      sw('s01-entrance', 'Level 1 corridor entrance, player eye height', 0.18, [20]),
      sw('s02-fight', 'Fodder wave mid-fight, wide', 0.0),
      sw('s03-hud', 'HUD over gameplay', 0.06, []),
      sw('s04-fodder', 'Fodder enemy close-up, neutral light', 0.0),
      sw('s05-weapon', 'First-person weapon, idle', 0.09, [21]),
      sw('s06-menu', 'Main menu', 0.0),
    ],
    notes: [
      { shot: 's01-entrance', text: 'Corridor is brighter after #16; ceiling panels now read colder than the art bible palette. Filed #20.', kind: 'fix' },
      { shot: 's03-hud', text: 'Health bar changed from red to green in #7. Reads fine; logged as a pending-ok taste call.', kind: 'pending-ok' },
      { shot: 's05-weapon', text: 'New emissive strip on the gun competes with the crosshair. Filed #21.', kind: 'fix' },
    ],
  };

  // blocked task belongs to legion-gemini but legion-gemini also has #8 in review; show blocked state
  const working = { 'nefer-claude': 9, 'fury-claude': 11, 'fury-gemini': 12, 'legion-claude': 16 };
  const all = Object.values(columns).flat();
  const agents = roster.workers.map((w) => {
    const holding = all.find((x) => x.number === working[w.id]);
    let state = holding ? (Date.now() - new Date(holding.updated) > roster.stale_after_minutes * 60_000 ? 'stale' : 'working') : 'idle';
    let task = holding ? { number: holding.number, title: holding.title, url: holding.url, since: holding.updated } : null;
    if (w.id === 'legion-gemini') { state = 'blocked'; task = { number: 17, title: 'Anomaly door puzzle', url: u(17), since: t(55) }; }
    const det = task ? details[task.number] : null;
    const future = (min) => new Date(Date.now() + min * 60_000).toISOString();
    let last_seen = t(1 + (w.id.length % 4)), quota_until = null;
    if (w.id === 'nefer-gemini') { state = 'limited'; quota_until = future(130); }
    if (w.id === 'legion-claude') { state = 'offline'; last_seen = t(74); }
    const mineDone = Object.entries(details).filter(([n, d]) => d.pr?.state === 'merged' && all.find((x) => x.number === Number(n))?.agent === w.id);
    return {
      ...w, state, task, now: det ? (det.blocked || det.now) : null, last_seen, quota_until,
      merged: mineDone.length, first_try: mineDone.filter(([, d]) => !d.sent_back).length,
      done_count: columns.done.filter((x) => x.agent === w.id).length,
    };
  });
  // growth: learn from the demo board, then a synthetic 4-week trend (demo runs span hours, not weeks)
  if (details[6]) details[6].sendback_reasons = ['proof'];
  const demoTasks = Object.entries(columns).flatMap(([k, list]) => list.map((x) => ({
    ...x, state: k, type: details[x.number]?.result?.type || details[x.number]?.type || null, labels: [], d: details[x.number] || {},
  })));
  const learning = computeLearning(demoTasks, roster.workers);
  const wk = (n) => isoWeek(Date.now() - n * 7 * 86_400_000);
  learning.weekly = [
    { week: wk(3), finished: 14, first_try_rate: 0.57, median_minutes: 74 },
    { week: wk(2), finished: 22, first_try_rate: 0.64, median_minutes: 61 },
    { week: wk(1), finished: 31, first_try_rate: 0.74, median_minutes: 52 },
    { week: wk(0), finished: 19, first_try_rate: 0.79, median_minutes: 46 },
  ];
  learning.reasons = { proof: 6, 'done-when': 4, rules: 3, scope: 1, visual: 5, 'quality-gate': 0, broken: 2 };
  learning.tools = [
    { number: 61, title: 'Enemy kit: base scene, hitbox + weakpoint setup, test template', done: true, url: u(61), saved: 'enemy tasks 6 → 2' },
    { number: 62, title: 'Proof capture preset for arena shots', done: true, url: u(62), saved: '~12 min per visual task' },
    { number: 63, title: 'Blender export check: scale, axes, naming', done: false, url: u(63), saved: null },
  ];
  learning.trials = [
    { id: 'D-012', lane: 'systems', change: 'Task descriptions include the godot-rules checklist', metric: 'first-try rate', before: 0.55, after: 0.72, status: 'kept' },
    { id: 'D-013', lane: 'art', change: 'Art tasks start from a greybox screenshot', metric: 'minutes per task', before: 88, after: 93, status: 'reverted' },
  ];
  learning.infeasible = 1;
  learning.growth_share_24h = 0.14;

  // councils: one decided, one mid-vote, one writing proposals
  const seat = (agent, state, number) => ({ agent, state, number, url: u(number) });
  const councils = [
    {
      id: 'D-008', topic: 'the enemy roster', round: 1, url: u(30), brief_url: null, result_url: null, updated: t(40),
      question: 'What is the best set of five enemy types for this game: each one\'s role in a fight, behaviour, attacks, weakpoints and counters, and how they combine in arenas?',
      research: seat('legion-claude', 'done', 31),
      proposals: [
        { letter: 'A', summary: 'Classic trinity: swarm, flanker, heavy, plus a sniper and a shielded support', ...seat('fury-claude', 'done', 32) },
        { letter: 'B', summary: 'Every enemy guards a weakpoint that disables its main attack; AI enemies are a flyer and a mortar', ...seat('nefer-claude', 'done', 33) },
        { letter: 'C', summary: 'Parry-first roster: three enemies with parryable signature attacks, one grapple-hunter', ...seat('legion-claude', 'done', 34) },
      ],
      ballots: ['nefer-claude', 'fury-claude', 'legion-claude', 'nefer-gemini'].map((a, i) => seat(a, 'done', 35 + i)),
      ballots_needed: councilSeats().length,
      result: {
        counted_at: t(42), outcome: 'winner', winner: 'B', pass_score: 60, quorum: 'full', tie_note: null,
        weights: { pillars: 3, fit: 3, fun: 2, buildable: 2, clarity: 1 },
        voters: [{ id: 'nefer-claude', authored: 'B' }, { id: 'fury-claude', authored: 'A' }, { id: 'legion-claude', authored: 'C' }, { id: 'nefer-gemini', authored: null }],
        scores: [{ p: 'B', score: 81.3, fit: 4.3, ballots: 3 }, { p: 'C', score: 73.0, fit: 3.7, ballots: 3 }, { p: 'A', score: 63.3, fit: 4.0, ballots: 3 }],
        matrix: {
          A: { 'nefer-claude': 66, 'legion-claude': 63, 'nefer-gemini': 61 },
          B: { 'fury-claude': 83, 'legion-claude': 80, 'nefer-gemini': 81 },
          C: { 'nefer-claude': 75, 'fury-claude': 71, 'nefer-gemini': 73 },
        },
        amendments: [
          { id: 'B-1', to: 'B', change: 'Mortar shells are parryable when they land within 3 m of the player', by: 'legion-claude', support: 3, passed: true },
          { id: 'B-2', to: 'B', change: 'Flyer drops a satchel charge on death', by: 'fury-claude', support: 1, passed: false },
          { id: 'C-1', to: 'C', change: 'Grapple-hunter can cut the player\'s grapple line', by: 'nefer-claude', support: 1, passed: false },
        ],
        problems: [],
      },
      nefer: 'pending-ok',
    },
    {
      id: 'D-009', topic: 'combat rules: Rage, parry, grapple, satchel', round: 1, url: u(40), brief_url: null, result_url: null, updated: t(8),
      question: 'Which rules for Rage, parry/melee, the grapple, the satchel charge and gun modes make the combat loop best serve the three pillars?',
      research: seat('fury-claude', 'done', 41),
      proposals: [
        { letter: 'A', summary: 'Rage as a short frenzy: 6 s, refunded by parries', ...seat('nefer-claude', 'done', 42) },
        { letter: 'B', summary: 'Rage charges stored in 3 segments, spend one at a time', ...seat('legion-claude', 'done', 43) },
        { letter: 'C', summary: 'Keep the orchestrator draft, but parry also builds Rage on whiff-free streaks', ...seat('fury-claude', 'done', 44) },
      ],
      ballots: [seat('legion-claude', 'done', 45), seat('fury-claude', 'done', 46), seat('nefer-gemini', 'done', 47), seat('nefer-claude', 'claimed', 48)],
      ballots_needed: councilSeats().length, result: null, nefer: null,
    },
    {
      id: 'D-010', topic: 'arena and level structure', round: 1, url: u(50), brief_url: null, result_url: null, updated: t(20),
      question: 'How are the five levels built from arenas: how many, how big, how waves escalate, and what joins one arena to the next?',
      research: seat('nefer-claude', 'done', 51),
      proposals: [
        { letter: 'A', summary: null, ...seat('legion-claude', 'claimed', 52) },
        { letter: 'B', summary: null, ...seat('fury-claude', 'review', 53) },
        { letter: 'C', summary: null, ...seat(null, 'ready', 54) },
      ],
      ballots: [], ballots_needed: councilSeats().length, result: null, nefer: null,
    },
    {
      id: 'D-011', topic: 'a boss for the Factory finale', round: 1, url: u(60), brief_url: null, result_url: null, updated: t(2),
      question: 'Does the last level end in a boss fight, and if so, what tests everything the player has learned?',
      research: null, proposals: [], ballots: [], ballots_needed: councilSeats().length, result: null, nefer: null,
    },
  ];
  for (const c of councils) { c.steps = councilSteps(c); c.stage = councilStage(c, c.steps); }

  write({
    generated_at: new Date().toISOString(), repo: 'demo/anomaly', demo: true,
    councils, learning, model_order: Object.keys(roster.models || {}),
    jam: { ...jam, start: t(320 + 60) },
    lanes,
    game: {
      title: 'Anomaly',
      pitch: 'Placeholder pitch: a first-person shooter in a research lab where something is wrong, and the rooms change when you are not looking.',
      design_doc: null,
    },
    build: { status: 'passing', when: t(68), url: null, commit: 'a41c9e2', message: 'Merge #7 Pause menu', play_url: 'play/' },
    milestones: [
      ['Foundation', 'Project skeleton, player controller, CI'],
      ['Core loop', 'Shoot, get hit, kill fodder, survive waves'],
      ['Shell', 'Menus, pause, settings'],
      ['Level 1', 'Lab corridor + first anomaly puzzle'],
      ['Level 2', 'Second area, brute enemy'],
      ['Polish + ship', 'Juice, bugs, build, submission'],
    ].map(([title, description], i) => ({
      number: i + 1, title, url: null, due: null, description,
      done: columns.done.filter((x) => x.milestone === title).length,
      total: all.filter((x) => x.milestone === title).length,
    })),
    decisions: [
      { id: 'D-001', status: 'final', q: 'Event bus or direct signals between lanes?', decided: 'One EventBus autoload; lanes never reference each other directly', affects: '#2', when: t(300) },
      { id: 'D-002', status: 'final', q: 'Hitscan or projectile for the first gun?', decided: 'Hitscan; projectiles later for special weapons', affects: '#6', when: t(150) },
      { id: 'D-003', status: 'final', q: 'Split #9 (fodder AI) into chase and melee?', decided: 'Kept as one task: both states share the nav agent setup', affects: '#9', when: t(60) },
      { id: 'D-004', status: 'pending-ok', q: 'Door puzzle trigger: looking away or a sound cue?', decided: 'Looking away (fits "rooms change when you are not looking")', affects: '#17', when: t(54) },
      { id: 'D-005', status: 'pending-ok', q: 'Health bar colour on the HUD', decided: 'Keep the green from #7; red is reserved for danger', affects: '#7', when: t(34) },
      { id: 'D-006', status: 'overruled', q: 'Sprint as toggle or hold?', decided: 'Hold (Nefer: hold, toggle as an option later)', affects: '#4', when: t(190) },
      { id: 'D-007', status: 'final', q: 'Send back #6: no proof image', decided: 'Sent back; resubmitted with a capture', affects: '#6', when: t(100) },
      { id: 'D-008', status: 'pending-ok', q: 'Council: the enemy roster', decided: 'Proposal B (81/100) + amendment B-1: every enemy guards a weakpoint that disables its main attack', affects: 'Enemies milestone', when: t(40) },
    ],
    agents, columns, details, sweep,
    needs_you: [
      { title: '#17 Anomaly door puzzle: which trigger rule?', url: u(17), reason: 'decision' },
      { title: 'PR #21 Weapon feel pass', url: u(21), reason: 'playtest' },
    ],
    feed: [
      { t: t(3), kind: 'review', text: '#10 Footstep + gun SFX hookup', url: u(10) },
      { t: t(6), kind: 'review', text: '#8 Health + damage component', url: u(8) },
      { t: t(9), kind: 'claimed', text: '#11 Weapon recoil + hit feedback', url: u(11) },
      { t: t(14), kind: 'claimed', text: '#12 Muzzle flash + impact VFX', url: u(12) },
      { t: t(55), kind: 'blocked', text: '#17 Anomaly door puzzle', url: u(17) },
      { t: t(70), kind: 'merged', text: '#7 Pause menu', url: u(7) },
      { t: t(95), kind: 'merged', text: '#6 Hitscan weapon base', url: u(6) },
    ],
  });
}

if (process.argv.includes('--councils')) console.log(JSON.stringify(readCouncils({}), null, 2)); // local check of design/decisions/
else if (process.argv.includes('--demo')) demo();
else if (!process.env.GITHUB_TOKEN || !process.env.GITHUB_REPOSITORY) {
  console.error('Set GITHUB_TOKEN and GITHUB_REPOSITORY, or pass --demo');
  process.exit(1);
} else live().catch((e) => { console.error(e); process.exit(1); });
