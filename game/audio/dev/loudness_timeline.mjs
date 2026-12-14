// #2118: momentary loudness once a second for each wav, to see where a segment is loud or quiet.
// Usage: node game/audio/dev/loudness_timeline.mjs <a.wav> [b.wav ...]
import { spawnSync } from 'node:child_process';

for (const wav of process.argv.slice(2)) {
  const log = spawnSync('ffmpeg', ['-hide_banner', '-nostats', '-i', wav, '-af', 'ebur128', '-f', 'null', '-'],
    { encoding: 'utf8', maxBuffer: 1 << 28 }).stderr;
  const values = [...log.matchAll(/M:\s*(-?[\d.]+)/g)].map((m) => Math.round(Number(m[1])));
  console.log(wav.split('/').pop(), values.filter((_, i) => i % 10 === 9).join(' '));
}
