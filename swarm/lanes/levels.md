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
| _(nothing yet)_ | | First: a greybox test arena for milestone 1 |

## Planned structure
| Thing | Where |
|---|---|
| One folder per level; one scene per arena plus the level scene that joins them | `game/levels/<level>/` |
| Greybox first (CSG or simple meshes), art pass later replaces pieces | same |
| Arena trigger, door lock, wave hook-up | `game/levels/common/` |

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
- _(add what you learn here, in the same PR)_
