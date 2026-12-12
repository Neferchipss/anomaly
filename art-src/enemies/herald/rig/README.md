# Herald rig (#958)

Rigid-part rig of NEFER's Higgsfield Herald (`../herald.blend`): idle and walk, runtime GLB `game/art/enemies/herald/herald_rigged_runtime.glb`.

## Rebuild
Blender 5.1 (set `RIG_BLENDER`), from the repo root:
1. `blender -b art-src/enemies/herald/herald.blend --python tools/rig/characters/herald_rig.py -- tools/rig/characters/herald.json` -> skeleton, rigid weights, leg IK (`.swarm/rig/herald/herald_controls.blend`)
2. `python tools/rig/rig.py tools/rig/characters/herald.json actions` then `render <action> player_views` and `sheets <action> "" "" melee,mid,far,flank,above` (the pipeline steps, unchanged)
3. `blender -b .swarm/rig/herald/herald_actions.blend --python tools/rig/characters/herald_export.py -- tools/rig/characters/herald.json`

## What it is
- 32 bones: `root`, `hips`, spine x3, `neck`, `head`, `crown` (horn hub, the weakpoint mesh moves with it), clavicle/upperarm/forearm/hand x2, thigh/shin/foot x2, tarpaulin flaps `tarp_front/back/L/R`, `cape_L/R`. IK helpers (`foot_ik_*`, `knee_pole_*`) are non-deform and baked out of the GLB.
- No UniRig / SkinTokens: every sculpt island is 100 % on one bone (classified by position and albedo brightness: bone-white tarpaulin vs gunmetal). The stilts are cut at the knee (z 0.88 m) with a 14 cm blend, ankle plates ride the foot bone. Forearm, fist and the hanging cables are one rigid piece; `hand_*` carries no weight (tell anchor point).
- Knees bend backward (digitigrade stilts): the knee pole sits behind the leg.
- Meshes: `herald` (body + stilts, one material), `horn_crown`, `horn_crown_broken` (placed at the hub; both are visible in the file, gameplay swaps them as before). 15,672 tris, 3 meshes.
- `idle` 3.0 s loop: weight shift, breathing, head scan, horns sway lagging the head, tarpaulin flaps. `walk` 1.33 s loop, `travel_mps` 1.35 (planted plates move at exactly that, linear keys), hips lowered 14 cm, forward hunch, torso counter-twist.
- Bone lengths are constant over both actions (0.0 % change): rigid segments, nothing telescopes.

## Not done (follow-ups)
`preach` (horn blast), `hit_react`, `stagger`, `death`; the `lane:enemies` wiring into `HeraldVisual`; the pistons are modelled as the stilt's own two tubes riding the shin (no separate telescoping rod bones: the sculpt's tubes are not separable islands).
Sheets: `idle_player_views_sheet.png`, `walk_player_views_sheet.png` (melee, mid, far, flank, above).
