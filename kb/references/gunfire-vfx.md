# Gunfire VFX: muzzle flashes, tracers and bullet impacts
Used by: #73 (muzzle flashes, tracers, bullet impacts)

## References
| Game | Where | Why it's good |
|---|---|---|
| Forgive Me Father 2 | [Steam store page & gameplay trailers](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) · [Byte Barrel DevLogs](https://store.steampowered.com/news/app/2272250) | Our primary comic-FPS north star (`design/VISION.md`): muzzle flashes and impacts read as bold comic panels — flat-shaded spiky starbursts with crisp dark ink outlines, zero photorealistic smoke blur, and strong figure-ground contrast against busy arenas. |
| ULTRAKILL | [Steam store page & gameplay trailers](https://store.steampowered.com/app/1229490/ULTRAKILL/) | Masterclass in fast-FPS readability and rhythmic punch: 1–2 frame geometric muzzle flashes synced with a brief barrel point light, razor-clean hitscan tracers (single beam vs. shotgun pellet fan), and unmistakably distinct wall sparks vs. meaty target hit bursts. |
| DOOM Eternal | [Steam store page & trailers](https://store.steampowered.com/app/782330/DOOM_Eternal/) · [SIGGRAPH 2020 *Advances in Real-Time Rendering*: "Rendering the Hellscape of DOOM Eternal"](https://advances.realtimerendering.com/s2020/index.htm) | Gold standard for layered gunfire weight at locked 60+ fps: hot white-gold core + jagged directional flares + short-lived barrel light, distinct silhouettes per weapon class, and high-throughput pooled/clustered impact decals and directional surface sparks. |
| Borderlands 3 | [Steam store page & trailers](https://store.steampowered.com/app/397540/Borderlands_3/) · [Gnomon × Gearbox Software: *Borderlands 3* VFX & Tech Art presentation (YouTube)](https://www.youtube.com/watch?v=_xKg-U58tFE) | Reference for full-3D comic/ink VFX integration: graphic hard-edged star cards with per-shot rotation variation so rapid full-auto never looks static, cel-banded dust puffs, and crisp ink-rimmed bullet holes that read cleanly under bright arena lighting. |

> *Note on measurements below:* No third-party frames are committed to this public repo (`kb/guides/references.md`). Timings and layer counts are synthesised from 60 fps gameplay study conventions and the linked technical presentations, then verified against live Godot 4.6 captures in Anomaly.

## What makes it good (measured)
- **Timing (frames @60 fps):**
  - **Muzzle flash:** 0-frame startup (appears on the fire frame). Pistol: **3 frames (~50 ms)** peak→snap-out; Rifle full-auto: **2 frames (~33 ms)** with per-shot roll jitter so consecutive shots never merge into a static blob; Volley/shotgun: **3–4 frames (~55–65 ms)** wider burst with rapid scale collapse on the final frame. Barrel light matches flash lifetime (`2–3 frames`) and drops cleanly to 0.
  - **Tracer:** **2–4 frames (~35–65 ms)** travel + tail fade (fast streak traveling ~180–260 m/s visually, or clamped to hit distance so close shots still flash a crisp connecting line for 2–3 frames).
  - **World impact (wall/floor):** **2-frame** hot core flash, **6–10 frames (~100–165 ms)** ballistic spark needles + **8–14 frames (~135–230 ms)** angular dust chips; **bullet hole decal** persists until recycled by the ring-buffer pool (e.g. 64–96 decals max, smooth fade on eviction).
  - **Damageable hit (target/enemy):** **3–4 frame** bold comic starburst + **4–5 frame** expanding ink-edged shock ring + **7–11 frame** chunky directional impact shards (meatier silhouette and ~1.4× larger radius than wall sparks so hits read instantly at 5 m and 20 m).
- **Shape:**
  - **Pistol flash:** tight, disciplined 5-point comic star + sharp forward lance cone (~0.22 m wide, ~0.42 m forward).
  - **Rifle flash:** compact 4-point crisp cross-star (~0.17 m wide, ~0.30 m forward), alternating/rotating every shot for rapid-fire cadence.
  - **Volley flash:** wide, aggressive 8-point jagged fan burst + lateral vent spikes (~0.42 m wide, ~0.50 m forward) selling shotgun blast spread.
  - **Tracers:** slender tapered lance/streak with dark ink border; pistol crisp & bright, rifle thinner & brisk, volley 8-pellet fan of shorter, hotter streaks.
  - **World bullet hole:** jagged comic crater with 5–7 irregular ink-outlined fracture ticks radiating from a dark scorched centre (~0.11–0.16 m diameter), randomized rotation/scale per hit.
  - **Damageable hit burst:** chunky jagged starburst + concentric expanding comic ring + thick triangular shards spraying along the hit normal (never a thin wall spark).
- **Layers:**
  - **Muzzle flash (3 layers):** crossed 3D comic starburst fins (front view + side lance) + core hot-spot diamond + brief unshadowed `OmniLight3D` at `Muzzle`.
  - **Tracer (2 layers):** bright cel-core ribbon + hard `#141012` ink silhouette border (reads against both bright sunset sky `#d96743` and dark scrap `#312b2d`).
  - **World impact (4 layers):** brief impact flash star + 5–7 ballistic ink-edged spark needles + 2–3 flat cel dust/debris chips + projected/surface-aligned comic bullet hole decal.
  - **Damageable impact (4 layers):** chunky comic starburst + expanding ink shock-ring + 6–9 meaty directional hit shards + brief warm hit light flash.
- **Colour and value:**
  - Standard gunfire core: off-white hot centre (`#fff7d6`) → warm sunset gold mid (`#ffb833`) → burnt orange outer fringe (`#e85a1c`) framed by art-bible ink (`#141012`, never pure `#000000`).
  - World dust chips: desaturated warm sand/tan (`#c1ac91` / `#7d6b59`) with `#141012` outline so debris blends with wasteland surfaces without stealing focus from enemies.
  - Damageable hits: crisp warm ivory-white core (`#fff8ee`) + vivid crimson-orange comic burst (`#e63b2e` / `#ff7a29`, distinct from reserved Rage `#ff2d3a` unless `is_rage_shot` is true); **weakpoint hits** shift to reserved `#ffb21f` hot amber (`kb/art-bible.md`); **Rage shots** add reserved `#ff2d3a` red outer ink/flare.
- **Motion:**
  - Muzzle flash pops at full scale on frame 0, snaps down on frame 2–3, and rotates randomly around barrel Z per shot.
  - Tracers zip from `Muzzle` toward `hit_point` with stretched leading edge and rapid alpha/width collapse.
  - World sparks launch in a cone around `hit_normal` with strong gravity (`~18 m/s²`) and light drag, stretching along velocity; dust chips expand quickly then snap-shrink (comic pop, no slow realistic fade).
  - Damageable shards punch outward along `hit_normal` + lateral spray with heavier drag and squash-out at end of life.
- **Sound:** *(Owned by a separate audio task; visuals leave clean frame-0 sync hooks on `Events.weapon_fired` and `Events.hit_landed`.)*
- **Gameplay:**
  - Immediate frame-0 confirmation of fire mode (tight pistol vs. rapid compact rifle vs. wide volley blast) without obscuring the crosshair or screen centre third (`kb/art-bible.md`).
  - Tracers visually link the gun barrel to each hit (and show volley pellet spread across 8 rays) without lingering as screen clutter.
  - Distinct world vs. Damageable impact silhouettes tell the player at a glance—at both 5 m and 20 m—whether a shot chipped cover or connected with a target (and whether it struck a weakpoint).

## In our style
- FMF2's 2D hand-drawn starburst muzzle sprites → **Our procedural 3D crossed-card comic starburst shader** (`spatial_vfx_muzzle_flash.gdshader`) with signed-distance spiky silhouettes, 2-band flat core/rim fill, and `#141012` ink border — reads cleanly from first-person AND angled spectator cameras with zero photo textures.
- ULTRAKILL's high-contrast geometric beams & barrel light → **Our ink-edged tapered tracer shader** (`spatial_vfx_tracer.gdshader`) + pooled unshadowed `OmniLight3D` at `Muzzle`, keeping bright sunset sky readability via the dark `#141012` ink edge.
- DOOM Eternal's clustered high-throughput decals & sparks → **Our pre-allocated zero-allocation pools** (ring-buffered comic bullet-hole decals + `MultiMeshInstance3D` batched sparks, dust chips, and impact shards) holding 60+ fps under full-auto rifle fire.
- Borderlands 3's inked bullet holes & per-shot card variation → **Our procedural comic crater shader** (`spatial_vfx_bullet_hole.gdshader` / baked ink-crack decal) with `#141012` fracture ticks and per-shot roll/scale variation so consecutive rifle hits on a wall look hand-inked, not stamped copies.

## Checklist (a PR passes when all are true)
- [ ] **Mode-distinct muzzle flashes at `Muzzle`:** pistol tight & punchy (3 frames), rifle smaller & rapid with per-shot rotation (2 frames), volley wide multi-spike blast (3–4 frames), each with a brief barrel `OmniLight3D` and zero photo textures.
- [ ] **Ink-edged comic style:** flashes, tracers, sparks, debris, bullet holes, and damageable bursts all use hard flat colour bands and `#141012` ink borders consistent with `kb/art-bible.md`.
- [ ] **Readable tracers:** fast ink-edged streaks connect `Muzzle` to hit points (including multi-pellet fans for volley) without cluttering the centre crosshair.
- [ ] **World vs. Damageable distinction:** world hits spawn sparks + angular debris + persistent pooled comic bullet-hole decals; Damageable hits spawn a noticeably meatier starburst + expanding shock-ring + chunky shards (amber `#ffb21f` on weakpoint, red accent `#ff2d3a` on Rage shot) with no wall decal.
- [ ] **Zero-allocation pooling & 60 fps budget:** all VFX nodes, meshes, and lights are pre-allocated; 0 node/resource allocations per shot; full-auto rifle in `test_arena.tscn` holds ≥ 60 fps (measured and printed in PR).
- [ ] **Reads at 5 m and 20 m:** impacts and tracers stay clearly legible at close range and across the arena against both sand/slate walls and the sunset sky.
