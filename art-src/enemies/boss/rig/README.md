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
