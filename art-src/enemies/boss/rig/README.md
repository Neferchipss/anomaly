# Boss Core rig (#988)

Rebuild: `.swarm/blender.json` `{ "file": "art-src/enemies/boss/core.blend", "script": "tools/rig/characters/boss_core_rig.py" }`
and `.swarm/core_run.json` `{ "steps": ["build", "check", "export"] }` → `game/art/enemies/boss/boss_core_rigged_runtime.glb` + `boss_core_rigged.blend` here.
Review renders: `{ "steps": ["render"], "actions": ["petals_fall"] }`, then `python tools/rig/characters/boss_core_sheet.py <action>`.

Bones: `root` > `petal_0..3` (hinge at the petal base), `valve_0..2` > `valve_N_cap`, `iris` > `iris_lid_up`, `iris_lid_down`. Meshes are `<part>_mesh`, each 100 % on one bone; `valve_N_broken_mesh` ships with the glTF extra `hidden_by_default`.
The vent nozzle of each valve is cut off as its own part (`valve_N_cap`) and both pieces are closed with a disc, so `valve_vent` can blow the cap off.

Clips (30 fps): idle 3.0 s loop, petals_brace 0.8 s, petals_fall 1.5 s (four petals one after another, lying convex side down on the floor 3.8 m+ from the axis, 0.02 m above it), iris_glare 1.4 s (holds the locked-on pose; lids fold back 125°), valve_vent 1.3 s for valve_0, `valve_vent_1`/`_2` the same for the other valves (or retarget the `valve_0` / `valve_0_cap` tracks). valve_vent scales the cap to 0 in its last 4 frames (it is far off by then): the game spawns or hides the debris.
Amber petal glow, steam and sparks are game effects (shader/VFX), not in the clips. After `petals_fall` the petals stay where the clip ends; `iris_glare` is meant to be played after it.
`check` evaluates the real armature on every frame of idle, petals_brace and petals_fall against the floor, the plinth steps and the heart sphere (worst penetration 0.000 m).
Gotcha: unparent mesh parts only after every part's world matrix is read (children of a part you unparented first end up at the origin).

# Boss Piston Arm rig (#987)

Runtime GLB: `game/art/enemies/boss/boss_piston_arm_rigged_runtime.glb` (8,372 tris, 2 skinned meshes on one skeleton, 7 bones, 6 actions at 30 fps). The model is the #560 `piston_arm.blend`, unchanged; parts are rigid, so each part is 100 % on one bone (no UniRig, no SkinTokens).

| Bone | Carries | Note |
|---|---|---|
| `mount` | wall plate, housing, torn cables | static |
| `upper` | upper arm beam, piston barrel, hoses | pivots in the housing top (y 3.4) |
| `forearm` | elbow drum, forearm, rod bracket | |
| `fist` | palm, four fingers | wrist |
| `joint` | `knuckle_joint` (the Arm Joint, the only amber) | own bone and own mesh `boss_piston_arm_joint` (material `piston_knuckle`); also the tell anchor |
| `piston` | piston rod | STRETCH_TO `piston_target`, baked to plain keys on export |
| `piston_target` | nothing | helper on the forearm bracket; not a deform bone |

Actions (frames at 30 fps): `idle` 90 (loop, 3.0 s) · `slam` 84 (rise = 36 f = 1.2 s, 4 f strike at f36-40) · `sweep` 84 (wind-up 30 f = 1.0 s, 14 f swing) · `jab` 54 (cyan tell 18 f = 0.6 s, 3 f punch at f18-21) · `retract` 66 · `die` 84 (ends hanging with the fist on the floor). Wind-ups equal the tell times in `design/DESIGN.md` (Final boss, Attacks). Strike frames are linear; each has a hard stop, a rebound and a recovery. AI, hitboxes, weakpoints and attack timing are not touched.

## Rebuild
Blender 5.1, from the repo root (on the swarm: `node scripts/agent-tools.mjs blender` with `.swarm/blender.json`; the steps take `-- tools/rig/characters/boss_piston_arm.json`):
1. `blender -b art-src/enemies/boss/piston_arm.blend --python tools/rig/characters/boss_piston_arm_prep.py -- <json>`: new rig, parts re-parented, preview floor/wall/tell ring, saves `.swarm/rig/boss_piston_arm/boss_piston_arm_controls.blend`.
2. `python tools/rig/rig.py <json> all --from actions --to sheets` (actions, render, sheets).
3. `blender -b .swarm/rig/boss_piston_arm/boss_piston_arm_actions.blend --python tools/rig/characters/boss_piston_arm_export.py -- <json>`: the runtime GLB, `boss_piston_arm_rigged.blend` here, and the VERIFY line.

## Review (kb/character-animation-pipeline.md checklist), from the hall floor
Camera at eye height 1.7 m on the floor, 68 degree vertical FOV, the arm axis 4.5 m up. View names keep the pipeline's: `melee` 6 m from the resting fist, `mid` 12 m, `far` 19 m, `flank` 12 m at 55 degrees, `above` = **below**: on the floor 9 m beside the arm looking up. Sheets: `<action>_player_views_sheet.png` here.
- Tells: slam rise and sweep wind-up read from the front at 6 m and 12 m (the arm lifts / swings clear of the wall plate); the jab's cyan ring (preview stand-in for the game's knuckle flash: rig custom property `tell`, never exported) reads at 19 m.
- Attack arc: slam and jab come toward the camera, the sweep crosses the hall ring toward it in `above`. From dead ahead the slam is foreshortened; flank and below show it.
- Clipping: the hoses (on `upper`) shear slightly against the forearm at big elbow bends; rigid parts do not bend. The retract pulls the beam through the wall plate (hidden by the wall in game).
- Weakpoint: the amber joint is in frame and unhidden in every sampled frame of all six actions (the fist covers part of it only when the fist is foreshortened head-on in `melee`).
- Fixed after the first review: the die pose pushed the fist under the floor (pitch -22 -> -18); the `above` view first sat under the elbow and showed nothing (moved 9 m out).
- Not covered: foot sliding and hair do not apply.

Assumptions to check in the wiring task: the arm axis is 4.5 m above the floor (D-004 says the joint is 3-6 m up); the game rotates the whole arm root to aim, the animations are authored along +Y (Godot -Z).