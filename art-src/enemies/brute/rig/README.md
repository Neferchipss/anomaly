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
Attack set (#1005), timings from `Tuning`: `gatling_sweep` 3.4 s (spin-up f0-30 = 1.0 s with the barrel roll accelerating, sweep f30-90 = 2.0 s, recovery to f102; longer than 3 s on purpose, the game seeks the sections), `backhand` 1.73 s (cyan tell f2-18 = 0.6 s, strike f18-21, overshoot f24), `stomp` 1.93 s (rear up f0-24 = 0.8 s, slam lands f30 = where the game spawns the ground ring), `charge_windup` 0.6 s, `charge` loop 0.47 s at `travel_mps` 12, `wall_stun` 2.0 s (impact f3, rear end up and tank tilted out from f20 to f46, recovery after), `hit_react` 0.3 s, `stagger` 1.0 s (hold f5-22: loop it for the 3 s tank stagger), `death` 2.4 s (ends flat on the ground, last 14 frames static). Drum and tank are visible in all of them.
Player-view sheets: `previews/<action>_player_views_sheet.png`. The tell ring in the backhand sheets is the preview stand-in for the game's ParryTell.
Not touched: AI, hitboxes, weakpoints, attack timing. Wiring the actions into the Brute's visual script is a follow-up task.
