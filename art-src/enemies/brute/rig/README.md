# Brute rig (#957)

Source: `../brute.blend` (the team art; the sculpt's torso armour plate is inside `torso`). The parts are already separate
shells, so there is no UniRig / SkinTokens step.

Rebuild (Blender 5.1, repo root, `RIG_BLENDER` set per `tools/rig/machine.example.json`):
```
python tools/rig/characters/brute_build.py all     # rig, actions, render, sheets, export
```
Bones (20): `root` > `body` (barrel, 100 % rigid) > `rear_tank` (weakpoint, rigid), `spine` (torso, rigid) > `feed_drum`
(weakpoint, rigid), `head`, `gatling` (arm) > `barrel`; four legs `thigh_{FL,FR,RL,RR}` > `shin_*` > `hoof_*`, the leg meshes
skinned (3 bones, smooth bands at knee and ankle). Leg IK: two-bone, knees forward, solved in `brute_actions.py` for every foot
and keyed as FK. Dropped from the rig: `feed_drum_stump`, `rear_tank_burst` (the broken states, a follow-up).

Actions (30 fps): `idle` 3.0 s loop (breath 1.5 s, weight shift 3 s, head scan, barrel flex, left fore paws once);
`walk` 0.8 s loop, 4-beat gait, `travel_mps` 2.2 (Tuning.brute_walk_speed): the body is lowered 0.17 m so a 1.1 m stance fits
the legs, each footfall dips the body fast and releases slowly, nose and gun drop a beat after the front feet land.
Planted feet move back at exactly 2.2 m/s (linear). No foot reach is clamped (checked in the build log).

Player views are measured from the Brute's middle (it is 3.6 m long, muzzle at y 2.7): see `render.views` in `brute.json`.
Previews: `previews/*_sheet.png` (one row per view), `previews/walk_flank.mp4`.
Runtime GLB: `game/art/enemies/brute/brute_rigged_runtime.glb` (21.0k tris, no embedded images: bind the brute textures by material
name as for the current `brute.glb`).
Not touched: AI, hitboxes, weakpoints, attack timing. Wiring it into the Brute's visual script, and the attacks (gatling,
backhand, stomp, charge), hit_react, stagger and death are follow-up tasks.
