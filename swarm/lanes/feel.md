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
| Rage comic screen overlay | `game/vfx/rage/rage_overlay.tscn` (`rage_overlay.gd`) | `CanvasLayer` (`layer = 0`, `mouse_filter = IGNORE`) reacting strictly to `Events.rage_changed`, `rage_activated`, `rage_ended`; all tunables in `Tune.data` (`rage_overlay_*`) |
| Rage comic overlay shader | `game/shaders/comic/canvas_vfx_rage_overlay.gdshader` | Single-pass Porter-Duff comic ink (`#141012`) + signal-red (`#ff2d3a`) 45° Ben-Day halftones + stepped Spider-Verse radial speed lines with strict center-aim `safe_radius` |
| Rage overlay proof scene | `game/vfx/rage/rage_overlay_proof.tscn` (`rage_overlay_proof.gd`) | Standalone arena showcase driving `Events` signals (`1`/`2`/`3`/`R`/`Q`) for Off, 90% Ready, and Active states |
| Shared 3-band + halftone spatial shader | `game/shaders/comic/spatial_comic_surface.gdshader` | 3 hard light bands (0.65 / 0.30), zone shadow tint via `LIGHT_IS_DIRECTIONAL` (no multi-light stacking), shadow-only 45° SDF halftone (5 px @ 1080p, fades 20–35 m), hard spec (0.85), emissive bypass. All values are shader uniforms. |
| Screen-space Depth+Normal ink outline pass | `game/shaders/comic/compositor_comic_outline.gd` + `.glsl` | Forward+ `CompositorEffect` at `POST_OPAQUE`: 2.5 px outer / 1.25 px inner creases (`#141012`), Roystan `1 - N·V` grazing bias, inner crease fade (15–35 m), fog attenuation (40–160 m), High (3×3 Sobel) & Low (4-tap Roberts Cross) presets. |
| Subtle comic paper grain pass | `game/shaders/comic/compositor_comic_grain.gd` + `.glsl` | Forward+ `CompositorEffect` at `POST_TRANSPARENT`, capped ≤ 3% (default 1.8%), disabled in Low preset. |
| Reusable comic compositor | `game/shaders/comic/comic_compositor.tres` | Drop into any `WorldEnvironment.compositor` for the game look. |
| Comic shader test arena | `game/shaders/test/comic_test.tscn` (+ `.gd`) | Outskirts light, sunset sky, flat depth fog (40–180 m), beveled primitives, 2 m character stand-in, sunlit dark-albedo test, multi-light alcove, reserved emissives, distant wreck silhouettes. Keys `1`/`2`/`3` switch High/Low/Off; `T` toggles Linear/AgX. |
| Impact feel controller (`CameraFeel`) | `game/vfx/impact_feel/camera_feel.tscn` + `.gd` | Spring-damped weapon recoil (`pistol`/`rifle`/`volley`), distance-attenuated explosion trauma shake, and real-time weakpoint/Rage hit-stop; listens purely to `Events` and reads all tunables from `Tune.data` (`impact_feel_intensity` accessibility scale). |
| Impact feel proof scene + telemetry HUD | `game/vfx/impact_feel/impact_feel_proof.tscn` + `impact_feel_hud.gd` | Interactive range + live HUD overlay of trauma, recoil pitch/roll, shake P/Y/R/offset, and hit-stop state (`game/tools/shots/task-126.json`). |
| Comic gunfire VFX shaders | `game/shaders/vfx/` | 4 procedural unshaded comic shaders (`spatial_vfx_muzzle_flash`, `_tracer`, `_impact_burst`, `_bullet_hole`) using hard cel bands and `#141012` ink outlines |
| Pooled gunfire VFX controller | `game/vfx/gunfire/gunfire_vfx.tscn` + `gunfire_vfx.gd` (`GunfireVfx`) | Zero-allocation pooled `MultiMeshInstance3D` + lights driven by `Events.weapon_fired` / `hit_landed`; mode-distinct flashes (`pistol`, `rifle`, `volley`), tracers, world sparks/dust/craters, and Damageable starbursts/rings/shards (`#ffb21f` weakpoint, `#ff2d3a` Rage) |
| Gunfire VFX showcase & benchmark | `game/vfx/dev/gunfire_vfx_demo.tscn` | Runs in `test_arena.tscn` with `Player` + `TargetDummy`; `-- --autoplay` cycles all 3 modes; about 1000-1150 fps at 720p on an RTX 3060 Laptop during full-auto rifle |
| Comic gore VFX shaders | `game/shaders/vfx/` | 3 procedural comic gore shaders (`spatial_vfx_ink_splat`, `spatial_vfx_comic_gib`, `spatial_vfx_comic_gib_outline`) using `#141012` ink outlines, 3-band cel shading, and 45° halftone shadow/dissolve |
| Pooled comic gore controller | `game/vfx/gore/gore_vfx.tscn` + `gore_vfx.gd` (`GoreVfx`) | Event-only (`Events.hit_landed`, `enemy_killed`, `explosion`) pooled hit ink-splat bursts (`#ffb21f` amber-tinted on weakpoints), pooled `Decal` floor/wall blood splatters, and 4–8 chunky ink-outlined physics gibs on weakpoint or high-damage kills; gated by `Tune.data.gore_enabled` |
| Comic gore dev showcase | `game/vfx/dev/gore_vfx_demo.tscn` | Runs in `test_arena.tscn` with two `TargetDummy` targets and a backdrop wall to preview splats, decals, gib bursts, and `gore_enabled = false` |
| Named audio bus layout & helper | `game/audio/bus_layout.tres`, `game/audio/audio_buses.gd` (`AudioBuses`) | Defines `Master` → `Music`, `SFX`, `UI`; `AudioBuses.ensure_buses()` creates missing buses at runtime until `lane:core` wires `default_bus_layout` in `project.godot` |
| Layered metal combat music controller | `game/audio/combat_music.tscn` + `.gd` (`CombatMusic`) | `AudioStreamSynchronized` 5-stem vertical layer player on `Music` bus driven purely by `Events` (`arena_started`, `wave_started`, `arena_cleared`, `rage_activated`, `rage_ended`); ambience outside fights, +1 layer per wave, Rage peak layer, all crossfades clamped `<= 1.0 s` via `Tune.data.music_*` |
| Music track set, placeholder synth & recipe | `game/audio/music/` (`music_track_set.gd`, `combat_metal_default.tres`, `.prompt.md`, `metal_loop_synth.gd`) | Data-driven `MusicTrackSet` resource with `.prompt.md` recipe + licence record; ships deterministic 140 BPM D-Phrygian CC0 procedural placeholder `AudioStreamWAV` loops (`MetalLoopSynth`) until commercial-licence AI metal stems drop into the `.tres` slots |
| Combat music proof showcase | `game/audio/music/combat_music_proof.tscn` + `.gd` | Interactive & `screenshot_rig` live 5-stem mixer HUD + 3D level monoliths (`game/tools/shots/task-244.json`) driving real `Events` transitions |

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
- **Comic `canvas_item` overlay compositing:** Never layer `#141012` comic ink over saturated reserved colours (`#ff2d3a`) with `mix(col, ink_color, alpha)` — whenever `ink_strength < 1.0`, partial mixing turns the ink muddy brown-maroon. Composite graphic layers with straight-alpha Porter-Duff `blend_over(src, dst)` and graduate 45° SDF halftone dots strictly by dot radius (not soft semi-transparent airbrush alpha) so ink stays `#141012` and reserved colours stay vivid.
- **Proof captures of transient VFX / camera impulses (`screenshot_rig.tscn`):** Use `initial_settle_frames >= 30` and `settle_frames >= 4` so Vulkan shader compilation finishes before Shot 0 (short settle windows capture stale frames during physics catch-up ticks), pre-warm burst visuals at tiny scale instead of toggling `visible` mid-shot, and avoid `input_hold` actions bound to `InputEventJoypadMotion` (like `satchel` or `fire`) because a connected gamepad axis can zero them before `_physics_process` reads them.
- **Fresh-checkout `class_name` references in proof/HUD scripts:** `agent-tools.mjs capture` does not run `--import` first, so cross-script type annotations using bare `class_name` can fail to parse on fresh checkouts before `.godot/global_script_class_cache.cfg` is rebuilt; type them via `const MyClass := preload("res://...")` instead.
- **World-space `MultiMeshInstance3D` culling:** Pooled world-space `MultiMeshInstance3D` nodes must set an arena-wide `custom_aabb`, or particles/tracers/decals disappear whenever the node's origin leaves the camera frustum.
- **`class_name` cache in headless tests:** On a fresh checkout before `--import`, referencing a new `class_name` directly in tests/scenes fails to parse under `--headless --script`; type via `const ScriptRef := preload("res://...")`.
- **`screenshot_rig.gd` `input_hold` duration:** Always keep `input_hold` seconds strictly less than `settle_frames / 60.0`, otherwise `screenshot_rig.gd` advances to the next shot before releasing the action and it stays held.
- **Short-lived VFX & spawn-frame hitches:** Any 2–3 frame VFX (34–58 ms) spawned in `_physics_process` will vanish before rendering a single frame if the next `_process(delta)` hits a frame hitch (`delta >= life`). Initialize `age = -1.0` on spawn and transition `-1.0 -> 0.0` without expiring on the first `_process` call so frame 0 always renders at full brightness. Also use `RenderingServer.viewport_set_measure_render_time()` to measure real GPU frame time instead of wall-clock `delta` when background window throttling caps present rate.
- **`MultiMesh.set_instance_color()` colour space (Godot 4.6 Forward+):** `MultiMesh.set_instance_color()` writes raw values into `COLOR` in spatial shaders without `source_color` sRGB-to-linear conversion, washing out sRGB art-bible hex colours (crimson reads salmon-pink, `#ffb21f` amber reads pale yellow). Convert RGB with `.srgb_to_linear()` (keeping `.a` linear) before calling `set_instance_color()` so `MultiMesh` VFX match `Decal` and albedo textures.
- **Layered `AudioStreamSynchronized` crossfades & named buses (Godot 4.6.2):** Interpolate linear gain (`0.0..1.0`) and convert via `linear_to_db(gain) + trim_db` (muting at `-60.0 dB`) rather than linearly tweening raw dB (which spends most of a fade near silence before jumping at the end). Keep all synchronized stems identical in sample length for zero phase drift, and call `AudioBuses.ensure_buses()` before routing players to `&"Music"`/`&"SFX"`/`&"UI"` so audio works cleanly even before `project.godot` (`lane:core`) references `res://audio/bus_layout.tres`.
