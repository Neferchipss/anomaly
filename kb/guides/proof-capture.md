# Proof capture

Every PR needs a **Proof** image: what the change looks like in the game. The dashboard shows it next to the "In the game" sentence, so pick a frame a non-programmer understands.

Verified approach for Godot 4.6.x on a laptop with a GPU, 2026-12-06. Capture on your own machine, not in CI (GitHub runners have no GPU).

## 1. Take the screenshot
Use the `godot-screenshot-rig` skill (`.claude/skills/godot-screenshot-rig/SKILL.md`). Short version:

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

`game/proof_out/` holds a `.gdignore` file (so Godot never imports the PNGs) and is git-ignored. Proof images are uploaded, never committed.

## 2. Motion (optional)
If a still can't show it (recoil, an enemy lunging), record a short clip with Godot's movie writer and turn it into a GIF:
```
godot --path game --write-movie proof_out/task-11.avi --fixed-fps 30 --quit-after 120 res://levels/test_room.tscn
ffmpeg -i game/proof_out/task-11.avi -vf "fps=15,scale=640:-1" game/proof_out/task-11.gif
```
Keep it under ~5 MB.

## 3. Upload it
Proofs are attached to the repo's `proofs` release (one shared pre-release, created once by the orchestrator, never deleted):
```
gh release upload proofs game/proof_out/task-9-chase.png --clobber
```
The image URL is then
`https://github.com/<owner>/<repo>/releases/download/proofs/task-9-chase.png`.
Name files `task-<issue>-<what>.png` so they never collide.

## 4. Put it in the PR
Under `### Proof` in the PR template:
```markdown
![proof](https://github.com/<owner>/<repo>/releases/download/proofs/task-9-chase.png)
```

## Art tasks
Proof is a turntable render from Blender (see `blender-to-godot.md`) **or** the asset placed in a test scene and captured as above. Not a screenshot of the Blender UI.

## Tech tasks with nothing to see
Use a capture of the evidence instead: test output, the CI check passing, a before/after timing. Still an image, still one sentence in **In the game** saying what it unlocks.
