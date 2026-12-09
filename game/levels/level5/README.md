# Level 5 — Inside the Factory

Greybox walks from D-003 Proposal C (task #446). Both pieces face `-Z`, expose `Start`, `End`, `PathWaypoints` and `PlayerSpawn`, and are joined later by the level root. Tests: `game/tests/test_level5_walks.gd` (walk time 18–25 s at `Tune.data.player_run_speed`, floor under every waypoint, a capsule walks Start→End, containment from every waypoint in 8 directions, warm-white `ExitWarm`, no reserved colours).

## C5A — The Breach Intake (`l5_c5a_breach_intake.tscn`, `l5_c5a_breach_intake.gd`)

~223 m, ~21.2 s. Sunlit yard (sky open, orange sun) → breach header at `Z = -40` → dark steel rib arches every 14 m → ramp down to `-10 m` → piston hall (flat) → ramp down to `-16 m` → the Furnace Foundry's upper overlook (`End`, placeholder `FoundryOverlookFrame`, warm-white). Past the overlook rail the floor drops to the foundry; an ember glow and manifold sit at the far end so the view down the walk is toward furnace light.

- **Pistons:** 12 `Piston` nodes (group `piston`) of head + shaft + collar, cycling with a slow-rise / hard-slam stroke (`PISTON_PERIOD_S = 3.4`, stroke 5 m, staggered phases; `set_time(t)` gives a deterministic pose). Visual only, no collision; the head bottom never gets closer than `8.5 m` to the floor beneath it (tested over a full cycle).
- **Siphon cables:** 8 black cables (`Cable_L1..L4_*`, group `siphon_cable`) run along the roof from the breach and drop into the `FurnaceManifold`.
- **Fuse banks (D-006 stub):** 8 `FuseBank*` boxes (group `fuse_bank`, meta `d006_stub`, `smashable`) against the walls beside the descent, clear of the path. They do nothing yet; the D-006 task makes them smashable.
- **Story beat:** `StoryBeat_WhatTheWreckWasHarvesting` (`Marker3D`, meta `story_beat = "[STORY BEAT: what the wreck was harvesting]"`) where the cables converge. NEFER writes the story.

## C5B — The Spine Catwalk (`l5_c5b_spine_catwalk.tscn`, `l5_c5b_spine_catwalk.gd`)

~223 m, ~21.2 s. Foundry exit landing → 8 m girder ramp up to `+6 m` → terminal landing → ramp up to `+14 m` → top deck → `BossHallEntryFrame` (placeholder, warm-white). 1.9 m collidable rails keep a walker on the bridge; the whole chamber is enclosed (walls, ceiling, catch floor at `-34 m`) and the glowing core sits under the bridge.

- **Terminal (D-005 stub):** `SkillTerminal` (group `skill_terminal`, meta `d005_stub`) on the landing, west side.
- **Cache:** `SupplyCache` (group `supply_cache`) on the landing, east side: `health_large`, `ammo_rifle_pickup`, `ammo_volley_pickup`, `satchel_pickup`.
- **The wreck wakes:** `WakeTrigger` (`Area3D`) near the top of the second ramp. On the player entering, `wake()` runs once: the four rib arches ahead (group `shudder_rib`) shudder and the script emits `wreck_woke`. **No music contract exists yet**, so nothing drops the music; the audio lane should connect to `wreck_woke`.
- **Story beat:** `StoryBeat_TheWreckWakesUp` (`Marker3D`, meta `story_beat = "[STORY BEAT: The Wreck Wakes Up]"`).

## Lighting
Exits (`ExitWarm`, the two frames, terminal and cache lights) are neutral warm white `#fff4e0`. The furnace and core glow is ember `(0.9, 0.4, 0.2)`, set dressing only and not used for wayfinding; no amber, cyan, red or acid green anywhere. Neutral steel fill lights keep the greybox readable.

## Levels lane standard
- **Teaches / tests:** C5A: the move from daylight into the machine and a first sight of moving hazards-that-aren't (pistons overhead, never in the way). C5B: the last decompression before the boss — rest, resupply, spend skill points.
- **Says about the world:** the siphon cables the player has followed since Level 1 all end here, in the wreck's furnace; the wreck was harvesting the world and the spine is where it wakes.
- **Points to the wreck:** you are inside it; furnace light ahead, cables converging down to it, then the glowing core under the bridge and arches shuddering toward the boss hall.
- **Routes:** each walk is a single line (connector pieces); C5B has a landing with two sides (terminal / cache). No dead ends.
- **Navigation reads:** the ember glow at the end of each view, rib arches marching toward it, and warm-white frames at each exit; no HUD arrows, no reserved colours.

## Art pass (#605)
Both walks wear the wreck look: dark steel, rust and soot, braided black siphon cables and an ember crust on the furnace and core. One `WreckDressing` node per scene (`res://art/env/level5/l5_dress_intake.gd` / `l5_dress_catwalk.gd`) retextures the greybox boxes and adds visual-only meshes; no collision, group or waypoint moved. See `kb/references/level5-wreck-walks.md` (Art pass).
