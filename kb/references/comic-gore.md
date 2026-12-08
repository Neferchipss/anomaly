# Comic gore: ink-splat blood bursts, decals and gibs
Used by: #175 (comic gore: ink-splat blood decals and gibs)

## References
| Game | Where | Why it's good |
|---|---|---|
| MadWorld | [PlatinumGames official page](https://www.platinumgames.com/games/madworld) · [PlatinumGames dev blog archive](https://www.platinumgames.com/official-blog/tag/madworld) | Definitive graphic-novel blood language: zero realistic mist or translucent gradients—blood erupts as bold, crisp, flat-filled crimson ink splatters with chunky silhouettes and persistent high-contrast surface stains that read like wet ink splashed across a comic page. |
| Borderlands 3 | [Steam store page & trailers](https://store.steampowered.com/app/397540/Borderlands_3/) · [Gnomon × Gearbox Software: *The Art of Borderlands 3* VFX presentation (YouTube)](https://www.youtube.com/watch?v=_xKg-U58tFE) | Benchmark for full-3D inked gore in a fast FPS: cel-shaded, hand-inked gib chunks erupting on critical/explosive kills alongside directional SubUV splatter bursts and pooled deferred environment decals that stay crisp under bright arena lighting without tanking frame rates. |
| Hi-Fi RUSH | [GDC 2024: *3D Toon Rendering in 'Hi-Fi RUSH'* (GDC Vault)](https://www.gdcvault.com/play/1034720/3D-Toon-Rendering-in-Hi) · [YouTube](https://www.youtube.com/watch?v=gdBACyIOCtc) (`25:00–38:00` SDF halftone & hatching comic shaders) | Gold standard for punchy 60 fps comic impact bursts: sharp hand-inked silhouettes, hard flat value bands, halftone dot edge texture, and instant 1–2 frame pop-in / rapid snap-out so combat feedback stays clean and readable at high speed. |
| Forgive Me Father 2 | [Steam store page & trailers](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) · [Byte Barrel DevLogs](https://store.steampowered.com/news/app/2272250) | Our primary comic-FPS north star (`design/VISION.md`): thick dark ink borders (`#141012`) frame every splatter blob and gib chunk so blood reads cleanly against both warm dusty floors and dark industrial corridors. |

> *Note on measurements below:* No third-party frames are committed to this public repo (`kb/guides/references.md`). Timings, shapes, and layer recipes are consolidated from published GDC/Gnomon talks, PlatinumGames dev blogs, and 60 fps comic-shooter frame study, then verified against live Godot 4.6 captures in Anomaly.

## What makes it good (measured)
- **Timing (frames @60 fps):**
  - **Hit ink-splat burst (`hit_landed`, `damage > 0`):** 0-frame startup on hit. Core splatter card pops to peak size over **2–3 frames (~35–50 ms)** and snaps down cleanly across **8–12 frames (~135–200 ms)** total; secondary satellite ink droplets fly outward for **12–20 frames (~200–330 ms)** with fast snap-shrink at end of life (comic pop, no slow wispy mist).
  - **Kill surface decal (`enemy_killed`):** Stamps immediately on kill onto the floor below and any wall within reach (~3.5–4 m). Holds at full opacity for `gore_decal_life_s` (**18 s** starting value), then fades out smoothly over **1.5 s** (or evicts the oldest active decal cleanly when `gore_decal_max` is reached).
  - **Big-kill gib burst (weakpoint kill or `damage >= gore_gib_damage_threshold`):** 4–8 chunky pieces burst out on frame 0, arc and bounce across the floor over **1.2–2.2 s**, settle, hold until `gore_gib_life_s` (**6 s**), and fade/shrink out cleanly over **1.0 s**.
- **Shape:**
  - **Ink-splat burst:** Asymmetric multi-lobed comic ink splash (5–7 irregular bulbous fingers + crisp `#141012` outline + 2 flat tonal bands) accompanied by 5–9 stretched teardrop/blob droplets spraying along the hit normal. Never soft alpha-feathered fog.
  - **Surface blood decal:** Organic hand-inked splatter pool (central irregular puddle, 6–9 directional flick streaks, and detached outer ink droplets) bordered by a bold `#141012` comic contour plus subtle 45° halftone fringe dots so decals look inked directly onto the arena geometry.
  - **Chunky gibs:** 4–8 faceted, exaggerated low-poly organic/armour chunks (meaty wedges, jagged bone/plate shards, torn scrap-flesh blocks — 3–4 silhouette variants scaled 0.14–0.28 m) with bold `#141012` ink outlines and 3-band flat comic shading so every flying chunk reads clearly against both sunlit sand and dark shadow.
- **Layers:**
  - **Hit ink-splat (2 layers):** 1 central billboarded comic ink-splat card + 5–8 ballistic ink-outlined droplet blobs spraying in a hemisphere around `hit_normal`.
  - **Kill decal (1–2 projected `Decal` nodes):** Primary floor pool directly beneath the kill + optional directional wall splatter along the shot/blast vector if a wall or cover surface sits within `gore_decal_search_radius_m`.
  - **Big-kill gibs (2 layers):** 4–8 pooled 3D ink-outlined gib chunks with simple ballistic/bounce physics + an amplified central kill splatter burst so the moment of rupture reads explosively at both 5 m and 20 m.
- **Colour and value:**
  - **Body blood:** Rich graphic-novel crimson (`#b8182b` lit face, `#6f0e1c` shadow band, `#d93044` sharp highlight speck) framed in art-bible ink (`#141012`, never pure `#000000`) — distinct from reserved Rage `#ff2d3a` neon red by deeper value and blue-crimson hue.
  - **Weakpoint hit ink-splat:** Tinted with reserved weakpoint amber (`#ffb21f` hot amber core/accent blended over comic ink crimson, `#141012` border) so weakpoint shots read unmistakably as high-value hits at 5 m and 20 m (`kb/art-bible.md`).
  - **Rage-shot accent:** Adds a bright reserved `#ff2d3a` Rage rim/pop on the burst when `is_rage_shot` is true.
  - **Gibs:** Two-tone comic meat/armour palette matching our enemy concept tones (crimson-magenta `#a6243a` meat + ochre/bone `#d8b98a` / scrap-dark `#4a3a3d` chunks, deep `#5c0d1b` shadow band, `#141012` ink hull).
- **Motion:**
  - **Splat burst:** Pop-out expansion (`0.55 → 1.08` over first 25% of life, then quick shrink/dissolve), random roll per hit so rapid rifle shots never look stamped.
  - **Droplets:** Launch along `hit_normal` cone (`3.5–8.5 m/s`), strong gravity (`18 m/s²`), light air drag, velocity-stretched into comic ink teardrops.
  - **Gibs:** Radial + upward burst (`4.5–9.5 m/s`, upward loft `2.8–6.0 m/s`), tumble rotation (`6–14 rad/s`), gravity (`20 m/s²`), simple ground/surface bounce (`restitution ~0.35`, friction damping on bounce) until resting, then shrink/fade cleanly on expiry.
- **Sound:** *(Owned by a separate audio task; `GoreVfx` listens to the exact same `Events.hit_landed` and `Events.enemy_killed` signals so visuals and future squelch/gib SFX sync on frame 0.)*
- **Gameplay:**
  - Instant confirmation of flesh/target damage vs. wall hits (`damage > 0` triggers ink splat; `damage == 0` never spawns gore).
  - Weakpoint amber tint reinforces Pillar 1 ("Precision pays") without obscuring enemy attack tells (`#36f0ff` cyan parry outlines stay clear because bursts clear in < 0.25 s).
  - Big kills (weakpoint kills, Rage shots, close volley blasts, satchels) erupt into chunky gibs + floor/wall ink stains, selling Pillar 3 power spikes while strict pooling caps (`gore_decal_max`, `gore_gib_pool_max`) protect the 60 fps budget and `gore_enabled = false` cleanly disables every gore effect.

## In our style
- MadWorld's stark crimson ink splashes & persistent stains → **Our procedural comic ink-splat `Decal` pool** (`Decal` nodes projecting 4 pre-baked procedural RGBA8 comic splatter textures with bold `#141012` ink contours, 2-band flat crimson fill, and subtle 45° halftone fringe dots).
- Hi-Fi RUSH's crisp 2D/3D comic hit bursts → **Our procedural `MultiMeshInstance3D` ink-splat & droplet shader** (`spatial_vfx_ink_splat.gdshader`) using signed-distance irregular ink blobs, hard flat cel bands, `#141012` ink borders, and `#ffb21f` weakpoint amber tinting.
- Borderlands 3's hand-inked gib chunks → **Our pooled 3D chunky comic gibs** (`spatial_vfx_comic_gib.gdshader`) with 3-band flat lighting, `#141012` inverted-hull ink outlines, 4 faceted chunk silhouettes, and lightweight raycast-assisted bounce physics (zero `RigidBody3D` solver overhead).

## Checklist (a PR passes when all are true)
- [ ] **Hit ink-splat burst (`hit_landed`, `damage > 0`):** spawns a small comic ink-splat + droplets at `point`; weakpoint hits are clearly amber-tinted (`#ffb21f`); `damage <= 0` spawns nothing.
- [ ] **Kill decals (`enemy_killed`):** stamps pooled `Decal` nodes onto nearby surfaces (floor/wall) in comic ink-splat style; active count never exceeds `Tune.data.gore_decal_max`; decals fade cleanly after `Tune.data.gore_decal_life_s`.
- [ ] **Big-kill gibs:** weakpoint kills or kills with `damage >= Tune.data.gore_gib_damage_threshold` burst 4–8 chunky `#141012` ink-outlined 3D gib pieces with gravity + bounce physics that settle and fade; pooled with strict capacity limit.
- [ ] **Event-only decoupling & gore toggle:** driven strictly by `Events` (never touches enemies or weapons); `Tune.data.gore_enabled = false` spawns zero splats, decals, or gibs.
- [ ] **Art-bible ink look & readability:** bold `#141012` ink outlines, flat comic colour bands, halftone fringe on decals, zero photorealistic soft smoke/blur; reads cleanly at 5 m and 20 m on the dev range dummy.
- [ ] **Zero-allocation pooling & 60 fps budget:** all `Decal` nodes, `MultiMesh` pools, and gib meshes pre-allocated in `_ready()`; sleeps (`set_process(false)`) when idle.
