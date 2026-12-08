#!/usr/bin/env node
// Agent tools: a few fixed commands that do the git / GitHub / Godot work for an agent, so an agent that may
// only run exact, pre-approved command strings (Antigravity's headless mode: no wildcards) can still finish a task.
// Every input comes from a file the agent writes, never from the command line, so each command is one exact string.
//
// Run from the worker's checkout. The runner writes .swarm/task.json (issue, branch, worker, model, repo) first.
//   node scripts/agent-tools.mjs whoami       who am I, which task, which branch
//   node scripts/agent-tools.mjs sync         fetch origin/main and merge into your task branch (keeps main's *.uid/*.import; re-run after resolving conflict markers to finish)
//   node scripts/agent-tools.mjs status       post/update the status comment from .swarm/status.md
//   node scripts/agent-tools.mjs checkpoint   commit everything and push the task branch (message: .swarm/commit.txt, optional)
//   node scripts/agent-tools.mjs test         run the headless Godot tests
//   node scripts/agent-tools.mjs capture      render proof shots from game/tools/shots/task-<n>.json, upload them, print the URLs
//   node scripts/agent-tools.mjs blender      run Blender headless: .swarm/blender.json { "file": "...blend", "script": "...py" }
//   node scripts/agent-tools.mjs submit       checkpoint + open/update the PR from .swarm/pr.md + set status:review
//   node scripts/agent-tools.mjs block        set status:blocked with the reason in .swarm/blocked.md
//   node scripts/agent-tools.mjs infeasible   outcome:infeasible + status:blocked with .swarm/infeasible.md (swarm/GROWTH.md S1)
import { readFileSync, existsSync, readdirSync, rmSync } from 'node:fs';
import { execFileSync, spawnSync } from 'node:child_process';
import { join } from 'node:path';

const cwd = process.cwd();
const sw = (f) => join(cwd, '.swarm', f);
const read = (f, required = true) => {
  if (!existsSync(sw(f))) { if (required) die(`write .swarm/${f} first`); return ''; }
  return readFileSync(sw(f), 'utf8').trim();
};
function die(msg) { console.error(`agent-tools: ${msg}`); process.exit(1); }
if (!existsSync(sw('task.json'))) die('no .swarm/task.json: run inside a worker checkout started by scripts/worker.mjs');
const T = JSON.parse(readFileSync(sw('task.json'), 'utf8'));
const SIGN = `— ${T.worker} (${T.model})`;
const run = (cmd, args, opts = {}) => {
  try { return execFileSync(cmd, args, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], ...opts }).trim(); } catch (e) {
    if (opts.allowFail) return null;
    die(`${cmd} ${args.slice(0, 3).join(' ')}… failed: ${String(e.stderr || e.message).trim().slice(0, 600)}`);
  }
};
const git = (...a) => run('git', a);
const gh = (...a) => run('gh', [...a, '--repo', T.repo]);
const sign = (body) => `${body.replace(/\s*— [\w-]+ \([^)]*\)\s*$/, '')}\n\n${SIGN}`;

const GODOT_SIDECAR_RE = /\.(uid|import)$/i;
const CONFLICT_MARKER_RE = /^(?:<{7}(?:\s|$)|={7}\r?$|>{7}(?:\s|$)|\|{7}(?:\s|$))/m;
const gitLines = (...a) => {
  const out = run('git', ['-c', 'core.quotepath=false', ...a], { allowFail: true });
  return out ? out.split(/\r?\n/).filter(Boolean) : [];
};
const isMerging = () => Boolean(run('git', ['rev-parse', '-q', '--verify', 'MERGE_HEAD'], { allowFail: true }));
const listUnmerged = () => gitLines('diff', '--name-only', '--diff-filter=U');
const hasConflictMarkers = (f) => {
  const p = join(cwd, f);
  if (!existsSync(p)) return false;
  try { return CONFLICT_MARKER_RE.test(readFileSync(p, 'utf8')); } catch { return false; }
};

