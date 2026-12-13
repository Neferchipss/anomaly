#!/usr/bin/env node
// Worker runner: keeps one AI worker (Claude or Gemini CLI) busy on the GitHub board for a session.
// Claims tasks per swarm/PROTOCOL.md, hands each to the agent CLI in its own git worktree, posts heartbeats
// and the per-attempt metrics comment (swarm/GROWTH.md 1), and releases tasks it couldn't finish.
//
//   node scripts/worker.mjs --worker fury-claude            run a session (runner.json session_hours)
//   node scripts/worker.mjs --worker fury-claude --hours 2  shorter session
//   node scripts/worker.mjs --worker fury-claude --dry      show what it would claim and the prompt; changes nothing
//   node scripts/worker.mjs --worker fury-claude --once     one task, then stop
//   node scripts/worker.mjs --worker fury-gemini --model neon   run this session on another model (abilities from agents.json → models)
//
// Needs: git, gh (logged in with this worker's fine-grained token), and the agent CLI on PATH.
// Run it from a clone of the repo. Stop it with Ctrl+C: it pushes nothing itself, the agent pushes as it goes.
import { readFileSync, writeFileSync, mkdirSync, existsSync, appendFileSync, readdirSync } from 'node:fs';
import { execFileSync, spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { dirname, join, resolve } from 'node:path';
import { tiersOf, sitsOnCouncil, modelLabel, modelFromId, currentModel } from './roster.mjs';
const familyOf = (model) => roster.models?.[model]?.family || null;
import { qWin, parseReset, parseModelIds } from './agent-cli.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const cfg = JSON.parse(readFileSync(join(root, 'swarm/runner.json'), 'utf8'));
const roster = JSON.parse(readFileSync(join(root, 'swarm/agents.json'), 'utf8'));
const lanes = JSON.parse(readFileSync(join(root, 'swarm/lanes.json'), 'utf8')).lanes;
const arg = (k) => { const i = process.argv.indexOf(`--${k}`); return i > 0 ? process.argv[i + 1] : null; };
const flag = (k) => process.argv.includes(`--${k}`);

const ME = arg('worker');
const me = roster.workers.find((w) => w.id === ME);
if (!me) { console.error(`usage: worker.mjs --worker <id>  (ids: ${roster.workers.map((w) => w.id).join(', ')})`); process.exit(2); }
const machine = roster.machines[me.machine] || {};
const agentCfg = cfg.agents[me.kind];
if (!agentCfg) { console.error(`No CLI for kind "${me.kind}": add swarm/runner.json → agents.${me.kind} (command, args, prompt_via) and quota_patterns.${me.kind}`); process.exit(2); }
// the model can change: --model overrides agents.json for this session; abilities come from agents.json → models
// CONFIGURED is what we ask for; MODEL is what the CLI reports actually serving it (detected at startup, see detectModel)
const CONFIGURED = arg('model') || me.model || me.kind;
if (!roster.models?.[CONFIGURED]) { console.error(`Unknown model "${CONFIGURED}": add it to swarm/agents.json → models (tiers, council, label, match)`); process.exit(2); }
// runner.json → models.<name> is the CLI args, or { <kind>: args } when the same model runs in several CLIs (Opus in Claude Code and in agy)
const modelArgsCfg = cfg.models?.[CONFIGURED];
const modelArgs = (Array.isArray(modelArgsCfg) ? modelArgsCfg : modelArgsCfg?.[me.kind]) || [];
if (modelArgs.some((a) => a.startsWith('<'))) { console.error(`swarm/runner.json → models.${CONFIGURED} still has a placeholder id: set the exact model id first`); process.exit(2); }
let recheckModel = false;
let MODEL = CONFIGURED, MODEL_LABEL = modelLabel(CONFIGURED), MODEL_ID = null, MODEL_SOURCE = 'configured';
let SIGN = `— ${ME} (${MODEL_LABEL})`;
let myTiers = tiersOf(MODEL);
// largest task size this worker claims: agents.json → workers[].max_size, else its model's max_size ("small" = size:small only)
const MAX_SIZE = me.max_size || roster.models?.[CONFIGURED]?.max_size || null;
const DRY = flag('dry'), ONCE = flag('once');
const EXIT_IDLE = flag('exit-when-idle') || Boolean(me.ballots_only); // voters stop when no ballot is left
// a reload (see reloadIfRunnerChanged) passes the session end through SWARM_END_AT so the --hours budget carries over
const HOURS = Number(arg('hours') || cfg.session_hours);
const END = Number(process.env.SWARM_END_AT) > Date.now() ? Number(process.env.SWARM_END_AT) : Date.now() + HOURS * 3_600_000;
const MIN = 60_000;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const now = () => new Date().toISOString().replace(/\.\d+Z$/, 'Z');
const log = (...a) => console.log(`[${new Date().toLocaleTimeString()}] ${ME}:`, ...a);

// ---------- shell helpers ----------
const IS_WIN = process.platform === 'win32';
// network blips (GitHub timeouts, resets) are retried with backoff instead of ending the session
const NETWORK_ERR = /TLS handshake timeout|i\/o timeout|timed out|ECONNRESET|connection reset|could not resolve host|unexpected EOF|HTTP 50[234]|Bad Gateway|Service Unavailable|Something went wrong while executing your query/i;
const LOCK_ERR = /could not lock config file|Unable to create '[^']*\.lock'|index\.lock': File exists|cannot lock ref/i;
function run(cmd, args, opts = {}) {
  for (let attempt = 1; ; attempt++) {
    try {
      return execFileSync(cmd, args, { encoding: 'utf8', stdio: ['pipe', 'pipe', 'pipe'], shell: false, ...opts }).trim();
    } catch (e) {
      const msg = (e.stderr || e.message).toString().trim();
      if (attempt < 4 && NETWORK_ERR.test(msg)) { Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 5000 * attempt); continue; }
      // many workers share one .git: two writing its config or a ref at once collide on the lock file (#871); wait a moment and retry
      if (attempt < 6 && LOCK_ERR.test(msg)) { Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 500 + Math.floor(Math.random() * 1500) * attempt); continue; }
      if (opts.allowFail) return null;
      throw new Error(`${cmd} ${args.join(' ')} failed: ${msg.slice(0, 400)}`);
    }
  }
}
const gh = (args, opts) => run('gh', args, opts);
const ghJson = (args, opts) => JSON.parse(gh(args, opts) || 'null');
const git = (dir, args, opts) => run('git', ['-C', dir, ...args], opts);

const REPO = arg('repo') || process.env.GITHUB_REPOSITORY || (() => {
  const url = git(root, ['remote', 'get-url', 'origin'], { allowFail: true }) || '';
  return /github\.com[:/](.+?)(?:\.git)?$/.exec(url)?.[1] || null;
})();
if (!REPO) { console.error('No GitHub repo: run from a clone with an origin remote, or pass --repo owner/name'); process.exit(2); }

// ---------- board reads ----------
const labelsOf = (i) => (i.labels || []).map((l) => (typeof l === 'string' ? l : l.name));
const pick = (i, p) => labelsOf(i).find((l) => l.startsWith(p))?.slice(p.length) || null;
const order = (id) => roster.workers.findIndex((w) => w.id === id);

