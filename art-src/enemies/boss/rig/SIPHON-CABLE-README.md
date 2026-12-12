# Boss Siphon Cable rig (#989)

Runtime GLB: `game/art/enemies/boss/boss_siphon_cable_rigged_runtime.glb` (one cable; the game instances it 4 times). The model is the #562 kit (`siphon_cable.blend`) instanced into a chain: 10 rigid 1.5 m segments + the end clamp, 13 bones, 3 actions at 30 fps. Parts are rigid, each 100 % on one bone (no UniRig, no skinning, no cloth or soft body).

| Bone | Carries | Note |
|---|---|---|
| `seg_01` .. `seg_10` | one `siphon_segment` each | chain root is `seg_01` (no parent), so the snap can drop it; hangs down -Z in Blender (Godot -Y) from the anchor at the origin |
| `clamp` | `siphon_end_clamp` | child of `seg_10`; also the tell anchor (preview cyan flash sits here) |
| `anchor` | `siphon_anchor` (mesh `boss_siphon_cable_anchor`, the only amber: material `siphon_weakpoint`) | the weakpoint, visible in idle and lash; scale 1 until the snap, then 0.001 (hidden) |
| `anchor_broken` | `siphon_anchor_broken` (in mesh `boss_siphon_cable`) | scale 0.001 until the snap, then 1 |

Actions: `idle` 120 f (4 s loop, slow heavy sway travelling down the chain) · `lash` 78 f: wind-up = the design's 0.5 s cyan tell (f0-15, the cable draws back from the player in a C-curve), the whip runs down the chain (joint 0 at f15, the tip at f~19, linear), crack at the tip, damped recoil to rest at f78 · `snap` 96 f: hit shiver (f0-5), anchor swap at f5 (constant), the cable drops 0.6 m and whips free, then settles into a limp, slightly crooked dead hang. Bends between neighbours are capped at 14 deg so the rigid boxes do not shear into each other; floor clearance is printed by the actions step (`CHECK` lines: lowest tail 0.9 m above the floor in idle/lash, 0.3 m in snap). AI, hitboxes, weakpoints and attack timing are not touched.

## Rebuild
Blender 5.1, from the repo root:
1. `blender -b art-src/enemies/boss/siphon_cable.blend --python tools/rig/characters/boss_siphon_cable_prep.py -- tools/rig/characters/boss_siphon_cable.json`
2. `python tools/rig/rig.py tools/rig/characters/boss_siphon_cable.json all --from actions --to sheets`
3. `blender -b .swarm/rig/boss_siphon_cable/boss_siphon_cable_actions.blend --python tools/rig/characters/boss_siphon_cable_export.py -- tools/rig/characters/boss_siphon_cable.json`

## Review (kb/character-animation-pipeline.md checklist)
Camera at eye height 1.7 m on the floor (anchor 17 m up, preview floor at z = -17), 68 degree vertical FOV. `melee` 6 m, `mid` 12 m, `far` 19 m (anchor in frame), `flank` 12 m at 55 degrees, `above` = a grapple point (hook at 7 m up, 7 m out, 6 m aside). Sheets: `<action>_player_views_sheet.png` here.
- Tells: the cyan flash on the tip reads at 6, 12 and 19 m. The draw-back moves away from the player, so from dead ahead it is subtle: the flank and grapple views show the C-curve.
- Attack arc: the whip comes toward the camera (foreshortened head-on, a clear sweep in flank).
- Clipping: no neighbouring segments intersect at the capped bends (checked in flank and grapple views).
- Weakpoint: the amber anchor is in frame at `mid` and `far` (and a sliver at `flank`) in idle and lash; the `melee` and grapple views look at the lower cable, so it is out of frame there. After the snap swap (f5) there is no amber.
- Sheets are `boss_siphon_cable_<action>_player_views_sheet.png` here.
- Not covered: foot sliding and hair do not apply. The cable's end is free: the game attaches the clamp end to the core and may offset the root.
