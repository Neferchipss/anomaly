#!/usr/bin/env node
// Orchestrator launcher: keeps the orchestrator (swarm/ORCHESTRATOR.md) running for a session.
// It watches the board cheaply with `gh` and only wakes the orchestrator model when something changed,
// the ready queue runs low, or it has been quiet too long: Opus on a subscription is the scarcest resource.
//
//   node scripts/orchestrator.mjs              run a session (runner.json → orchestrator.session_hours)
//   node scripts/orchestrator.mjs --once       one cycle now, then stop
//   node scripts/orchestrator.mjs --dry        show what would wake it and the prompt; runs nothing
//
// Runs on the orchestrator's machine with that machine's gh login (shared with the workers there): GitHub can't
// tell agents apart, so merges are checked by the review marker + merge audit (swarm/GROWTH.md S3).
import { readFileSync, writeFileSync, mkdirSync, existsSync, appendFileSync, openSync } from 'node:fs';
import { execFileSync, spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { dirname, join, resolve } from 'node:path';
import { createHash } from 'node:crypto';
import { roster, modelLabel, modelFromId } from './roster.mjs';
import { spawnCli, parseReset, parseModelIds } from './agent-cli.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const cfg = JSON.parse(readFileSync(join(root, 'swarm/runner.json'), 'utf8'));
const O = cfg.orchestrator;
const me = roster.orchestrator;
const flag = (k) => process.argv.includes(`--${k}`);
const arg = (k) => { const i = process.argv.indexOf(`--${k}`); return i > 0 ? process.argv[i + 1] : null; };
const DRY = flag('dry'), ONCE = flag('once');
const MIN = 60_000;
const END = Date.now() + Number(arg('hours') || O.session_hours) * 3_600_000;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (...a) => console.log(`[${new Date().toLocaleTimeString()}] orchestrator:`, ...a);

const run = (cmd, args, opts = {}) => {
  try { return execFileSync(cmd, args, { encoding: 'utf8', stdio: ['pipe', 'pipe', 'pipe'], ...opts }).trim(); } catch (e) {
    if (opts.allowFail) return null; throw new Error(`${cmd} ${args.join(' ')}: ${String(e.stderr || e.message).slice(0, 300)}`);
  }
};
const REPO = arg('repo') || process.env.GITHUB_REPOSITORY || /github\.com[:/](.+?)(?:\.git)?$/.exec(run('git', ['-C', root, 'remote', 'get-url', 'origin'], { allowFail: true }) || '')?.[1];
if (!REPO) { console.error('No GitHub repo: run from a clone with an origin remote, or pass --repo owner/name'); process.exit(2); }
const ghJson = (args) => JSON.parse(run('gh', [...args, '--repo', REPO]) || '[]');

const CONFIGURED = arg('model') || me.model;
let MODEL = CONFIGURED, MODEL_ID = null;
const modelArgsCfg = cfg.models?.[CONFIGURED];
const modelArgs = (Array.isArray(modelArgsCfg) ? modelArgsCfg : modelArgsCfg?.claude) || []; // per-CLI shape since #80
const label = () => modelLabel(MODEL);

// ---------- board snapshot (no model involved) ----------
function snapshot() {
  const issues = ghJson(['issue', 'list', '--state', 'open', '--json', 'number,title,updatedAt,labels', '--limit', '300']);
  const prs = ghJson(['pr', 'list', '--state', 'open', '--json', 'number,title,updatedAt,reviewDecision', '--limit', '100']);
  const names = (i) => i.labels.map((l) => l.name);
  const hb = issues.find((i) => names(i).includes('swarm:heartbeat'));
  const work = issues.filter((i) => i !== hb); // heartbeats change every 5 min: not a reason to wake
  const ready = work.filter((i) => names(i).includes('status:ready')).length;
  // what wakes a cycle: label/status changes, new or closed items, and comments only on to:orchestrator issues.
  // Plain updatedAt would wake it on every worker status comment (NEFER 2026-12-08: coordination token budget).
  const key = (x) => { const ls = (x.labels || []).map((l) => l.name).sort(); return `${x.number}:${ls.includes('to:orchestrator') ? x.updatedAt : ''}:${ls.join(',')}${x.reviewDecision || ''}`; };
  const items = new Map([...work.map((i) => [`#${i.number}`, { key: key(i), text: `#${i.number} ${i.title} [${names(i).filter((n) => /^(status|needs|outcome|priority):/.test(n)).join(', ')}]` }]),
    ...prs.map((p) => [`PR${p.number}`, { key: key(p), text: `PR #${p.number} ${p.title}${p.reviewDecision ? ` (${p.reviewDecision})` : ''}` }])]);
  const paused = hb ? names(hb).includes('swarm:paused') : false;
  const ballotsOpen = work.filter((i) => /^D-\d+ Ballot:/.test(i.title) && names(i).includes('status:ready') && !names(i).some((n) => n.startsWith('agent:'))).length;
  return { items, ready, ballotsOpen, prs: prs.length, blocked: work.filter((i) => names(i).includes('status:blocked')).length, paused,
    hash: createHash('sha1').update([...items.values()].map((v) => v.key).sort().join('|')).digest('hex') };
}

// ---------- heartbeat as id=orchestrator ----------
let hbId = null, quotaUntil = 0;
function heartbeat(extra = '') {
  if (DRY) return;
  const hb = ghJson(['issue', 'list', '--label', 'swarm:heartbeat', '--state', 'open', '--json', 'number', '--limit', '1'])[0];
  if (!hb) return;
  const body = `<!-- swarm:heartbeat id=orchestrator -->\nmodel: ${label()}\nmodel_id: ${MODEL_ID || 'unknown'}\nquota: ${quotaUntil > Date.now() ? `limited until ${new Date(quotaUntil).toISOString()}` : 'ok'}${extra ? `\n${extra}` : ''}`;
  if (!hbId) hbId = JSON.parse(run('gh', ['api', `repos/${REPO}/issues/${hb.number}/comments`, '--paginate']) || '[]').find((c) => (c.body || '').startsWith('<!-- swarm:heartbeat id=orchestrator -->'))?.id || null;
  if (hbId) run('gh', ['api', '-X', 'PATCH', `repos/${REPO}/issues/comments/${hbId}`, '-f', `body=${body}`], { allowFail: true });
  else hbId = JSON.parse(run('gh', ['api', '-X', 'POST', `repos/${REPO}/issues/${hb.number}/comments`, '-f', `body=${body}`]) || '{}').id || null;
}

// ---------- the orchestrator's own checkout ----------
const wt = join(resolve(root, cfg.workdir), 'orchestrator');
const logs = join(resolve(root, cfg.workdir), 'logs', 'orchestrator');

// ---------- voters (NEFER 2026-12-08): start this machine's ballots_only workers when ballots are open ----------
// The cycle's model can't launch processes, so the runner does it. Voters take one ballot each and exit when none is left.
const voters = new Map(); // id -> child process
function startVoters(open) {
  if (!open || DRY) return;
  const mine = roster.workers.filter((w) => w.ballots_only && w.machine === me.machine && !voters.has(w.id));
  for (const w of mine.slice(0, open)) {
    mkdirSync(join(logs, 'voters'), { recursive: true });
    const fd = openSync(join(logs, 'voters', `${w.id}.log`), 'a');
    const child = spawn(process.execPath, [join(root, 'scripts/worker.mjs'), '--worker', w.id, '--hours', '2'], { cwd: root, env: process.env, detached: true, stdio: ['ignore', fd, fd] });
    voters.set(w.id, child);
    child.on('exit', () => voters.delete(w.id));
    child.unref();
    log(`started voter ${w.id} (${open} ballot(s) open)`);
  }
}
function freshCheckout() {
  mkdirSync(logs, { recursive: true });
  run('git', ['-C', root, 'fetch', '--prune', 'origin']);
  if (!existsSync(join(wt, '.git'))) run('git', ['-C', root, 'worktree', 'add', '--detach', wt, 'origin/main']);
  run('git', ['-C', wt, 'fetch', '--prune', 'origin']);
  if (run('git', ['-C', wt, 'status', '--porcelain'])) { run('git', ['-C', wt, 'stash', 'push', '-u', '-m', `orchestrator leftovers ${new Date().toISOString()}`]); log('stashed leftover edits from the last cycle'); }
  run('git', ['-C', wt, 'checkout', '--detach', 'origin/main']);
}

function prompt(changes, s, reason) {
  return `You are the **orchestrator** of the Anomaly swarm, running **${label()}**. Sign everything you write on GitHub with \`— orchestrator (${label()})\`.
Your checkout is a fresh copy of origin/main. You keep no memory between cycles: the board, the shared threads and the repo are your memory.

Run ONE cycle of swarm/ORCHESTRATOR.md now (read it first, then CLAUDE.md, swarm/PROTOCOL.md, swarm/GROWTH.md, swarm/COUNCIL.md as needed), then stop.
Woken because: ${reason}.
Board now: ${s.ready} ready, ${s.blocked} blocked, ${s.prs} open PRs${s.paused ? ', SWARM PAUSED' : ''}.
${changes.length ? `Changed since your last cycle:\n${changes.slice(0, 60).map((c) => `- ${c}`).join('\n')}${changes.length > 60 ? `\n- …and ${changes.length - 60} more` : ''}` : 'Nothing changed on the board since your last cycle (this is a scheduled check).'}

Hard rules: you never build features. You are the only agent allowed to merge. To merge a PR that passes review: first comment on it \`<!-- swarm:review verdict=pass sha=<the PR's head sha> -->\` with a one-line verdict (the merge audit checks this marker for the exact commit), then \`gh pr merge <n> --squash\`. Your own changes (DESIGN.md, lanes, kb, art bible, scripts) go on a branch \`orch/<topic>\`: first open an issue for it (no lane, \`type:tech\`, a \`Touches: <paths>\` line), then a PR that says \`Closes #<that issue>\` with the template's sections; protected files need the guard:ok label you set. You review and merge it like any PR, with the review marker. Escalate to Nefer as the runbook says. Keep this cycle short: do the top items, leave the rest for the next cycle.`;
}

async function detect() {
  const probe = cfg.probe?.claude;
  if (!probe) return;
  const { out } = await spawnCli(O.command, [...probe, ...modelArgs], { timeoutMs: 120_000 });
  const ids = parseModelIds(out).ids;
  const known = ids.map((id) => [id, modelFromId(id)]).find(([, m]) => m);
  if (known) [MODEL_ID, MODEL] = known;
  log(MODEL === CONFIGURED ? `model: ${label()} (${MODEL_ID || 'unverified'})` : `WARNING: configured ${CONFIGURED}, CLI reports ${MODEL_ID}: running as ${label()}`);
}

async function main() {
  if (!DRY && run('gh', ['auth', 'status'], { allowFail: true }) === null) { console.error('gh is not logged in (kb/guides/worker-setup-windows.md step 2)'); process.exit(2); }
  if (!DRY) await detect();
  // a failed heartbeat (network) is logged and retried next interval; it never ends the session (same as worker.mjs)
  const safeHeartbeat = (extra) => { try { heartbeat(extra); } catch (e) { log(`heartbeat failed, will retry: ${String(e.message).slice(0, 200)}`); } };
  safeHeartbeat();
  if (!DRY) setInterval(() => safeHeartbeat(), cfg.heartbeat_minutes * MIN);
  let last = null, lastCycle = 0;
  while (Date.now() < END) {
    if (quotaUntil > Date.now()) { log(`usage limit: waiting until ${new Date(quotaUntil).toLocaleTimeString()}`); await sleep(Math.min(quotaUntil - Date.now(), 10 * MIN)); continue; }
    // a failed board read (GitHub unreachable) waits one poll and tries again instead of ending the session
    let s;
    try { s = snapshot(); } catch (e) { log(`board read failed, will retry: ${String(e.message).slice(0, 200)}`); await sleep(O.poll_minutes * MIN); continue; }
    startVoters(s.ballotsOpen);
    const changes = last ? [...s.items].filter(([k, v]) => last.items.get(k)?.key !== v.key).map(([, v]) => v.text)
      .concat([...last.items.keys()].filter((k) => !s.items.has(k)).map((k) => `${k} closed or merged`)) : [...s.items.values()].map((v) => v.text);
    const quietFor = (Date.now() - lastCycle) / MIN;
    // batch changes: at least min_gap_minutes between cycles, unless something waits for review or for Nefer's word
    const urgent = changes.some((c) => /status:review|PR #|to:orchestrator/.test(c));
    const gapOk = !last || urgent || quietFor >= (O.min_gap_minutes ?? 15);
    const reason = !last ? 'session start' : !gapOk ? null : changes.length ? `${changes.length} change(s) on the board`
      : s.ready < O.min_ready ? `only ${s.ready} ready tasks (target ${O.min_ready})` : quietFor >= O.max_quiet_minutes ? `${Math.round(quietFor)} min since the last cycle` : null;
    if (!reason) { await sleep(O.poll_minutes * MIN); continue; }
    if (DRY) { log(`would wake: ${reason}`); console.log('\n----- prompt -----\n' + prompt(changes, s, reason)); process.exit(0); }
    try { freshCheckout(); } catch (e) { log(`checkout refresh failed, will retry: ${String(e.message).slice(0, 200)}`); await sleep(O.poll_minutes * MIN); continue; }
    const logFile = join(logs, `${new Date().toISOString().replace(/[:.]/g, '-')}.log`);
    log(`cycle: ${reason}`);
    safeHeartbeat(`cycle: ${reason}`);
    const started = Date.now();
    const { code, out } = await spawnCli(O.command, [...O.args, ...modelArgs], {
      cwd: wt, stdin: prompt(changes, s, reason), timeoutMs: O.cycle_timeout_minutes * MIN,
      env: { ...process.env, SWARM_WORKER_ID: 'orchestrator', SWARM_MODEL: label() },
      onData: (t) => appendFileSync(logFile, t),
    });
    // only a failed cycle can be a usage limit: a finished one may just mention "rate limit" in its report (same as worker.mjs, #76)
    const hit = code !== 0 && (cfg.quota_patterns.claude || []).some((p) => new RegExp(p, 'i').test(out.slice(-4000)));
    if (hit) { quotaUntil = parseReset(out) || Date.now() + cfg.quota_backoff_minutes * MIN; log('usage limit reached'); }
    log(`cycle done in ${Math.round((Date.now() - started) / MIN)} min (exit ${code}). Log: ${logFile}`);
    try { last = snapshot(); } catch (e) { log(`board read failed after the cycle: ${String(e.message).slice(0, 200)}`); } // what the orchestrator itself changed doesn't wake it again
    lastCycle = Date.now();
    safeHeartbeat();
    if (ONCE) break;
    await sleep(O.poll_minutes * MIN);
  }
  log('session over'); process.exit(0);
}
main().catch((e) => { console.error(e); process.exit(1); });