function resolveSidecarConflicts(unmerged) {
  const resolved = [];
  for (const f of unmerged) {
    if (!GODOT_SIDECAR_RE.test(f)) continue;
    // Keep origin/main's version (MERGE_HEAD): check out if present on main, or delete if main removed it.
    const inMain = run('git', ['cat-file', '-e', `MERGE_HEAD:${f}`], { allowFail: true }) !== null;
    if (inMain) {
      git('checkout', 'MERGE_HEAD', '--', f);
      git('add', '--', f);
    } else {
      git('rm', '-f', '--', f);
    }
    resolved.push(f);
  }
  return resolved;
}

function findStrayGodotSidecars() {
  const untracked = gitLines('ls-files', '--others', '--exclude-standard');
  const untrackedSidecars = untracked.filter((f) => GODOT_SIDECAR_RE.test(f));
  if (!untrackedSidecars.length) return [];
  const baseRef = run('git', ['rev-parse', '-q', '--verify', 'origin/main'], { allowFail: true })
    ? 'origin/main'
    : run('git', ['rev-parse', '-q', '--verify', 'main'], { allowFail: true })
      ? 'main'
      : null;
  const mainFiles = baseRef ? new Set(gitLines('ls-tree', '-r', '--name-only', baseRef)) : new Set();
  const added = new Set([
    ...(baseRef ? gitLines('diff', '--name-only', '--no-renames', '--diff-filter=A', `${baseRef}...HEAD`) : []),
    ...gitLines('diff', '--cached', '--name-only', '--no-renames', '--diff-filter=A').filter((f) => !mainFiles.has(f)),
    ...untracked.filter((f) => !GODOT_SIDECAR_RE.test(f) && !mainFiles.has(f)),
  ]);
  return untrackedSidecars.filter((f) => !added.has(f.replace(GODOT_SIDECAR_RE, '')));
}

