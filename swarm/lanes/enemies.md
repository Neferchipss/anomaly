# Lane: Enemies

## What this lane is
Enemy scenes, their AI and attacks, weakpoints, and spawning waves in arenas. The roster is decided by council D-001 (`design/decisions/D-001-enemy-roster/`); build only what's decided.

## Read first
- `design/DESIGN.md` → Enemies (after D-001), Mechanics (parry, weakpoints)
- `kb/guides/godot-rules.md`, `kb/guides/headless-tests.md`
- Art for enemies comes from `lane:art` as `.glb` in `game/art/enemies/`; this lane wires it in.

## What exists
| Thing | Where | Notes |
|---|---|---|
| _(nothing yet)_ | | Existing sculpts: Jackal Claw (fodder) and the centaur Brute, in `design/refs/concept/` and with the art lane |

## Planned structure
| Thing | Where |
|---|---|
| Shared enemy base: health, weakpoint areas, stagger, death, drops | `game/enemies/base/` |
| One folder per enemy type: scene, AI script, attacks | `game/enemies/<name>/` |
| Wave spawner, spawn points, arena wave definitions (resources) | `game/spawning/` |

Once two enemies exist, the third should reuse the base: if it doesn't fit, say so in the PR (a retro will turn it into an **enemy kit**, swarm/GROWTH.md 3).

## Rules
- **References first** (NEFER's quality standard): before building, check `kb/references/` or research games that do this really well, write the breakdown, match its quality in our style, compare side by side (`kb/guides/references.md`). The PR's References section is checked.
- Only change `game/enemies/**`, `game/spawning/**`.
- **Every attack has a tell** the player can see and hear before it lands, and says whether it's parryable (DESIGN → Mechanics). An attack without a tell is a bug.
- **Weakpoints are marked visibly** and register through the `weakpoint` contract (Rage depends on it).
- Numbers (health, damage, timings) come from the tuning resource.
- Navigation: NavigationAgent3D on the level's navmesh (`lane:levels`); never hand-placed paths.
- Proof: a clip of the enemy doing each attack, with its tell, against the test arena.

## Contracts this lane uses (to be defined by the orchestrator)
- `damage`, `weakpoint` (with systems), `event-bus` and `tuning` (core), `spawn-point` and `navmesh` (with levels).

## Gotchas
- The camera sees only 34° above a level aim (68° vertical FOV). A flyer that must be on screen to attack needs horizontal distance ≥ 1.8 × (altitude − 1.7 m); see `kb/references/scrap-kite.md`.
