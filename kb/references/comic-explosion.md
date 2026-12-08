# Comic explosion (satchel and blast VFX + SFX)
Used by: #241 (satchel blasts look and sound like a comic explosion)

## References
| Game | Where | Why it's good |
|---|---|---|
| Hi-Fi RUSH | [GDC 2024: *3D Toon Rendering in 'Hi-Fi RUSH'* (GDC Vault)](https://www.gdcvault.com/play/1034720/3D-Toon-Rendering-in-Hi) · [YouTube](https://www.youtube.com/watch?v=gdBACyIOCtc) (`25:00–38:00` SDF halftone & hatching comic shaders) | Gold standard for punchy 60 fps graphic-novel explosions: instant frame-0 spiky impact flash, flat-banded cel fireballs with sharp dark ink silhouettes, 45° halftone dot erosion instead of soft alpha fade, and tight rhythm-snappy clearing so fast combat stays readable. |
| Borderlands 3 | [Steam store page & trailers](https://store.steampowered.com/app/397540/Borderlands_3/) · [Gnomon × Gearbox Software: *The Art of Borderlands 3* VFX presentation (YouTube)](https://www.youtube.com/watch?v=_xKg-U58tFE) | Benchmark for full-3D inked FPS explosions and punchy layered audio: stacked "sandwich" architecture (core flash + cel-banded billowing fireball clouds + crisp expanding shockwave ring + outlined 3D scrap/shrapnel chunks), paired with a 3-tier explosion sound (crisp transient crack + chest-punch sub-bass + turbulent roar/debris tail) that cuts through loud gunplay and music. |
| Forgive Me Father 2 | [Steam store page & trailers](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) · [Byte Barrel DevLogs](https://store.steampowered.com/news/app/2272250) | Our primary comic-FPS north star (`design/VISION.md`): thick `#141012` ink borders around every fiery puff, shock ring, and flying shard keep explosive silhouettes unmistakable against sunlit wasteland sand, dark scrap cover, and sunset sky. |

> *Note on measurements below:* No third-party frames or audio are committed to this public repo (`kb/guides/references.md`). Timings, layer counts, and audio envelopes are distilled from the linked GDC/Gnomon presentations and 60 fps stylized FPS VFX study, then tuned and verified against live Godot 4.6 captures in Anomaly.

## What makes it good (measured)
- **Timing (frames @60 fps — total visual lifetime ≤ 0.80 s / 48 frames):**
  - **Frame 0–4 (`0–67 ms`):** Instant blinding comic starburst flash pops to peak scale on frame 0 (`~0.85 × radius` diameter), paired with a frame-0 warm point light flash (`0–200 ms` rapid decay) and the high-frequency audio transient crack.
  - **Frame 1–10 (`17–167 ms`):** Multi-lobe billowing 3D fireball erupts rapidly with cubic ease-out (`0.18 → 1.0` scale) to fill the blast core (`~0.75 × radius` envelope).
  - **Frame 0–22 (`0–367 ms`):** Ground-aligned + kinetic mid-air comic shock rings race outward from `0.15 × radius` to `1.05 × radius` with ease-out deceleration, thinning and snapping out cleanly to visually demarcate the exact damage/knockback `radius`.
  - **Frame 10–44 (`167–733 ms`):** Fireball cools through hard stepped comic colour bands (incandescent cream → solar orange → vermilion-crimson → dark charcoal smoke) and dissolves cleanly via **45° screen-space Ben-Day halftone erosion** + shrinkage, gone by `~0.72 s`.
  - **Frame 0–45 (`0–750 ms`):** 10–14 chunky 3D ink-outlined debris shards arc outward and bounce once, plus 14–18 fast velocity-stretched comic ember needles (`0–420 ms`), all shrinking/dissolving cleanly before `0.78 s` (strictly `< 0.80 s`).
- **Shape:**
  - **Impact starburst:** Jagged asymmetric 11-spike comic panel flash with thick `#141012` ink border and off-white hot centre — screams "BOOM" on frame 0 at both 5 m and 20 m.
  - **Billowing fireball:** 1 central displaced 3D icosphere + 8 satellite puff spheres arranged radially around the blast origin (5 total on `low_quality`), vertex-displaced into lumpy cel clouds (never smooth spheres) with thick inverted-hull `#141012` ink outlines.
  - **Shock ring:** Crisp concentric comic ring with broken radial speed-notch ticks and `#141012` inner/outer ink borders, scaling directly to `radius` (a 5 m satchel reads dramatically bigger than a 3 m Pouncer bottle).
  - **Debris & embers:** Faceted angular scrap/slag 3D chunks (`0.18–0.38 m` scaled by `radius`) tumbling with inverted-hull ink outlines + long sharp ember needles streaking radially past the fireball edge.
- **Layers (6 total):**
  1. Frame-0 billboarded comic starburst flash (`MultiMeshInstance3D`)
  2. Multi-lobe 3D ink-outlined billowing fireball (`MultiMeshInstance3D`, 3-band cel + 45° halftone dissolve + inverted-hull ink `next_pass`)
  3. Dual expanding comic shock rings — ground-aligned radius ring + angled mid-air kinetic ring (`MultiMeshInstance3D`)
  4. Chunky 3D ink-outlined debris shards with ballistic gravity & ground bounce (`MultiMeshInstance3D`)
  5. High-speed velocity-stretched comic ember/spark needles (`MultiMeshInstance3D`)
  6. Brief unshadowed warm `OmniLight3D` flash + 3D spatialized layered comic blast SFX (`AudioStreamPlayer3D`)
- **Colour and value:**
  - **Peak flash & hot core:** Incandescent cream-white `#fff8df` (energy ~`1.35`, just above `glow_hdr_threshold = 1.25` without washing out ink lines).
  - **Mid fireball:** Vivid comic solar orange `#ff921c` → fiery vermilion `#e33b1e` (distinct from reserved weakpoint `#ffb21f` and Rage `#ff2d3a` by warm orange-red progression and heavy soot/ink framing).
  - **Cooling smoke & soot:** Warm charcoal `#362d30` lit / `#1d171a` shadow with 45° Ben-Day halftone dot erosion.
  - **Shock ring:** Hot ivory inner arc `#fff4d4` + warm sunset-orange outer band `#ff8c24` framed by crisp `#141012` ink edges.
  - **Debris:** Scrap iron `#463f42`, rusted steel `#8f5638`, and charred slag `#262022` with `#141012` outlines so flying chunks pop against sand, slate walls, and sunset sky.
- **Motion:**
  - **Fireball:** Explosive cubic ease-out burst in the first 10 frames, gentle upward buoyancy drift (`1.2–2.8 m/s` scaled by `radius`), subtle billowing vertex turbulence, rapid halftone erosion in the final 45% of life.
  - **Shock ring:** Fast quadratic/cubic ease-out expansion to `1.05 × radius`, tapering ring width as radius grows so it snaps off cleanly instead of lingering.
  - **Debris & embers:** Radial + upward hemisphere launch (`speed ∝ sqrt(radius)`), tumble spin (`7–16 rad/s`), strong gravity (`22 m/s²`), simple ground-plane bounce (`restitution 0.35`) so shards skip dynamically across the floor before snapping out by `0.75 s`.
- **Sound (layered comic blast, ~0.85 s total):**
  - **0–35 ms Transient Crack:** High-frequency broadband snap + rapid metallic FM ping (`2200 → 420 Hz`) for instant comic-panel punch that cuts cleanly through metal music and gunfire.
  - **0–280 ms Sub-Bass Thump:** Exponential pitch-drop sine/triangle punch (`145 → 36 Hz`) with warm soft-clip harmonics for physical chest weight.
  - **15–580 ms Turbulent Fireball Roar:** Band-passed pink/brown noise with `22–38 Hz` crackle flutter and tanh comic saturation, fast attack and punchy decay.
  - **110–780 ms Scrap Debris Tail:** Staggered resonant metallic pings and gritty gravel bursts selling flying scrap without a muddy long reverb tail.
  - **Pitch variation:** ±8% random pitch scale per blast (slightly deeper for larger `radius`) so back-to-back blasts stay fresh.
- **Gameplay:**
  - Shock ring expansion directly communicates the exact blast `radius` (e.g., 5 m satchel vs. 3 m Pouncer bottle vs. 8 m Rage Burst) on frame 1–20.
  - Complete visual clearance within `0.8 s` guarantees a satchel blast never leaves lingering smoke curtains that hide incoming enemy tells (`#36f0ff` cyan parries) or weakpoint glints (`#ffb21f`).
  - Zero-allocation pooling handles simultaneous chain blasts (satchel + Pouncer bottles + barrels) well within the 1 ms GPU VFX budget.

## In our style
- Hi-Fi RUSH's flat-banded cel fireballs + halftone erosion → **Our `spatial_vfx_comic_fireball.gdshader` + `spatial_vfx_comic_fireball_outline.gdshader`** driving vertex-displaced 3D cloud lobes in a single `MultiMeshInstance3D` pool with stepped 4-stage thermal cel bands and 45° screen-space Ben-Day halftone dissolve.
- Borderlands 3's layered explosion sandwich + inked debris chunks → **Our pooled `ExplosionVfx` controller** combining a jagged comic starburst, multi-lobe 3D fireball, dual expanding ink-bordered shock rings (`spatial_vfx_comic_shockring.gdshader`), tumbling 3D ink-outlined scrap shards, velocity-stretched ember needles, warm blast light, and layered 3D blast SFX.
- Borderlands 3's 3-tier punchy explosion mix → **Our synthesized `game/audio/sfx/satchel_blast.wav`** (reproducible via `satchel_blast_synth.gd`), layering transient crack + sub-bass pitch drop + saturated fireball roar + scrap clatter tail, routed to `SFX` bus (falling back to `Master`).

## Checklist (a PR passes when all are true)
- [ ] **Driven strictly by `Events.explosion`:** emits zero cross-lane dependencies; reacts cleanly to `origin`, `radius`, `force`, `source`.
- [ ] **Ink-outlined fireball, shock ring, and debris sized by `radius`:** visually scales with `radius` (e.g. 3 m vs. 5 m vs. 8 m) and uses art-bible `#141012` ink outlines, stepped cel colour bands, and 45° halftone dissolve.
- [ ] **Gone within 0.8 s:** every visual layer (starburst, fireball lobes, shock rings, debris chunks, ember streaks, blast light) finishes and returns to the inactive pool at or before `0.8 s`.
- [ ] **Layered blast sound in `game/audio/`:** plays spatialized 3D audio on `Events.explosion` with pitch variation and credits recorded in `CREDITS.md`.
- [ ] **Zero-allocation pooling & low-quality fallback:** all `MultiMeshInstance3D`, `OmniLight3D`, and `AudioStreamPlayer3D` slots pre-allocated in `_ready()`; sleeps (`set_process(false)`) when idle; `low_quality` cuts lobe/debris/ember counts and skips dynamic light.
- [ ] **Reads at 5 m and 20 m:** verified via gameplay-speed and 25% slow-motion proof GIF clips in `test_arena.tscn`.
