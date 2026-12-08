#!/usr/bin/env node
// Agent tools: a few fixed commands that do the git / GitHub / Godot work for an agent, so an agent that may
// only run exact, pre-approved command strings (Antigravity's headless mode: no wildcards) can still finish a task.
// Every input comes from a file the agent writes, never from the command line, so each command is one exact string.
//
// Run from the worker's checkout. The runner writes .swarm/task.json (issue, branch, worker, model, repo) first.
//   node scripts/agent-tools.mjs whoami       who am I, which task, which branch
//   node scripts/agent-tools.mjs sync         fetch origin/main and merge it into your task branch (prints any conflict files)
//   node scripts/agent-tools.mjs status       post/update the status comment from .swarm/status.md
//   node scripts/agent-tools.mjs checkpoint   commit everything and push the task branch (message: .swarm/commit.txt, optional)
//   node scripts/agent-tools.mjs test         run the headless Godot tests
//   node scripts/agent-tools.mjs capture      render proof shots from game/tools/shots/task-<n>.json, upload them, print the URLs
//   node scripts/agent-tools.mjs blender      run Blender headless: .swarm/blender.json { "file": "...blend", "script": "...py" }
//   node scripts/agent-tools.mjs botrun       run headless bot balance runs: botrun <scene> [--runs N] (or .swarm/botrun.json)
//   node scripts/agent-tools.mjs submit       checkpoint + open/update the PR from .swarm/pr.md + set status:review
//   node scripts/agent-tools.mjs block        set status:blocked with the reason in .swarm/blocked.md
//   node scripts/agent-tools.mjs infeasible   outcome:infeasible + status:blocked with .swarm/infeasible.md (swarm/GROWTH.md S1)
import { readFileSync, existsSync, readdirSync } from 'node:fs';
import { execFileSync, spawnSync } from 'node:child_process';
import { dirname, join } from 'node:path';

const cwd = process.cwd();
const sw = (f) => join(cwd, '.swarm', f);
const read = (f, required = true) => {
  if (!existsSync(sw(f))) { if (required) die(`write .swarm/${f} first`); return ''; }
  return readFileSync(sw(f), 'utf8').trim();
};
function die(msg) { console.error(`agent-tools: ${msg}`); process.exit(1); }
const cmd = process.argv[2];
const needsTask = cmd !== 'botrun';
if (needsTask && !existsSync(sw('task.json'))) die('no .swarm/task.json: run inside a worker checkout started by scripts/worker.mjs');
const T = existsSync(sw('task.json'))
  ? JSON.parse(readFileSync(sw('task.json'), 'utf8'))
  : { worker: 'local', model: 'local', issue: 0, branch: '', title: '', repo: '' };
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

