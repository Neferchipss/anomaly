# Boss feel layer: phase-change slow motion, crimson hall, shake (#564)

Goal: the fight's weight comes from the hall, not a giant mesh (D-004).

## What the references do
- **DOOM Eternal** glory kills: a short time-scale dip with a brief ease out, so the hit reads without stalling play. https://en.wikipedia.org/wiki/Doom_Eternal
- **Dark Souls / Elden Ring** boss phase changes: the arena lighting and music shift, the camera does not move much. https://en.wikipedia.org/wiki/Elden_Ring
- **Godot docs, Camera shake via trauma** (Squirrel Eiserloh GDC 2016 "Math for Game Programmers: Juicy Cameras"): shake = trauma^2 with noise. https://www.youtube.com/watch?v=tu-Qe66AvtY (about 4:00)

## Our numbers
| Beat | Value |
|---|---|
| Slow motion | 1.0 s real time at scale 0.3, 0.12 s ease in, 0.35 s ease out; phases 2, 3 and defeat |
| Crimson | 0.0 / 0.3 / 0.6 / 1.0 after intro / Strip / Climb / Cut; dies on defeat (1.2 per s fade) |
| Ribs | up to 0.6 m shift (grows per phase) on a 14 s wave, dust puff at each phase start |
| Girders | 1.6 degrees sway on a 5 s wave, Phase 3 only |
| Shake | slam 0.8, cable cut 0.45 trauma, none past 40 m, falloff exponent 1.5 |
| Wake eye (#1577) | the Core's lids open for 2 s on `boss_started` (the title card), then close; visual only, the iris stays locked |
| Finisher (#1577) | after the 4th cut the Core sits on the plinth (hang 0) for the whole iris time |
| Dark after the kill (#1577) | the Core's glow and turning stop; hall lamps and `PlinthGlowRing` fade to 0 at 0.5 per s (about 2 s); a restart relights at once |

Compared with the references: the dip is longer than DOOM's because it marks a phase, not a kill; shake is distance scaled like our explosion trauma (#126). Only visual nodes in groups `boss_hall_light`, `boss_rib`, `boss_girder` are touched; collision bodies are skipped.

The ending follows the task's references (Shadow of the Colossus: a beaten colossus loses its glow and goes still; God of War (2018): the boss wakes with a clear eye-opening beat). Their store pages could not be opened from the worker that wrote this, so no link is given for them here.

The death sequence (#2329) is the exception: it sends trauma to the player's `CameraFeel` at full strength, because distance scaling left about 0.09 at 32 m, which is invisible once squared.
