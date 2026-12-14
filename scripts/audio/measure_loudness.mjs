// #2118: records each stretch of the game for 30 s and prints its integrated LUFS and true peak.
// Usage: node scripts/audio/measure_loudness.mjs <out-dir> [segment ...]
import { spawnSync } from 'node:child_process';
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';

const root = resolve(import.meta.dirname, '../..');
const [outArg, ...wanted] = process.argv.slice(2);
const out = resolve(outArg ?? '.swarm/loudness');
const segments = wanted.length ? wanted
  : 'title opening flyover quiet fight rage boss1 boss3 death clear closing credits stress'.split(' ');
mkdirSync(out, { recursive: true });
const godot = spawnSync('godot_console', ['--version']).status === 0 ? 'godot_console' : 'godot';

console.log('| segment | LUFS | true peak dBFS |\n|---|---|---|');
for (const seg of segments) {
  const avi = `${out}/${seg}.avi`;
  const wav = `${out}/${seg}.wav`;
  const run = spawnSync(godot, ['--path', `${root}/game`, '--write-movie', avi, '--fixed-fps', '30',
    'res://audio/dev/loudness_rig.tscn', '--', `--seg=${seg}`], { encoding: 'utf8', timeout: 400_000, maxBuffer: 1 << 28 });
  writeFileSync(`${out}/${seg}.log`, `${run.stdout}${run.stderr}`);
  spawnSync('ffmpeg', ['-hide_banner', '-nostats', '-y', '-i', avi, '-vn', '-c:a', 'pcm_s32le', wav]);
  rmSync(avi, { force: true });
  const report = spawnSync('ffmpeg', ['-hide_banner', '-nostats', '-i', wav, '-af', 'ebur128=peak=true', '-f', 'null', '-'],
    { encoding: 'utf8', maxBuffer: 1 << 28 }).stderr.split('Summary:')[1] ?? '';
  const lufs = report.match(/I:\s+(\S+) LUFS/)?.[1] ?? 'none';
  const peak = report.match(/Peak:\s+(\S+) dBFS/)?.[1] ?? 'none';
  console.log(`| ${seg} | ${lufs} | ${peak} |`);
}
