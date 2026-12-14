# Level 5 — Inside the Factory

## The Ledger map (`l5_ledger_layer.tscn`, task #665)

The fun layer (D-006 proposal C) is one scene, `L5Ledger`, instanced by `level_5.tscn`; positions are in Level 5 space (the route runs -Z and down: Breach Intake y 0 to -16, z 0 to -228; Foundry floor y -22, z -240 to -276; Catwalk landing y -16, z -380 to -412, top deck y -8, z -476 to -532). `level_id = level_5`. Test: `game/tests/test_level5_ledger.gd`.

| Where | Marked props (12) | Remnants (5) | Secrets / other |
|---|---|---|---|
| **C5A Breach Intake** yard + Piston Hall + Overlook | `l5_m01` crate, `l5_m02` drum (yard W), `l5_m03` lamp, `l5_m04` junk (Piston Hall), `l5_m05` jar (Overlook W) | `l5_boot` (yard E end), `l5_ration_tag` (Piston Hall W) | signs `sign_10` (yard), `sign_11` (Piston Hall); tableau `tableau_brute_oven` (Overlook E) |
| **Open Secret `l5_open`** (yard E wall, z -22) | `l5_m11` crate, `l5_m12` drum inside | | padlock on the door; the amber keyhole is the weakpoint, shooting it opens the door and the padlock drops off |
| **A1 Furnace Foundry** | `l5_m06` drum (W floor), `l5_m07` crate (E floor): 2 of the allowed 3 | | 4 cover crates (`CoverCrate_N1/N2/S1/S2`, 2 hits, ammo only, per-arena cap) replace the four low cover boxes; the furnace vents are untouched |
| **C5B Spine Catwalk** landing + top deck | `l5_m08` lamp, `l5_m09` junk (landing), `l5_m10` crate (top deck W) | `l5_wedding_wire` (landing E), `l5_work_card` (top deck E) | sign `sign_12` (landing E) |
| **Tool Secret `l5_tool`** (landing far W corner, z -407.5) | | `l5_radio_battery` | `tool = any`: a dead hook out front (grapple it) and a sealed vent plate in the door (blast it); holds Contraband `l5_contraband` |

