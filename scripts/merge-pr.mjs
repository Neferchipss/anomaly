#!/usr/bin/env node
// The orchestrator's merge step, done by a script instead of by hand (no model tokens spent on git).
//
//   node scripts/merge-pr.mjs <pr> "<one-line verdict>"      bring up to date, wait for CI, mark, merge
//   node scripts/merge-pr.mjs <pr> --sync-only               only bring the branch up to date with main
//
// 1. Merges origin/main into the PR branch in a private worktree (../anomaly-swarm/orch-merge).
//    Conflicts only in append-style tables (any INDEX.md, swarm/lanes/*.md) are resolved by keeping
//    both sides. Any other conflict: the task goes back to its worker (status:ready + resume, comment
//    naming the files) and the script stops for this PR.
// 2. Pushes, waits for the PR's checks (build runs the headless tests on the PR merged with main).
// 3. Posts the review marker for the exact head sha, squash-merges, deletes the branch.
// Exit code: 0 merged (or synced), 2 sent back / checks failed, 1 error.
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';

const [prArg, ...rest] = process.argv.slice(2);
const PR = Number(prArg);
const SYNC_ONLY = rest.includes('--sync-only');
const VERDICT = rest.filter((a) => a !== '--sync-only').join(' ').trim();
if (!PR || (!SYNC_ONLY && !VERDICT)) {
  console.error('usage: node scripts/merge-pr.mjs <pr> "<one-line verdict>" | <pr> --sync-only');
  process.exit(1);
}
const root = resolve(import.meta.dirname, '..');
// next to the main clone (works from any worktree: the orchestrator's cycle checkout lives in ../anomaly-swarm/)
const mainRepo = resolve(execFileSync('git', ['-C', root, 'rev-parse', '--path-format=absolute', '--git-common-dir'], { encoding: 'utf8' }).trim(), '..');
const WT = resolve(mainRepo, '../anomaly-swarm/orch-merge');
const SIG = `— orchestrator (${process.env.SWARM_MODEL || 'orchestrator'})`;
// append-style docs: both sides' new lines are kept (kb guides gain gotcha bullets from many tasks)
const UNION_OK = (f) => /(^|\/)INDEX\.md$/.test(f) || /^swarm\/lanes\/[a-z0-9-]+\.md$/.test(f) || /^kb\/.+\.md$/.test(f) || f === 'CREDITS.md'
  // every task appends its own fields here; the build check re-imports and re-tests the merged result
  || /^game\/core\/tuning\.(gd|tres)$/.test(f);

const sh = (cmd, args, opts = {}) => execFileSync(cmd, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], ...opts }).trim();
const git = (...a) => sh('git', ['-C', WT, ...a]);
const tryGit = (...a) => { try { return git(...a); } catch { return null; } };
const gh = (...a) => sh('gh', a);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (m) => console.log(`#${PR}: ${m}`);

function unionResolve(file) {
  const p = join(WT, file);
  const raw = readFileSync(p, 'utf8');
  const out = raw.split(/(?<=\n)/).filter((l) => !/^(<<<<<<<|=======|>>>>>>>)( |\r?\n|$)/.test(l)).join('');
  writeFileSync(p, out);
}

function sendBack(files, branch) {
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
  log(`sent back (code conflicts: ${files.join(', ')})`);
  process.exit(2);
}

async function main() {
  const pr = JSON.parse(gh('pr', 'view', String(PR), '--json', 'headRefName,state'));
  if (pr.state !== 'OPEN') { log(`not open (${pr.state})`); process.exit(1); }
  const branch = pr.headRefName;
  if (!existsSync(WT)) sh('git', ['-C', mainRepo, 'worktree', 'add', '--detach', WT, 'origin/main']);
  // main moves while we wait for CI (other merges): re-sync and retry a few times
  for (let attempt = 1; attempt <= 8; attempt++) {
    await sync(branch);
    if (SYNC_ONLY) process.exit(0);
    const head = await waitForChecks();
    gh('pr', 'comment', String(PR), '--body', `<!-- swarm:review verdict=pass sha=${head} -->\n${VERDICT}\n\n${SIG}`);
    // run from the detached merge worktree, so gh never tries to switch a local checkout off the deleted branch
    try { sh('gh', ['pr', 'merge', String(PR), '--squash', '--delete-branch'], { cwd: WT }); } catch (e) {
      const st = JSON.parse(gh('pr', 'view', String(PR), '--json', 'state,mergeStateStatus'));
      if (st.state !== 'MERGED') {
        log(`merge attempt ${attempt} failed (${st.mergeStateStatus}): ${String(e.stderr || e.message).split('\n')[0]}`);
        if (st.mergeStateStatus === 'BEHIND' || /expected|not up to date/i.test(String(e.stderr))) continue;
        process.exit(1);
      }
    }
    log('merged');
    return;
  }
  log('gave up: main kept moving'); process.exit(1);
}

