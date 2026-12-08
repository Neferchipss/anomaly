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
| Comic gunfire VFX shaders | `game/shaders/vfx/` | 4 procedural unshaded comic shaders (`spatial_vfx_muzzle_flash`, `_tracer`, `_impact_burst`, `_bullet_hole`) using hard cel bands and `#141012` ink outlines |
| Pooled gunfire VFX controller | `game/vfx/gunfire/gunfire_vfx.tscn` + `gunfire_vfx.gd` (`GunfireVfx`) | Zero-allocation pooled `MultiMeshInstance3D` + lights driven by `Events.weapon_fired` / `hit_landed`; mode-distinct flashes (`pistol`, `rifle`, `volley`), tracers, world sparks/dust/craters, and Damageable starbursts/rings/shards (`#ffb21f` weakpoint, `#ff2d3a` Rage) |
| Gunfire VFX showcase & benchmark | `game/vfx/dev/gunfire_vfx_demo.tscn` | Runs in `test_arena.tscn` with `Player` + `TargetDummy`; `-- --autoplay` cycles all 3 modes; about 1000-1150 fps at 720p on an RTX 3060 Laptop during full-auto rifle |
| Comic gore VFX shaders | `game/shaders/vfx/` | 3 procedural comic gore shaders (`spatial_vfx_ink_splat`, `spatial_vfx_comic_gib`, `spatial_vfx_comic_gib_outline`) using `#141012` ink outlines, 3-band cel shading, and 45° halftone shadow/dissolve |
| Pooled comic gore controller | `game/vfx/gore/gore_vfx.tscn` + `gore_vfx.gd` (`GoreVfx`) | Event-only (`Events.hit_landed`, `enemy_killed`, `explosion`) pooled hit ink-splat bursts (`#ffb21f` amber-tinted on weakpoints), pooled `Decal` floor/wall blood splatters, and 4–8 chunky ink-outlined physics gibs on weakpoint or high-damage kills; gated by `Tune.data.gore_enabled` |
| Comic gore dev showcase | `game/vfx/dev/gore_vfx_demo.tscn` | Runs in `test_arena.tscn` with two `TargetDummy` targets and a backdrop wall to preview splats, decals, gib bursts, and `gore_enabled = false` |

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
- **Godot 4.6 Forward+ outlines (`CompositorEffect`):** Run screen-space Depth + Normal outlines at `EFFECT_CALLBACK_TYPE_POST_OPAQUE` (before transparent VFX and pre-tonemap glow) with `needs_normal_roughness = true`, `access_resolved_depth = true`, and `access_resolved_color = true`. Guard Reverse-Z sky pixels (`raw_depth == 0.0`), decode view normals to signed `[-1, 1]` (`normalize(raw_nr.xyz * 2.0 - 1.0)`, noting `normal_roughness_compatibility()` re-packs normals into `[0, 1]`), include a Roystan `(1 - N·V)` grazing-angle bias on depth edges, and fade inner normal creases by `15–35 m` so 20 m silhouettes stay clean (`kb/research/10-comic-shader.md`).
- **Multi-light `light()` shadow tinting:** `light()` loops per light, `LIGHT_COLOR` is pre-multiplied by `PI`, and Forward+ multiplies `DIFFUSE_LIGHT` by `ALBEDO` automatically after `light()`. Use `ambient_light_disabled` and `mix()` the zone shadow tint floor into the lit band inside `if (LIGHT_IS_DIRECTIONAL)` (never put shadow floor in `fragment()` `EMISSION`, which bleeds into lit faces and pre-tonemap glow, and never add it per local light).
- **Halftones & AA:** Never enable TAA with 45° screen-space halftones (causes ghosting/smearing on fast FPS turns); use SMAA 1x (Godot 4.5+) or MSAA 2x with resolved compositor buffers, and fade halftone dots past `20–35 m`.
- **Godot 4.5+ stencil outlines:** Do not manually edit `Material.next_pass` on materials using `BaseMaterial3D.STENCIL_MODE_OUTLINE` (Godot manages and overwrites it); use `GeometryInstance3D.material_overlay` or custom `stencil_mode` spatial shaders for selective gameplay-tell rims (e.g., `#36f0ff` parry outlines).
- **World-space `MultiMeshInstance3D` culling:** Pooled world-space `MultiMeshInstance3D` nodes must set an arena-wide `custom_aabb`, or particles/tracers/decals disappear whenever the node's origin leaves the camera frustum.
- **`class_name` cache in headless tests:** On a fresh checkout before `--import`, referencing a new `class_name` directly in tests/scenes fails to parse under `--headless --script`; type via `const ScriptRef := preload("res://...")`.
- **`screenshot_rig.gd` `input_hold` duration:** Always keep `input_hold` seconds strictly less than `settle_frames / 60.0`, otherwise `screenshot_rig.gd` advances to the next shot before releasing the action and it stays held.
- **Short-lived VFX & spawn-frame hitches:** Any 2–3 frame VFX (34–58 ms) spawned in `_physics_process` will vanish before rendering a single frame if the next `_process(delta)` hits a frame hitch (`delta >= life`). Initialize `age = -1.0` on spawn and transition `-1.0 -> 0.0` without expiring on the first `_process` call so frame 0 always renders at full brightness. Also use `RenderingServer.viewport_set_measure_render_time()` to measure real GPU frame time instead of wall-clock `delta` when background window throttling caps present rate.
- **`MultiMesh.set_instance_color()` colour space (Godot 4.6 Forward+):** `MultiMesh.set_instance_color()` writes raw values into `COLOR` in spatial shaders without `source_color` sRGB-to-linear conversion, washing out sRGB art-bible hex colours (crimson reads salmon-pink, `#ffb21f` amber reads pale yellow). Convert RGB with `.srgb_to_linear()` (keeping `.a` linear) before calling `set_instance_color()` so `MultiMesh` VFX match `Decal` and albedo textures.