Counts: 12 marked props (10 on routes + 2 in the Open pocket), 2 inside the Foundry; 5 Remnants (2 in the Intake, 2 on the Catwalk, 1 in the Tool pocket; none in the arena); 2 Secrets. The Tool pocket is a self-built box in the landing's west corner, off the centre line the ramps use; nothing on the route needs it. A fall off the Catwalk is killed and respawned by the player's fall death (#610). Level 5 starts with every tool, so the `any` pocket opens to whichever you use first; the test sets an empty kit to prove both devices are inert until their tool is owned.

**Toys (#1125, unmarked, no reward; `Toys` node, `level1/toy_prop.gd`):** `IntakeSign` (`sign_08`, Piston shaft east rim at z -150), `PistonShell` (dormant jackal shell, Overlook east side at z -195) and `LandingSign` (`sign_09`, Catwalk landing west rim at z -372). Each falls flat when shot and creaks back up in under 3 s; all at least 20 m from every `SpawnChute`. Test `test_level_toys.gd`.

`l5_ledger_layer.gd`: each Foundry `CoverCrate_*` replaces a kept cover box mesh (its collider in the arena's `BakedCollision` is disabled and the mesh hides when the cover crate breaks). `l5_contraband.gd`: the Contraband pickup (stand-in art until a Contraband kit exists); it reports `Ledger.report_contraband` once. Proof-only overlays are in `proof/task_665_*`.

## The assembled level (`level_5.tscn`, `level_5.gd`, #603)

Order: C5A Breach Intake (origin) -> A1 Furnace Foundry at `(0, -22, -258.4)` (its entry alcove floor meets the Intake's overlook deck at `y -16`) -> C5B Spine Catwalk at `(-15, -22, -289.8)` (its landing starts where the Foundry's exit stub ends) -> `l5_boss_heart.tscn` at `(-15, -14.5, -564.8)` (its entry stub meets the Catwalk's top deck, `y 14` local). Pieces are instanced whole; `Level5.STRIP` removes what only makes sense stand-alone (extra Player/HUD/spawns/environments, the Intake's side walls + rail + catch floor, the Foundry's alcove back wall and exit-stub end cap, the Catwalk's back/far walls). Patch nodes close the joints again: `IntakeWalls` (side walls shortened to the alcove, end wall with the alcove opening), `CatwalkPatch/BackWall` (behind the landing, opening for the stub), `CatwalkPatch/DeckEnd` (far wall with a 2.4 x 2.8 doorway into the boss hall tunnel). `_open_boss_tunnel()` cuts the boss stub's 0.6 m outer cap at runtime (the boss scene file is not edited).
- No `LevelExit`: the level ends when the boss dies. **`Level5.complete_level()`** emits `Events.level_completed(&"level_5", time_sec)` once and ignores later calls (returns true only on the call that emitted). The boss task (#565) connects the boss's death to it.
- Spawn at the Intake's yard. Death inside the Foundry restarts that arena (its own checkpoint). No ambience yet (the Level 4/5 ambience task adds it); `CombatMusic` uses the default track set.
- Test `game/tests/test_level_5.gd`; proof driver `level_5_proof.tscn` (`task-603.json`: roofs hidden, route dotted).
- `l5_catwalk_dressing.tscn`: set dressing for the Spine Catwalk landing (generator, car battery, cable spool, pump props); no script.
- Gotcha: the Catwalk's art dressing (`art/env/level5/l5_dress_catwalk.gd`) looks up `Geometry/Floors/TopDeck` and friends, so never strip those nodes; patch around them instead.

## Boss stage: the Heart of the Wreck (`l5_boss_heart.tscn`, task #448)

Greybox, 56 m across (hall radius 29 m, walls 1 m thick), 22 m ceiling. Controller `l5_boss_heart.gd` (`class_name BossHeartStage`), supply stations `l5_supply_station.gd` (`SupplyStation`). Test: `game/tests/test_l5_boss_heart.gd`.

```
                       S  (entry tunnel, PlayerSpawn, EntryShutter @ z=+28.5)
              ___ Gallery +6.5 m, r 22..28 ___
          Hook_3 .       Chute_0         . Hook_1   (8 hooks, r 25.5, y 10, 19.5 m apart)
        /  Ramp_SW   Floor ring       Ramp_SE  \    outer lane r 13..22: 12 turbine fins (1.1 / 2.2 m)
       |  Chute   inner sprint lane r 6.6..13  Chute |   inner lane: open ground, no cover
        \  Ramp_NW   [ Plinth r5, BossAnchor ]  Ramp_NE /
          Hook_5 .       Chute            . Hook_7
```

| Part | What |
|---|---|
| `BossAnchor` | Empty `Marker3D` at `(0, 1.5, 0)`, the plinth top. The boss task parents its rig here. |
| Floor | `0 m`. Inner sprint lane (`r 6.6..13`, nothing on it) and outer lane (`r 13..22`) with 12 radial turbine fins, alternating `2.2 m` and `1.1 m`, spaced 30 deg so there is always a fin to cross behind. |
| Gallery | `+6.5 m` catwalk ring, `r 22..28`, open edge (blast-jump from anywhere on the floor, or walk up). 4 radial ramps (`Ramp_NE/SE/SW/NW`, 27 deg) land on it at 45/135/225/315 deg. |
| Grapple | 8 `GrapplePoint`s `Hook_0..7` at `r 25.5`, `y 10`, every 45 deg, **19.5 m** apart (grapple range 25 m), so the whole ring chains without touching the floor. Non-colliding crane girder + cables above them (decor); nothing solid within 2.4 m of a hook. `Hook_2` sits straight down the entry tunnel so a hook is visible on the way in. |
| Spawns | 4 `SpawnChute`s `Chute_0..3` on the gallery rim at 67.5/157.5/247.5/337.5 deg. One fodder enemy per chute per wave (the `Arena` slot rule). |
| Supplies | 8 `SupplyStation`s: 4 on the gallery rim, 4 on the inner lane. Each shows one pickup, and `respawn_s` (18 s gallery, 24 s floor) after it is taken puts out the *next kind* in its list (volley / health / rifle / satchel; floor adds `health_large`). Neighbours start on different kinds. |
| Entry | One tunnel through the south wall at gallery height, closed by `EntryShutter` (`BlastShutter`, open at start). `FightTrigger` sits 3.5 m inside the shutter, not in the doorway; crossing it seals the shutter. |
| Oculi | `Oculi` (`l5_hall_oculi.tscn`, `L5BossOculi`, #1115): two 7 m round openings in the ceiling at `x +-17.5` showing a greybox machine (gear teeth, chain, piston heads, 0.5 m/s at most) in a closed well above. Unshaded, no lights, no collision; `set_time(t)` gives a pose, `PERIOD_S` 48. The invisible `Geometry/OculusLids` keep the ceiling solid. The modelled machine (#1116) replaces what is under each `Machine` node. Test `test_l5_boss_oculi.gd` |
| Containment | Solid 1 m shell, solid ceiling at 22 m, gallery `+6.5 m` + 8 m blast-jump = `14.5 m` < ceiling. Checked by rays at 4 heights (floor, grapple orbit, 10 m over the gallery, ceiling) and by capsule probes from floor, gallery and orbit. |

### Hooks for the boss task (D-004)
No boss ships here. The stage exposes:
- `BossAnchor` (`Marker3D`); `boss_anchor_path` export, `get_boss_anchor()`.
- Signals: `fight_started(player)`, `phase_changed(phase)` (1-based), `spawn_wave_requested(count, chutes)`, `fodder_spawned(enemy)`, `fight_ended()`.
- `start_phase(n)` emits `phase_changed(n)` and, if `phase_fodder_counts[n] > 0`, a fodder wave (default `[0, 0, 4, 4, 4]`: none in phase 1, 4 from phase 2). Call it from the boss, or by hand to test: `start_phase(2)`.
- `spawn_wave(count, scene)` for the boss to send any enemy scene out of the chutes. `end_fight()` unseals the shutter. `reset_fight()` runs on `Events.player_respawned` (clears fodder, reopens the shutter, resets stations).
- NodePath exports for every part (`boss_anchor_path`, `entry_shutter_path`, `spawn_chutes_path`, `grapple_points_path`, `supply_stations_path`, `enemies_path`, `fight_trigger_path`) so the boss scene can re-point them; `get_grapple_hooks()`, `get_spawn_chutes()`, `get_supply_stations()`.

### Phase behaviour (D-004, task #563)
`start_phase(n)` (called by `BossController` through group `boss_stage`, or by hand) now also drives:
- **Wall sockets** `WallSockets/Socket_0..3`: arm mounts in the `r 22` wall under the gallery at `y 2.2`, on the 22.5 / 112.5 / 202.5 / 292.5 deg diagonals between the chutes, `-Z` toward the core (`get_wall_sockets()`). An arm reaches `arm_reach_m` (15 m) in front of its socket and cannot come out of the wall: the gallery slab (`y < 6.5`, `r > 22`) is solid, so the outer 2 m of the catwalk (`r 26..28`) is out of reach (tested with rays).
- **Ring anchors** `RingAnchors/Anchor_0..3` at `y 16.5` (`Tune.boss_anchor_height_m`), straight above `Hook_1/3/5/7`, on a non-colliding `AnchorGirder`. Hook (`y 10`) + satchel blast jump (8 m) = `18 m`, so each clears its anchor by 1.5 m (`get_ring_anchors()`).
- **Slag (Phase 2 only):** `SlagFloor` glows over `r 6.6..22`; `is_slag_at(p)` is true for feet below `slag_height_m` (0.4) on the floor ring, except ramp strips. Fin tops, gallery, plinth, ramps and the air (hooks) are safe. `slag_dps` 14, in 0.25 s bites. 8 `SlagGeyser`s (`l5_slag_geyser.gd`) cycle rest, **1.5 s orange crack glow**, 1.2 s column (45 dps), staggered so about two are up at once. Phases 1, 3, `end_fight()` and `reset_fight()` drain it (`slag_changed(active)`).
- **Refills:** on `Events.boss_window` the stage restores full health, full ammo reserves and `satchel_max` satchels (`drop_refill()`, `refill_dropped(player)`). `GalleryStation_3` is a satchel-only rim station (`always_on`, 6 s respawn): `get_satchel_station()`.
- **Adds as `ArenaWave` `.tres`** (`phase_waves[phase]`, one enemy per chute, 4 max): P1 `l5_boss_wave_p1` 2 Claws + 2 Pouncers; P2 `l5_boss_wave_p2` 1 Brute + 3 Kites (they clamp under the 22 m ceiling themselves); P3 `l5_boss_wave_p3` 2 Pouncers + 2 Claws, then `late_wave_phase3` (`l5_boss_wave_p3_late`, 1 Brute) after `late_wave_delay_s` (35 s). `step(delta)` runs the slag, geysers and that timer (`_process` calls it).
- Test `test_l5_boss_phases.gd`; proof driver `proof/l5_phase_proof.tscn` (`task-563.json`).

### Levels lane standard
- **Teaches / tests:** everything at once: orbit the hall by grapple while the boss works, drop to the floor lanes for cover-as-movement behind fins, blast-jump to the gallery for height.
- **Says about the world:** the reactor chamber at the heart of the wreck; the siphon cables all end on a glowing plinth where something is about to wake.
- **Points to the wreck:** you are inside it; the plinth glow ring and crimson light (`CoreLight`) pull the eye to the centre.
- **Routes:** floor lanes, 4 ramps, blast-jump anywhere, 8-hook airborne ring; every point has 2+ ways out.
- **Navigation reads:** the crimson core and the bright entry light, lane stripe between the two floor lanes, ring of lit hooks overhead. No reserved gameplay colours.

Greybox walks from D-003 Proposal C (task #446). Both pieces face `-Z`, expose `Start`, `End`, `PathWaypoints` and `PlayerSpawn`, and are joined later by the level root. Tests: `game/tests/test_level5_walks.gd` (walk time 18–25 s at `Tune.data.player_run_speed`, floor under every waypoint, a capsule walks Start→End, containment from every waypoint in 8 directions, warm-white `ExitWarm`, no reserved colours).

## C5A — The Breach Intake (`l5_c5a_breach_intake.tscn`, `l5_c5a_breach_intake.gd`)

~223 m, ~21.2 s. Sunlit yard (sky open, orange sun) → breach header at `Z = -40` → dark steel rib arches every 14 m → ramp down to `-10 m` → piston hall (flat) → ramp down to `-16 m` → the Furnace Foundry's upper overlook (`End`, placeholder `FoundryOverlookFrame`, warm-white). Past the overlook rail the floor drops to the foundry; an ember glow and manifold sit at the far end so the view down the walk is toward furnace light.

- **Pistons:** 12 `Piston` nodes (group `piston`) of head + shaft + collar, cycling with a slow-rise / hard-slam stroke (`PISTON_PERIOD_S = 3.4`, stroke 5 m, staggered phases; `set_time(t)` gives a deterministic pose). Visual only, no collision; the head bottom never gets closer than `8.5 m` to the floor beneath it (tested over a full cycle).
- **Siphon cables:** 8 black cables (`Cable_L1..L4_*`, group `siphon_cable`) run along the roof from the breach and drop into the `FurnaceManifold`.
- **Fuse banks (salvage props):** 8 `FuseBank*` boxes (group `fuse_bank`, meta `salvage_prop`, `smashable`) against the walls beside the descent, clear of the path. They are smashable salvage props.
- **Story beat:** `StoryBeat_WhatTheWreckWasHarvesting` (`Marker3D`, meta `story_beat = "[STORY BEAT: what the wreck was harvesting]"`) where the cables converge. NEFER writes the story.

## C5B — The Spine Catwalk (`l5_c5b_spine_catwalk.tscn`, `l5_c5b_spine_catwalk.gd`)

~223 m, ~21.2 s. Foundry exit landing → 8 m girder ramp up to `+6 m` → terminal landing → ramp up to `+14 m` → top deck → `BossHallEntryFrame` (placeholder, warm-white). 1.9 m collidable rails keep a walker on the bridge; the whole chamber is enclosed (walls, ceiling, catch floor at `-34 m`) and the glowing core sits under the bridge.

- **Terminal (skill terminal):** `SkillTerminal` (group `skill_terminal`, meta `skill_terminal`) on the landing, west side.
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
| 2 | **Brute #1** (`brute_w`), 3 Claws, 2 Pouncers | a living Brute holds Wave 3 back (#2041) |
| 3 | Herald (`herald_n`), 4 Claws, 2 Pouncers, 2 Kites | the only Herald; Brute #1 is dead by now |
| 4 | **Brutes #2 and #3** (`brute_e`, `brute_w`), 1 Claw, 3 Pouncers, 2 Kites | the only wave with 2 Brutes alive at once: the second comes 4 s after the first from the opposite chute, with its own warning |

- **Lighting.** The surface shader ignores ambient light, so the hall is keyed by one unshadowed neutral `DirectionalLight3D` (tops, sides and walls fall in different comic bands), with soft steel omni fill and the ember pit glow.

Test: `game/tests/test_l5_a1_furnace_foundry.gd`. `l5_a1_proof.tscn/.gd` hold both vents in their active phase (and hide the slab) for `game/tools/shots/task-452.json`.

**Levels lane standard.** *Teaches/tests:* the final exam: every tool and every enemy at once; the vents and the two Brutes force blast-jumps and grapple routes. *World:* the foundry is where the siphon cables end: they drop from the ceiling into the slag pit. *Points to the wreck:* you are inside it; the pit glow and cables converge below the rings. *Routes:* two ring loops, 4 bridges, 2 ramps, 2 satchel ledges, grapple hooks; no dead ends (every ring has 2 ways down). *Navigation reads:* warm-white exit light at the north shutter; ember pit glow is dressing only.

**Reach pass (#1980).** `EntryStep` (alcove `y 5` -> south ring `y 6`; blockout and baked) and `IntakeStep` (`level_5.tscn`, alcove -> overlook deck) take out the two 1 m lips: the alcove stays at `y 5` because Level 3 joins there. `level_5.gd` strips the Intake's cable drops and frees its art dressing that reaches inside `FOUNDRY_INSIDE`. Exit lamps are 1.1 m solid posts (`LampBlockers`). Test `test_reach_furnace_foundry.gd`.

## Exit lamps (#1187)

`l5_exit_lamps.gd` (`L5ExitLamps`): `ExitLamps` node in the Foundry (12 floor posts, arena to exit door) and the Catwalk (10 deck-rail posts toward the boss hall door). Glow housings only, no real lights (both rooms are already over the six-light limit). Dark until `Events.arena_cleared(l5_a1_furnace_foundry)`, then switch on in order, all `#fff4e0`. Test `test_l5_exit_lamps.gd`, proof `l5_exit_lamps_proof.tscn` + `task-1187.json`.

## Baked boss hall (#792)

`l5_boss_heart.tscn` is baked from `blockout/l5_boss_heart_blockout.tscn` by `game/tools/bake_csg.gd` (see the Level 4 README). The hall shell (a combiner with subtractions) is one mesh plus one trimesh; its 64-gon is turned 0.5 degrees so no radial ray runs exactly along a seam. The entry stub is open through, closed by a separate `Geometry/EntryTunnelCap` that `Level5._open_boss_tunnel()` removes. The hall's collision is `Geometry/Hall` (a `StaticBody3D` with one trimesh `Shape`), the path the CSG had; `test_arena_design_table.gd` reads it. The baker puts that shape in `BakedCollision/Hall`, so move it back after a re-bake. `Slag/SlagFloor` stays a node (the stage toggles `visible`). **Not baked: `l5_c5a_breach_intake` and `l5_c5b_spine_catwalk`**: the art dressers `art/env/level5/l5_dress_*.gd` read their CSG boxes by name and retexture the CSG materials, so they need an art-lane change first.

## Checking a ramp (#1948)

A walk test alone does not prove a ramp: a running player hops a metre of missing floor, and a lip of a few centimetres at the top stops them only along the edges. `game/tests/test_ramps_walk.gd` walks the middle and both edges, up and down, and samples the floor every 10 cm. Add new ramps to its lists.

## Baked Furnace Foundry (#1808)

`l5_a1_furnace_foundry.tscn` is baked from `blockout/l5_a1_furnace_foundry_blockout.tscn` (the CSG source: edit that, then re-bake; never instance it in the game). Baked: merged meshes in `BakedMeshes`, box colliders in `BakedCollision` named after their CSG boxes. The four `KiteBracket_*` colliders are trimesh on purpose: a solid box pushes the Kite that spawns on it upwards and it sticks in its chute. Re-bake from the repo root (`Geometry/` left off each name below):

```
godot --headless --path game --script res://tools/bake_csg.gd -- res://levels/level5/blockout/l5_a1_furnace_foundry_blockout.tscn res://levels/level5/l5_a1_furnace_foundry.tscn <args>
```

- `--scope=`: `Entry/AlcoveBack`, `ExitStub/StubEnd` (Level 3 and 5 remove them), `Floors/FloorWest|FloorEast|FloorNorth|FloorSouth|PitFloor`, `Trusses/Truss_1..4` (tests find them by name).
- `--keep=`: `Cover/Cover_N1|N2|S1|S2` (cover crates), `Rings/OuterRing*` and `Rings/InnerRing*` (8, found by name).
- `--trimesh=`: `Supports/KiteBracket_NW|NE|SW|SE`.

Level 3 keeps the floor, pit floor and ceiling meshes out of the sun's shadow map by material name (`Level3.FOUNDRY_FLAT_MATERIALS`). Test: `game/tests/test_foundry_baked.gd`.

