// Renders the four loading pictures from the game's own levels (#2034).
//
//   node game/ui/loading/render_pictures.mjs            all four
//   node game/ui/loading/render_pictures.mjs 2 3        only Levels 2 and 3 (4 is the boss hall)
//
// Each `shots/level_<n>.json` is a screenshot-rig spec (tools/screenshot_rig.tscn) whose scene is a
// stage (`stages/level_<n>_stage.tscn`: the level with its enemies stood in place). Change the camera
// or the enemies there and run this again. A window opens briefly; do not use --headless.
// Output: game/ui/loading/pictures/level_<n>.jpg (ffmpeg on the PATH) or .png (without it).
import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const game = resolve(here, '..', '..');
const out = join(here, 'pictures');
const raw = join(game, 'proof_out', 'loading');
const wanted = process.argv.slice(2).map(Number).filter((n) => n >= 1 && n <= 4);
const levels = wanted.length ? wanted : [1, 2, 3, 4];
// `godot` is the shared-laptop wrapper: it queues the one rendered run, like `agent-tools capture`.
const godot = 'godot';
const hasFfmpeg = spawnSync('ffmpeg', ['-version'], { stdio: 'ignore' }).status === 0;

mkdirSync(out, { recursive: true });
let failed = 0;
for (const n of levels) {
  const spec = `res://ui/loading/shots/level_${n}.json`;
  const run = spawnSync(godot, ['--path', game, '--rendering-driver', 'vulkan', 'res://tools/screenshot_rig.tscn', '--', `--spec=${spec}`],
    { stdio: 'inherit', timeout: 1_500_000 });
  const png = join(raw, `level_${n}.png`);
  if (run.status !== 0 || !existsSync(png)) {
    console.error(`level ${n}: no picture (godot exit ${run.status})`);
    failed++;
    continue;
  }
  if (hasFfmpeg) {
    const jpg = join(out, `level_${n}.jpg`);
    // A spec may name a `picture_filter` (an ffmpeg filter): the boss hall is lit dark for its fight.
    const filter = JSON.parse(readFileSync(join(here, 'shots', `level_${n}.json`), 'utf8')).picture_filter;
    const conv = spawnSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', png, ...(filter ? ['-vf', filter] : []), '-q:v', '3', jpg]);
    if (conv.status !== 0) { failed++; continue; }
    console.log(`level ${n}: ${jpg}`);
  } else {
    copyFileSync(png, join(out, `level_${n}.png`));
    console.log(`level ${n}: ${join(out, `level_${n}.png`)} (no ffmpeg: kept as PNG)`);
  }
}
process.exit(failed ? 1 : 0);
