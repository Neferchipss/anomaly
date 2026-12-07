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
| Melee attack-token pool (`MeleeTokenPool`) | `game/enemies/base/melee_token_pool.gd` | Global cap (`Tune.data.enemy_max_melee_attackers = 2`) per D-001 shared rules; prunes freed nodes automatically |
| Weakpoint hitbox (`WeakpointHitbox`) | `game/enemies/base/weakpoint_hitbox.gd` | `StaticBody3D` on layer 3 (bit 4), mask 0; exposes `apply_damage()` and `hit()` forwarding `is_weakpoint = true` to owning enemy |
| Jackal Claw (fodder A, Level 1) | `game/enemies/jackal_claw/jackal_claw.tscn` + `jackal_claw.gd` + `jackal_claw_visual.gd` | 60 HP, 8.2 m/s half-ring pack rusher, amber `#ffb21f` mask weakpoint (×2.5), parryable 2-swipe combo with 0.5 s cyan `#36f0ff` tell (`is_parryable()` / `try_parry()` + signals). Placeholder silhouette lives under `VisualRoot` for clean `lane:art` `.glb` swap |
| Jackal Claw proof scene | `game/enemies/jackal_claw/proof/jackal_claw_proof.tscn` | Live 5-Claw half-ring rush + 10 m eye-height readability showcase (idle, swipe 1 tell, swipe 2 tell) |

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
- **Weakpoint hitboxes & hitscan rays:** put enemy weakpoint `StaticBody3D` hitboxes on `collision_layer = 4` (layer 3), `collision_mask = 0` so `CharacterBody3D` movement never bumps its own weakpoint while default hitscan rays (`collision_mask = all`, `collide_with_bodies = true`) strike the weakpoint before the body capsule.
- **NavigationAgent3D fallback in bare arenas/tests:** check `NavigationServer3D.map_get_regions(nav_map).is_empty()` before using `NavigationAgent3D.get_next_path_position()` so enemies follow baked level navmeshes when present and fall back cleanly to direct steering in unbaked test arenas or headless tests.
- **GDScript test closures:** lambdas capture primitive locals (`float`, `int`) by value; store mutable test timers/counters in a typed `Array` (e.g., `var sim_clock: Array[float] = [0.0]`) when reading them inside signal callbacks.
- **Amber weakpoint glow under linear tonemapping:** emission > `~0.6` on `#ffb21f` clips the green channel toward yellow in default test environments; keep albedo `#ffb21f` with deeper orange emission `#ff7b00` at `~0.55` so masks read as true hot amber at 10 m.