function ensureBranch() {
  const cur = git('rev-parse', '--abbrev-ref', 'HEAD');
  if (cur === T.branch) return;
  if (cur !== 'HEAD' && cur.startsWith(`task/${T.issue}-`)) { T.branch = cur; return; }
  git('checkout', '-B', T.branch);
}
function checkpoint(msg) {
  ensureBranch();
  const unmerged = listUnmerged();
  if (unmerged.length) {
    const auto = resolveSidecarConflicts(unmerged);
    if (auto.length) console.log(`Kept origin/main for conflicting Godot sidecar(s): ${auto.join(', ')}`);
    const unresolved = listUnmerged().filter(hasConflictMarkers);
    if (unresolved.length) die(`conflict markers still present in: ${unresolved.join(', ')}`);
  }
  const stray = findStrayGodotSidecars();
  git('add', '-A'); // .swarm/ is git-ignored; naming it in a pathspec makes git refuse the whole add
  for (let i = 0; i < stray.length; i += 50) {
    git('rm', '--cached', '-q', '--ignore-unmatch', '--', ...stray.slice(i, i + 50));
  }
  if (stray.length) console.log(`skipped ${stray.length} stray Godot *.uid/*.import file(s)`);
  const staged = run('git', ['diff', '--cached', '--name-only'], { allowFail: true });
  const merging = isMerging();
  if (staged || merging) git('commit', '-m', `${msg || read('commit.txt', false) || `#${T.issue} checkpoint`}\n\n${SIGN}`);
  git('push', '-u', 'origin', T.branch);
  return staged ? staged.split(/\r?\n/).filter(Boolean).length : 0;
}
function statusComment() {
  const body = `<!-- swarm:status -->\n${read('status.md')}`;
  const comments = JSON.parse(run('gh', ['api', `repos/${T.repo}/issues/${T.issue}/comments`, '--paginate']) || '[]');
  const mine = comments.find((c) => (c.body || '').startsWith('<!-- swarm:status -->'));
  if (mine) run('gh', ['api', '-X', 'PATCH', `repos/${T.repo}/issues/comments/${mine.id}`, '-f', `body=${sign(body)}`]);
  else gh('issue', 'comment', String(T.issue), '--body', sign(body));
}

const cmd = process.argv[2];
switch (cmd) {
  case 'whoami':
    console.log(`${T.worker} running ${T.model}. Task #${T.issue}: ${T.title}. Branch ${T.branch}. Sign with: ${SIGN}`);
    break;
  case 'sync': {
    ensureBranch();
    if (isMerging()) {
      const unmerged = listUnmerged();
      const auto = resolveSidecarConflicts(unmerged);
      if (auto.length) console.log(`Kept origin/main for conflicting Godot sidecar(s): ${auto.join(', ')}`);
      const remaining = listUnmerged();
      const withMarkers = remaining.filter(hasConflictMarkers);
      if (withMarkers.length) {
        console.log('Conflict markers still present. Edit these files to remove all markers, then run `node scripts/agent-tools.mjs sync` again:');
        console.log(withMarkers.join('\n'));
        break;
      }
      for (const f of remaining) {
        if (existsSync(join(cwd, f))) git('add', '--', f);
        else git('rm', '-f', '--', f);
      }
      git('commit', '--no-edit');
      console.log(`Completed merge of origin/main into ${T.branch}.`);
      break;
    }
    git('fetch', 'origin', 'main');
    const untrackedSidecars = gitLines('ls-files', '--others', '--exclude-standard').filter((f) => GODOT_SIDECAR_RE.test(f));
    if (untrackedSidecars.length) {
      const mainFiles = new Set(gitLines('ls-tree', '-r', '--name-only', 'origin/main'));
      const dropped = [];
      for (const f of untrackedSidecars) {
        if (mainFiles.has(f)) {
          rmSync(join(cwd, f), { force: true });
          dropped.push(f);
        }
      }
      if (dropped.length) console.log(`Kept origin/main for untracked colliding Godot sidecar(s): ${dropped.join(', ')}`);
    }
    const r = spawnSync('git', ['merge', 'origin/main', '--no-edit'], { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
    const out = (r.stdout || '').trim();
    const err = (r.stderr || '').trim();
    if (r.status === 0) {
      console.log(out || 'Synced with origin/main cleanly.');
      break;
    }
    const unmerged = listUnmerged();
    if (!unmerged.length) die(`git merge origin/main failed:\n${out}\n${err}`.slice(0, 800));
    const auto = resolveSidecarConflicts(unmerged);
    if (auto.length) console.log(`Kept origin/main for conflicting Godot sidecar(s): ${auto.join(', ')}`);
    const remaining = listUnmerged();
    if (!remaining.length) {
      git('commit', '--no-edit');
      console.log(`Synced with origin/main cleanly (auto-resolved ${auto.length} Godot sidecar conflict(s)).`);
      break;
    }
    console.log('Merged origin/main with conflicts. Edit these files to remove conflict markers, then run `node scripts/agent-tools.mjs sync` again to complete the merge:');
    console.log(remaining.join('\n'));
    break;
  }
  case 'status':
    statusComment(); console.log('status comment updated');
    break;
  case 'checkpoint':
    console.log(`pushed ${T.branch} (${checkpoint()} files committed)`);
    break;
  case 'test': {
    if (!existsSync(join(cwd, 'game/tests/run_all.gd'))) { console.log('no game/tests/run_all.gd yet: nothing to run'); break; }
    const godotBin = process.platform === 'win32' && spawnSync('godot_console', ['--version'], { stdio: 'ignore' }).status === 0 ? 'godot_console' : 'godot';
    // Register any new class_name scripts before running tests so fresh worktrees don't fail with parse errors.
    spawnSync(godotBin, ['--headless', '--path', 'game', '--import'], { cwd, encoding: 'utf8', timeout: 120_000, stdio: ['ignore', 'pipe', 'pipe'] });
    const res = spawnSync(godotBin, ['--headless', '--path', 'game', '--script', 'res://tests/run_all.gd'], { cwd, encoding: 'utf8', timeout: 180_000, stdio: ['ignore', 'pipe', 'pipe'] });
    const out = (res.stdout || '').trim();
    const err = (res.stderr || '').trim();
    if (out) console.log(out);
    if (err) console.error(err);
    if (res.error?.code === 'ETIMEDOUT' || res.signal) die('tests TIMED OUT after 180 s (check for unhandled await or infinite loop)');
    if (res.status !== 0) die(`tests FAILED (exit ${res.status})`);
    break;
  }
  case 'capture': {
    const spec = `res://tools/shots/task-${T.issue}.json`;
    if (!existsSync(join(cwd, `game/tools/shots/task-${T.issue}.json`))) die(`write game/tools/shots/task-${T.issue}.json first (format: kb/guides/proof-capture.md)`);
    run('godot', ['--path', 'game', '--rendering-driver', 'vulkan', 'res://tools/screenshot_rig.tscn', '--', `--spec=${spec}`]);
    const pngs = existsSync(join(cwd, 'game/proof_out')) ? readdirSync(join(cwd, 'game/proof_out')).filter((f) => f.startsWith(`task-${T.issue}-`) && f.endsWith('.png')) : [];
    if (!pngs.length) die(`no game/proof_out/task-${T.issue}-*.png produced`);
    for (const f of pngs) run('gh', ['release', 'upload', 'proofs', join('game/proof_out', f), '--clobber', '--repo', T.repo]);
    for (const f of pngs) console.log(`![proof](https://github.com/${T.repo}/releases/download/proofs/${f})   (local: game/proof_out/${f})`);
    break;
  }
  case 'blender': {
    const b = JSON.parse(read('blender.json'));
    if (!b.file || !b.script) die('.swarm/blender.json needs "file" and "script"');
    console.log(run('blender', ['-b', b.file, '--python', b.script]));
    break;
  }
  case 'submit': {
    const pr = read('pr.md');
    if (!new RegExp(`close[sd]?\\s+#${T.issue}\\b`, 'i').test(pr)) die(`.swarm/pr.md must contain "Closes #${T.issue}" (use .github/pull_request_template.md)`);
    checkpoint(`#${T.issue} ${T.title}`);
    const existing = run('gh', ['pr', 'list', '--repo', T.repo, '--head', T.branch, '--json', 'number', '-q', '.[0].number'], { allowFail: true });
    if (existing) gh('pr', 'edit', existing, '--body', sign(pr));
    else gh('pr', 'create', '--head', T.branch, '--base', 'main', '--title', `#${T.issue} ${T.title}`, '--body', sign(pr));
    gh('issue', 'edit', String(T.issue), '--add-label', 'status:review', '--remove-label', 'status:claimed');
    console.log(`PR ${existing ? `#${existing} updated` : 'opened'}; #${T.issue} is in review. Stop here.`);
    break;
  }
  case 'block':
  case 'infeasible': {
    const text = read(cmd === 'block' ? 'blocked.md' : 'infeasible.md');
    if (cmd === 'infeasible' && !/\*\*Infeasible:\*\*/.test(text)) die('.swarm/infeasible.md needs **Infeasible:**, **Evidence:** and **Closest possible:** lines');
    if (cmd === 'block' && !/\*\*Blocked:\*\*/.test(text)) die('.swarm/blocked.md needs a **Blocked:** line');
    checkpoint(`#${T.issue} ${cmd}`);
    gh('issue', 'comment', String(T.issue), '--body', sign(text));
    gh('issue', 'edit', String(T.issue), '--add-label', cmd === 'block' ? 'status:blocked' : 'status:blocked,outcome:infeasible', '--remove-label', 'status:claimed');
    console.log(`#${T.issue} marked ${cmd === 'block' ? 'blocked' : 'infeasible'}. Stop here.`);
    break;
  }
  default:
    die('commands: whoami, sync, status, checkpoint, test, capture, blender, submit, block, infeasible');
}
