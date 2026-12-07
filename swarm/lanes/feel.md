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
- **Comic `canvas_item` overlay compositing:** Never layer `#141012` comic ink over saturated reserved colours (`#ff2d3a`) with `mix(col, ink_color, alpha)` — whenever `ink_strength < 1.0`, partial mixing turns the ink muddy brown-maroon. Composite graphic layers with straight-alpha Porter-Duff `blend_over(src, dst)` and graduate 45° SDF halftone dots strictly by dot radius (not soft semi-transparent airbrush alpha) so ink stays `#141012` and reserved colours stay vivid.
