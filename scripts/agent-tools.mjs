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
//   node scripts/agent-tools.mjs test         run the headless Godot tests (whole suite: CI does this; locally use one of:)
//   node scripts/agent-tools.mjs test --changed           only the tests related to the branch's diff vs origin/main (--base <ref> to change it)
//   node scripts/agent-tools.mjs test --changed --list    print those tests (last line, comma-separated) without running them; CI uses it on PRs
//   node scripts/agent-tools.mjs test --only <a,b>        only these test files (names or globs, e.g. test_boot.gd,test_enemy_*); combines with --changed
//   node scripts/agent-tools.mjs capture      render proof shots (and optional clips) from game/tools/shots/task-<n>.json, upload them, print the URLs
//   node scripts/agent-tools.mjs clip         render animated proof clip(s) from game/tools/shots/clip-<n>.json or task-<n>.json, encode GIF/MP4, upload, print embed
//   node scripts/agent-tools.mjs blender      run Blender headless: .swarm/blender.json { "script": "...py", "file": "...blend" (optional) }, factory startup (not on PATH? BLENDER_BIN, else newest Program Files install)
//   node scripts/agent-tools.mjs botrun       run headless bot balance runs: botrun <scene> [--runs N] (or .swarm/botrun.json)
//   node scripts/agent-tools.mjs precheck [--task <n>] [--body <file>]   the PR guard's rules on this branch; resets stray generated files
//   node scripts/agent-tools.mjs submit      checkpoint + open/update the PR from .swarm/pr.md + set status:review
//   node scripts/agent-tools.mjs block        set status:blocked with the reason in .swarm/blocked.md
//   node scripts/agent-tools.mjs infeasible   outcome:infeasible + status:blocked with .swarm/infeasible.md (swarm/GROWTH.md S1)
import { readFileSync, existsSync, readdirSync, mkdirSync, statSync, rmSync } from 'node:fs';
import { execFileSync, spawnSync } from 'node:child_process';
import { dirname, join, delimiter } from 'node:path';
// proof images go to this GitHub release; 'proofs' hit GitHub's 1000-asset limit on 2026-12-11 (its old links still work)
const PROOF_RELEASE = 'proofs-3';

// Tool not on PATH (e.g. a worker restarted from a plain shell)? Add <TOOL>_BIN's folder or the usual install folder.
function addToPathIfMissing(tool, envBin, fallbackDir) {
  if (spawnSync(tool, ['--version'], { stdio: 'ignore' }).status === 0) return;
  const bin = process.env[envBin] || '';
  const dir = bin ? (/\.exe$/i.test(bin) ? dirname(bin) : bin) : fallbackDir();
  if (dir && existsSync(dir)) {
    const key = Object.keys(process.env).find((k) => k.toUpperCase() === 'PATH') || 'PATH';
    process.env[key] = `${dir}${delimiter}${process.env[key] || ''}`;
  }
}
function newestBlenderDir() {
  const root = 'C:\\Program Files\\Blender Foundation';
  if (!existsSync(root)) return '';
  const newest = readdirSync(root)
    .filter((n) => n.startsWith('Blender ') && existsSync(join(root, n, 'blender.exe')))
    .sort((a, b) => b.localeCompare(a, 'en', { numeric: true }))[0];
  return newest ? join(root, newest) : '';
}
addToPathIfMissing('godot', 'GODOT_BIN', () => 'C:\\Tools\\Godot'); // #300
addToPathIfMissing('blender', 'BLENDER_BIN', newestBlenderDir); // #324

