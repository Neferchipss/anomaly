# First-person hero weapon (Multi-F Gun craft, materials & viewmodel framing)
Used by: #66

## References
| Game | Where | Why it's good |
|---|---|---|
| **Forgive Me Father 2** | [Steam DevLogs](https://store.steampowered.com/news/app/2272250) | Bold comic silhouettes, exaggerated upper-receiver readability, crisp ink contours against busy arenas |
| **Borderlands 3** (Romain Lambert breakdown) | [80.lv — Making a Compact Gun in the Borderlands Style](https://80.lv/articles/making-a-compact-gun-in-the-borderlands-style/) | Lower-right viewmodel anchor, chunky bevels that catch ink/edge wear, clean flat colour blocking with worn metal edges instead of noisy photo PBR |
| **DOOM Eternal** | [GDC / gameplay framing reference](https://store.steampowered.com/app/782330/DOOM_Eternal/) | Unobstructed screen centre third, clear barrel line pointing toward the crosshair, zero wall-clipping via separate depth/near-plane separation |
| **Our concept art** | `design/refs/concept/slide-10-weapon-concept.png` (`slide-10-weapon-concept-img2.jpeg`) | Authoritative shape, modular breakup, and colour scheme for the Multi-F Gun (oxide red armour panels, dark gunmetal frame, mid-steel barrel/rods, matte charcoal magazines/grip, scraped steel edge wear) |

## What makes it good (measured)
- **Framing (68° vertical FOV / ~100° horizontal @ 16:9):**
  - Weapon sits cleanly in the **bottom-right quadrant** (roughly right 28–36% of frame width, bottom 30–38% of frame height), leaving the **screen centre third** and crosshair completely clear (`kb/art-bible.md`).
  - Barrel axis aligns gently inward (~2–4° yaw, ~1–2° pitch) toward the crosshair so the player reads the aim line intuitively without the receiver blocking sightlines.
  - Camera-closest parts (rear receiver, stock mount, top rail, upper shroud, left-side bolts/grooves) dominate screen pixels and therefore get the highest silhouette fidelity, clean quad loops, and texel density.
- **Shape & topology:**
  - Real-world length ~0.78–0.82 m overall; hero weapon budget **10k–20k triangles** (`swarm/lanes/art.md`).
  - Silhouette edges carry chunky chamfers/bevels (≥ 4–8 mm on major plates, ≥ 2 cm aesthetic language scaled to hand-held prop) so the Forward+ screen-space normal/depth outline shader catches crisp 1.25 px inner creases and 2.5 px outer silhouettes without jagged aliasing.
  - Modular parts grouped and named in `snake_case` by functional motion (`body`, `barrel`, `forend`, `stock`, `trigger`, `magazine`, `pistol_magazine`, `top_rail`, `charging_handle`, `grip`, `foregrip`) so mode transforms (#15) and reload animations can keyframe them independently.
- **Colour & value (sampled from `slide-10-weapon-concept-img2.jpeg`):**
  - Oxide/scrap red armour panels: base `#983b36` (mid-lit value, distinct from reserved Rage `#ff2d3a`).
  - Dark gunmetal frame/receiver: base `#4e5054` (cool neutral, never pure black so `#141012` ink lines read).
  - Mid steel (barrel, guide rods, mechanical hardware, bolts): `#7d8185`.
  - Deep charcoal (magazines, grip pads, lower rail): `#323438`.
  - Worn steel edge accents (curvature-driven, concentrated on convex panel ridges): `#b8c0c4`.
  - **Flat, comic-friendly albedo:** no baked directional lighting or harsh shadows in the colour map; the comic shader (`lane:feel`) supplies 3-band lighting, zone-tinted shadows, halftone dots, and screen-space ink outlines.
  - **ORM:** mostly matte-to-satin roughness (`0.55–0.82`) per `kb/art-bible.md` ("roughness mostly high and flat; metal reads through colour and highlights, not reflections"), AO baked into red channel, selective metallic (`0.65–0.85` on steel/bare worn edges, `0.08–0.20` on painted red panels and grip).
- **Anti-clipping (first-person viewmodel):**
  - Prevent the 0.8 m weapon from penetrating walls when the player stands flush against cover (capsule radius `0.4 m` in `player.tscn`).
  - Approach in Godot 4.6: either scale the viewmodel down in camera space (e.g. `0.35×` scale placed closer inside the 0.4 m player capsule radius with `camera.near = 0.03`, preserving identical perspective and lighting/shadows in the main Forward+ pass AND working automatically with the main camera's `CompositorEffect` comic outlines!) or a dedicated viewmodel SubViewport layer. **Inside-capsule near-plane viewmodel scaling** keeps the gun inside `r < 0.38 m` of the camera so it physically cannot clip any wall the 0.4 m capsule stops against, while still receiving real scene lighting and screen-space comic outlines without needing a second compositor/camera rig.

## In our style
- Borderlands hand-inked texture lines → subtle painted panel-seam darkening + worn steel edge highlights in flat 2048 albedo; heavy contour ink comes from our Forward+ `CompositorEffect` outline pass (`kb/research/10-comic-shader.md`).
- Realistic PBR micro-grime/reflection → clean flat comic colour zones, broad matte roughness (`0.55–0.82`), concentrated crevice AO and crisp convex edge wear.
- Concept's top curved magazine → absent in NEFER's source FBX (`multi-f-gun-v1.fbx`), intentionally omitted per task #66 and noted in PR.

## Checklist (a PR passes when all are true)
- [ ] Overall length ~0.8 m, transforms applied, facing +Y in Blender (-Z in Godot), origin at rear grip
- [ ] All parts grouped and named `snake_case` for future transform/reload animation
- [ ] 10k–20k triangles total, clean quad-dominant topology on camera-facing surfaces, passes `game-retopo` grader
- [ ] Single 2048 UV texture set (flat comic base colour + packed ORM + baked normal) matching `slide-10-weapon-concept.png` colour blocking (red panels, gunmetal, worn steel edges, no baked lighting)
- [ ] `reference-inspector` score computed against `slide-10-weapon-concept-img2.jpeg`
- [ ] Sits cleanly in bottom-right at 68° FOV without clipping walls when standing flush against cover, `Muzzle` aligned to barrel tip, `test_multi_f.gd` passes
