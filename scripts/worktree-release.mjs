// Frees a task branch from a worktree (#676). Pure decisions + git steps, so a check can run them without the runner.
//   node scripts/worktree-release.mjs --check     scripted check of both decisions
import { fileURLToPath } from 'node:url';

// release / pause: abort an unfinished merge or rebase, then detach so the branch is free for the next worker.
// `git` is (dir, args, opts) => output|null (allowFail semantics). Returns the steps it ran, in order.
export function freeBranch(git, dir) {
  const steps = [];
  for (const [name, args] of [['merge --abort', ['merge', '--abort']], ['rebase --abort', ['rebase', '--abort']], ['checkout --detach', ['checkout', '-q', '--detach']]]) {
    git(dir, args, { allowFail: true });
    steps.push(name);
  }
  return steps;
}

// `git worktree list --porcelain` -> [{ path, branch }] (branch null when detached)
export function parseWorktrees(porcelain) {
  return String(porcelain || '').split(/\r?\n\r?\n/).map((blk) => {
    const path = /^worktree (.+)$/m.exec(blk)?.[1];
    const branch = /^branch refs\/heads\/(.+)$/m.exec(blk)?.[1] || null;
    return path ? { path: path.trim(), branch } : null;
  }).filter(Boolean);
}

export const usedByPath = (msg) => /(?:is already used by worktree|is already checked out) at '([^']+)'/.exec(String(msg))?.[1] || null;
const norm = (p) => String(p).replace(/\\/g, '/').replace(/\/+$/, '').toLowerCase();

// pure decision for the "already used by worktree at <path>" failure:
//   detach  = the other worktree belongs to a worker that holds no claim on this task
//   release = it belongs to a worker that holds the task (or to no known worker): never touch it
export function otherWorktreeAction({ path, porcelain, workerIds, issueLabels, me }) {
  const wanted = norm(path);
  const entry = parseWorktrees(porcelain).find((w) => norm(w.path) === wanted);
  const owner = [...workerIds].sort((a, b) => b.length - a.length).find((id) => wanted.split('/').pop() === id.toLowerCase());
  if (!entry || !owner || owner === me) return { action: 'release', owner: owner || null, reason: 'not another known worker\'s worktree' };
  if (issueLabels.includes(`agent:${owner}`)) return { action: 'release', owner, reason: `${owner} holds the task` };
  return { action: 'detach', owner, path: entry.path };
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1] && process.argv.includes('--check')) {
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
