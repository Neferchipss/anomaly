# Proof capture

Every PR needs a **Proof** image (or GIF): what the change looks like in the game. The dashboard shows it next to the "In the game" sentence, so pick a frame or short loop a non-programmer understands.

Verified for Godot 4.6.2 + `ffmpeg` on Windows with a GPU (`vulkan`), 2026-12-07. Capture on your own machine, not in CI (GitHub runners have no GPU).

## First: do you need a picture? (2026-12-13)

All workers share one laptop and its one graphics card, so a capture makes everyone wait. Choose the cheapest proof that shows the change:

| The task changes | Proof |
|---|---|
| Logic, saves, enemy paths, numbers, sounds | **No picture**, when the task says `Proof: test output`: paste the passing test line |
| Collisions, ramps, prop placement, layout | **Plain** stills: put `"plain": true` at the top level of the spec (sun only: no shadows, small lights, glow or fog). Not `DEBUG_DRAW_UNSHADED`: our toon shader draws black without a light |
| Textures, lighting, UI, effects, the look of something | Normal stills, at most 4 |
| Motion or timing that a still can't show | One `clip` |

- Put every shot in one spec, so the level loads once. Set the spec up fully before you run it; don't capture to explore. To find out where things are, read the scene or use a headless script with ray casts.
- Load the smallest scene that shows the change (one arena, one prop), not the whole level.
- The default size is 960x540 at 30 fps. Set `width`/`height` only when small text must be readable.
- **`[queue] waiting for a free ... slot`**: Godot runs take turns on the laptop (3 headless, 1 rendered). Let it wait. If it ends with exit code 75, nothing ran and nothing failed: do other work, then run it again.
- **Before and after in one run** (the capture queue is slow): put two copies of the scene in one proof scene, far apart, with the new node removed from the first, and give each spot a second shot offset by the same distance (`levels/level5/proof/task_2125_foundry.gd`). `capture` may exit 1 on Godot's "RID allocations leaked at exit" lines even though the PNGs rendered; it then skips the upload, so check `game/proof_out/` and upload by hand.

## When to use `capture` vs `clip`

- The rig lives in `game/tools/screenshot_rig.gd` + `.tscn` (added once by a `lane:core` task; copy from the skill's `scripts/` if it isn't there yet and say so in your PR).
- Write a spec for your shot, e.g. `game/tools/shots/task-9.json`:
  ```json
  { "scene": "res://levels/level1.tscn",
    "output_dir": "res://proof_out",
    "shots": [ { "name": "task-9-chase", "position": [0, 2, 8], "look_at": [0, 1, 0] } ] }
  ```
  For something moving, use `spawn_scene` + `focus_offset` and the rig follows it.
- Run it **without `--headless`** (headless renders nothing and still logs success):
  ```
  godot --path game --rendering-driver vulkan res://tools/screenshot_rig.tscn -- --spec=res://tools/shots/task-9.json
  ```
  On Windows `d3d12` also works. A window flashes open; that's expected.
- **Check the PNG exists and open it.** Wrong framing is the usual failure; adjust and rerun. For `spawn_scene` UI/`CanvasLayer` shots (e.g. short hit-marker flashes), use `settle_frames >= 4` — `settle_frames: 2` can read the previous shot's Vulkan framebuffer before the new frame presents.
- **Changed a texture or its `.import`? Reimport before the "after" shot** (verified Godot 4.6.2, 2026-12-12): `capture` imports only when no cache exists, so it silently renders the old texture. `agent-tools.mjs test --only <file>` runs the import first.
| Command | Output | Use when |
|---|---|---|
| `node scripts/agent-tools.mjs capture` | PNG still(s) | Layout, models, materials, lighting, HUD arrangement, static before/after comparisons |
| `node scripts/agent-tools.mjs clip` | Palette-optimized GIF (< 5 MB) or MP4 | Motion, timing, and feel: weapon recoil, grapple arcs, dash/jump momentum, enemy lunges, hit-stop, animated VFX |

Both commands render into `game/proof_out/` (git-ignored, holds `.gdignore`), upload to the repo's `proofs` release, and print the ready-to-paste markdown embed line. **Always open the output file locally to check framing before submitting.**

## 1. Still screenshots (`capture`)

Write `game/tools/shots/task-<n>.json` (see `.claude/skills/godot-screenshot-rig/SKILL.md` for all rig options):

```json
{
  "scene": "res://levels/level1.tscn",
  "output_dir": "res://proof_out",
  "shots": [
    { "name": "task-9-chase", "position": [0, 2, 8], "look_at": [0, 1, 0] }
  ]
}
```