// Godot sidecars (*.uid, *.import) the PR adds for files it doesn't add or change itself: generated by a
// Godot run, out of lane, and they fail the guard. Main has its own copies (#199).
function dropStraySidecars() {
  const diff = git('diff', '--name-status', 'origin/main...HEAD').split('\n').filter(Boolean).map((l) => l.split('\t'));
  const touched = new Set(diff.map(([, p]) => p));
  const stray = diff.filter(([st, p]) => st === 'A' && /\.(uid|import)$/.test(p) && !touched.has(p.replace(/\.(uid|import)$/, ''))).map(([, p]) => p);
  // a PR made only of sidecars adds them on purpose (e.g. #199): leave it alone
  if (!stray.length || stray.length === diff.length) return false;
  git('rm', '-q', '--cached', ...stray);
  git('commit', '-q', '-m', `Drop ${stray.length} stray Godot sidecar file(s) (generated, out of this task's scope)`);
  for (const p of stray) tryGit('clean', '-qf', '--', p);
  log(`dropped stray sidecars: ${stray.join(', ')}`);
  return true;
}

async function sync(branch) {
  git('fetch', '-q', 'origin', branch, 'main');
  tryGit('merge', '--abort');
  git('checkout', '-q', '-f', '--detach', `origin/${branch}`);
  git('clean', '-qfd');
  let changed = dropStraySidecars();
  if (tryGit('merge-base', '--is-ancestor', 'origin/main', 'HEAD') === null) {
    if (tryGit('merge', '--no-edit', 'origin/main') === null) {
      const files = git('diff', '--name-only', '--diff-filter=U').split('\n').filter(Boolean);
      const hard = files.filter((f) => !UNION_OK(f));
      if (hard.length) { git('merge', '--abort'); sendBack(hard, branch); }
      for (const f of files) unionResolve(f);
      git('add', ...files);
      git('commit', '-q', '--no-edit');
      log(`kept both sides in ${files.join(', ')}`);
    }
    changed = true;
  }
  if (changed) {
    git('push', '-q', 'origin', `HEAD:${branch}`);
    log('brought up to date with main');
    await sleep(20_000);
  }
}

// waits until the PR's current head has its required checks, none pending; exits 2 on a failure
async function waitForChecks() {
  for (let i = 0; i < 90; i++) {
    const v = JSON.parse(gh('pr', 'view', String(PR), '--json', 'headRefOid,statusCheckRollup'));
    // newest run per check name (a rerun or a second trigger adds entries for the same head)
    const latest = new Map();
    for (const c of (v.statusCheckRollup || []).filter((x) => x.name)) {
      const prev = latest.get(c.name);
      if (!prev || String(c.startedAt || '') > String(prev.startedAt || '')) latest.set(c.name, c);
    }
    const runs = [...latest.values()];
    const done = runs.length >= 2 && runs.every((c) => c.status === 'COMPLETED' || c.state);
    if (done) {
      const bad = runs.filter((c) => !['SUCCESS', 'NEUTRAL', 'SKIPPED'].includes(c.conclusion || c.state));
      if (bad.length) { log(`checks failed: ${bad.map((c) => `${c.name}=${c.conclusion || c.state}`).join(', ')}`); process.exit(2); }
      return v.headRefOid;
    }
    await sleep(10_000);
  }
  log('checks never finished'); process.exit(1);
}
main().catch((e) => { console.error(e.message); process.exit(1); });
