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
//   node scripts/agent-tools.mjs capture      render proof shots (and optional clips) from game/tools/shots/task-<n>.json, upload them, print the URLs
//   node scripts/agent-tools.mjs clip         render animated proof clip(s) from game/tools/shots/clip-<n>.json or task-<n>.json, encode GIF/MP4, upload, print embed
//   node scripts/agent-tools.mjs blender      run Blender headless: .swarm/blender.json { "file": "...blend", "script": "...py" }
//   node scripts/agent-tools.mjs submit       checkpoint + open/update the PR from .swarm/pr.md + set status:review
//   node scripts/agent-tools.mjs block        set status:blocked with the reason in .swarm/blocked.md
//   node scripts/agent-tools.mjs infeasible   outcome:infeasible + status:blocked with .swarm/infeasible.md (swarm/GROWTH.md S1)
import { readFileSync, existsSync, readdirSync, mkdirSync, statSync, rmSync } from 'node:fs';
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
    git('rm', '--cached', '-f', '-q', '--ignore-unmatch', '--', ...stray.slice(i, i + 50));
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
      run('gh', ['release', 'upload', 'proofs', join('game/proof_out', outFile), '--clobber', '--repo', T.repo]);
      const url = `https://github.com/${T.repo}/releases/download/proofs/${outFile}`;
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
      for (const f of pngs) run('gh', ['release', 'upload', 'proofs', join('game/proof_out', f), '--clobber', '--repo', T.repo]);
      for (const f of pngs) console.log(`![proof](https://github.com/${T.repo}/releases/download/proofs/${f})   (local: game/proof_out/${f})`);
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
    die('commands: whoami, sync, status, checkpoint, test, capture, clip, blender, submit, block, infeasible');
}
