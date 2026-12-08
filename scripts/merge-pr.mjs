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
const UNION_OK = (f) => /(^|\/)INDEX\.md$/.test(f) || /^swarm\/lanes\/[a-z0-9-]+\.md$/.test(f);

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
  git('fetch', '-q', 'origin', branch, 'main');
  tryGit('merge', '--abort');
  git('checkout', '-q', '-f', '--detach', `origin/${branch}`);
  git('clean', '-qfd');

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
    git('push', '-q', 'origin', `HEAD:${branch}`);
    log('brought up to date with main');
    await sleep(15_000);
  }
  if (SYNC_ONLY) process.exit(0);

  let checks = '';
  for (let i = 0; i < 90; i++) {
    try { checks = gh('pr', 'checks', String(PR)); } catch (e) { checks = String(e.stdout || ''); }
    if (checks && !/\t(pending|queued|in_progress)\t/.test(checks)) break;
    await sleep(10_000);
  }
  if (/\tfail\t/.test(checks)) { log(`checks failed:\n${checks}`); process.exit(2); }

  const head = gh('pr', 'view', String(PR), '--json', 'headRefOid', '-q', '.headRefOid');
  gh('pr', 'comment', String(PR), '--body', `<!-- swarm:review verdict=pass sha=${head} -->\n${VERDICT}\n\n${SIG}`);
  // run from the detached merge worktree, so gh never tries to switch a local checkout off the deleted branch
  try { sh('gh', ['pr', 'merge', String(PR), '--squash', '--delete-branch'], { cwd: WT }); } catch (e) {
    if (gh('pr', 'view', String(PR), '--json', 'state', '-q', '.state') !== 'MERGED') {
      log(`merge failed: ${String(e.stderr || e.message).split('\n')[0]}`); process.exit(1);
    }
  }
  log('merged');
}
main().catch((e) => { console.error(e.message); process.exit(1); });