const cwd = process.cwd();
const sw = (f) => join(cwd, '.swarm', f);
const read = (f, required = true) => {
  if (!existsSync(sw(f))) { if (required) die(`write .swarm/${f} first`); return ''; }
  return readFileSync(sw(f), 'utf8').trim();
};
function die(msg) { console.error(`agent-tools: ${msg}`); process.exit(1); }
const cmd = process.argv[2];
const needsTask = cmd !== 'botrun' && cmd !== 'test';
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
function checkpoint(msg, { push = true } = {}) {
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
    git('rm', '--cached', '-f', '-q', '--ignore-unmatch', '--', ...stray.slice(i, i + 50));
  }
  if (stray.length) console.log(`skipped ${stray.length} stray Godot *.uid/*.import file(s)`);
  const staged = run('git', ['diff', '--cached', '--name-only'], { allowFail: true });
  const merging = isMerging();
  if (staged || merging) git('commit', '-m', `${msg || read('commit.txt', false) || `#${T.issue} checkpoint`}\n\n${SIGN}`);
  if (push) git('push', '-u', 'origin', T.branch);
  return staged ? staged.split(/\r?\n/).filter(Boolean).length : 0;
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
// `test --changed`: the tests related to this branch's diff vs origin/main (or --base <ref>), committed or not.
// Picks changed/added game/tests/**/test_*.gd, plus tests whose file name holds a changed file's name or folder,
// or whose text holds its res:// path or (for .gd) its class_name. Returns { tests: [rel under game/tests], why }.
function changedTests(base) {
  run('git', ['fetch', '-q', 'origin', 'main'], { allowFail: true });
  const mb = run('git', ['merge-base', base, 'HEAD'], { allowFail: true }) || base;
  const changed = [...new Set([
    ...gitLines('diff', '--name-only', mb),
    ...gitLines('ls-files', '--others', '--exclude-standard'),
  ])].filter((f) => f.startsWith('game/') && !GODOT_SIDECAR_RE.test(f));
  const all = [];
  (function walk(dir) {
    if (!existsSync(join(cwd, dir))) return;
    for (const e of readdirSync(join(cwd, dir), { withFileTypes: true })) {
      const p = `${dir}/${e.name}`;
      if (e.isDirectory()) walk(p);
      else if (/^test_.*\.gd$/.test(e.name)) all.push(p);
    }
  })('game/tests');
  const why = new Map();
  const add = (t, reason) => { if (!why.has(t)) why.set(t, reason); };
  const GENERIC = new Set(['game', 'tests', 'core', 'dev', 'data', 'scripts', 'scenes', 'art', 'audio', 'tools', 'proof', 'shots', 'assets', 'textures', 'materials', 'models', 'test', 'common', 'shared', 'ui']);
  const texts = new Map(all.map((t) => [t, readFileSync(join(cwd, t), 'utf8')]));
  for (const f of changed) {
    if (/^game\/tests\/(.*\/)?test_[^/]*\.gd$/.test(f)) { if (all.includes(f)) add(f, 'changed test'); continue; }
    const res = `res://${f.slice('game/'.length)}`;
    const stem = f.split('/').pop().replace(/\.[^.]+$/, '').toLowerCase();
    const folder = (f.split('/').slice(-2, -1)[0] || '').toLowerCase();
    let cls = null;
    if (f.endsWith('.gd') && existsSync(join(cwd, f))) cls = /^\s*class_name\s+(\w+)/m.exec(readFileSync(join(cwd, f), 'utf8'))?.[1] || null;
    const clsRe = cls ? new RegExp(`\\b${cls}\\b`) : null;
    for (const t of all) {
      const name = t.split('/').pop().toLowerCase();
      const text = texts.get(t);
      if (text.includes(res)) add(t, `references ${res}`);
      else if (clsRe && clsRe.test(text)) add(t, `uses class ${cls} (${f})`);
      else if (stem.length >= 4 && name.includes(stem)) add(t, `named after ${f}`);
      else if (folder.length >= 4 && !GENERIC.has(folder) && name.includes(folder)) add(t, `named after folder ${folder}/ (${f})`);
    }
  }
  // A changed level scene also picks the tests of every scene that holds it, however deep (2026-12-13: two baked arenas
  // passed their own tests and broke `test_l3_dressing` / `test_join_walls`, which load the level around them). Tests
  // over 45 s stay on the merge train, so a PR job keeps inside its time limit.
  const levelScenes = changed.filter((f) => f.startsWith('game/levels/') && f.endsWith('.tscn'));
  if (levelScenes.length) {
    const scenes = gitLines('ls-files', '--', 'game/*.tscn').filter((f) => existsSync(join(cwd, f)))
      .map((f) => [`res://${f.slice('game/'.length)}`, readFileSync(join(cwd, f), 'utf8')]);
    let slow = {};
    try { slow = JSON.parse(readFileSync(join(cwd, 'game/tests/shard_timings.json'), 'utf8')); } catch {}
    for (const f of levelScenes) {
      const holders = new Set([`res://${f.slice('game/'.length)}`]);
      for (const inner of holders) for (const [path, text] of scenes) if (text.includes(`path="${inner}"`)) holders.add(path);
      for (const path of [...holders].slice(1)) for (const t of all) {
        if (texts.get(t).includes(path) && !(slow[t.slice('game/tests/'.length)] > 45_000)) add(t, `loads ${path}, which holds ${f}`);
      }
    }
  }
  return { tests: [...why.keys()].map((t) => t.slice('game/tests/'.length)).sort(), why, changed };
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

const RIG_CLIP_KEYS = [
  'orbit', 'position', 'end_position', 'look_at', 'end_look_at', 'rotation_deg', 'end_rotation_deg',
  'spawn_scene', 'focus_path', 'focus_offset', 'focus_look_at_offset', 'input_hold', 'timeline', 'settle_frames',
];
const even = (n) => Math.max(2, Math.round(n / 2) * 2);

function ensureImportCache() {
  if (!existsSync(join(cwd, 'game/.godot/global_script_class_cache.cfg'))) {
    run('godot', ['--headless', '--path', 'game', '--import'], { allowFail: true });
  }
}

function extractClips(rootSpec) {
  const defaults = {};
  for (const [k, v] of Object.entries(rootSpec)) {
    if (k !== 'shots' && k !== 'clip' && k !== 'clips') defaults[k] = v;
  }
  if (Array.isArray(rootSpec.clips)) return rootSpec.clips.map((c) => ({ ...defaults, ...c }));
  if (rootSpec.clip && typeof rootSpec.clip === 'object') return [{ ...defaults, ...rootSpec.clip }];
  return [{ ...defaults }];
}

function resolveClipSpec() {
  const clipFile = join(cwd, `game/tools/shots/clip-${T.issue}.json`);
  if (existsSync(clipFile)) {
    const root = JSON.parse(readFileSync(clipFile, 'utf8'));
    const clips = extractClips(root);
    if (!clips.length) die(`game/tools/shots/clip-${T.issue}.json has no clip entries`);
    return { resSpec: `res://tools/shots/clip-${T.issue}.json`, clips };
  }
  const taskFile = join(cwd, `game/tools/shots/task-${T.issue}.json`);
  if (existsSync(taskFile)) {
    const root = JSON.parse(readFileSync(taskFile, 'utf8'));
    if (root.clip || (Array.isArray(root.clips) && root.clips.length)) {
      return { resSpec: `res://tools/shots/task-${T.issue}.json`, clips: extractClips(root) };
    }
  }
  die(`write game/tools/shots/clip-${T.issue}.json (or add a "clip" / "clips" field to game/tools/shots/task-${T.issue}.json; format: kb/guides/proof-capture.md)`);
}

function encodeGif(tmpAvi, outPath, { width, fps, durationS, skipS, maxBytes }) {
  const tiers = [
    { w: even(width), fps, colors: 256, bayer: 5 },
    { w: even(width), fps, colors: 128, bayer: 4 },
    { w: even(Math.round(width * 0.8)), fps: Math.max(10, Math.min(fps, 12)), colors: 128, bayer: 3 },
    { w: even(Math.min(width, 480)), fps: Math.max(8, Math.min(fps, 10)), colors: 96, bayer: 3 },
  ];
  let lastSize = 0;
  let used = tiers[0];
  for (const t of tiers) {
    const vf = `fps=${t.fps},scale=${t.w}:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=${t.colors}:stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=${t.bayer}:diff_mode=rectangle`;
    const args = ['-y', '-hide_banner', '-loglevel', 'error'];
    if (skipS) args.push('-ss', skipS);
    args.push('-i', tmpAvi, '-t', String(durationS), '-vf', vf, '-loop', '0', outPath);
    run('ffmpeg', args);
    lastSize = statSync(outPath).size;
    used = t;
    if (lastSize <= maxBytes) break;
  }
  if (lastSize > maxBytes) {
    die(`${outPath} is ${(lastSize / 1048576).toFixed(2)} MB (cap ${(maxBytes / 1048576).toFixed(2)} MB): shorten duration_s or lower width/fps`);
  }
  return { size: lastSize, width: used.w, fps: used.fps };
}

function encodeMp4(tmpAvi, outPath, { width, fps, durationS, skipS, maxBytes }) {
  const tiers = [
    { w: even(width), fps, crf: 23 },
    { w: even(width), fps, crf: 28 },
    { w: even(Math.round(width * 0.8)), fps: Math.min(fps, 24), crf: 28 },
  ];
  let lastSize = 0;
  let used = tiers[0];
  for (const t of tiers) {
    const args = ['-y', '-hide_banner', '-loglevel', 'error'];
    if (skipS) args.push('-ss', skipS);
    args.push(
      '-i', tmpAvi, '-t', String(durationS),
      '-vf', `fps=${t.fps},scale=${t.w}:-2:flags=lanczos`,
      '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', String(t.crf),
      '-movflags', '+faststart', '-an', outPath,
    );
    run('ffmpeg', args);
    lastSize = statSync(outPath).size;
    used = t;
    if (lastSize <= maxBytes) break;
  }
  if (lastSize > maxBytes) {
    die(`${outPath} is ${(lastSize / 1048576).toFixed(2)} MB (cap ${(maxBytes / 1048576).toFixed(2)} MB): shorten duration_s or lower width/fps`);
  }
  return { size: lastSize, width: used.w, fps: used.fps };
}

function runClips(resSpec, clips) {
  ensureImportCache();
  const outDir = join(cwd, 'game/proof_out');
  mkdirSync(outDir, { recursive: true });

  for (let i = 0; i < clips.length; i++) {
    const c = clips[i];
    if (!c.scene) die(`clip #${i} in ${resSpec} needs a "scene" (e.g. "res://levels/test/test_arena.tscn")`);
    const format = String(c.format || 'gif').toLowerCase();
    if (format !== 'gif' && format !== 'mp4') die(`unsupported clip format "${format}" (use "gif" or "mp4")`);

    const rawName = String(c.name || (clips.length === 1 ? `task-${T.issue}-clip` : `task-${T.issue}-clip-${i + 1}`)).replace(/\.(gif|mp4|avi)$/i, '');
    const safeName = (rawName.startsWith(`task-${T.issue}`) ? rawName : `task-${T.issue}-${rawName}`).replace(/[^a-zA-Z0-9._-]/g, '-');
    const outFile = `${safeName}.${format}`;
    const outPath = join(outDir, outFile);
    const tmpAvi = join(outDir, `_clip_tmp_${safeName}.avi`);

    const durationS = Math.max(0.2, Number(c.duration_s ?? 2.0));
    const fps = Math.max(1, Number(c.fps ?? (format === 'mp4' ? 30 : 15)));
    const captureFps = Math.max(fps, Number(c.capture_fps ?? 30));
    const width = even(Number(c.width ?? (format === 'mp4' ? 960 : 640)));
    const height = even(Number(c.height ?? Math.round((width * 9) / 16)));
    const scaleUp = Math.min(2, 1280 / width, 720 / height);
    const renderW = even(Number(c.render_width ?? Math.max(width, Math.round(width * scaleUp))));
    const renderH = even(Number(c.render_height ?? Math.max(height, Math.round(height * scaleUp))));
    const useRig = c.direct === true ? false : RIG_CLIP_KEYS.some((k) => c[k] !== undefined);
    const settleFrames = Math.max(0, Number(c.settle_frames ?? (useRig ? 10 : Math.round(Number(c.skip_s || 0) * captureFps))));
    const recordFrames = Math.max(1, Math.round(durationS * captureFps));
    const totalFrames = settleFrames + recordFrames;
    const maxBytes = Math.round(Number(c.max_mb ?? 5.0) * 1024 * 1024);
    const driver = String(c.rendering_driver || 'vulkan');

    const godotArgs = [
      '--path', 'game',
      '--rendering-driver', driver,
      '--resolution', `${renderW}x${renderH}`,
      '--fixed-fps', String(captureFps),
      '--write-movie', tmpAvi,
      '--quit-after', String(useRig ? totalFrames + 4 : totalFrames),
    ];
    if (useRig) {
      godotArgs.push('res://tools/clip_rig.tscn', '--', `--spec=${resSpec}`, `--clip=${i}`);
    } else {
      godotArgs.push(String(c.scene));
      if (Array.isArray(c.args) && c.args.length) godotArgs.push('--', ...c.args.map(String));
    }

    rmSync(tmpAvi, { force: true });
    try {
      run('godot', godotArgs);
      if (!existsSync(tmpAvi) || statSync(tmpAvi).size === 0) {
        die(`godot --write-movie produced no frames at ${tmpAvi} (scene=${c.scene}, useRig=${useRig})`);
      }
      const skipS = settleFrames > 0 ? (settleFrames / captureFps).toFixed(4) : null;
      const enc = format === 'mp4'
        ? encodeMp4(tmpAvi, outPath, { width, fps, durationS, skipS, maxBytes })
        : encodeGif(tmpAvi, outPath, { width, fps, durationS, skipS, maxBytes });
      run('gh', ['release', 'upload', PROOF_RELEASE, join('game/proof_out', outFile), '--clobber', '--repo', T.repo]);
      const url = `https://github.com/${T.repo}/releases/download/${PROOF_RELEASE}/${outFile}`;
      const mb = (enc.size / 1048576).toFixed(2);
      const embed = format === 'gif'
        ? `![proof](${url})`
        : `<video src="${url}" controls loop muted></video>`;
      console.log(`${embed}   (local: game/proof_out/${outFile}, ${mb} MB, ${enc.width}px @ ${enc.fps} fps)`);
    } finally {
      rmSync(tmpAvi, { force: true });
    }
  }
}

// ---------- precheck: the guard's rules, run on this branch before a PR is opened or updated ----------
const GENERATED_RE = /(^|\/)\.godot\/|\.(import|uid)$/i;
const argFlag = (k) => { const i = process.argv.indexOf(`--${k}`); return i > 0 ? process.argv[i + 1] : null; };
// A new .uid sidecar is stray when its script/shader already exists on origin/main (main owns every existing uid; #976).
// files = [{status, path}] from the branch diff; onMain(path) says whether origin/main has that path.
function strayUids(files, onMain) {
  return files.filter((f) => f.status === 'A' && /\.uid$/i.test(f.path) && !onMain(f.path) && onMain(f.path.replace(/\.uid$/i, '')));
}
function uidSelfCheck() {
  const main = new Set(['game/a.gd', 'game/a.gd.uid', 'game/b.gd']);
  const got = strayUids([
    { status: 'A', path: 'game/b.gd.uid' },   // script on main, uid new: stray
    { status: 'A', path: 'game/new.gd.uid' }, // script added by the PR: kept
    { status: 'M', path: 'game/a.gd.uid' },   // already on main: untouched
  ], (p) => main.has(p)).map((f) => f.path);
  if (got.length !== 1 || got[0] !== 'game/b.gd.uid') die(`uid self-check FAILED: ${got}`);
  console.log('uid self-check ok');
}
async function precheck(bodyFile) {
  const { checkPr } = await import('./pr-guard.mjs');
  const n = String(argFlag('task') || T.issue);
  run('git', ['fetch', '-q', 'origin', 'main'], { allowFail: true });
  checkpoint(`#${n} precheck`, { push: false }); // commit what is there, so the diff below is the real one
  const issue = JSON.parse(run('gh', ['issue', 'view', n, '--repo', T.repo, '--json', 'labels,title,body']));
  const pr = run('gh', ['pr', 'list', '--repo', T.repo, '--head', T.branch, '--json', 'labels', '-q', '.[0]'], { allowFail: true });
  const prLabels = pr ? (JSON.parse(pr).labels || []).map((l) => l.name) : [];
  const body = existsSync(bodyFile) ? readFileSync(bodyFile, 'utf8') : '';
  const diff = () => gitLines('diff', '--name-status', '--no-renames', 'origin/main...HEAD').map((l) => { const [st, ...p] = l.split('\t'); return { status: st[0], path: p.join('\t') }; });
  const check = (files) => checkPr({ files, issueLabels: issue.labels.map((l) => l.name), prLabels, body, issueTitle: issue.title, issueBody: issue.body });
  let files = diff();
  let res = check(files);
  // out-of-scope generated Godot files (another lane's .import/.uid, .godot/) are never real work: put them back to origin/main
  const onMain = (p) => run('git', ['cat-file', '-e', `origin/main:${p}`], { allowFail: true }) !== null;
  // new .uid sidecars for scripts that already exist on main are noise even inside the lane (#976); .uid for scripts the PR adds stay
  const strayUidSet = new Set(strayUids(files, onMain).map((f) => f.path));
  const stray = files.filter((f) => strayUidSet.has(f.path) || (GENERATED_RE.test(f.path) && res.fails.some((m) => m.startsWith(`${f.path} is outside`))));
  if (stray.length) {
    for (const f of stray) {
      if (run('git', ['cat-file', '-e', `origin/main:${f.path}`], { allowFail: true }) !== null) git('checkout', 'origin/main', '--', f.path);
      else git('rm', '-f', '-q', '--ignore-unmatch', '--', f.path);
    }
    git('add', '-A');
    git('commit', '-m', `#${n} precheck: reset stray generated Godot files to origin/main\n\n${SIGN}`);
    console.log(`Reset ${stray.length} stray generated file(s) to origin/main:\n${stray.map((f) => `  ${f.path}`).join('\n')}`);
    files = diff();
    res = check(files);
  }
  // a protected file the task's own "Touches:" line names is the orchestrator's call (guard:ok), not something the worker can fix
  const touches = (/^\s*Touches:\s*(.+)$/im.exec(issue.body || '')?.[1] || '').split(',').map((s) => s.trim().replace(/^`|`$/g, ''));
  const waiting = res.fails.filter((m) => /^Protected file (\S+):/.test(m) && touches.includes(/^Protected file (\S+):/.exec(m)[1]));
  if (waiting.length) { res.fails = res.fails.filter((m) => !waiting.includes(m)); res.notes.push(...waiting.map((m) => `${m} (named in the task's Touches: the orchestrator adds guard:ok)`)); }
  // a changed existing test is a guard warning, not a failure (the merge waits for guard:ok, which only exists once the PR does; #895).
  // The worker explains each changed test in the PR body; the reviewer or orchestrator grants guard:ok after reading it.
  res.notes = res.notes.map((m) => (/^Existing test \S+ was (changed|deleted)/.test(m) ? `${m} Open the PR anyway and add a "### Changed tests" section saying why each one changed.` : m));
  for (const m of res.notes) console.log(`note: ${m}`);
  if (res.fails.length) {
    console.log(`PRECHECK FAIL (the guard would fail this PR):\n${res.fails.map((m) => `- ${m}`).join('\n')}`);
    return false;
  }
  console.log('PRECHECK PASS (the guard rules find nothing).');
  return true;
}

switch (cmd) {
  case 'uid-selfcheck':
    uidSelfCheck();
    break;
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
    // --only <a,b> and/or --changed pick the files (TEST_ONLY for run_all.gd); neither = the whole suite
    const only = (argFlag('only') || '').split(',').map((s) => s.trim()).filter(Boolean);
    if (process.argv.includes('--changed')) {
      // agents that may only type exact commands (agy) list the extra tests their task names in .swarm/test-only.txt
      only.push(...read('test-only.txt', false).split(/[,\s]+/).filter((t) => t && !only.includes(t)));
      const base = argFlag('base') || 'origin/main';
      const { tests, why, changed } = changedTests(base);
      console.log(`test --changed: ${changed.length} changed file(s) under game/ vs ${base}; ${tests.length} related test file(s):`);
      for (const [t, r] of why) console.log(`  ${t.slice('game/tests/'.length)}  <- ${r}`);
      only.push(...tests.filter((t) => !only.includes(t)));
      // --list (CI, batch testing 2026-12-13): print the picked files as the last line and stop. The cheap whole-game
      // checks always run. Never an empty last line: that means the whole suite, which one PR job cannot finish in its
      // 25 min limit (#1695, #1722, #1196 were cut off). The merge train runs the whole suite before anything merges.
      if (process.argv.includes('--list')) {
        // orphans, perf and light budgets: each turned main red on 2026-12-14 after a PR that never ran them (9 s together)
        const ALWAYS_RUN = ['test_no_orphan_scenes.gd', 'test_perf_budget.gd', 'test_static_light_budget.gd', 'test_boot.gd', 'test_no_missing_resources.gd', 'test_credits_screen.gd', 'test_tuning_fields_used.gd', 'test_group_wiring.gd',
          // the assembled levels (12 s together): a HUD or menu scene sits inside all of them (#1972 turned main red for 40 min)
          ...[1, 2, 3, 4, 5].map((n) => `test_level_${n}.gd`)];
        // and every quick test: the 162 files under 0.4 s take 14 s together, and whole-repo checks such as
        // test_lane_file_paths relate to no changed file by name (2026-12-13: five trains lost to misses like that)
        let timings = {};
        try { timings = JSON.parse(readFileSync(join(cwd, 'game/tests/shard_timings.json'), 'utf8')); } catch {}
        const quick = Object.keys(timings).filter((t) => timings[t] <= 400 && existsSync(join(cwd, 'game/tests', t)));
        console.log([...new Set([...only, ...ALWAYS_RUN, ...quick])].join(','));
        break;
      }
      if (!only.length) { console.log('No related tests: nothing to run locally. the whole suite runs on the merge train.'); break; }
    }
    const env = { ...process.env };
    if (only.length) { env.TEST_ONLY = only.join(','); console.log(`TEST_ONLY=${env.TEST_ONLY}`); }
    else console.log('Running the WHOLE suite (slow; the merge train runs it in 4 shards). Workers: use `test --changed` instead.');
    const godotBin = resolveGodotBin();
    // Register any new class_name scripts before running tests so fresh worktrees don't fail with parse errors.
    spawnSync(godotBin, ['--headless', '--path', 'game', '--import'], { cwd, encoding: 'utf8', timeout: 120_000, stdio: ['ignore', 'pipe', 'pipe'] });
    const res = spawnSync(godotBin, ['--headless', '--path', 'game', '--script', 'res://tests/run_all.gd'], { cwd, env, encoding: 'utf8', timeout: 480_000, stdio: ['ignore', 'pipe', 'pipe'] });
    const out = (res.stdout || '').trim();
    const err = (res.stderr || '').trim();
    if (out) console.log(out);
    if (err) console.error(err);
    if (res.error?.code === 'ETIMEDOUT' || res.signal) die('tests TIMED OUT after 480 s (check for unhandled await or infinite loop)');
    if (res.status !== 0) die(`tests FAILED (exit ${res.status})`);
    break;
  }
  case 'capture': {
    const specFile = join(cwd, `game/tools/shots/task-${T.issue}.json`);
    const spec = `res://tools/shots/task-${T.issue}.json`;
    if (!existsSync(specFile)) die(`write game/tools/shots/task-${T.issue}.json first (format: kb/guides/proof-capture.md)`);
    const parsed = JSON.parse(readFileSync(specFile, 'utf8'));
    const hasShots = Array.isArray(parsed.shots) && parsed.shots.length > 0;
    const hasClips = Boolean(parsed.clip || (Array.isArray(parsed.clips) && parsed.clips.length > 0));
    if (!hasShots && !hasClips) die(`game/tools/shots/task-${T.issue}.json needs "shots" and/or "clip"/"clips"`);
    if (hasShots) {
      ensureImportCache();
      run('godot', ['--path', 'game', '--rendering-driver', 'vulkan', 'res://tools/screenshot_rig.tscn', '--', `--spec=${spec}`]);
      const pngs = existsSync(join(cwd, 'game/proof_out')) ? readdirSync(join(cwd, 'game/proof_out')).filter((f) => f.startsWith(`task-${T.issue}-`) && f.endsWith('.png')) : [];
      if (!pngs.length) die(`no game/proof_out/task-${T.issue}-*.png produced`);
      for (const f of pngs) run('gh', ['release', 'upload', PROOF_RELEASE, join('game/proof_out', f), '--clobber', '--repo', T.repo]);
      for (const f of pngs) console.log(`![proof](https://github.com/${T.repo}/releases/download/${PROOF_RELEASE}/${f})   (local: game/proof_out/${f})`);
    }
    if (hasClips) runClips(spec, extractClips(parsed));
    break;
  }
  case 'clip': {
    const { resSpec, clips } = resolveClipSpec();
    runClips(resSpec, clips);
    break;
  }
  case 'blender': {
    const b = JSON.parse(read('blender.json'));
    if (!b.script) die('.swarm/blender.json needs "script" (and "file" to open an existing .blend)');
    // --factory-startup: user add-ons on the host can fail to import and kill the run before the script starts (#361)
    console.log(run('blender', ['-b', '--factory-startup', ...(b.file ? [b.file] : []), '--python', b.script]));
    break;
  }
  case 'botrun':
    runBotBalance(process.argv.slice(3));
    break;
  case 'precheck':
    process.exit((await precheck(argFlag('body') || sw('pr.md'))) ? 0 : 1);
    break;
  case 'submit': {
    const pr = read('pr.md');
    if (!new RegExp(`close[sd]?\\s+#${T.issue}\\b`, 'i').test(pr)) die(`.swarm/pr.md must contain "Closes #${T.issue}" (use .github/pull_request_template.md)`);
    if (!(await precheck(sw('pr.md')))) die('precheck failed: fix the lines above, then run submit again. The task stays status:claimed.');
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
    die('commands: whoami, sync, status, checkpoint, precheck, test, capture, clip, blender, botrun, submit, block, infeasible');
}
