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

## A1 — The Furnace Foundry (`l5_a1_furnace_foundry.tscn`, `l5_a1_furnace_foundry.gd`, #452)

Enclosed turbine hall, `42 × 36 m`, ceiling underside `15 m`, 4 waves, every enemy type. Everything is CSG greybox generated into one scene; walls/ceiling are closed, so containment holds on every tier.

- **Tiers.** `0 m` floor annulus; recessed slag pit (`-3 m`, walkable, two `3 m`-rise exit ramps `PitRampWest/East`); **two concentric catwalk rings at `6.0 m`** (`Geometry/Rings`: `OuterRing*` 2.5 m wide, `InnerRing*` 2.5 m wide, joined by `ConnectorWest/East`); **4 narrow pit bridges** at `6.0 m` (`Geometry/Bridges`, 1.6 m wide, two along X, two along Z); `RampWest/East` (26.6°) carry the floor up to the outer ring. Entry alcove is at ring height (`PlayerSpawn` `(0, 6, 27.5)`), so the fight opens on the catwalk looking across the pit; the exit `BlastShutter` (`(-15, 0, -18.2)`, 2.4 m) is on the north wall with a closed stub behind it where the connector joins later.
- **Trusses.** 4 girders at `13.0–14.2 m` (`Geometry/Trusses`). `FurnaceFoundryController` holds every live Kite at `10–11.8 m` over the hall floor. Tune's Kite band (`6–12 m`, D-001) is measured from the player's feet, so on its own it would carry a Kite to `13.5 m` between the trusses when the player stands on a ring; the global value is not changed.
- **Grapple hooks (5, `GrapplePoints/`).** Hang from the trusses at `11.5 m`: `Grapple_North_West/East` (20 m apart), `Grapple_West/East`, `Grapple_Entry` (visible from the spawn). Each has a neighbour `18–24 m` away.
- **Satchel ledges (2, `Geometry/SatchelLedges`).** `Ledge_SouthWest/East`, top `6.5 m`, flush with the outer ring's south inner edge: a blast jump from the floor lands on them, they cost a satchel, and they hold the large health and a rifle ammo pickup.
- **Furnace vents (2).** `Vent_NorthWest` `(-13.5, 0, -12)` and `Vent_NorthEast` `(13.5, 0, -12)` (the #447 `FurnaceVent` prop, staggered by 3.5 s) on the north floor rim, between the chutes and the pit, in reach of satchel blasts from the rings and the floor. `FurnaceFoundryController.get_vents()` returns them.
- **Chutes.** 8 floor `SpawnChute`s on the walls (out of the entry's sight line), 4 Kite chutes on cantilevered brackets at `9 m` under the north/south rings, and three `1.5×` scaled chutes (`brute_w`, `brute_e`, `herald_n`) because a Brute (3.4 m) and Herald (3.5 m) do not fit the stock casing.
- **Waves** (`l5_a1_wave_1..4.tres`, one enemy per marker per wave):
| Wave | Enemies | Notes |
|---|---|---|
| 1 | 6 Claws, 2 Kites | Kites debut under the trusses |
| 2 | **Brute #1** (`brute_w`), 3 Claws, 2 Pouncers | `advance_ratio_override = 0.25` so the Brute alone does not hold Wave 3 back |
| 3 | Herald (`herald_n`), 4 Claws, 2 Pouncers, 2 Kites | the only Herald; Brute #1 may still be alive |
| 4 | **Brute #2** (`brute_e`), 5 Claws, 3 Pouncers, 2 Kites | the only wave where 2 Brutes may be alive at once |

- **Lighting.** The surface shader ignores ambient light, so the hall is keyed by one unshadowed neutral `DirectionalLight3D` (tops, sides and walls fall in different comic bands), with soft steel omni fill and the ember pit glow.

Test: `game/tests/test_l5_a1_furnace_foundry.gd`. `l5_a1_proof.tscn/.gd` hold both vents in their active phase (and hide the slab) for `game/tools/shots/task-452.json`.

**Levels lane standard.** *Teaches/tests:* the final exam: every tool and every enemy at once; the vents and the two Brutes force blast-jumps and grapple routes. *World:* the foundry is where the siphon cables end: they drop from the ceiling into the slag pit. *Points to the wreck:* you are inside it; the pit glow and cables converge below the rings. *Routes:* two ring loops, 4 bridges, 2 ramps, 2 satchel ledges, grapple hooks; no dead ends (every ring has 2 ways down). *Navigation reads:* warm-white exit light at the north shutter; ember pit glow is dressing only.
