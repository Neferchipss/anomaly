// Runs hitch_probe once per arena with an empty APPDATA (cold user:// shader cache) and prints a
// table (#2080). `node game/tools/perf/hitch_run.mjs <tag> [arena-substring ...]`
import { execFileSync } from 'node:child_process';
import { mkdirSync, readdirSync, readFileSync, existsSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';

const [tag = 'run', ...only] = process.argv.slice(2);
const out = resolve('.swarm', 'hitch', tag);
mkdirSync(out, { recursive: true });

const arenas = [];
for (const dir of readdirSync('game/levels').filter((d) => /^level\d$/.test(d)).sort()) {
  for (const f of readdirSync(join('game/levels', dir)).sort()) {
    if (/^l\d+_a\d+_.*\.tscn$/.test(f) && !f.includes('proof')) arenas.push(`levels/${dir}/${f}`);
  }
}
arenas.push('levels/level5/l5_boss_heart.tscn');

for (const arena of arenas.filter((a) => !only.length || only.some((o) => a.includes(o)))) {
  const name = arena.split('/').pop().replace('.tscn', '');
  const json = join(out, `${name}.json`);
  const env = { ...process.env, APPDATA: mkdtempSync(join(tmpdir(), 'hitch-')), __GL_SHADER_DISK_CACHE: '0' };
  try {
    const log = execFileSync('godot', ['--path', 'game', '--rendering-driver', 'vulkan',
      'res://tools/perf/hitch_probe.tscn', '--', `--arena=${arena}`, '--duration=40', `--out=${json}`],
    { env, encoding: 'utf8', timeout: 1500000, stdio: ['ignore', 'pipe', 'pipe'] });
    console.log(log.split('\n').filter((l) => l.startsWith('[hitch]')).join('\n'));
  } catch (e) {
    console.log(`[hitch] ${name} FAILED ${e.status} ${String(e.stdout || '').slice(-1500)} ${String(e.stderr || '').slice(-1500)}`);
  }
}

console.log('\n| Arena | Worst ms | > 33 ms | > 50 ms | Warm-up ms |\n|---|---|---|---|---|');
for (const f of existsSync(out) ? readdirSync(out).sort() : []) {
  const r = JSON.parse(readFileSync(join(out, f), 'utf8'));
  console.log(`| ${r.arena} | ${r.worst_ms} | ${r.over_33} | ${r.over_50} | ${r.warmup_ms} |`);
}