function heartbeatIssue() {
  return ghJson(['issue', 'list', '--repo', REPO, '--label', 'swarm:heartbeat', '--state', 'open', '--json', 'number,labels', '--limit', '1'])?.[0] || null;
}
let hbCommentId = null;
let quotaUntil = 0;
function heartbeat(extra = '') {
  if (DRY) return;
  const hb = heartbeatIssue();
  if (!hb) { log('no swarm:heartbeat issue: run scripts/bootstrap.mjs'); return; }
  // "beat:" changes every time: GitHub ignores an identical edit, so without it a worker on one long task looks dead
  const body = `<!-- swarm:heartbeat id=${ME} -->\nbeat: ${new Date().toISOString()}\nmodel: ${MODEL_LABEL}\nmodel_id: ${MODEL_ID || 'unknown'} (${MODEL_SOURCE})${MODEL !== CONFIGURED ? `\nmodel_mismatch: configured ${CONFIGURED}, running ${MODEL}` : ''}\nquota: ${quotaUntil > Date.now() ? `limited until ${new Date(quotaUntil).toISOString()}` : 'ok'}${extra ? `\n${extra}` : ''}`;
  if (!hbCommentId) {
    const comments = ghJson(['api', `repos/${REPO}/issues/${hb.number}/comments`, '--paginate']) || [];
    hbCommentId = comments.find((c) => (c.body || '').startsWith(`<!-- swarm:heartbeat id=${ME} -->`))?.id || null;
  }
  if (hbCommentId) gh(['api', '-X', 'PATCH', `repos/${REPO}/issues/comments/${hbCommentId}`, '-f', `body=${body}`], { allowFail: true });
  else hbCommentId = JSON.parse(gh(['api', '-X', 'POST', `repos/${REPO}/issues/${hb.number}/comments`, '-f', `body=${body}`]) || '{}').id || null;
}
const paused = () => labelsOf(heartbeatIssue() || {}).includes('swarm:paused');

// learned routing from the published dashboard data (GROWTH 4); falls back to agents.json
async function preferredLanes() {
  const [owner, name] = REPO.split('/');
  const url = cfg.status_url || `https://${owner}.github.io/${name}/status.json`;
  try {
    const r = await fetch(url, { signal: AbortSignal.timeout(8000) });
    if (r.ok) { const s = await r.json(); if (!s.demo && s.learning?.prefer?.[ME]) return s.learning.prefer[ME]; }
  } catch { /* offline or not published yet */ }
  return me.prefer_lanes || [];
}

// task tier (PROTOCOL → Task tiers): growth, council and research work is always judgment; no tier label = judgment
const JUDGMENT_ALWAYS = ['type:council', 'type:research', 'type:tool', 'type:balance', 'rule-trial', 'source:retro'];
const tierOf = (i) => (labelsOf(i).some((l) => JUDGMENT_ALWAYS.includes(l)) || !labelsOf(i).includes('tier:execution') ? 'judgment' : 'execution');

// a ballot file of mine already on main for this council (its ballot issue is closed, so the open-issue check can't see it)
function votedAlready(id) {
  const dir = join(root, 'design/decisions');
  const d = existsSync(dir) ? readdirSync(dir).find((n) => n.startsWith(`${id}-`)) : null;
  return Boolean(d && existsSync(join(dir, d, 'ballots', `${ME}.md`)));
}

// council seat rules (swarm/COUNCIL.md): one seat per stage per worker, research ≠ proposer, kind balance
function councilAllowed(issue, all) {
  const d = /^(D-\d+) (Research|Proposal [A-Z]|Ballot):/.exec(issue.title);
  if (!d) return true;
  if (!sitsOnCouncil(MODEL)) return false;
  const [, id, stage] = d;
  const mine = all.filter((i) => i.title.startsWith(`${id} `) && i.number !== issue.number && pick(i, 'agent:') === ME)
    .map((i) => /^D-\d+ (Research|Proposal|Ballot)/.exec(i.title)?.[1]);
  if (stage.startsWith('Proposal')) {
    if (mine.includes('Proposal')) return false; // one proposal each
    // at least council.claude_proposers_min of the proposals go to Claude-family workers (NEFER, 2026-12-08)
    const min = roster.council?.claude_proposers_min || 0;
    if (min > 0 && familyOf(MODEL) !== 'claude') {
      const others = all.filter((i) => i.number !== issue.number && i.title.startsWith(`${id} Proposal`))
        .map((i) => pick(i, 'agent:')).filter((a) => a && familyOf(currentModel(a)) !== 'claude').length;
      if (others >= (roster.council?.proposers || 3) - min) return false;
    }
    return true;
  }
  if (stage === 'Ballot') return !mine.includes('Ballot') && !votedAlready(id); // one ballot each, also after earlier ballots merged
  return true;
}

