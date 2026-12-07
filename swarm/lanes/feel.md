# Lane: Feel (VFX and audio)

## What this lane is
What makes it look and sound like this game: the **FMF2-style comic rendering** (ink outlines, flat lighting bands, halftone shading) as shaders and screen effects, plus particles, decals, muzzle flashes, hit-stop, camera shake, the Rage screen effect, sound effects, music and audio buses.

## Read first
- `kb/art-bible.md` (the look, in measurable terms); `design/VISION.md` (why FMF2's rendering, desktop target)
- `kb/guides/godot-rules.md`; skill `godot-screenshot-rig` (look at every shader change; never tune blind)
- `kb/guides/image-generation.md` for hand-painted decal and texture art

## What exists
| Thing | Where | Notes |
|---|---|---|
| Shared 3-band + halftone spatial shader | `game/shaders/comic/spatial_comic_surface.gdshader` | 3 hard light bands (0.65 / 0.30), zone shadow tint via `LIGHT_IS_DIRECTIONAL` (no multi-light stacking), shadow-only 45° SDF halftone (5 px @ 1080p, fades 20–35 m), hard spec (0.85), emissive bypass. All values are shader uniforms. |
| Screen-space Depth+Normal ink outline pass | `game/shaders/comic/compositor_comic_outline.gd` + `.glsl` | Forward+ `CompositorEffect` at `POST_OPAQUE`: 2.5 px outer / 1.25 px inner creases (`#141012`), Roystan `1 - N·V` grazing bias, inner crease fade (15–35 m), fog attenuation (40–160 m), High (3×3 Sobel) & Low (4-tap Roberts Cross) presets. |
| Subtle comic paper grain pass | `game/shaders/comic/compositor_comic_grain.gd` + `.glsl` | Forward+ `CompositorEffect` at `POST_TRANSPARENT`, capped ≤ 3% (default 1.8%), disabled in Low preset. |
| Reusable comic compositor | `game/shaders/comic/comic_compositor.tres` | Drop into any `WorldEnvironment.compositor` for the game look. |
| Comic shader test arena | `game/shaders/test/comic_test.tscn` (+ `.gd`) | Outskirts light, sunset sky, flat depth fog (40–180 m), beveled primitives, 2 m character stand-in, sunlit dark-albedo test, multi-light alcove, reserved emissives, distant wreck silhouettes. Keys `1`/`2`/`3` switch High/Low/Off; `T` toggles Linear/AgX. |

## Planned structure
| Thing | Where |
|---|---|
| Comic rendering: outline post-process, banded lighting, halftone | `game/shaders/comic/` |
| Particles, decals, hit effects | `game/vfx/` |
| Sounds, music, audio bus layout | `game/audio/` |

## Rules
- **References first** (NEFER's quality standard): before building, check `kb/references/` or research games that do this really well, write the breakdown, match its quality in our style, compare side by side (`kb/guides/references.md`). The PR's References section is checked.
- Only change `game/vfx/**`, `game/audio/**`, `game/shaders/**`.
- **Desktop renderer (Forward+) is the target.** The web build is a preview and may look simpler; never compromise the desktop look for it.
- Every shader or effect change is proven with before/after shots from `swarm/shots.json`, matched against the art bible (and with `reference-inspector` when there's a target image).
- **VFX must look good** (NEFER): every effect is layered (core burst, secondary particles, decal or residue, light flash, sound), timed in frames to its reference, readable at 5 m and 20 m, and redrawn in our comic style (ink edge, flat bands, halftone). Proof for anything that moves is a clip at gameplay speed, plus one slowed to 25%.
- Feedback serves the pillars: weakpoint hits must feel and sound different from body hits; Rage must be unmistakable; every enemy tell needs a sound.
- Audio: everything through named buses (master, music, sfx, ui); volume settings live in the options menu (`lane:ui`).
- **Music is metal, made with AI tools** (NEFER). Each track keeps a `.prompt.md` recipe next to it (tool, prompt, date, settings), like generated images (`kb/guides/image-generation.md`), and the tool's licence terms must allow use in a released game: note them in `CREDITS.md`. Music is layered per intensity (traversal, wave, Rage, boss) so it can rise with the fight.
- **Gore** is comic-book gore in the art style (ink-splat decals, gibs), always behind the options toggle.
- Performance: an effect that costs more than 1 ms on FURY's machine (Quadro T2000, the weakest GPU) needs a cheaper fallback at the "low" quality setting.

## Contracts this lane uses (to be defined by the orchestrator)
- `event-bus` (hits, weakpoint hits, Rage, deaths: effects react to signals), `tuning` (effect strengths).

## Gotchas
- **Godot 4.6 Forward+ `CompositorEffect` implementation gotchas (verified 2026-12-07 on Godot 4.6.2):**
  - Run Depth + Normal outlines at `EFFECT_CALLBACK_TYPE_POST_OPAQUE` (`1`) with `needs_normal_roughness = true`, `access_resolved_depth = true`, `access_resolved_color = true`. Use `render_scene_data.get_view_projection(view)` (NOT `get_cam_projection(view)`, which takes 0 args).
  - Compile `.glsl` compute shaders lazily on the first `_render_callback` using `RDShaderSource.source_compute` (stripping `#[compute]`) + `rd.shader_compile_spirv_from_source(...)`. Never call `load()` inside `RenderingServer.call_on_render_thread()` from `_init()` (deadlocks ResourceLoader) and never `preload("...glsl")` (breaks `--headless` before import).
  - Convert sRGB colours (ink `#141012`, fog `#6f7376`) via `.srgb_to_linear()` before writing to the `POST_OPAQUE` linear HDR buffer, or ink washes out to mid-grey after sRGB encoding.
  - Guard Reverse-Z sky pixels (`raw_depth == 0.0`), decode view normals via `normalize(raw_nr.xyz * 2.0 - 1.0)`, apply Roystan `(1 - N·V)` grazing-angle bias on depth edges, and fade inner normal creases `15–35 m` so 20 m silhouettes stay clean.
  - With `FOG_MODE_DEPTH` (40–180 m), set `fog_sky_affect = 0.0` so flat depth fog doesn't overwrite the Outskirts sunset sky; `TONE_MAPPER_LINEAR` preserves saturated art-bible swatches without AgX washout.
  - Under `TONE_MAPPER_LINEAR`, linear band brightness `0.68` maps to `0.84` sRGB (subtle lit→mid step) — use `band_mid_brightness ≈ 0.52` (`~0.74` sRGB) for crisp 3-band separation, and keep reserved emissive energy near `1.32` (just above `glow_hdr_threshold = 1.25`) so `#ffb21f` hot amber does not clip R/G into lemon yellow.
- **Multi-light `light()` shadow tinting:** `light()` loops per light, `LIGHT_COLOR` is pre-multiplied by `PI`, and Forward+ multiplies `DIFFUSE_LIGHT` by `ALBEDO` automatically after `light()`. Use `ambient_light_disabled` and `mix()` the zone shadow tint floor into the lit band inside `if (LIGHT_IS_DIRECTIONAL)` (never put shadow floor in `fragment()` `EMISSION`, which bleeds into lit faces and pre-tonemap glow, and never add it per local light).
- **Halftones & AA:** Never enable TAA with 45° screen-space halftones (causes ghosting/smearing on fast FPS turns); use SMAA 1x (Godot 4.5+) or MSAA 2x with resolved compositor buffers, and fade halftone dots past `20–35 m`.
- **Godot 4.5+ stencil outlines:** Do not manually edit `Material.next_pass` on materials using `BaseMaterial3D.STENCIL_MODE_OUTLINE` (Godot manages and overwrites it); use `GeometryInstance3D.material_overlay` or custom `stencil_mode` spatial shaders for selective gameplay-tell rims (e.g., `#36f0ff` parry outlines).
