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
| _(nothing yet)_ | | Milestone 1 starts with research: the comic shader on a test scene |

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
- _(add what you learn here, in the same PR)_