const BALLOT_RE = /^D-\d+ Ballot:/;
const HAS_VOTERS = roster.workers.some((w) => w.ballots_only);
async function chooseTask() {
  const open = ghJson(['issue', 'list', '--repo', REPO, '--state', 'open', '--json', 'number,title,labels,body,createdAt', '--limit', '300']) || [];
  const openNums = new Set(open.map((i) => i.number));
  const ready = open.filter((i) => labelsOf(i).includes('status:ready'));
  const prefer = await preferredLanes();
  const tools = new Set([...(machine.extra_tools || []), ...(agentCfg.capabilities || []), ...(me.tools || [])]); // me.tools: per-worker tools in agents.json (tool:sfx, 2026-12-10)
  const ok = (i) => {
    const deps = /depends on\s*:?\s*((?:#\d+[\s,and]*)+)/i.exec(i.body || '');
    if (deps && [...deps[1].matchAll(/#(\d+)/g)].some((m) => openNums.has(Number(m[1])))) return false;
    const need = labelsOf(i).filter((l) => l.startsWith('tool:')).map((l) => l.slice(5));
    if (need.some((t) => !tools.has(t))) return false;
    // small-work workers (max_size "small", e.g. the Haiku tier) claim ONLY size:small tasks (speed-up 2026-12-11)
    if (MAX_SIZE === 'small' && !labelsOf(i).includes('size:small')) return false;
    // smaller models (agents.json -> models.<m>.deny_lanes / deny_labels / max_estimate_min) never claim taste work,
    // visual lanes, hero art, re-scoped or high-stakes tasks, or anything estimated past their limit, however the task
    // is tiered (NEFER 2026-12-11: Haiku may take medium tasks, but only what it can do well)
    const M = roster.models?.[CONFIGURED] || {};
    if ((M.deny_lanes || []).some((l) => labelsOf(i).includes(`lane:${l}`))) return false;
    if ((M.deny_labels || []).some((l) => labelsOf(i).includes(l))) return false;
    const estMin = Number(((i.body || '').match(/Estimate:\s*~?(\d+)\s*min/i) || [])[1]);
    if (M.max_estimate_min && estMin > M.max_estimate_min) return false;
    if (!myTiers.includes(tierOf(i))) return false;
    if (labelsOf(i).includes('type:council') && !councilAllowed(i, open)) return false;
    // ballots go to voter workers only (agents.json → council, NEFER 2026-12-07); voters take nothing else
    const isBallot = BALLOT_RE.test(i.title);
    if (me.ballots_only ? !isBallot : isBallot && HAS_VOTERS) return false;
    return true;
  };
  const rank = (i) => {
    const L = labelsOf(i), lane = pick(i, 'lane:');
    // judgment-capable workers take judgment work first, so execution work is left for the execution-only workers
    const tj = myTiers.includes('judgment') && tierOf(i) === 'execution' ? 0.5 : 0;
    // everyone else takes size:small work last at the same priority, so the stronger models go to the harder work
    const ts = MAX_SIZE !== 'small' && L.includes('size:small') ? 0.25 : 0;
    // sent-back work (`resume`) goes before every fresh task, so open PRs finish instead of piling up (2026-12-12: 133 open);
    // inside each group the usual order applies
    const sentBack = L.includes('resume') ? 0 : 10;
    const tier = sentBack + (L.includes('priority:high') ? 0 : prefer.includes(lane) ? 2 + prefer.indexOf(lane) / 100 : 3) + tj + ts;
    return [tier, i.createdAt];
  };
  // WIP cap (NEFER 2026-12-13): at or over wip_cap open PRs, take only sent-back work (conflicts, failed tests), urgent
  // tasks and ballots, so finished work merges before new work starts. Under the cap nothing changes.
  const cap = Number(cfg.wip_cap) || 0;
  const unfinished = (i) => { const L = labelsOf(i); return L.includes('resume') || L.includes('priority:high') || BALLOT_RE.test(i.title); };
  const openPrs = cap ? (ghJson(['pr', 'list', '--repo', REPO, '--state', 'open', '--json', 'number', '--limit', '300'], { allowFail: true }) || []).length : 0;
  const capped = cap > 0 && openPrs >= cap;
  if (capped) log(`${openPrs} open PRs (cap ${cap}): only sent-back and urgent tasks`);
  const cands = ready.filter((i) => ok(i) && (!capped || unfinished(i))).sort((a, b) => { const [ta, ca] = rank(a), [tb, cb] = rank(b); return ta - tb || ca.localeCompare(cb); });
  return { task: cands[0] || null, prefer, count: cands.length };
}

async function claim(issue) {
  gh(['issue', 'edit', String(issue.number), '--repo', REPO, '--add-label', `status:claimed,agent:${ME}`, '--remove-label', 'status:ready']);
  await sleep(cfg.claim_wait_seconds * 1000);
  const fresh = ghJson(['issue', 'view', String(issue.number), '--repo', REPO, '--json', 'labels']);
  const agents = labelsOf(fresh).filter((l) => l.startsWith('agent:')).map((l) => l.slice(6));
  const winner = agents.sort((a, b) => order(a) - order(b))[0];
  if (winner !== ME) {
    gh(['issue', 'edit', String(issue.number), '--repo', REPO, '--remove-label', `agent:${ME}`], { allowFail: true });
    log(`lost #${issue.number} to ${winner}`);
    // the "winner" may have backed off too (#522): if nobody holds the task a moment later, put it back
    await sleep(2000 + Math.random() * 4000);
    const after = labelsOf(ghJson(['issue', 'view', String(issue.number), '--repo', REPO, '--json', 'labels'], { allowFail: true }) || {});
    if (after.includes('status:claimed') && !after.some((l) => l.startsWith('agent:'))) {
      gh(['issue', 'edit', String(issue.number), '--repo', REPO, '--remove-label', 'status:claimed', '--add-label', 'status:ready'], { allowFail: true });
      const url = gh(['issue', 'comment', String(issue.number), '--repo', REPO, '--body', `Claim race: reset to ready\n\n${SIGN}`], { allowFail: true });
      // both losers can get here at once: the later comment is deleted, so one remains
      const id = Number(/issuecomment-(\d+)/.exec(url || '')?.[1]);
      const comments = id ? ghJson(['api', `repos/${REPO}/issues/${issue.number}/comments`, '--paginate'], { allowFail: true }) || [] : [];
      const mine = comments.find((c) => c.id === id);
      if (mine && comments.some((c) => c.id < id && c.body.startsWith('Claim race:') && Date.parse(mine.created_at) - Date.parse(c.created_at) < MIN)) {
        gh(['api', '-X', 'DELETE', `repos/${REPO}/issues/comments/${id}`], { allowFail: true });
      }
      log(`#${issue.number} was left with no owner: reset to ready`);
    }
    return false;
  }
  return true;
}

// ---------- freeing a task branch from a stale worktree (#676); `--check-worktree` runs the scripted check ----------
// release / pause: abort an unfinished merge or rebase, then detach so the branch is free for the next worker.
// `git` is (dir, args, opts) => output|null (allowFail semantics). Returns the steps it ran, in order.
function freeBranch(git, dir) {
  const steps = [];
  for (const [name, args] of [['merge --abort', ['merge', '--abort']], ['rebase --abort', ['rebase', '--abort']], ['checkout --detach', ['checkout', '-q', '--detach']]]) {
    git(dir, args, { allowFail: true });
    steps.push(name);
  }
  return steps;
}

// `git worktree list --porcelain` -> [{ path, branch }] (branch null when detached)
function parseWorktrees(porcelain) {
  return String(porcelain || '').split(/\r?\n\r?\n/).map((blk) => {
    const path = /^worktree (.+)$/m.exec(blk)?.[1];
    const branch = /^branch refs\/heads\/(.+)$/m.exec(blk)?.[1] || null;
    return path ? { path: path.trim(), branch } : null;
  }).filter(Boolean);
}

const usedByPath = (msg) => /(?:is already used by worktree|is already checked out) at '([^']+)'/.exec(String(msg))?.[1] || null;
const norm = (p) => String(p).replace(/\\/g, '/').replace(/\/+$/, '').toLowerCase();

// pure decision for the "already used by worktree at <path>" failure:
//   detach  = the other worktree belongs to a worker that holds no claim on this task
//   release = it belongs to a worker that holds the task (or to no known worker): never touch it
function otherWorktreeAction({ path, porcelain, workerIds, issueLabels, me }) {
  const wanted = norm(path);
  const entry = parseWorktrees(porcelain).find((w) => norm(w.path) === wanted);
  const owner = [...workerIds].sort((a, b) => b.length - a.length).find((id) => wanted.split('/').pop() === id.toLowerCase());
  if (!entry || !owner || owner === me) return { action: 'release', owner: owner || null, reason: 'not another known worker\'s worktree' };
  if (issueLabels.includes(`agent:${owner}`)) return { action: 'release', owner, reason: `${owner} holds the task` };
  return { action: 'detach', owner, path: entry.path };
}

function worktreeCheck() {
  let bad = 0;
  const ok = (name, cond) => { console.log(`${cond ? 'ok  ' : 'FAIL'} ${name}`); if (!cond) bad++; };
  const calls = [];
  const steps = freeBranch((dir, args) => { calls.push(`${dir}:${args.join(' ')}`); return ''; }, '/wt/a');
  ok('release: aborts merge, aborts rebase, then detaches, in that order',
    steps.join(',') === 'merge --abort,rebase --abort,checkout --detach' && calls[0] === '/wt/a:merge --abort' && calls[2] === '/wt/a:checkout -q --detach');
  const porcelain = 'worktree C:/work/main\nHEAD abc\nbranch refs/heads/main\n\nworktree C:/work/swarm/nefer-claude-11\nHEAD def\nbranch refs/heads/task/482-x\n';
  const ids = ['nefer-claude-1', 'nefer-claude-11', 'nefer-claude-9'];
  const path = usedByPath("fatal: 'task/482-x' is already used by worktree at 'C:/work/swarm/nefer-claude-11'");
  ok('error text gives the other worktree path', path === 'C:/work/swarm/nefer-claude-11');
  const base = { path, porcelain, workerIds: ids, me: 'nefer-claude-9' };
  const a = otherWorktreeAction({ ...base, issueLabels: ['status:claimed', 'agent:nefer-claude-9'] });
  ok('already used, owner holds no claim: detach that worktree', a.action === 'detach' && a.owner === 'nefer-claude-11');
  const b = otherWorktreeAction({ ...base, issueLabels: ['status:claimed', 'agent:nefer-claude-11'] });
  ok('already used, owner holds the claim: release, never touch it', b.action === 'release');
  const c = otherWorktreeAction({ ...base, path: 'C:/elsewhere/manual', issueLabels: [] });
  ok('already used by an unknown checkout: release', c.action === 'release');
  const d = otherWorktreeAction({ ...base, path: 'C:/work/swarm/nefer-claude-1', porcelain: porcelain + '\nworktree C:/work/swarm/nefer-claude-1\nbranch refs/heads/task/482-x\n', issueLabels: ['agent:nefer-claude-11'] });
  ok('worker id matching is exact (claude-1 is not claude-11)', d.action === 'detach' && d.owner === 'nefer-claude-1');
  process.exit(bad ? 1 : 0);
}

// ---------- worktree: one checkout per worker, so two workers on a machine never collide ----------
const base = resolve(root, cfg.workdir);
const wt = join(base, ME);
const logs = join(base, 'logs', ME);
function prepareWorktree(issue) {
  mkdirSync(logs, { recursive: true });
  git(root, ['fetch', '--prune', 'origin']);
  if (!existsSync(join(wt, '.git'))) git(root, ['worktree', 'add', '--detach', wt, 'origin/main']);
  git(wt, ['fetch', '--prune', 'origin']);
  if (git(wt, ['status', '--porcelain'])) {
    // leftover work from a crash: park it on a local side branch, never on someone's task branch (PROTOCOL Recovery)
    const parked = `parked/${ME}-${Date.now()}`;
    git(wt, ['checkout', '-b', parked]);
    git(wt, ['add', '-A']);
    git(wt, ['commit', '-m', `parked by runner before #${issue.number}`, '--no-verify'], { allowFail: true });
    log(`parked uncommitted work on ${parked}`);
  }
  const existing = git(wt, ['branch', '-r', '--list', `origin/task/${issue.number}-*`]).split('\n').map((s) => s.trim()).filter(Boolean)[0];
  if (existing) {
    const local = existing.replace(/^origin\//, '');
    try { git(wt, ['checkout', '-B', local, existing]); }
    catch (e) {
      // another worktree still holds the branch (a worker stopped mid-task, #676): free it when its worker holds no claim, retry once
      const other = usedByPath(e.message);
      if (!other) throw e;
      const labels = labelsOf(ghJson(['issue', 'view', String(issue.number), '--repo', REPO, '--json', 'labels']) || {});
      const d = otherWorktreeAction({ path: other, porcelain: git(wt, ['worktree', 'list', '--porcelain'], { allowFail: true }), workerIds: roster.workers.map((w) => w.id), issueLabels: labels, me: ME });
      if (d.action !== 'detach') throw new Error(`${local} is held by the worktree at ${other} (${d.reason}); releasing the claim`);
      log(`${local} was held by ${d.owner}'s worktree with no claim: freeing it`);
      freeBranch(git, d.path);
      git(wt, ['checkout', '-B', local, existing]);
    }
    return local;
  }
  git(wt, ['checkout', '--detach', 'origin/main']);
  return null;
}

// ---------- the prompt ----------
const TOOL_LIST = `- \`node scripts/agent-tools.mjs whoami\`: who you are, your task and branch
- \`node scripts/agent-tools.mjs sync\`: fetches \`origin/main\` and merges it into your task branch (keeps main's \`*.uid\`/\`*.import\` automatically; on conflicts prints the files, then run \`sync\` a second time after removing markers to complete the merge)
- \`node scripts/agent-tools.mjs status\`: posts .swarm/status.md as your status comment (Plan checklist, **Now:**, **Log**)
- \`node scripts/agent-tools.mjs checkpoint\`: commits everything and pushes your branch (.swarm/commit.txt = message, optional)
- \`node scripts/agent-tools.mjs test --changed\`: runs only the headless Godot tests related to your branch's changes (changed/added tests, and tests naming or referencing a changed script, scene or folder); prints which it chose. Run it before every push to a PR. Do NOT run the whole suite (\`test\` alone) locally: it is too slow, and CI runs it in 4 shards on your PR
- \`node scripts/agent-tools.mjs test --only test_a.gd,test_b.gd\`: runs just these test files (names or globs); add \`--changed\` to run both sets (if you can only type exact commands: list them in .swarm/test-only.txt and run \`test --changed\`)
- \`node scripts/agent-tools.mjs capture\`: renders proof shots from game/tools/shots/task-<n>.json, uploads them, prints the image links
- \`node scripts/agent-tools.mjs blender\`: runs Blender headless with .swarm/blender.json { "file", "script" }
- \`node scripts/agent-tools.mjs precheck --task <n> --body .swarm/pr.md\`: runs the PR guard's rules on your branch and PR body draft; resets stray generated \`*.import\`/\`*.uid\`/\`.godot\` files from other lanes to origin/main; lists anything else it would fail. Run it before \`gh pr create\` and before every push to an open PR, and fix every line it prints
- \`node scripts/agent-tools.mjs submit\`: runs precheck (refuses on failure), then commits, pushes and opens the PR from .swarm/pr.md, sets status:review
- \`node scripts/agent-tools.mjs block\`: blocked, with .swarm/blocked.md (a **Blocked:** line)
- \`node scripts/agent-tools.mjs infeasible\`: can't be done, with .swarm/infeasible.md (**Infeasible / Evidence / Closest possible**)`;
const TOOLS_ONLY = (issue) => `# Your commands (the ONLY ones you can run)
You cannot run any other shell command: it will be refused and end your session immediately. **To list or search files, ALWAYS use your built-in file tools (\`list_dir\`, \`find_by_name\`, \`grep_search\`, \`read_file\`) — NEVER call \`run_command\` with \`ls\`, \`dir\`, \`Get-ChildItem\`, \`git\`, or \`gh\`.** **Only read and write files inside your checkout** (your working directory): opening anything outside it (e.g. ~/.gemini/skills, other folders) is refused and also ends your session. **Never open anything under \`.git/\`** (it points outside your checkout); \`node scripts/agent-tools.mjs whoami\` tells you your branch and task. The skills you need are in the repo under \`.claude/skills/\`. Type these exactly, nothing added:
${TOOL_LIST}
Write the input files in .swarm/ (they are never committed), then run the command. Branch, commits, pushes, labels and the PR are done for you by these tools; don't try git or gh yourself.`;
const TOOLS_OPTIONAL = `# Shortcuts (optional for you)
These fixed commands do the protocol steps for you and avoid mistakes:
${TOOL_LIST}`;
function buildPrompt(issue, branch) {
  const lane = pick(issue, 'lane:');
  const type = pick(issue, 'type:');
  const isResume = labelsOf(issue).includes('resume');
  const rules = me.kind === 'gemini' ? 'GEMINI.md' : 'CLAUDE.md';
  return `You are worker **${ME}**, running **${MODEL_LABEL}**, on ${me.person}'s machine (${machine.gpu || '?'}, ${machine.vram_gb || '?'} GB) in the Anomaly swarm. You may claim tiers: ${myTiers.join(', ')}.
Identify yourself: end every issue comment, status comment and PR body you write with the line \`${SIGN}\`. If anyone asks who you are, answer with that line.${myTiers.includes('judgment') ? '' : '\nYou take execution tasks only: if the task leaves a choice open, set status:blocked with **Blocked: needs decision: <what>** and stop. Never guess.'}
The runner has already claimed this task for you. Your working directory is your own checkout of ${REPO}.

# Task #${issue.number}: ${issue.title}
Labels: ${labelsOf(issue).filter((l) => !l.startsWith('status:')).join(', ')}
${agentCfg.tools_mode === 'agent-tools'
    ? (branch ? 'This task was started before: continue from the first unchecked Plan step in its status comment. Your branch is already checked out.' : 'Your branch is set up for you (whoami shows it).')
    : branch ? `This task was started before: continue on the existing branch \`${branch}\` from the first unchecked Plan step in its status comment.` : `Create the branch \`task/${issue.number}-<short-name>\` from origin/main.`}${isResume ? '\n**Resume task:** run `node scripts/agent-tools.mjs sync` first to merge `origin/main` into your branch (if conflicts are listed, edit out the conflict markers and run `node scripts/agent-tools.mjs sync` a second time to complete the merge) before continuing or running tests.' : ''}

${(issue.body || '').trim()}

${agentCfg.tools_mode === 'agent-tools' ? TOOLS_ONLY(issue) : TOOLS_OPTIONAL}

# How to work (all of it is in the repo; read before starting)
The Contracts thread (#5, signal/field/action names you must use exactly) and the Decisions thread are copied into \`.swarm/contracts.md\` and \`.swarm/decisions.md\`: read them instead of the issues.
1. ${rules}, then swarm/PROTOCOL.md and swarm/GROWTH.md. ${type === 'council' ? 'This is a council task: read swarm/COUNCIL.md and the brief in design/decisions/.' : `Then kb/INDEX.md${lane ? ` and swarm/lanes/${lane}.md` : ''}.`}
2. Post your status comment on #${issue.number} (format in PROTOCOL → Status comment) with your Plan, and keep its **Now:** line current.
3. Push your branch after every finished Plan step. Tests: run \`node scripts/agent-tools.mjs test --changed\` (plus \`--only <file>\` for any test the task names) before pushing; a new test must first be seen to FAIL without your fix, then pass. Run them once when the work is done, and again only after a fix. Godot runs take turns on this laptop: \`[queue] waiting\` is normal, and exit code 75 means it never started (not a failure; try again later). Never run the whole suite locally: CI runs it in 4 shards on your PR, and if CI fails on your PR, fixing it is part of this task. Before you open a PR (\`gh pr create\`) and before each push to an open PR, run \`node scripts/agent-tools.mjs precheck --task ${issue.number} --body <your PR body file>\` and fix what it lists (empty References, missing Learned line, out-of-lane files; a changed existing test is only a note: explain it in the PR). The task is not accepted for \`status:review\` while precheck fails.
4. **Before you open the PR**, check yourself; a miss sends the task back and costs a whole new session:
   - every Done-when item is met (tick each one in your status comment against what you built);
   - your new test exercises the task's own example numbers (the values the task names), not only values you picked;
   - anything the player sees or hears is instanced from a real level, the player, the HUD or an autoload, not only from a proof scene;
   - every file you changed is in your lane or on the task's Touches line (if not, undo it, or block);
   - you changed existing tests only if the task names them.
5. Finish with ONE of:
   - a PR from \`.github/pull_request_template.md\` (Closes #${issue.number}, a Proof of the cheapest kind that shows the change (table at the top of kb/guides/proof-capture.md), a Learned line), then set \`status:review\` on the issue;
   - \`status:blocked\` with a **Blocked:** line, if you need something from another lane or the orchestrator;
   - \`outcome:infeasible\` + \`status:blocked\` with **Infeasible / Evidence / Closest possible** lines, if it can't be done as written. That counts as done. Never fake a pass.
6. Stay inside this task's scope. Never edit protected files (GROWTH S3), never push to main, never merge, never remove labels other than your own status changes.
7. Stop when the task is in review, blocked or infeasible. Don't start another task: the runner does that.

Session limits: about ${cfg.task_timeout_minutes} minutes for this task. If you run out of time, push what you have and update the status comment so the next attempt can continue.`;
}

// ---------- running the agent ----------
// the agent process tree dies with the runner: a crash must never leave an orphan agent working in the checkout
let currentChild = null;
function killTree(child) { if (!child || child.exitCode !== null) return; if (IS_WIN) run('taskkill', ['/pid', String(child.pid), '/T', '/F'], { allowFail: true }); else child.kill('SIGTERM'); }
for (const sig of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(sig, () => { killTree(currentChild); process.exit(130); });
process.on('exit', () => killTree(currentChild));
process.on('uncaughtException', (e) => { console.error(e); killTree(currentChild); process.exit(1); });
function runAgent(prompt, issue, attempt) {
  return new Promise((resolveP) => {
    const logFile = join(logs, `${issue.number}-${attempt}.log`);
    writeFileSync(logFile, `# ${now()} #${issue.number} attempt ${attempt}\n`);
    // model args go before Gemini's -p prompt arg, at the end for Claude
    const pIdx = me.kind === 'gemini' ? agentCfg.args.indexOf('-p') : -1;
    let args = pIdx >= 0 ? [...agentCfg.args.slice(0, pIdx), ...modelArgs, ...agentCfg.args.slice(pIdx)] : [...agentCfg.args, ...modelArgs];
    if (agentCfg.prompt_via === 'file') {
      // agy takes the prompt only as an argument: write the task to a file and point at it (no command-line length or quoting limits)
      // inside the checkout (.swarm/ is git-ignored): an extra --add-dir workspace makes agy run commands from THAT folder
      const promptFile = join(wt, '.swarm', 'task-prompt.md');
      writeFileSync(promptFile, prompt);
      writeFileSync(join(logs, `${issue.number}-${attempt}.task.md`), prompt); // copy for the log
      const extra = [];
      if (agentCfg.settings) { const sf = join(logs, 'agy-settings.json'); writeFileSync(sf, JSON.stringify(agentCfg.settings)); extra.push('--settings', sf); }
      args = [...extra, ...args, agentCfg.prompt_file_line.replace('{file}', promptFile)];
    }
    const env = { ...process.env, SWARM_WORKER_ID: ME, SWARM_MODEL: MODEL_LABEL };
    const child = IS_WIN
      ? spawn(process.env.ComSpec || 'cmd.exe', ['/d', '/s', '/c', [agentCfg.command, ...args].map(qWin).join(' ')], { cwd: wt, env, windowsVerbatimArguments: true })
      : spawn(agentCfg.command, args, { cwd: wt, env });
    currentChild = child;
    let tail = '', head = '';
    const onData = (b) => { const s = b.toString(); appendFileSync(logFile, s); tail = (tail + s).slice(-20000); if (head.length < 8000) head += s; };
    child.stdout.on('data', onData); child.stderr.on('data', onData);
    if (agentCfg.prompt_via === 'stdin') { child.stdin.write(prompt); child.stdin.end(); }
    const timer = setTimeout(() => {
      appendFileSync(logFile, `\n# runner: timeout after ${cfg.task_timeout_minutes} min\n`);
      if (IS_WIN) run('taskkill', ['/pid', String(child.pid), '/T', '/F'], { allowFail: true }); else child.kill('SIGTERM');
    }, cfg.task_timeout_minutes * MIN);
    child.on('close', (code) => { clearTimeout(timer); currentChild = null; resolveP({ code, tail, head, logFile }); });
    child.on('error', (e) => { clearTimeout(timer); currentChild = null; resolveP({ code: -1, tail: String(e), logFile }); });
  });
}

// Waits for the task PR's CI and returns the failing test lines, or null when green, absent or not in review.
async function waitForPrCi(n) {
  const st = ghJson(['issue', 'view', String(n), '--repo', REPO, '--json', 'labels,state']);
  if (!st || st.state === 'CLOSED' || !labelsOf(st).includes('status:review')) return null;
  const pr = (ghJson(['pr', 'list', '--repo', REPO, '--state', 'open', '--json', 'number,headRefName']) || []).find((p) => p.headRefName.startsWith(`task/${n}-`));
  if (!pr) return null;
  const until = Date.now() + 35 * MIN;
  while (Date.now() < until) {
    // a long CI queue parks finished workers for 35 min with tasks waiting (2026-12-12): take the next task instead;
    // a red build then goes back through the orchestrator
    const queued = (ghJson(['run', 'list', '--repo', REPO, '--workflow', 'game-build.yml', '--status', 'queued', '--limit', '50', '--json', 'databaseId']) || []).length;
    if (queued > 15) { log(`#${n}: ${queued} builds queued, not waiting for CI`); return null; }
    await new Promise((r) => setTimeout(r, MIN));
    // a minute after the push GitHub may have no checks yet, and gh exits with an error then
    const checks = ghJson(['pr', 'checks', String(pr.number), '--repo', REPO, '--json', 'name,state,link'], { allowFail: true }) || [];
    const ci = checks.filter((c) => /^(tests|build)/.test(c.name));
    if (!ci.length || ci.some((c) => !['SUCCESS', 'FAILURE', 'SKIPPED', 'NEUTRAL', 'CANCELLED'].includes(c.state))) continue;
    const bad = ci.filter((c) => c.state === 'FAILURE');
    if (!bad.length) return null;
    const lines = new Set();
    const excerpts = [];
    const seen = new Set(); // the test shards are jobs of one run: read each run's failed log once
    for (const c of bad) {
      const run = /runs\/(\d+)/.exec(c.link || '')?.[1];
      if (!run || seen.has(run)) continue;
      seen.add(run);
      const out = (() => { try { return execFileSync('gh', ['run', 'view', run, '--repo', REPO, '--log-failed'], { encoding: 'utf8', maxBuffer: 1 << 26 }); } catch { return ''; } })();
      for (const l of out.split('\n')) if (/\bFAIL\b|SCRIPT ERROR|Parse Error/.test(l) && !/display server/.test(l)) lines.add(l.replace(/^.*?Z /, '').slice(0, 300));
      const ex = failedLogExcerpt(out);
      if (ex) excerpts.push(`--- ${c.name} (gh run view ${run} --log-failed, filtered tail) ---\n${ex}`);
    }
    // workers can't read CI logs themselves (2026-12-12: they guessed at the cause): paste the failing part, ~8 KB at most
    const head = [...lines].slice(0, 15).join('\n') || `${bad.map((c) => c.name).join(', ')} failed (see the PR checks)`;
    let tail = excerpts.join('\n\n');
    const room = Math.max(2000, 8000 - head.length);
    if (tail.length > room) tail = `${tail.slice(0, room)}\n[… cut at ~8 KB]`;
    return tail ? `${head}\n\n${tail}` : head;
  }
  return null; // CI too slow: leave it to the reviewer
}

// The useful end of a `gh run view --log-failed` dump: lines that name an error, failure or assertion plus two lines
// of context around each, last 60 of them (the plain last 60 lines when nothing matches). Job/step/time prefixes dropped.
function failedLogExcerpt(out) {
  const lines = String(out || '').split(/\r?\n/).map((l) => l.replace(/^[^\t]*\t[^\t]*\t/, '').replace(/^\d{4}-\d\d-\d\dT[\d:.]+Z ?/, '').slice(0, 300)).filter((l) => l.trim());
  if (!lines.length) return '';
  const hit = /\b(FAIL(ED|URE)?|ERROR|Error|error|assert|Assert|expected|Expected|SCRIPT ERROR|Parse Error)\b|##\[error\]|exit code [1-9]/;
  const keep = new Set();
  lines.forEach((l, i) => { if (hit.test(l) && !/display server/.test(l)) for (let k = Math.max(0, i - 2); k <= Math.min(lines.length - 1, i + 2); k++) keep.add(k); });
  const picked = keep.size ? [...keep].sort((a, b) => a - b).map((i) => lines[i]) : lines;
  return picked.slice(-60).join('\n');
}

// A `resume` task sent back by scripts/merge-pr.mjs only because its PR conflicts with main: try `agent-tools sync`
// without an agent session (2026-12-12: each such send-back cost a full session). Returns true when the branch is
// merged with main, pushed and back in status:review; false (nothing pushed, merge aborted) means run the agent as usual.
const SENT_BACK_CONFLICT = /^Sent back: PR #(\d+) needs main merged in \(code conflicts\)/;
const NOT_A_SENDBACK = (b) => /^<!-- swarm:(metrics|status|heartbeat)/.test(b) || /^Claim race:/.test(b);
function mechanicalResume(issue, branch) {
  if (!branch || !labelsOf(issue).includes('resume')) return false;
  const comments = (ghJson(['api', `repos/${REPO}/issues/${issue.number}/comments`, '--paginate'], { allowFail: true }) || []).map((c) => (c.body || '').trim());
  const latest = comments.filter((b) => !NOT_A_SENDBACK(b)).pop() || '';
  const prNum = SENT_BACK_CONFLICT.exec(latest)?.[1];
  if (!prNum) return false;
  const pr = ghJson(['pr', 'view', prNum, '--repo', REPO, '--json', 'state,headRefName'], { allowFail: true });
  if (!pr || pr.state !== 'OPEN' || pr.headRefName !== branch) return false;
  log(`#${issue.number}: sent back for conflicts with main only: trying agent-tools sync without an agent session`);
  // the runner's own agent-tools (current main), run in the task checkout: it works on process.cwd()
  const out = run('node', [join(root, 'scripts', 'agent-tools.mjs'), 'sync'], { cwd: wt, allowFail: true });
  const merging = git(wt, ['rev-parse', '-q', '--verify', 'MERGE_HEAD'], { allowFail: true });
  if (out === null || merging || /with conflicts/i.test(out)) {
    git(wt, ['merge', '--abort'], { allowFail: true });
    log(`#${issue.number}: real conflicts remain: handing it to the agent`);
    return false;
  }
  if (git(wt, ['merge-base', '--is-ancestor', 'origin/main', 'HEAD'], { allowFail: true }) === null) return false;
  if (git(wt, ['push', 'origin', `HEAD:${branch}`], { allowFail: true }) === null) return false;
  const L = labelsOf(ghJson(['issue', 'view', String(issue.number), '--repo', REPO, '--json', 'labels']) || {});
  const drop = ['status:claimed', 'resume'].filter((l) => L.includes(l));
  // review keeps the agent: label (PROTOCOL → labels), so the task stays this worker's while it waits
  gh(['issue', 'edit', String(issue.number), '--repo', REPO, '--add-label', 'status:review', ...(drop.length ? ['--remove-label', drop.join(',')] : [])], { allowFail: true });
  gh(['issue', 'comment', String(issue.number), '--repo', REPO, '--body', `Synced with main by ${ME}'s runner, no agent session: \`node scripts/agent-tools.mjs sync\` merged \`origin/main\` into \`${branch}\` with no conflicts left (the send-back was for conflicts only). Pushed; PR #${prNum} is back in review.\n${SIGN}`], { allowFail: true });
  log(`#${issue.number}: synced and pushed without an agent session; back in review`);
  return true;
}

const RESCOPE_AFTER = 2; // failed or blocked attempts before a task goes back to the orchestrator (speed-up 2026-12-11)
function finish(issue, started, result, attempt, priorFails = 0) {
  const minutes = Math.round((Date.now() - started) / MIN);
  const seen = parseModelIds(result.head || '').ids;
  if (seen.length) adoptModel(seen, ''); // the run itself says which model served it
  const fresh = ghJson(['issue', 'view', String(issue.number), '--repo', REPO, '--json', 'labels,state']);
  const L = labelsOf(fresh);
  let outcome = fresh.state === 'CLOSED' ? 'review'
    : L.includes('outcome:infeasible') ? 'infeasible'
    : L.includes('status:review') ? 'review'
    : L.includes('status:blocked') ? 'blocked' : 'released';
  // a task never stays in review while the guard's rules fail: run precheck on the PR body and send it back to the worker
  if (outcome === 'review' && fresh.state !== 'CLOSED' && !L.includes('outcome:infeasible')) {
    const bodyFile = join(wt, '.swarm', 'pr-final.md');
    const prs = ghJson(['pr', 'list', '--repo', REPO, '--state', 'open', '--json', 'headRefName,body']) || [];
    const mine = prs.find((p) => p.headRefName.startsWith(`task/${issue.number}-`));
    if (mine) {
      writeFileSync(bodyFile, mine.body || '');
      let failed = null;
      try { execFileSync('node', ['scripts/agent-tools.mjs', 'precheck', '--task', String(issue.number), '--body', bodyFile], { cwd: wt, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }); }
      catch (e) { failed = String(e.stdout || e.stderr || e.message).trim(); }
      if (failed) {
        gh(['issue', 'edit', String(issue.number), '--repo', REPO, '--remove-label', 'status:review'], { allowFail: true });
        gh(['issue', 'comment', String(issue.number), '--repo', REPO, '--body', `Not in review yet: \`precheck\` (the guard's rules) fails on this branch.\n\n${failed.slice(0, 1500)}\n\nFix these, run \`node scripts/agent-tools.mjs precheck\` until it passes, then submit again.\n${SIGN}`], { allowFail: true });
        outcome = 'released';
      }
    }
  }
  // only a run that stopped short can have hit a usage limit: a finished run's log may mention "quota" or contain "429" in an id
  const quotaHit = outcome === 'released' && (cfg.quota_patterns[me.kind] || []).some((p) => new RegExp(p, 'i').test(result.tail.slice(-4000)));
  if (quotaHit) { quotaUntil = parseReset(result.tail) || Date.now() + cfg.quota_backoff_minutes * MIN; recheckModel = true; }
  // the second failed or blocked attempt: stop retrying, the orchestrator re-scopes (splits, clarifies or re-tiers) the task
  const rescope = !quotaHit && (outcome === 'released' || outcome === 'blocked') && priorFails + 1 >= RESCOPE_AFTER;
  if (rescope) {
    const drop = [`agent:${ME}`, 'status:claimed', 'status:ready', 'resume'].filter((l) => L.includes(l));
    gh(['issue', 'edit', String(issue.number), '--repo', REPO, ...(drop.length ? ['--remove-label', drop.join(',')] : []), '--add-label', 'status:blocked,needs:rescope'], { allowFail: true });
    log(`#${issue.number}: ${priorFails + 1} failed/blocked attempts → status:blocked + needs:rescope`);
    gh(['issue', 'comment', String(issue.number), '--repo', REPO, '--body', `Two attempts failed: sent to the orchestrator to re-scope.${outcome === 'released' ? ` (This attempt: ${result.code === 0 ? 'agent stopped before review' : `agent exit ${result.code}`} after ${minutes} min; the branch, if pushed, has the work so far.)` : ''}\n${SIGN}`], { allowFail: true });
  } else if (outcome === 'released') {
    const keep = quotaHit && quotaUntil - Date.now() <= cfg.keep_claim_if_reset_within_minutes * MIN;
    if (!keep) {
      gh(['issue', 'edit', String(issue.number), '--repo', REPO, '--remove-label', `agent:${ME},status:claimed`, '--add-label', 'status:ready,resume'], { allowFail: true });
      gh(['issue', 'comment', String(issue.number), '--repo', REPO, '--body', `Released by ${ME}'s runner after ${minutes} min (${quotaHit ? 'usage limit' : result.code === 0 ? 'agent stopped before review' : `agent exit ${result.code}`}). The branch, if pushed, has the work so far.\n${SIGN}`], { allowFail: true });
    } else outcome = 'paused';
  }
  gh(['issue', 'comment', String(issue.number), '--repo', REPO, '--body',
    `<!-- swarm:metrics worker=${ME} model=${MODEL} model_id=${MODEL_ID || 'unknown'} attempt=${attempt} minutes=${minutes} outcome=${outcome} quota_hits=${quotaHit ? 1 : 0} exit=${result.code} -->\n_Runner: attempt ${attempt}, ${minutes} min, ${outcome}._\n${SIGN}`], { allowFail: true });
  log(`#${issue.number} → ${outcome} after ${minutes} min${quotaHit ? ' (usage limit)' : ''}. Log: ${result.logFile}`);
  // let go of the task branch: git allows a branch in only one worktree, and another worker may take this task next
  // an unfinished merge or rebase is aborted first, or it keeps the branch held (#676); pushed work stays on the remote branch
  if (outcome !== 'paused') freeBranch(git, wt); // a paused task is resumed by this worker from its held branch
  return { outcome, quotaHit };
}

// ---------- usage limits straight from the CLI (agy usage), before claiming ----------
function checkUsage() {
  if (!agentCfg.usage_command) return null;
  const out = run(agentCfg.command, agentCfg.usage_command, { allowFail: true });
  if (!out) return null;
  const row = agentCfg.usage_row?.[roster.models?.[MODEL]?.family] || agentCfg.usage_row?.[me.kind];
  let until = 0;
  for (const line of out.split(/\r?\n/)) {
    const [label, what, pct, reset] = line.split('\t');
    if (row && label?.trim() !== row) continue;
    const left = parseFloat(pct);
    if (Number.isFinite(left) && left <= (agentCfg.min_remaining_pct ?? 5) && reset && new Date(reset) > new Date()) until = Math.max(until, new Date(reset).getTime());
  }
  return until || null;
}

// ---------- which model is really running? ask the CLI, not the model and not the config ----------
async function detectModel() {
  const probeArgs = cfg.probe?.[me.kind];
  if (!probeArgs) return { ids: [], note: 'no probe configured for this kind' };
  const pIdx = me.kind === 'gemini' ? probeArgs.indexOf('-p') : -1;
  const args = pIdx >= 0 ? [...probeArgs.slice(0, pIdx), ...modelArgs, ...probeArgs.slice(pIdx)] : [...probeArgs, ...modelArgs];
  const out = await new Promise((res) => {
    const child = IS_WIN
      ? spawn(process.env.ComSpec || 'cmd.exe', ['/d', '/s', '/c', [agentCfg.command, ...args].map(qWin).join(' ')], { windowsVerbatimArguments: true })
      : spawn(agentCfg.command, args);
    let buf = '';
    child.stdout.on('data', (b) => { buf += b; });
    child.stdin.end();
    const t = setTimeout(() => { if (IS_WIN) run('taskkill', ['/pid', String(child.pid), '/T', '/F'], { allowFail: true }); else child.kill(); }, (cfg.probe.timeout_seconds || 120) * 1000);
    child.on('close', () => { clearTimeout(t); res(buf); });
    child.on('error', () => { clearTimeout(t); res(''); });
  });
  return parseModelIds(out);
}
function adoptModel(ids, note) {
  const known = ids.map((id) => [id, modelFromId(id)]).find(([, m]) => m);
  if (known) { [MODEL_ID, MODEL] = known; MODEL_SOURCE = 'detected'; }
  else if (ids.length) { MODEL_ID = ids[0]; MODEL = 'unknown'; MODEL_SOURCE = 'detected, unrecognised'; }
  else { MODEL_SOURCE = `configured, unverified${note ? `: ${note}` : ''}`; }
  // an unrecognised model gets probation abilities (roster.mjs fallback): execution only, no council
  MODEL_LABEL = MODEL === 'unknown' ? `unrecognised model ${MODEL_ID}` : modelLabel(MODEL);
  myTiers = tiersOf(MODEL);
  SIGN = `— ${ME} (${MODEL_LABEL})`;
  if (MODEL !== CONFIGURED) log(`WARNING: configured ${CONFIGURED} but the CLI reports ${MODEL_ID || '?'} → acting as ${MODEL_LABEL} (tiers: ${myTiers.join(', ')})`);
  else log(`model: ${MODEL_LABEL} (${MODEL_SOURCE}${MODEL_ID ? `, ${MODEL_ID}` : ''})`);
}

// ---------- pick up runner changes between tasks (#600) ----------
const RUNNER_FILES = ['scripts/worker.mjs', 'scripts/agent-tools.mjs', 'scripts/pr-guard.mjs', 'swarm/agents.json'];
// pure decision: reload only when the runner holds no task (held = a task kept through a usage limit) and main changed a runner file
const shouldReload = ({ held, changed, dry = false, once = false }) => !held && !dry && !once && Boolean(changed);
const START_SHA = (!DRY && !flag('no-reload')) ? git(root, ['rev-parse', 'HEAD'], { allowFail: true }) : null;
function runnerChangedOnMain() {
  if (!START_SHA) return false;
  if (git(root, ['fetch', '-q', 'origin', 'main'], { allowFail: true }) === null) return false; // offline: try again after the next task
  // git diff --quiet exits 1 on a difference: run() maps that to null with allowFail, any success means "no change"
  return git(root, ['diff', '--quiet', START_SHA, 'origin/main', '--', ...RUNNER_FILES], { allowFail: true }) === null;
}
// returns a promise that settles when the re-spawned runner exits, or null when no reload happened
function reloadIfRunnerChanged(held) {
  if (!START_SHA || !shouldReload({ held, changed: held ? false : runnerChangedOnMain(), once: ONCE })) return null;
  log(`runner changed on main: reloading (${Math.max(0, Math.round((END - Date.now()) / MIN))} min of the session left)`);
  try { git(root, ['checkout', '-q', '--detach', 'origin/main']); } catch (e) { log(`reload skipped, checkout failed: ${String(e.message).slice(0, 200)}`); return null; }
  return new Promise((res) => {
    const child = spawn(process.execPath, process.argv.slice(1), { stdio: 'inherit', detached: false, env: { ...process.env, SWARM_END_AT: String(END) } });
    process.removeAllListeners('SIGINT');
    process.on('SIGINT', () => { child.kill('SIGINT'); });
    child.on('exit', (code) => res(code ?? 0));
    child.on('error', (e) => { log(`reload failed: ${e.message}`); res(1); });
  });
}

// ---------- main loop ----------
async function main() {
  for (const [cmd, a] of [['git', ['--version']], ['gh', ['auth', 'status']]]) {
    if (run(cmd, a, { allowFail: true }) === null) { console.error(`${cmd} is missing or not logged in (${cmd} ${a.join(' ')})`); process.exit(2); }
  }
  if (!DRY && !flag('no-probe')) { const { ids, note } = await detectModel(); adoptModel(ids, note); }
  else MODEL_SOURCE = 'configured, unverified (no probe)';
  let lastProbe = Date.now();
  log(`${MODEL_LABEL} worker on ${REPO}, session ${HOURS} h${DRY ? ' (dry run)' : ''}`);
  let hbTimer = null;
  // a failed heartbeat (network) is logged and retried next interval; it never ends the session
  const safeHeartbeat = () => { try { heartbeat(); } catch (e) { log(`heartbeat failed, will retry: ${String(e.message).slice(0, 200)}`); } };
  if (!DRY) { safeHeartbeat(); hbTimer = setInterval(safeHeartbeat, cfg.heartbeat_minutes * MIN); }
  const stop = () => { if (hbTimer) clearInterval(hbTimer); log('stopping'); process.exit(0); };
  process.on('SIGINT', stop);

  let held = null; // a task kept through a short usage limit (PROTOCOL Recovery)
  while (Date.now() < END) {
    if (quotaUntil > Date.now()) { log(`usage limit: waiting until ${new Date(quotaUntil).toLocaleTimeString()}`); heartbeat(); await sleep(Math.min(quotaUntil - Date.now(), 10 * MIN)); continue; }
    // subscriptions can quietly fall back to a weaker model: re-check after a limit, and every few hours
    if (!DRY && !flag('no-probe') && (recheckModel || Date.now() - lastProbe > (cfg.probe?.recheck_hours || 3) * 3_600_000)) {
      const { ids, note } = await detectModel(); adoptModel(ids, note); recheckModel = false; lastProbe = Date.now(); heartbeat();
    }
    if (!DRY && paused()) { log('swarm paused: not claiming'); await sleep(cfg.idle_poll_minutes * MIN); continue; }
    const usageUntil = DRY ? null : checkUsage();
    if (usageUntil) { quotaUntil = usageUntil; log(`usage nearly used up: resting until ${new Date(usageUntil).toLocaleString()}`); continue; }
    let task, prefer = [], count = 0;
    if (held) { task = held; held = null; log(`resuming #${task.number} after the usage limit`); }
    else ({ task, prefer, count } = await chooseTask());
    if (!task) { log('nothing claimable'); if (DRY || ONCE || EXIT_IDLE) break; await sleep(cfg.idle_poll_minutes * MIN); continue; }
    if (DRY) {
      log(`would claim #${task.number} ${task.title} (${count} claimable; lanes in order: ${prefer.join(' → ') || 'none'})`);
      console.log('\n----- prompt -----\n' + buildPrompt(task, null));
      break;
    }
    const resumed = labelsOf(task).includes(`agent:${ME}`) && task.resumedFromHold;
    if (!resumed) { if (!(await claim(task))) continue; log(`claimed #${task.number} ${task.title}`); }
    let branch;
    try { branch = prepareWorktree(task); } catch (e) {
      log(`worktree failed: ${e.message}`);
      gh(['issue', 'comment', String(task.number), '--repo', REPO, '--body', `Released by ${ME}'s runner: could not set up the task branch (${String(e.message).slice(0, 300)}).\n${SIGN}`], { allowFail: true });
      gh(['issue', 'edit', String(task.number), '--repo', REPO, '--remove-label', `agent:${ME},status:claimed`, '--add-label', 'status:ready'], { allowFail: true });
      await sleep(cfg.idle_poll_minutes * MIN); continue;
    }
    const slug = task.title.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 30) || 'task';
    mkdirSync(join(wt, '.swarm'), { recursive: true });
    writeFileSync(join(wt, '.swarm', 'task.json'), JSON.stringify({ issue: task.number, title: task.title, branch: branch || `task/${task.number}-${slug}`, worker: ME, model: MODEL_LABEL, repo: REPO }, null, 2));
    // the shared threads, readable offline: Antigravity workers can't call gh, so they'd never see a contract
    for (const [label, file, title] of [['swarm:contracts', 'contracts.md', 'Contracts'], ['swarm:decisions', 'decisions.md', 'Decisions']]) {
      try {
        const th = ghJson(['issue', 'list', '--repo', REPO, '--label', label, '--state', 'open', '--json', 'number,body', '--limit', '1'])?.[0];
        if (!th) continue;
        const cs = ghJson(['api', `repos/${REPO}/issues/${th.number}/comments`, '--paginate']) || [];
        writeFileSync(join(wt, '.swarm', file), `# ${title} (issue #${th.number}, copied by the runner at ${new Date().toISOString()})

${th.body || ''}

${cs.map((c) => c.body).join('\n\n---\n\n')}
`);
      } catch (e) { log(`could not copy ${title}: ${String(e.message).slice(0, 120)}`); }
    }
    const metrics = (ghJson(['api', `repos/${REPO}/issues/${task.number}/comments`, '--paginate']) || []).map((c) => c.body || '').filter((b) => b.includes('<!-- swarm:metrics'));
    const attempt = 1 + metrics.length;
    // earlier attempts that failed (released without a usage limit) or ended blocked: the re-scope rule counts these
    const priorFails = metrics.filter((b) => /outcome=(released|blocked)\b/.test(b) && !/quota_hits=[1-9]/.test(b)).length;
    heartbeat(`task: #${task.number}`);
    const started = Date.now();
    // a send-back for conflicts with main only: merged and pushed by the runner, no agent session (null result)
    const mech = mechanicalResume(task, branch);
    let result = mech ? null : await runAgent(buildPrompt(task, branch), task, attempt);
    // CI gate (2026-12-11: ~30 of 50 send-backs were PRs whose own CI was already red). Before the reviewer spends a
    // run on it, wait for this PR's checks (no model quota is used while waiting); if a test or the build failed,
    // give the same worker one fix round with the failing lines, on the same branch.
    const ciFail = await waitForPrCi(task.number);
    if (ciFail) {
      log(`#${task.number}: PR CI failed, fix round`);
      const fixPrompt = `${buildPrompt(task, branch)}\n\n## Your PR's CI failed: fix it now\nYou already opened the PR for this task and set status:review. CI on it failed:\n\n\`\`\`\n${ciFail}\n\`\`\`\n\nFix the cause on the same branch (don't loosen a test to make it pass unless the test itself is wrong; say so in the PR), run the failing tests with \`node scripts/agent-tools.mjs test --only <file>\`, push, and keep status:review. If it isn't yours to fix (main is red, a flaky test), say so in a status comment and stop.`;
      result = await runAgent(fixPrompt, task, `${attempt}-ci`);
    }
    let outcome = 'review';
    // mechanical sync with green CI: nothing ran, so no metrics comment; just let go of the branch
    if (mech && !result) freeBranch(git, wt);
    else ({ outcome } = finish(task, started, result, attempt, priorFails));
    if (outcome === 'paused') held = { ...task, resumedFromHold: true, labels: [...(task.labels || []), { name: `agent:${ME}` }] };
    heartbeat();
    if (ONCE) break;
    const reloaded = reloadIfRunnerChanged(held);
    if (reloaded) { if (hbTimer) clearInterval(hbTimer); process.exit(await reloaded); }
  }
  if (hbTimer) clearInterval(hbTimer);
  log('session over');
}
if (flag('check-worktree')) worktreeCheck();
else main().catch((e) => { console.error(e); process.exit(1); });
