# Lane: Levels

## What this lane is
The arenas and the paths between them: greybox layout, navigation meshes, grapple points, spawn points, arena triggers (doors lock, waves, doors open), pickup placement and lighting. Five levels, one per moodboard zone (DESIGN → Levels; council D-003 decides the structure).

## Read first
- `design/DESIGN.md` → Core loop, Levels; `kb/art-bible.md` → the zone's palette and lighting
- `design/VISION.md` → the zones (Abandoned Outskirts, Outpost 1, the Street, Outpost 2, Inside the Factory)
- `kb/guides/godot-rules.md`; `kb/guides/proof-capture.md` (every level change gets reference shots, `swarm/shots.json`)

## What exists
| Thing | Where | Notes |
|---|---|---|
| Grey test arena (not a game level) | `game/levels/test/test_arena.tscn` | 40 x 40 m; `PlayerSpawn` (feet, faces -Z); `TargetSpots/Target1..6`; platforms 2/4/6 m; `GrapplePoints/` (3 reachable `GrapplePoint` anchors); no navmesh yet |
| Grapple point prop | `game/levels/props/grapple_point.tscn` | Root `Node3D` (`class_name GrapplePoint`, group `&"grapple_point"`, script `grapple_point.gd`); `enabled: bool = true`, `set_highlighted(on: bool)` switches to `#9dff4a` with expanded lock-on ring/brackets; zero physics collision so feet arrive cleanly at `global_position` |
| Arena exit blast shutter | `game/levels/props/blast_shutter.tscn` | `class_name BlastShutter` extending `ArenaDoor` (`blast_shutter.gd`); 2.4 m wide × 2.8 m tall corrugated steel shutter with matte black & bone-white hazard chevrons (`spatial_prop_hazard_chevron.gdshader`), closed on start, blocks player & grapple LOS, opens upward over `Tune.data.blast_shutter_open_time_s` with `SFX` hydraulic hiss on `Arena.unlock()` or `Events.arena_cleared` |
| Enemy spawn chute prop | `game/levels/props/spawn_chute.tscn` | `class_name SpawnChute` extending `Marker3D` (`spawn_chute.gd`); recessed alcove with `spawn(scene: PackedScene) -> Node3D` that plays a `Tune.data.spawn_chute_tell_s` (0.7 s) `SFX` hydraulic clang + dust puff + chute-flap tell (`arena_prop_sfx_synth.gd`) before adding the enemy at the chute and emitting `spawned(node)` |
| Arena controller, doors, wave & checkpoint data | `game/levels/arena/` | `arena.gd` (`class_name Arena`), `arena_door.tscn` / `.gd` (`ArenaDoor`), `arena_wave.gd` (`ArenaWave`), `arena_wave_spawn.gd` (`ArenaWaveSpawn`), `arena_checkpoint.gd` (`ArenaCheckpoint`), `arena_standin_enemy.tscn` / `.gd` (TODO: swap for `Damageable` when contract `damage` merges). Emits `Events.arena_started`, 1-based `Events.wave_started`, and `Events.arena_cleared` once; advances waves at `Tune.data.arena_wave_advance_ratio` (20%); saves `ArenaCheckpoint` and snapshots entry pickups on entry (`get_checkpoint()`, `checkpoint_saved`, auto-discovers child/sibling `Pickups`/`PickupSpots` or explicit `pickups_container_path`/`pickup_paths`). Listens to `Events.player_respawned` (`reset_arena()`, `arena_reset`) to remove living enemies and `&"enemy_projectile"` shots, restore doors and pickups to arena-entry state, and restart Wave 1 while leaving cleared/idle arenas untouched. |
| 3-wave arena demo & restart proof | `game/levels/test/arena_demo.tscn`, `arena_restart_proof.tscn` | Playable greybox arena with entrance/exit `ArenaDoor`s, 6 spawn markers, 3 `ArenaWave` `.tres` resources (`arena_demo_wave_1..3.tres`), moving placeholder capsules, Player + HUD; `arena_restart_proof.tscn` drives `m2_arena.tscn` through Wave 2 → death → `Events.player_respawned` for proof capture |
| M2 combat arena ("The Crane Yard") | `game/levels/m2/m2_arena.tscn` | ~40 × 40 m Outpost 1 greybox with 3 height tiers (`0 m`, `+3 m` walkable decks, `+6.5–7.0 m` grapple/satchel-only ledges), 6 chained `GrapplePoint`s, `15 m` containment walls, edge pickup spots, 3 `ArenaWave` `.tres` resources (`m2_arena_wave_1..3.tres`) with `jackal_claw_*` / `jackal_pouncer_*` spawn markers + `target_dummy` placeholders, and `README.md` flow doc |
| Level 1 Arena 1 ("The Dry Cistern") | `game/levels/level1/l1_a1_dry_cistern.tscn` | `28 × 24 m` Zone 1 (Abandoned Outskirts) sunken concrete basin, 1.5 tiers (`0 m` floor + four dual-ramp `+1.5 m` corner rim terraces), dry central channel + severed siphon conduit, 4 open-backed `2.2 m` spillway piers, one-way `3.5 m` survey drop-in, `14 m` containment walls (`12.5 m` above basin tier / `10.5 m` above survey rim), bright sunlit North archway, side sluice chutes, `PlayerSpawn`, entry/exit `ArenaDoor`s, 3 `health_small` + 2 `ammo_rifle_pickup` outer-rim spots, and 2 real `jackal_claw.tscn` `ArenaWave` `.tres` files (`l1_a1_wave_1..2.tres`); documented in `game/levels/level1/README.md` |
| Level 1 Arena 2 ("The Windmill Basin") | `game/levels/level1/l1_a2_windmill_basin.tscn` | 32 × 28 m Zone 1 octagonal greybox, 2 walkable tiers (`0 m` figure-8 sand dunes + `+2.4 m` flanking ridges), central wind-turbine pylon with slow rotating shadow-casting blades (`l1_a2_windmill_basin.gd`, zero collision/damage), `+3.5 m` one-way entry drop-in, `13 m` containment (`>= 10 m` above Tier 1), rim health/rifle pickups, 3 `JackalClaw` waves (`l1_a2_wave_1..3.tres`: `9 + 9` fill Rage to 100 by Wave 3; Wave 3 unlocks `NorthBreachShutter` `ArenaDoor` for a 7-Claw pack), and `game/levels/level1/README.md` |
| Level 1 connectors (C1A Sunlit Ridge & C1B Siphon Culvert) | `game/levels/level1/l1_c1a_sunlit_ridge.tscn`, `l1_c1b_siphon_culvert.tscn`, `README.md` | Zone 1 Abandoned Outskirts greybox connectors (`~157 m` / `~199 m`, `< 30 s` at `10.5 m/s`) exposing direct `Start` and `End` `Marker3D`s (facing `-Z`) + `PathWaypoints` for joining in `level_1.tscn`. Fog-exempt (`disable_fog = true`) dark maroon wreck silhouette, environmental storytelling (overturned fleeing buggy; severed black power trunk), static scrap crate, 3 m one-way cistern drop, skylight wreck reveal, and two unreachable L2/L3 revisit teasers (10 m disabled grapple ring alcove + cracked dust-leaking bulkhead). Pure light/sky-gap wayfinding with zero reserved colours |

