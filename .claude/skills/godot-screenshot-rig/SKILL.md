---
name: godot-screenshot-rig
description: Capture real rendered PNG screenshots from any Godot 4 project by scripting camera placements — closes the "working blind" gap where an agent edits visuals/shaders/art without ever seeing a frame. Use when asked to iterate on visual style, art direction, lighting, shaders, or asset swaps in a Godot project, or whenever you need to visually verify a Godot scene change without a human at the keyboard.
---

# Godot Screenshot Rig

Any agent editing visuals in a Godot project blind (no eyes on a rendered frame) is guessing.
This skill gives you a scriptable way to launch a Godot project, place a camera at named spots
(static landmarks, or chasing a spawned/moving object), and save real PNGs you can then `Read`
as images. Iterate: change a shader/material/asset → rerun → read the PNG → compare.

## Setup (one-time per project)

Copy the two bundled files into the target project's `tools/` directory (create it if it doesn't exist):

- `scripts/screenshot_rig.gd` → `<project>/tools/screenshot_rig.gd`
- `scripts/screenshot_rig.tscn` → `<project>/tools/screenshot_rig.tscn`

These are plain Godot 4 assets with no project-specific dependencies — they don't reference any
autoload or class the target project defines. Read `screenshot_rig.gd`'s header comment; it's the
full spec reference and duplicating it here would just drift out of sync.

Then write a `tools/screenshots.json` spec **for that project** (not bundled — every project's
scenes/coordinates/classes differ). Minimum viable spec:

```json
{
  "scene": "res://path/to/scene_to_screenshot.tscn",
  "output_dir": "res://docs/screenshots/latest",
  "shots": [
    { "name": "overview", "position": [0, 10, 20], "look_at": [0, 0, 0] }
  ]
}
```

To find real coordinates for landmark shots, read the scene file or the script that builds it
(grep for `Vector3(` literals, building/road placements, spawn points) rather than guessing —
first-guess coordinates are frequently wrong (a camera facing a wall instead of the intended
landmark is the most common failure; expect to iterate 1-2 times per shot).

For a moving/gameplay shot (e.g. "see this vehicle class in motion"), use `spawn_scene` +
`focus_offset` + `input_hold` instead of guessing a moving camera path — the rig chases the
spawned node automatically. See the script header for the full field list (`position`, `look_at`,
`rotation_deg`, `focus_path`, `spawn_scene`, `spawn_position`, `spawn_rotation_deg`, `focus_offset`,
`focus_look_at_offset`, `input_hold`, `settle_frames`, `fov`, `output`).

## Running it — THE CRITICAL GOTCHA

**Do not pass `--headless`.** On Windows (and generally), the "headless" display driver only
supports the "dummy" (no-GPU) rendering driver. `get_viewport().get_texture()` silently returns
null in that mode and every `save_png` call fails — with no crash and a deceptively clean-looking
log (it'll happily print "ALL SHOTS SAVED" while having written zero files). **Always verify PNG
files actually exist on disk after a run — do not trust the log alone.**

Instead, run with a real rendering driver. This opens an actual (visible, briefly) window — that's
expected and fine for this workflow, it is not true CI-headless:

```
<path-to-godot-executable> --rendering-driver <d3d12|vulkan|opengl3> \
  res://tools/screenshot_rig.tscn -- --spec=res://tools/screenshots.json
```

Check the project's `project.godot` `[rendering]` section for its configured driver, or just find
the platform default (Vulkan on Linux/Mac, d3d12 or Vulkan on Windows) and try it — if wrong, Godot
usually reports a clear driver-init error rather than silently falling back to dummy.

Run this synchronously and wait for it to exit (it calls `get_tree().quit()` itself once every
shot is captured) — don't background it and poll, the whole run is typically a few seconds.

## After running

`Read` each output PNG directly — this tool's whole point is that you can now see what you changed.
Compare against a previous run's screenshots if doing before/after art-direction work (put them in
sibling directories, e.g. `docs/screenshots/before/` and `docs/screenshots/after/`, using the same
shot names and camera transforms so the comparison is apples-to-apples).

## Known limitations

- Requires a display-capable environment with a GPU driver (this is desktop iteration, not a
  server/CI pipeline).
- A window will briefly appear on screen during capture; this is unavoidable given the headless
  rendering gap described above.
- Shader/material changes that depend on runtime state (e.g. time-based effects) may need a longer
  `settle_frames` before the frame looks representative.
