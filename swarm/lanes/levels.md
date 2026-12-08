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
| Grey test arena (not a game level) | `game/levels/test/test_arena.tscn` | 40 x 40 m; `PlayerSpawn` (feet, faces -Z); `TargetSpots/Target1..6` (the spot a target stands on); platforms 2/4/6 m; no navmesh or grapple points yet |
| Arena controller, doors, wave & checkpoint data | `game/levels/arena/` | `arena.gd` (`class_name Arena`), `arena_door.tscn` / `.gd` (`ArenaDoor`), `arena_wave.gd` (`ArenaWave`), `arena_wave_spawn.gd` (`ArenaWaveSpawn`), `arena_checkpoint.gd` (`ArenaCheckpoint`), `arena_standin_enemy.tscn` / `.gd` (TODO: swap for `Damageable` when contract `damage` merges). Emits `Events.arena_started`, 1-based `Events.wave_started`, and `Events.arena_cleared` once; advances waves at `Tune.data.arena_wave_advance_ratio` (20%); saves `ArenaCheckpoint` on entry (`get_checkpoint()`, `checkpoint_saved`). |
| 3-wave arena demo | `game/levels/test/arena_demo.tscn` | Playable greybox arena with entrance/exit `ArenaDoor`s, 6 spawn markers, 3 `ArenaWave` `.tres` resources (`arena_demo_wave_1..3.tres`), moving placeholder capsules, Player + HUD |
| M2 combat arena ("The Crane Yard") | `game/levels/m2/m2_arena.tscn` | ~40 × 40 m Outpost 1 greybox with 3 height tiers (`0 m`, `+3 m` walkable decks, `+6.5–7.0 m` grapple/satchel-only ledges), 6 chained `GrapplePoint`s, `15 m` containment walls, edge pickup spots, 3 `ArenaWave` `.tres` resources (`m2_arena_wave_1..3.tres`) with `jackal_claw_*` / `jackal_pouncer_*` spawn markers + `target_dummy` placeholders, and `README.md` flow doc |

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
- `game/tools/shots/task-<n>.json` is allowed by the PR guard (keep it in the PR so the orchestrator can re-run your exact proof capture); any other file in `game/tools/` is still lane core.
- CSG collision appears after the scene is in the tree: tests wait a few `physics_frame`s before raycasting.
- Props with per-instance visual state (`GrapplePoint` highlight/disabled) should duplicate mutable materials in `_ready()` and assign `material_override`, not just set `resource_local_to_scene`, so runtime toggling never leaks across sibling instances.
- View-offset billboards (`skip_vertex_transform` signifier rings that sit in front of a 3D prop without disabling depth test) must shift along the camera ray and scale proportionally (`shrink = (dist - offset) / dist; VERTEX = view_center * shrink + vec3(VERTEX.xy * scale_xy * shrink, 0.0)`), not just add `+offset` to `view_center.z` — adding `+offset` to `z` alone causes off-axis parallax drift toward screen edges.
- CSG collision appears after the scene is in the tree: tests wait a few `physics_frame`s before raycasting.
- Sliding `ArenaDoor` uses `AnimatableBody3D` with `sync_to_physics = false` and `Tween.TWEEN_PROCESS_PHYSICS` so physics raycasts match the slab's position deterministically in headless tests.
- Proof capture specs live at `game/tools/shots/task-<n>.json` (allowed by the PR guard) and output PNGs to git-ignored `game/proof_out/`.
- Open-sky arenas with Tier-2 ledges (`+6.5 m`) need perimeter walls `>= 15 m` tall so an `~8 m` satchel blast-jump launched from an upper perch cannot escape a locked encounter.
- `target_dummy.tscn` never dies on its own; when wiring it as a temporary wave placeholder before real enemies land, bridge `Events.hit_landed` once `damage_taken + damage >= Tune.data.arena_standin_enemy_health` into deferred `Events.enemy_killed` + `queue_free()` (auto-inert once real enemies have `Damageable` or `died`).
