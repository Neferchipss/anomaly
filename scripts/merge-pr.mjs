#!/usr/bin/env node
// The orchestrator's merge step, done by a script instead of by hand (no model tokens spent on git).
//
//   node scripts/merge-pr.mjs <pr> "<one-line verdict>"        merge (see below)
//   node scripts/merge-pr.mjs <pr> --sync-only                 only bring the branch up to date with main
//   node scripts/merge-pr.mjs --batch <pr> <pr> ... --verdict-file <json>   merge several in order
//   node scripts/merge-pr.mjs --auto-lowrisk                  merge every green low-risk PR (rule trial #573)
//   node scripts/merge-pr.mjs --self-test                     check the low-risk rule on fixed examples
//   add --dry to any of these: print the decision per PR, change nothing
//
// Back to back (#569): `main` no longer requires branches to be up to date, so a PR that GitHub can merge
// cleanly is merged as it is, with no update step and no second CI run:
// 1. Refuses to merge while the latest `game-build` run on main is red (PROTOCOL → Broken main).
// 2. In a private worktree (../anomaly-swarm/orch-merge) drops stray Godot sidecars and checks whether the
//    branch merges with main cleanly. Only on a conflict does it merge main in: conflicts only in
//    append-style docs (any INDEX.md, swarm/lanes/*.md, kb/*.md, CREDITS.md, tuning) keep both sides; any
//    other conflict sends the task back to its worker (status:ready + resume, comment naming the files).
// 3. Waits for the required checks on the PR's current head (returns at once when they're already green).
// 4. Posts the review marker for that exact head sha, squash-merges, deletes the branch. If GitHub still
//    says BEHIND (strict mode back on), it updates the branch and tries again.
// 2a. Holds (does not merge, does not send back) a PR that changes or deletes an existing test on main until it has
//    `guard:ok`: the guard only warns about such edits (2026-12-12), so this is where the label is enforced.
// Exit code: 0 merged (or synced, or dry run), 2 sent back / checks failed, 3 main is red, 4 waiting for guard:ok, 1 error.
import { execFileSync, spawnSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { existingTestEdits } from './pr-guard.mjs';

const argv = process.argv.slice(2);
const DRY = argv.includes('--dry');
const SYNC_ONLY = argv.includes('--sync-only');
const BATCH = argv.includes('--batch');
const vfIdx = argv.indexOf('--verdict-file');
const VERDICT_FILE = vfIdx >= 0 ? argv[vfIdx + 1] : null;
const plain = argv.filter((a, i) => !a.startsWith('--') && !(vfIdx >= 0 && i === vfIdx + 1));
const SELF = import.meta.filename;
const TRIAL = 573;

// ---- low-risk rule (rule trial #573): no game risk, so no orchestrator review ----
// Every file inside a decision's ballots/ or proposals/, a decision's research.md, or kb/** (not the art bible),
// and the task is type:council or type:research, or the PR only touches kb/**. Anything else never is.
const LOWRISK_FILE = (f) => /^design\/decisions\/D-\d+[^/]*\/(ballots|proposals)\/[^/]+$/.test(f)
  || /^design\/decisions\/D-\d+[^/]*\/research\.md$/.test(f)
  || (/^kb\//.test(f) && f !== 'kb/art-bible.md');
function lowRisk(files, taskLabels) {
  if (!files.length) return 'no files';
  const out = files.filter((f) => !LOWRISK_FILE(f));
  if (out.length) return `touches ${out.slice(0, 3).join(', ')}${out.length > 3 ? ` +${out.length - 3}` : ''}`;
  const kbOnly = files.every((f) => f.startsWith('kb/'));
  if (!kbOnly && !taskLabels.some((l) => l === 'type:council' || l === 'type:research')) return 'task is not type:council / type:research';
  return null; // low-risk
}

if (argv.includes('--self-test')) selfTest();
else if (argv.includes('--auto-lowrisk')) autoLowRisk();
else if (BATCH) batch();
else {
  const PR = Number(plain[0]);
  const VERDICT = plain.slice(1).join(' ').trim();
  if (!PR || (!SYNC_ONLY && !DRY && !VERDICT)) {
    console.error('usage: node scripts/merge-pr.mjs <pr> "<one-line verdict>" | <pr> --sync-only | --batch <pr>... --verdict-file <json>  [--dry]');
    process.exit(1);
  }
  single(PR, VERDICT);
}

function selfTest() {
  const C = ['type:council'];
  const cases = [
    [['design/decisions/D-006-fun-layer/ballots/nefer-voter-claude-1.md'], C, true],
    [['design/decisions/D-006-fun-layer/proposals/A.md'], C, true],
    [['design/decisions/D-005-skill-tree/research.md'], ['type:research'], true],
    [['kb/guides/godot-rules.md'], ['type:feature'], true],
    [['kb/art-bible.md'], ['type:research'], false],
    [['design/decisions/D-006-fun-layer/ballots/x.md', 'game/player/player.gd'], C, false], // mixed: never
    [['design/decisions/D-006-fun-layer/brief.md'], C, false],
    [['design/DESIGN.md'], C, false],
    [['design/decisions/D-006-fun-layer/proposals/A.md'], ['type:feature'], false],
    [['kb/x.md', 'scripts/merge-pr.mjs'], C, false],
  ];
  let bad = 0;
  for (const [files, labels, want] of cases) {
    const got = lowRisk(files, labels) === null;
    if (got !== want) bad++;
    console.log(`${got === want ? 'ok  ' : 'FAIL'} ${want ? 'low-risk ' : 'excluded '} ${files.join(' + ')} [${labels}]`);
  }
  console.log(bad ? `${bad} failed` : 'all passed');
  process.exit(bad ? 1 : 0);
}

// ---- auto-lowrisk: merge green low-risk PRs without a review (rule trial #573) ----
function autoLowRisk() {
  const gh = (...a) => execFileSync('gh', a, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
  const prs = JSON.parse(gh('pr', 'list', '--state', 'open', '--limit', '100', '--json', 'number,title,body,files,statusCheckRollup,isDraft'));
  const labelsOf = new Map();
  const taskLabels = (n) => {
    if (!n) return [];
    if (!labelsOf.has(n)) { try { labelsOf.set(n, JSON.parse(gh('issue', 'view', String(n), '--json', 'labels')).labels.map((l) => l.name)); } catch { labelsOf.set(n, []); } }
    return labelsOf.get(n);
  };
  const green = (rollup) => {
    const latest = new Map();
    for (const c of (rollup || []).filter((x) => x.name)) {
      const prev = latest.get(c.name);
      if (!prev || String(c.startedAt || '') > String(prev.startedAt || '')) latest.set(c.name, c);
    }
    const runs = [...latest.values()];
    if (runs.length < 2 || !runs.every((c) => c.status === 'COMPLETED' || c.state)) return 'checks pending';
    const bad = runs.filter((c) => !['SUCCESS', 'NEUTRAL', 'SKIPPED'].includes(c.conclusion || c.state));
    return bad.length ? `checks failed (${bad.map((c) => c.name).join(', ')})` : null;
  };
  const picks = []; const lines = [];
  const proposals = new Map(); // decision folder -> [{pr, ok}]
  for (const pr of prs.sort((a, b) => a.number - b.number)) {
    const files = pr.files.map((f) => f.path);
    const task = Number(/(?:closes|fixes|resolves)\s+#(\d+)/i.exec(pr.body || '')?.[1] || 0);
    let why = pr.isDraft ? 'draft' : lowRisk(files, taskLabels(task));
    if (why) { lines.push(`#${pr.number}: excluded: ${why}`); continue; }
    why = green(pr.statusCheckRollup);
    const dec = /^design\/decisions\/([^/]+)\/proposals\//.exec(files[0])?.[1];
    if (dec && files.every((f) => f.startsWith(`design/decisions/${dec}/proposals/`))) {
      if (!proposals.has(dec)) proposals.set(dec, []);
      proposals.get(dec).push({ pr, why });
      continue;
    }
    if (why) { lines.push(`#${pr.number}: low-risk, waiting: ${why}`); continue; }
    picks.push(pr); lines.push(`#${pr.number}: merge (low-risk, green): ${pr.title.slice(0, 60)}`);
  }
  // blind rule: a council's proposals merge only all together, once all three are open and green
  for (const [dec, list] of proposals) {
    const ready = list.length >= 3 && list.every((x) => !x.why);
    for (const { pr, why } of list) {
      if (ready) { picks.push(pr); lines.push(`#${pr.number}: merge (proposal ${dec}, all ${list.length} green together)`); }
      else lines.push(`#${pr.number}: proposal ${dec}, held: ${list.length} of 3 open${why ? `, this one ${why}` : ', this one green'}`);
    }
  }
  console.log(lines.join('\n'));
  if (!picks.length) { console.log('nothing to merge'); return; }
  const verdict = `auto: low-risk (rule trial #${TRIAL})`;
  const vf = join(resolve(import.meta.dirname, '..'), '.git-auto-lowrisk.json');
  if (DRY) { console.log(`would merge: ${picks.map((p) => `#${p.number}`).join(' ')}`); return; }
  writeFileSync(vf, JSON.stringify(Object.fromEntries(picks.map((p) => [String(p.number), verdict]))));
  const r = spawnSync(process.execPath, [SELF, '--batch', ...picks.map((p) => String(p.number)), '--verdict-file', vf], { encoding: 'utf8', stdio: 'inherit' });
  process.exit(r.status ?? 1);
}

// ---- batch: one child per PR, so one PR's exit never stops the rest ----
function batch() {
  const prs = plain.map(Number).filter(Boolean);
  const verdicts = VERDICT_FILE ? JSON.parse(readFileSync(VERDICT_FILE, 'utf8')) : {};
  if (!prs.length || (!DRY && !VERDICT_FILE)) {
    console.error('usage: node scripts/merge-pr.mjs --batch <pr> <pr> ... --verdict-file <json {"<pr>": "<verdict>"}> [--dry]');
    process.exit(1);
  }
  const NAMES = { 0: DRY ? 'dry run' : 'merged', 1: 'error', 2: 'sent back / checks failed', 3: 'blocked: main is red', 4: 'waiting for guard:ok' };
  const summary = [];
  for (const pr of prs) {
    const v = verdicts[String(pr)];
    if (!DRY && !v) { summary.push(`#${pr}: skipped (no verdict in ${VERDICT_FILE})`); continue; }
    const args = [SELF, String(pr), ...(v ? [v] : []), ...(DRY ? ['--dry'] : [])];
    const r = spawnSync(process.execPath, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
    process.stdout.write(r.stdout || ''); process.stderr.write(r.stderr || '');
    const last = (r.stdout || '').trim().split('\n').pop() || '';
    summary.push(`#${pr}: ${NAMES[r.status] ?? `exit ${r.status}`}${DRY ? ` — ${last.replace(/^#\d+: /, '')}` : ''}`);
    if (r.status === 3) { summary.push('stopping: main is red'); break; }
  }
  console.log(`\nsummary\n${summary.join('\n')}`);
}

// ---- one PR ----
function single(PR, VERDICT) {
  const root = resolve(import.meta.dirname, '..');
  // next to the main clone (works from any worktree: the orchestrator's cycle checkout lives in ../anomaly-swarm/)
  const mainRepo = resolve(execFileSync('git', ['-C', root, 'rev-parse', '--path-format=absolute', '--git-common-dir'], { encoding: 'utf8' }).trim(), '..');
  const WT = resolve(mainRepo, '../anomaly-swarm/orch-merge');
  const SIG = `— orchestrator (${process.env.SWARM_MODEL || 'orchestrator'})`;
  // append-style docs: both sides' new lines are kept (kb guides gain gotcha bullets from many tasks)
  const UNION_OK = (f) => /(^|\/)INDEX\.md$/.test(f) || /^swarm\/lanes\/[a-z0-9-]+\.md$/.test(f) || /^kb\/.+\.md$/.test(f) || f === 'CREDITS.md'
    // every task appends its own fields here; the build check re-imports and re-tests the merged result
    || /^game\/core\/tuning\.(gd|tres)$/.test(f)
    // per-level notes and the music prompt book: every task appends its own section (#503, #496 sent back for these alone)
    || f === 'game/autoload/events.gd' /* signal declarations only: every task appends its own */
    || /^game\/levels\/[^/]+\/README\.md$/.test(f) || f === 'game/audio/music/SUNO-PROMPTS.md';

  const sh = (cmd, args, opts = {}) => execFileSync(cmd, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], ...opts }).trim();
  const git = (...a) => sh('git', ['-C', WT, ...a]);
  const tryGit = (...a) => { try { return git(...a); } catch { return null; } };
  const gh = (...a) => sh('gh', a);
  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
  const log = (m) => console.log(`#${PR}: ${m}`);
  const decide = (m, code = 0) => { log(m); process.exit(code); };

  // the newest finished game-build run on main; red means nothing merges until it's fixed
  function mainIsRed() {
    const runs = JSON.parse(gh('run', 'list', '--branch', 'main', '--workflow', 'game-build', '--limit', '10', '--json', 'conclusion,status,headSha,displayTitle,url'));
    const last = runs.find((r) => r.status === 'completed');
    if (!last || ['success', 'skipped', 'neutral', 'cancelled'].includes(last.conclusion)) return null;
    return `${last.headSha.slice(0, 7)} "${last.displayTitle}" (${last.conclusion}, ${last.url})`;
  }

  function unionResolve(file) {
    const p = join(WT, file);
    const raw = readFileSync(p, 'utf8');
    const out = raw.split(/(?<=\n)/).filter((l) => !/^(<<<<<<<|=======|>>>>>>>)( |\r?\n|$)/.test(l)).join('');
    writeFileSync(p, out);
  }

  function sendBack(files, branch) {
    if (DRY) decide(`needs a fix by its worker (code conflicts: ${files.join(', ')})`, 2);
    const issue = /#(\d+)/.exec(gh('pr', 'view', String(PR), '--json', 'body', '-q', '.body'))?.[1];
    const body = `This PR conflicts with main in code, not just index rows:\n${files.map((f) => `- \`${f}\``).join('\n')}\n\nWhoever picks this up: check out \`${branch}\`, \`git merge origin/main\`, resolve keeping both sides' intent, run the tests, push, and set \`status:review\` again.\n\n${SIG}`;
    gh('pr', 'comment', String(PR), '--body', body);
    if (issue) {
      const labels = JSON.parse(gh('issue', 'view', issue, '--json', 'labels')).labels.map((l) => l.name);
      const drop = labels.filter((l) => l.startsWith('agent:') || l === 'status:review');
      const args = ['issue', 'edit', issue, '--add-label', 'status:ready,resume'];
      if (drop.length) args.push('--remove-label', drop.join(','));
      gh(...args);
      gh('issue', 'comment', issue, '--body', `Sent back: PR #${PR} needs main merged in (code conflicts). Details on the PR.\n\n${SIG}`);
    }
    decide(`sent back (code conflicts: ${files.join(', ')})`, 2);
  }

  // Godot sidecars (*.uid, *.import) the PR adds for files it doesn't add or change itself: generated by a
  // Godot run, out of lane, and they fail the guard. Main has its own copies (#199).
  function dropStraySidecars() {
    const diff = git('diff', '--name-status', 'origin/main...HEAD').split('\n').filter(Boolean).map((l) => l.split('\t'));
    const touched = new Set(diff.map(([, p]) => p));
    const stray = diff.filter(([st, p]) => st === 'A' && /\.(uid|import)$/.test(p) && !touched.has(p.replace(/\.(uid|import)$/, ''))).map(([, p]) => p);
    // a PR made only of sidecars adds them on purpose (e.g. #199): leave it alone
    if (!stray.length || stray.length === diff.length) return false;
    if (DRY) { log(`would drop stray sidecars: ${stray.join(', ')}`); return false; }
    git('rm', '-q', '--cached', ...stray);
    git('commit', '-q', '-m', `Drop ${stray.length} stray Godot sidecar file(s) (generated, out of this task's scope)`);
    for (const p of stray) tryGit('clean', '-qf', '--', p);
    log(`dropped stray sidecars: ${stray.join(', ')}`);
    return true;
  }

  // files that conflict if HEAD were merged with main now (git merge-tree, nothing touched)
  function conflictsWithMain() {
    try { git('merge-tree', '--write-tree', '--name-only', '--no-messages', 'origin/main', 'HEAD'); return []; } catch (e) {
      if (e.status !== 1) throw e;
      return String(e.stdout).trim().split('\n').slice(1).filter(Boolean);
    }
  }

  // full: merge main in even without a conflict (only after GitHub said BEHIND)
  async function sync(branch, full) {
    // worktrees share refs: a fetch racing another worktree's fetch fails with "incorrect old value provided"; retry
    for (let i = 1; ; i++) { try { git('fetch', '-q', 'origin', branch, 'main'); break; } catch (e) { if (i >= 4) throw e; await sleep(3000 * i); } }
    tryGit('merge', '--abort');
    git('checkout', '-q', '-f', '--detach', `origin/${branch}`);
    git('clean', '-qfd');
    let changed = dropStraySidecars();
    const behind = tryGit('merge-base', '--is-ancestor', 'origin/main', 'HEAD') === null;
    const conflicts = behind ? conflictsWithMain() : [];
    if (conflicts.length || (full && behind) || SYNC_ONLY) {
      if (behind && conflicts.length) {
        const hard = conflicts.filter((f) => !UNION_OK(f));
        if (hard.length) sendBack(hard, branch);
      }
      if (DRY) { log(conflicts.length ? `needs update: would keep both sides in ${conflicts.join(', ')}` : 'needs update (behind main)'); return 'update'; }
      if (behind && tryGit('merge', '--no-edit', 'origin/main') === null) {
        const files = git('diff', '--name-only', '--diff-filter=U').split('\n').filter(Boolean);
        const hard = files.filter((f) => !UNION_OK(f));
        if (hard.length) { git('merge', '--abort'); sendBack(hard, branch); }
        for (const f of files) unionResolve(f);
        git('add', ...files);
        git('commit', '-q', '--no-edit');
        log(`kept both sides in ${files.join(', ')}`);
      }
      changed ||= behind;
    }
    if (changed) {
      git('push', '-q', 'origin', `HEAD:${branch}`);
      log('brought up to date with main');
      await sleep(20_000);
      return 'pushed';
    }
    return 'as-is';
  }

  // existing tests on main that the PR (checked out in WT by sync) changes or deletes, while it lacks guard:ok:
  // hold the merge. No send-back and no relabel: the task stays as it is until the orchestrator adds the label.
  function guardOkGate() {
    const files = git('diff', '--name-status', '--no-renames', 'origin/main...HEAD').split('\n').filter(Boolean)
      .map((l) => { const [st, ...p] = l.split('\t'); return { status: st[0], path: p.join('\t') }; });
    const edits = existingTestEdits(files).filter((f) => tryGit('cat-file', '-e', `origin/main:${f.path}`) !== null);
    if (!edits.length) return;
    const labels = JSON.parse(gh('pr', 'view', String(PR), '--json', 'labels')).labels.map((l) => l.name);
    if (labels.includes('guard:ok')) return;
    decide(`waiting for guard:ok: it ${edits.some((f) => f.status === 'D') ? 'changes or deletes' : 'changes'} existing test(s) ${edits.map((f) => f.path).join(', ')}; not merged, not sent back`, 4);
  }

  // the PR's required checks on its current head: {head, state: green|pending|failed, bad}
  function checks() {
    const v = JSON.parse(gh('pr', 'view', String(PR), '--json', 'headRefOid,statusCheckRollup'));
    // newest run per check name (a rerun or a second trigger adds entries for the same head)
    const latest = new Map();
    for (const c of (v.statusCheckRollup || []).filter((x) => x.name)) {
      const prev = latest.get(c.name);
      if (!prev || String(c.startedAt || '') > String(prev.startedAt || '')) latest.set(c.name, c);
    }
    const runs = [...latest.values()];
    const done = runs.length >= 2 && runs.every((c) => c.status === 'COMPLETED' || c.state);
    if (!done) return { head: v.headRefOid, state: 'pending' };
    const bad = runs.filter((c) => !['SUCCESS', 'NEUTRAL', 'SKIPPED'].includes(c.conclusion || c.state));
    return { head: v.headRefOid, state: bad.length ? 'failed' : 'green', bad: bad.map((c) => `${c.name}=${c.conclusion || c.state}`).join(', ') };
  }

  // waits until the required checks on the current head are done; exits 2 on a failure
  // is the PR branch missing commits that are on main? (GitHub compare API; strict mode is off, so it can be)
  let curBranch = '';
  function behindMain() {
    try { return Number(gh('api', `repos/{owner}/{repo}/compare/main...${encodeURIComponent(curBranch)}`, '--jq', '.behind_by')) > 0; } catch { return false; }
  }

  async function waitForChecks(retryBehind = false) {
    for (let i = 0; i < 90; i++) {
      const c = checks();
      // failed on a branch that is behind main: the failure may be main's (e.g. a red main since fixed). Sync once and wait for the new run (#822)
      if (c.state === 'failed' && retryBehind && behindMain()) return null;
      if (c.state === 'failed') decide(`checks failed: ${c.bad}`, 2);
      if (c.state === 'green') return c.head;
      await sleep(10_000);
    }
    decide('checks never finished', 1);
  }

  async function main() {
    const pr = JSON.parse(gh('pr', 'view', String(PR), '--json', 'headRefName,state,title'));
    if (pr.state !== 'OPEN') decide(`not open (${pr.state})`, 1);
    const branch = pr.headRefName;
    curBranch = branch;
    // a red main blocks every merge except the fix itself: an orchestrator PR titled "#<n> Broken main: ..." (or a revert) on an orch/ branch (2026-12-11: #969 deadlocked)
    const fixesMain = /^(#\d+ )?(Broken main:|Revert )/.test(pr.title) && branch.startsWith('orch/');
    if (!SYNC_ONLY && !fixesMain) { const red = mainIsRed(); if (red) decide(`blocked: main is red since ${red}; fix main first (PROTOCOL → Broken main)`, 3); }
    if (!existsSync(WT)) sh('git', ['-C', mainRepo, 'worktree', 'add', '--detach', WT, 'origin/main']);
    let full = false;
    for (let attempt = 1; attempt <= 8; attempt++) {
      const how = await sync(branch, full);
      if (SYNC_ONLY) process.exit(0);
      guardOkGate();
      if (DRY) {
        if (how === 'update') process.exit(0);
        const c = checks();
        decide(c.state === 'green' ? `merge now (checks green on ${c.head.slice(0, 7)})` : c.state === 'pending' ? 'merge after checks finish (pending)' : `blocked: checks failed (${c.bad})`, 0);
      }
      const head = await waitForChecks(!full);
      if (head === null) { log('checks failed on a branch behind main: syncing with main and waiting for a fresh run'); full = true; continue; }
      gh('pr', 'comment', String(PR), '--body', `<!-- swarm:review verdict=pass sha=${head} -->\n${VERDICT}\n\n${SIG}`);
      // run from the detached merge worktree, so gh never tries to switch a local checkout off the deleted branch
      // --match-head-commit: never merge a commit other than the one the marker names
      try { // the squash commit is titled from the PR, never from a worker's leftover commit message (#632 landed as "proposal A: ...")
      sh('gh', ['pr', 'merge', String(PR), '--squash', '--delete-branch', '--match-head-commit', head, '--subject', `${pr.title} (#${PR})`], { cwd: WT }); } catch (e) {
        const st = JSON.parse(gh('pr', 'view', String(PR), '--json', 'state,mergeStateStatus'));
        if (st.state !== 'MERGED') {
          log(`merge attempt ${attempt} failed (${st.mergeStateStatus}): ${String(e.stderr || e.message).split('\n')[0]}`);
          // strict mode still on, or main moved under a pending merge: update the branch this time
          if (st.mergeStateStatus === 'BEHIND' || /expected|not up to date|head/i.test(String(e.stderr))) { full = true; continue; }
          process.exit(1);
        }
      }
      log(`merged (${how === 'as-is' ? 'back to back, no update' : 'after update'})`);
      return;
    }
    decide('gave up: main kept moving', 1);
  }
  main().catch((e) => { console.error(e.message); process.exit(1); });
}