## Planned structure
| Thing | Where |
|---|---|
| One folder per level; one scene per arena plus the level scene that joins them | `game/levels/<level>/` |
| Greybox first (CSG or simple meshes), art pass later replaces pieces | same |
| Arena trigger, door lock, wave hook-up | `game/levels/arena/` |

## Rules
- **References first** (NEFER's quality standard): before building, check `kb/references/` or research games that do this really well, write the breakdown, match its quality in our style, compare side by side (`kb/guides/references.md`). The PR's References section is checked.
- **The level standard: meaningful and well-designed** (NEFER; binding, full text in `design/VISION.md` → Standards). Every level PR answers it in its Notes: one line each for what the space teaches/tests, what it says about the world, how it points to the wreck, its routes, and how navigation reads. Missing any point → sent back with the reason tag `standard`. An arena that could be swapped into another level unnoticed fails it.
- Only change `game/levels/**` (and `game/puzzles/**` if a level ever needs one).
- **Greybox before art.** A layout is playtested as greybox before the art lane dresses it.
- Arenas are built for movement: verticality for the grapple, space for satchel jumps, cover that doesn't let the player turtle (pillar 2: never stand still).
- Every arena has: navmesh baked, grapple points reachable, spawn points out of the player's sight line, pickups at the edges (DESIGN → Mechanics).
- Lighting follows the art bible for the zone; exposure lives in `game/core/` (not per level).
- Proof: reference shots from `swarm/shots.json` for the arena, plus a top-down layout shot.

## Contracts this lane uses (to be defined by the orchestrator)
- `grapple-point` (with systems), `spawn-point` and `navmesh` (with enemies), `event-bus` (arena started/cleared).

## Gotchas
- `game/tools/shots/task-<n>.json` is allowed by the PR guard (keep it in the PR so the orchestrator can re-run your exact proof capture; outputs PNGs to git-ignored `game/proof_out/`); any other file in `game/tools/` is still lane core.
- CSG collision appears after the scene is in the tree: tests wait a few `physics_frame`s before raycasting.
- Props with per-instance visual state (`GrapplePoint` highlight/disabled) should duplicate mutable materials in `_ready()` and assign `material_override`, not just set `resource_local_to_scene`, so runtime toggling never leaks across sibling instances.
- View-offset billboards (`skip_vertex_transform` signifier rings that sit in front of a 3D prop without disabling depth test) must shift along the camera ray and scale proportionally (`shrink = (dist - offset) / dist; VERTEX = view_center * shrink + vec3(VERTEX.xy * scale_xy * shrink, 0.0)`), not just add `+offset` to `view_center.z` — adding `+offset` to `z` alone causes off-axis parallax drift toward screen edges.
- Sliding `ArenaDoor` uses `AnimatableBody3D` with `sync_to_physics = false` and `Tween.TWEEN_PROCESS_PHYSICS` so physics raycasts match the slab's position deterministically in headless tests.
- Open-sky arenas with Tier-2 ledges (`+6.5 m`) need perimeter walls `>= 15 m` tall so an `~8 m` satchel blast-jump launched from an upper perch cannot escape a locked encounter.
- `target_dummy.tscn` carries a `Damageable` child whose `max_health` is set to `INF` in `_ready()` (so it never dies on its own); when bridging it as a wave placeholder before real enemies land, detect it via `"damage_taken" in node` plus non-finite `Damageable.max_health` (not `not has_node("Damageable")`), and bridge `Events.hit_landed` once `damage_taken + damage >= Tune.data.arena_standin_enemy_health` into deferred `Events.enemy_killed` + `queue_free()`.
- Restoring collected `Area3D` pickups synchronously inside `Events.player_respawned` (the same tick `Player/Health` teleports the player back to the entry checkpoint) can overlap the player's stale pre-respawn physics broadphase AABB if they died on top of that pickup spot; set `monitoring = false` before `add_child()` and re-enable it on the next `SceneTree.physics_frame` (`CONNECT_ONE_SHOT`), and store pickup instance IDs (`instance_from_id`) rather than typed `Node` references that dangle once `queue_free()`d.