Then run:
```
node scripts/agent-tools.mjs capture
```
A scene that calls `make_current()` on its own camera in `_ready` steals every shot from the rig (all stills come out identical): only take the camera when the viewport has none or it is your own child (#2195). For something moving, use `spawn_scene` + `focus_offset` + `input_hold`. Never pass `--headless` when running `screenshot_rig.tscn` manually (headless renders nothing and still logs success). A window briefly flashes open; that's expected.

## 2. Animated proof clips (`clip`)

Add a `"clip"` (or `"clips"` array) field to `game/tools/shots/task-<n>.json` — **recommended for all lanes**, because `game/tools/shots/task-*.json` is always allowed by `scripts/pr-guard.mjs` (a standalone `game/tools/shots/clip-<n>.json` is also supported, e.g. in `lane:core`).

Example — a 1.8 s smooth orbit of `test_arena.tscn` (`game/tools/shots/task-104.json`):
```json
{
  "scene": "res://levels/test/test_arena.tscn",
  "clip": {
    "name": "task-104-test-arena-orbit",
    "duration_s": 1.8,
    "fps": 15,
    "width": 640,
    "orbit": { "target": [0, 1.8, -2], "radius": 16.0, "height": 6.5, "start_deg": -30, "end_deg": 30 }
  }
}
```

Then run:
```
node scripts/agent-tools.mjs clip
```
(`node scripts/agent-tools.mjs capture` also processes `"clip"` / `"clips"` in `task-<n>.json` alongside any `"shots"`.)

**A bare or frozen enemy means its script does not compile** (verified Godot 4.6.2, 2026-12-10): Godot still instantiates the scene, as a plain node with no script, visual or AI. The clip rig exits 1 and names the node; read the `Parse Error` above it. `screenshot_rig` has no such check.

### What `clip` does
1. Launches Godot with `--rendering-driver vulkan --fixed-fps <capture_fps> --write-movie` so every frame advances deterministically regardless of GPU frame time.
2. Uses `game/tools/clip_rig.tscn` whenever camera motion (`orbit`, `position`→`end_position`, `look_at`→`end_look_at`, `rotation_deg`→`end_rotation_deg`), target following (`spawn_scene` / `focus_path` + `focus_offset`), or scripted input (`input_hold`, `timeline`) is configured; otherwise launches `scene` directly.
3. Supersamples up to 2× (capped at 1280×720) and runs two-pass `ffmpeg` Lanczos + `palettegen`/`paletteuse` encoding to keep GIFs crisp and under 5 MB (automatically stepping down palette/fps/width if a busy clip exceeds `max_mb`).
4. Uploads the result to the `proofs-3` release (`PROOF_RELEASE` in `scripts/agent-tools.mjs`; `proofs` and `proofs-2` are full at GitHub's 1000-asset limit) (`--clobber`) and prints `![proof](https://github.com/<owner>/<repo>/releases/download/proofs-3/task-<n>-<name>.gif)`.

### Useful clip options
- `format`: `"gif"` (default, embeds as `![proof](...)`) or `"mp4"` (H.264, prints `<video ...>`). Prefer `"gif"` for PR proofs so GitHub and the dashboard render it inline.
- `duration_s` (default `2.0`), `fps` (default `15` for GIF, `30` for MP4), `capture_fps` (default `30`), `width` (default `640`), `settle_frames` (default `10` with rig, skipped before encoding), `max_mb` (default `5.0`).
- **First-person / gameplay clips:** set `"spawn_scene": "res://player/player.tscn"`, `"spawn_position": [0, 0, 16]`, `"use_scene_camera": true`, and drive actions with `"input_hold": { "move_forward": 1.2 }` or `"timeline": [ { "at": 0.2, "tap": "fire" }, { "at": 0.6, "press": "grapple" } ]`.
- **Direct scene clip** (scene already has its own camera and animation): omit rig keys or set `"direct": true`, plus optional `"skip_s"` to trim startup frames.
- **HiDPI Windows crop gotcha (`--write-movie`, verified 2026-12-08 on Godot 4.6.2):** on 150% DPI Windows screens, `--resolution 1280x720` can center-crop a `1920x1080` canvas and clip HUD/screen-edge overlays; set `"render_width": 1920, "render_height": 1080` in the clip entry so the full viewport is captured before `ffmpeg` scales down to `width`.

## 3. Manual upload (only if running Godot by hand)

`agent-tools` uploads automatically. If you ran Godot/ffmpeg by hand, upload to the shared `proofs` release:
```
gh release upload proofs game/proof_out/task-9-chase.png --clobber
```
Name files `task-<issue>-<what>.png` (or `.gif`) so they never collide. Put the returned markdown link under `### Proof` in the PR body:
```markdown
![proof](https://github.com/<owner>/<repo>/releases/download/proofs-3/task-9-chase.png)
```

## Art tasks
Proof is a turntable render from Blender (see `blender-to-godot.md`) **or** the asset placed in a test scene and captured as above. Not a screenshot of the Blender UI.

## Tech tasks with nothing to see
Use a capture of the evidence instead: test output, the CI check passing, a before/after timing. Still an image, still one sentence in **In the game** saying what it unlocks.