function ensureBranch() {
  const cur = git('rev-parse', '--abbrev-ref', 'HEAD');
  if (cur === T.branch) return;
  if (cur !== 'HEAD' && cur.startsWith(`task/${T.issue}-`)) { T.branch = cur; return; }
  git('checkout', '-B', T.branch);
}
function checkpoint(msg) {
  ensureBranch();
  const unmerged = run('git', ['diff', '--name-only', '--diff-filter=U'], { allowFail: true });
  if (unmerged) {
    const unresolved = unmerged.split('\n').filter((f) => f && existsSync(join(cwd, f)) && /^<{7}\s/m.test(readFileSync(join(cwd, f), 'utf8')));
    if (unresolved.length) die(`conflict markers still present in: ${unresolved.join(', ')}`);
  }
  git('add', '-A'); // .swarm/ is git-ignored; naming it in a pathspec makes git refuse the whole add
  const staged = run('git', ['diff', '--cached', '--name-only'], { allowFail: true });
  const merging = run('git', ['rev-parse', '-q', '--verify', 'MERGE_HEAD'], { allowFail: true });
  if (staged || merging) git('commit', '-m', `${msg || read('commit.txt', false) || `#${T.issue} checkpoint`}\n\n${SIGN}`);
  git('push', '-u', 'origin', T.branch);
  return staged ? staged.split('\n').length : 0;
}
function statusComment() {
  const body = `<!-- swarm:status -->\n${read('status.md')}`;
  const comments = JSON.parse(run('gh', ['api', `repos/${T.repo}/issues/${T.issue}/comments`, '--paginate']) || '[]');
  const mine = comments.find((c) => (c.body || '').startsWith('<!-- swarm:status -->'));
  if (mine) run('gh', ['api', '-X', 'PATCH', `repos/${T.repo}/issues/comments/${mine.id}`, '-f', `body=${sign(body)}`]);
  else gh('issue', 'comment', String(T.issue), '--body', sign(body));
}

function resolveGodotBin() {
  return process.platform === 'win32' && spawnSync('godot_console', ['--version'], { stdio: 'ignore' }).status === 0
    ? 'godot_console'
    : 'godot';
}
function normalizeScenePath(raw) {
  let s = String(raw || '').trim().replace(/\\/g, '/');
  if (!s) return '';
  if (s.startsWith('res://')) return s;
  s = s.replace(/^\.\//, '');
  if (s.startsWith('game/')) s = s.slice('game/'.length);
  return `res://${s.replace(/^\/+/, '')}`;
}
function parseBotrunConfig(argv) {
  let cfg = {};
  if (!argv.length) {
    if (!existsSync(sw('botrun.json'))) die('usage: node scripts/agent-tools.mjs botrun <scene> [--runs N] (or write .swarm/botrun.json)');
    cfg = JSON.parse(read('botrun.json'));
  } else {
    for (let i = 0; i < argv.length; i++) {
      const a = argv[i];
      if (!a.startsWith('--') && !cfg.scene) { cfg.scene = a; continue; }
      const eq = a.indexOf('=');
      const key = (eq > 0 ? a.slice(2, eq) : a.slice(2)).replace(/-/g, '_');
      const val = eq > 0 ? a.slice(eq + 1) : argv[++i];
      if (val === undefined) die(`botrun: missing value for ${a}`);
      cfg[key] = val;
    }
  }
  const scene = normalizeScenePath(cfg.scene);
  if (!scene) die('botrun requires a scene path (e.g. res://levels/test/arena_demo.tscn)');
  const runs = Math.max(1, parseInt(cfg.runs ?? 1, 10) || 1);
  const duration = Math.max(1, Number(cfg.duration ?? 120) || 120);
  const accuracy = Math.min(1, Math.max(0, cfg.accuracy !== undefined ? Number(cfg.accuracy) : 0.6));
  const weakpoint = Math.min(1, Math.max(0, cfg.weakpoint !== undefined ? Number(cfg.weakpoint) : 0.35));
  const reaction = Math.max(0, cfg.reaction !== undefined ? Number(cfg.reaction) : 0.25);
  const timeScale = Math.min(8, Math.max(0.5, Number(cfg.time_scale ?? 1.0) || 1.0));
  const seed = cfg.seed !== undefined ? (parseInt(cfg.seed, 10) || 1000) : (Date.now() % 1000000);
  return { scene, runs, duration, accuracy, weakpoint, reaction, timeScale, seed };
}
function percentile(values, q) {
  const nums = values.filter((v) => typeof v === 'number' && Number.isFinite(v)).sort((a, b) => a - b);
  if (!nums.length) return null;
  if (nums.length === 1) return nums[0];
  const idx = (nums.length - 1) * q;
  const lo = Math.floor(idx);
  const hi = Math.ceil(idx);
  return lo === hi ? nums[lo] : nums[lo] + (nums[hi] - nums[lo]) * (idx - lo);
}
function fmtVal(v, kind) {
  if (v === null || v === undefined || !Number.isFinite(v)) return 'n/a';
  if (kind === 'pct') return `${(v * 100).toFixed(1)}%`;
  if (kind === 's') return `${v.toFixed(2)}s`;
  if (kind === 'int') return `${v.toFixed(1)}`;
  return `${v.toFixed(2)}`;
}
function runBotBalance(argv) {
  const cfg = parseBotrunConfig(argv);
  const relScene = cfg.scene.replace(/^res:\/\//, '');
  if (!existsSync(join(cwd, 'game', relScene))) die(`botrun: scene not found at game/${relScene}`);
  const godotBin = resolveGodotBin();
  spawnSync(godotBin, ['--headless', '--path', 'game', '--import'], { cwd, encoding: 'utf8', timeout: 120_000, stdio: ['ignore', 'pipe', 'pipe'] });

  const slug = relScene.split('/').pop().replace(/\.tscn$/i, '').replace(/[^a-zA-Z0-9_-]/g, '_');
  const stamp = new Date().toISOString().replace(/[-:T]/g, '').slice(0, 14);
  const results = [];
  const files = [];
  const timeoutMs = Math.max(60_000, Math.ceil((cfg.duration / Math.max(cfg.timeScale, 0.5) + 45) * 1000));

  for (let i = 0; i < cfg.runs; i++) {
    const runId = `${slug}_${stamp}_${String(i + 1).padStart(2, '0')}`;
    const args = [
      '--headless', '--path', 'game', 'res://tools/bot/bot_runner.tscn', '--',
      `--scene=${cfg.scene}`,
      `--duration=${cfg.duration}`,
      `--accuracy=${cfg.accuracy}`,
      `--weakpoint=${cfg.weakpoint}`,
      `--reaction=${cfg.reaction}`,
      `--run-id=${runId}`,
      `--seed=${cfg.seed + i}`,
      `--time-scale=${cfg.timeScale}`,
      '--auto-quit=true',
    ];
    const res = spawnSync(godotBin, args, { cwd, encoding: 'utf8', timeout: timeoutMs, stdio: ['ignore', 'pipe', 'pipe'] });
    const combined = `${res.stdout || ''}\n${res.stderr || ''}`;
    if (res.error?.code === 'ETIMEDOUT' || res.signal) die(`botrun ${i + 1}/${cfg.runs} TIMED OUT after ${Math.round(timeoutMs / 1000)}s`);
    const m = /\[bot_runner\]\s+RESULT_JSON_PATH=(.+)/.exec(combined);
    if (!m) die(`botrun ${i + 1}/${cfg.runs} did not produce telemetry output (exit ${res.status}):\n${combined.trim().slice(-600)}`);
    const jsonPath = m[1].trim();
    if (!existsSync(jsonPath)) die(`botrun ${i + 1}/${cfg.runs} telemetry file missing: ${jsonPath}`);
    const data = JSON.parse(readFileSync(jsonPath, 'utf8'));
    results.push(data);
    files.push(jsonPath);
    console.log(
      `run ${i + 1}/${cfg.runs}: cleared=${data.arena_cleared ? 'yes' : 'no'} duration=${Number(data.duration_s || 0).toFixed(2)}s `
      + `dmg=${Number(data.damage_dealt || 0).toFixed(0)}/${Number(data.damage_taken || 0).toFixed(0)} `
      + `acc=${(Number(data.accuracy || 0) * 100).toFixed(1)}% wp=${(Number(data.weakpoint_hit_rate || 0) * 100).toFixed(1)}% `
      + `kills=${data.enemies_killed ?? 0} deaths=${data.deaths ?? 0} rage=${Number(data.rage_gained || 0).toFixed(1)}`
    );
  }

  const clearedCount = results.filter((r) => r.arena_cleared).length;
  const waveKeys = [...new Set(results.flatMap((r) => Object.keys(r.wave_clear_times_s || {})))].sort((a, b) => Number(a) - Number(b));
  const modeKeys = [...new Set(['pistol', 'rifle', 'volley', ...results.flatMap((r) => Object.keys(r.ammo_used_per_mode || {}))])];

  const rows = [
    ['Run duration', results.map((r) => r.duration_s), 's'],
    ['Arena duration', results.map((r) => r.arena_duration_s), 's'],
    ...waveKeys.map((w) => [`Wave ${w} clear`, results.map((r) => r.wave_clear_times_s?.[w]).filter((v) => v !== undefined), 's']),
    ['Damage dealt', results.map((r) => r.damage_dealt), 'num'],
    ['Damage taken', results.map((r) => r.damage_taken), 'num'],
    ['Accuracy', results.map((r) => r.accuracy), 'pct'],
    ['Weakpoint hit rate', results.map((r) => r.weakpoint_hit_rate), 'pct'],
    ['Enemies killed', results.map((r) => r.enemies_killed), 'int'],
    ['Deaths', results.map((r) => r.deaths), 'int'],
    ...modeKeys.map((m) => [`Ammo used (${m})`, results.map((r) => r.ammo_used_per_mode?.[m] ?? 0), 'int']),
    ['Rage gained', results.map((r) => r.rage_gained), 'num'],
    ['Rage activations', results.map((r) => r.rage_activations), 'int'],
  ];

  console.log('');
  console.log(`=== Bot Balance Run Summary ===`);
  console.log(`Scene: ${cfg.scene} | Runs: ${cfg.runs} | Cleared: ${clearedCount}/${cfg.runs} (${((clearedCount / cfg.runs) * 100).toFixed(0)}%)`);
  console.log(`Config: duration<=${cfg.duration}s accuracy=${(cfg.accuracy * 100).toFixed(0)}% weakpoint=${(cfg.weakpoint * 100).toFixed(0)}% reaction=${cfg.reaction}s time_scale=${cfg.timeScale}x`);
  console.log('');
  console.log('| Metric | Median | p90 |');
  console.log('|---|---:|---:|');
  for (const [label, vals, kind] of rows) {
    console.log(`| ${label} | ${fmtVal(percentile(vals, 0.5), kind)} | ${fmtVal(percentile(vals, 0.9), kind)} |`);
  }
  console.log('');
  console.log(`Telemetry dir: ${dirname(files[0])} (${files.length} file${files.length === 1 ? '' : 's'})`);
}

switch (cmd) {
  case 'whoami':
    console.log(`${T.worker} running ${T.model}. Task #${T.issue}: ${T.title}. Branch ${T.branch}. Sign with: ${SIGN}`);
    break;
  case 'sync': {
    ensureBranch();
    git('fetch', 'origin', 'main');
    const r = spawnSync('git', ['merge', 'origin/main', '--no-edit'], { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
    const out = (r.stdout || '').trim();
    const err = (r.stderr || '').trim();
    if (r.status === 0) {
      console.log(out || 'Synced with origin/main cleanly.');
      break;
    }
    const conflicts = run('git', ['diff', '--name-only', '--diff-filter=U'], { allowFail: true });
    if (conflicts) {
      console.log('Merged origin/main with conflicts. Edit these files to remove conflict markers, then run test and checkpoint/submit:');
      console.log(conflicts);
      break;
    }
    die(`git merge origin/main failed:\n${out}\n${err}`.slice(0, 800));
  }
  case 'status':
    statusComment(); console.log('status comment updated');
    break;
  case 'checkpoint':
    console.log(`pushed ${T.branch} (${checkpoint()} files committed)`);
    break;
  case 'test': {
    if (!existsSync(join(cwd, 'game/tests/run_all.gd'))) { console.log('no game/tests/run_all.gd yet: nothing to run'); break; }
    const godotBin = resolveGodotBin();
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
  case 'botrun':
    runBotBalance(process.argv.slice(3));
    break;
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
    die('commands: whoami, sync, status, checkpoint, test, capture, blender, botrun, submit, block, infeasible');
}
