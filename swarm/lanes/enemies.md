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
| Shared enemy base (`EnemyBase`, `EnemyWeakpoint`) | `game/enemies/base/enemy_base.gd`, `enemy_weakpoint.gd` | Extends `CharacterBody3D` / `Area3D`. Wires health, amber `#ffb21f` weakpoints + hit flash, `Events.hit_landed` / `Events.enemy_killed`, stagger (`apply_stagger(duration_s, extra_wp_mult)`), `Events.explosion` knockback, death cleanup, and optional `Damageable` child bridge |
| Attack token pool (`AttackTokenPool`) | `game/enemies/base/attack_token_pool.gd` | Enforces D-001 caps (`enemy_attack_tokens_melee = 2`, `enemy_attack_tokens_ranged = 1`), off-screen frustum blocking, and auto-release on stagger/death/exit/timeout; discovered via group `&"enemy_attack_token_pool"` |
| Shared cyan parry tell (`ParryTell`) | `game/enemies/base/parry_tell.gd` (+ `parry_tell_overlay.gdshader`, `parry_glint.gdshader`) | Dual-layer electric cyan `#36f0ff` limb `material_overlay` + `#141012`-inked comic starburst glint; reusable on enemy attack limbs and parryable projectiles |
| Enemy base 4-state proof scene | `game/enemies/base/proof/enemy_base_proof.tscn` | Showcases Idle, Amber Weakpoint Hit, Electric Cyan Parry Tell, and Stagger states against Zone 1 palette |
| Existing concept sculpts | `design/refs/concept/` | Jackal Claw (fodder) and the centaur Brute, with the art lane |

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
- **The real gun can't hit `EnemyWeakpoint` yet:** `multi_f.gd` on `main` raycasts with `collide_with_areas = false` and never passes `is_weakpoint`, so every in-game shot on an `EnemyBase` is a body hit; the base tests call `EnemyWeakpoint.hit()` directly. Needs a follow-up once the `damage` contract (#68) merges. #68's gun also stops on any body that has `apply_damage` (which `EnemyBase` does), so weakpoints inside the capsule stay unreachable until the base moves to `Damageable` + `Hurtbox`.
- **Off-screen attack checks in headless tests:** `VisibleOnScreenNotifier3D.is_on_screen()` never updates under `--headless` (dummy renderer skips frustum culling). Use `Camera3D.is_position_behind()` + `Camera3D.is_position_in_frustum()` (as in `AttackTokenPool.is_attacker_on_screen`) so off-screen blocking works identically in gameplay and headless tests.
- **Weakpoint amber emission balance:** Keep idle `EnemyWeakpoint.base_emission` around `0.65` (not `1.6+`) so `#ffb21f` stays rich hot amber in idle and leaves clear HDR headroom for hit flashes (`3.8`) and stagger pulsing (`2.1`).
- **Parry tell overlays:** Always apply cyan `#36f0ff` tells via `GeometryInstance3D.material_overlay` (`ParryTell`) rather than mutating base materials or `next_pass`, and cancel active tells immediately inside `apply_stagger()` and death cleanup.
