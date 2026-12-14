#!/usr/bin/env node
// Films the reveal reel (task #2077): every shot of reveal.json in Godot's Movie Maker mode, trimmed and
// joined with ffmpeg, plus a contact sheet. From the repo root:
//   node game/tools/reveal/film.mjs [--shot a,b] [--out build/reveal] [--no-hud] [--no-music] [--keep-raw] [--upload <release>]
// Guide: kb/guides/reveal-reel.md
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';

const args = process.argv.slice(2);
const opt = (name, fallback) => (args.includes(name) ? args[args.indexOf(name) + 1] : fallback);
const root = process.cwd();
const project = join(root, 'game');
const list = opt('--list', 'res://tools/reveal/reveal.json');
const outDir = resolve(opt('--out', join('build', 'reveal')));
const only = (opt('--shot', '') || '').split(',').filter(Boolean);
const override = join(project, 'override.cfg');

const shots = JSON.parse(readFileSync(join(project, list.replace('res://', '')), 'utf8')).shots
  .filter((s) => only.length === 0 || only.includes(s.name));
if (!existsSync(join(project, 'project.godot'))) throw new Error('run from the repo root');
if (shots.length === 0) throw new Error('no shot matches');

function run(cmd, argv, opts = {}) {
  let res = spawnSync(cmd, argv, { cwd: root, stdio: 'inherit', ...opts });
  // 75: a busy machine's Godot queue never started the run, so ask again
  for (let i = 0; i < 10 && res.status === 75; i++) res = spawnSync(cmd, argv, { cwd: root, stdio: 'inherit', ...opts });
  if (res.status !== 0 && res.status !== opts.tolerate) {
    throw new Error(`${cmd} failed (exit ${res.status}${res.error ? `, ${res.error.message}` : ''})`);
  }
}
// Godot on Windows can crash while shutting down, after the movie is finished (access violation).
const CRASH_AT_EXIT = 0xC0000005;
const seconds = (file) => Number(spawnSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration',
  '-of', 'csv=p=0', file], { encoding: 'utf8' }).stdout);
const ffmpeg = (...argv) => run('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', ...argv]);

mkdirSync(join(outDir, 'userdata'), { recursive: true });
// the films are large and made again at any time: the folder ignores itself
writeFileSync(join(outDir, '.gitignore'), '*\n');
// models and sounds added since the last run are imported first, or they are missing from the film
run('godot', ['--headless', '--path', 'game', '--import']);

// Godot reads the movie quality and window size from the project settings at start.
const MARK = '; written by film.mjs';
// a killed run leaves ours behind: replace it, but never somebody else's
if (existsSync(override) && !readFileSync(override, 'utf8').startsWith(MARK)) {
  throw new Error('game/override.cfg already exists: remove it first');
}
writeFileSync(override, [
  MARK, '[editor]', 'movie_writer/video_quality=0.95', 'movie_writer/mix_rate=48000', '',
  '[display]', 'window/size/viewport_width=1920', 'window/size/viewport_height=1080', '',
].join('\n'));

// The player's own saves and settings are never touched: the film runs with a fresh user folder.
const userData = join(outDir, 'userdata');
const env = { ...process.env, APPDATA: userData, XDG_DATA_HOME: userData };

const clips = [];
const rows = [];
try {
  for (const shot of shots) {
    rmSync(userData, { recursive: true, force: true });
    mkdirSync(userData, { recursive: true });
    const raw = join(outDir, `${shot.name}.avi`);
    const meta = join(outDir, `${shot.name}.meta.json`);
    const clip = join(outDir, `${shot.name}.mp4`);
    rmSync(meta, { force: true });
    console.log(`[reveal] filming ${shot.name}`);
    const userArgs = [`--shot=${shot.name}`, `--list=${list}`, `--meta=${meta}`];
    if (args.includes('--no-hud')) userArgs.push('--no-hud');
    if (args.includes('--no-music')) userArgs.push('--no-music');
    run('godot', ['--path', 'game', '--rendering-driver', 'vulkan', '--resolution', '1920x1080',
      '--write-movie', raw, '--fixed-fps', '60', 'res://tools/reveal/reveal_director.tscn', '--', ...userArgs],
    { env, timeout: 1_800_000, tolerate: CRASH_AT_EXIT });
    if (!existsSync(raw) || !existsSync(meta)) throw new Error(`${shot.name}: Godot wrote no movie`);

    const { clock_frame: clockFrame, fps } = JSON.parse(readFileSync(meta, 'utf8'));
    const from = clockFrame / fps + shot.start_s;
    ffmpeg('-ss', from.toFixed(4), '-i', raw, '-t', String(shot.length_s),
      '-vf', 'scale=1920:1080:flags=lanczos,fps=60', '-c:v', 'libx264', '-preset', 'slow', '-crf', '19',
      '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '192k', '-ar', '48000', '-ac', '2', '-movflags', '+faststart', clip);
    // a movie cut off early (a crash mid-shot) must not pass as a finished one
    if (!(seconds(clip) >= shot.length_s - 0.1)) throw new Error(`${shot.name}: the movie ends early`);
    if (!args.includes('--keep-raw')) rmSync(raw, { force: true });
    clips.push(clip);

    // contact sheet row: six evenly spaced frames; also one large still for the PR
    const row = join(outDir, `${shot.name}.row.png`);
    const every = Math.floor((shot.length_s * 60) / 6);
    ffmpeg('-i', clip, '-vf', `select='eq(mod(n\\,${every})\\,${Math.floor(every / 2)})',scale=320:180,tile=6x1`,
      '-frames:v', '1', row);
    ffmpeg('-ss', (shot.still_s ?? shot.length_s / 2).toString(), '-i', clip, '-frames:v', '1',
      '-vf', 'scale=960:540', join(outDir, `${shot.name}.still.png`));
    rows.push(row);
  }
} finally {
  rmSync(override, { force: true });
}
rmSync(userData, { recursive: true, force: true });

const joined = join(outDir, 'reveal.mp4');
const concat = join(outDir, 'concat.txt');
writeFileSync(concat, clips.map((c) => `file '${c.replaceAll('\\', '/')}'`).join('\n'));
ffmpeg('-f', 'concat', '-safe', '0', '-i', concat, '-c', 'copy', '-movflags', '+faststart', joined);

const sheet = join(outDir, 'contact-sheet.png');
if (rows.length === 1) ffmpeg('-i', rows[0], sheet);
else ffmpeg(...rows.flatMap((r) => ['-i', r]), '-filter_complex', `vstack=inputs=${rows.length}`, '-frames:v', '1', sheet);
console.log(`[reveal] ${joined}\n[reveal] ${sheet}`);

const release = opt('--upload', '');
if (release) {
  run('gh', ['release', 'upload', release, joined, sheet, '--clobber']);
}
