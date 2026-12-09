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
| Shared enemy base (`EnemyBase`, `EnemyDamageable`, `EnemyWeakpoint`, `EnemyWeakpointHurtbox`) | `game/enemies/base/enemy_base.gd`, `enemy_damageable.gd`, `enemy_weakpoint.gd`, `enemy_weakpoint_hurtbox.gd` | `EnemyBase` extends `CharacterBody3D`; takes all damage through contract `damage` (`EnemyDamageable` direct child + `Hurtbox` / `EnemyWeakpointHurtbox` children; `apply_damage` forwards to `Damageable` for blasts/melee without emitting `hit_landed`). `EnemyDamageable` routes stagger weakpoint multipliers, `body_damage_scale`, and subclass overrides (`_override_damage_for`, `_should_defer_death_on_hit`, `force_kill`) through one path. `EnemyWeakpoint` stays a concrete `Area3D` (so `EnemyWeakpoint.new()` works) with amber `#ffb21f` glow/flash, stagger pulse, and breakable threshold while hosting an internal `EnemyWeakpointHurtbox` (`extends Hurtbox`) for hitscan rays; `StaticBody3D` weakpoints like `JackalClaw/MaskHitbox` attach `EnemyWeakpointHurtbox` directly |
| Attack token pool (`AttackTokenPool`) | `game/enemies/base/attack_token_pool.gd` | Enforces D-001 caps (`enemy_attack_tokens_melee = 2`, `enemy_attack_tokens_ranged = 1`), off-screen frustum blocking, and auto-release on stagger/death/exit/timeout; discovered via group `&"enemy_attack_token_pool"`. Shared by `JackalClaw`, `JackalPouncer`, and all `EnemyBase` enemies |
| Shared cyan parry tell (`ParryTell`) | `game/enemies/base/parry_tell.gd` (+ `parry_tell_overlay.gdshader`, `parry_glint.gdshader`) | Dual-layer electric cyan `#36f0ff` limb `material_overlay` + `#141012`-inked comic starburst glint; reusable on enemy attack limbs and parryable projectiles |
| Positional enemy presence loops (`EnemyAudioSynth`, `EnemyPresenceAudio`, `EnemyAudioLoopPool`) | `game/enemies/base/enemy_audio_synth.gd`, `enemy_presence_audio.gd`, `enemy_audio_loop_pool.gd`, `proof/enemy_audio_proof.tscn` | Synthesized seamless mono `LOOP_FORWARD` 3D cues on bus `SFX` (`jackal_claw` low-mid pant/skitter vs `jackal_pouncer` high-mid bottle hiss/resonance), auto-started on spawn, stopped immediately in `EnemyBase._die()`, and voice-capped by `Tune.data.enemy_audio_max_loops` (default 3) with type-diversity priority and distance hysteresis |
| Enemy base 4-state proof scene | `game/enemies/base/proof/enemy_base_proof.tscn` | Showcases Idle, Amber Weakpoint Hit, Electric Cyan Parry Tell, and Stagger states against Zone 1 palette |
| Jackal Claw (fodder A, Level 1) | `game/enemies/jackal_claw/jackal_claw.tscn` + `jackal_claw.gd` + `jackal_claw_visual.gd` | Extends `EnemyBase`. 60 HP (`EnemyDamageable`), `BodyHurtbox` (`Hurtbox`) + amber `#ffb21f` `MaskHitbox` (`EnemyWeakpointHurtbox`, ×2.5), 8.2 m/s half-ring pack rusher, shared `AttackTokenPool` (cap 2 melee), parryable 2-swipe combo using shared cyan `#36f0ff` `ParryTell` (`is_parryable()` / `try_parry()` + signals). Placeholder silhouette lives under `VisualRoot` for clean `lane:art` `.glb` swap |
| Jackal Claw proof scenes | `game/enemies/jackal_claw/proof/jackal_claw_proof.tscn`, `claw_weakpoint_proof.tscn` | Pack half-ring + 10 m readability showcase (`jackal_claw_proof.tscn`) and real Player Multi-F pistol weakpoint-hit proof (`claw_weakpoint_proof.tscn`) |
| Jackal Pouncer (fodder B, Level 2) | `game/enemies/jackal_pouncer/` (scene, AI, visual, burst, whistle, `proof/`) | Extends `EnemyBase` (`EnemyDamageable` + `BodyHurtbox` + `BottleL`/`BottleR` `EnemyWeakpoint`s + shared `AttackTokenPool`); visual extends `JackalClawVisual`. Orbit 8–12 m, 0.7 s crouch tell, parryable leap via `ParryableAttack` contract (#148, plus `parryable` / `try_parry()`), volatile bottle burst in crouch/air → corkscrew + deferred `force_kill()` blast that hurts enemies only |
| Brute, part 1 (heavy anchor, Level 3) | `game/enemies/brute/` (`brute.tscn`, `brute.gd`, `brute_visual.gd` greybox centaur, `brute_whine.gd` synth, `brute_wave.tres`, `proof/`) | Extends `EnemyBase`. 1200 HP + gatling numbers in `Tune.data.brute_*`. Walks in/out to hold 8–20 m; gatling = ranged token (never off-screen) → ~1 s white-hot spin-up (glow + rising whine, never cyan, `is_parryable()` always false) → 70° sweep of tracer ticks. `DrumHitbox` (`EnemyWeakpointHurtbox`, ×2.5, `break_health` from tuning = 400): on `weakpoint_broken` the gatling is aborted for good, token released, visual swaps to a stump that stays ×2.5, and `Brute.drum_broken` emits (part 2 hooks the Charge there). Rear tank is a placeholder mesh only |
| Deprecated files (unreferenced; pending removal task) | `game/enemies/base/melee_token_pool.gd`, `weakpoint_hitbox.gd` | Replaced by `AttackTokenPool` and `EnemyWeakpointHurtbox`; nothing references either file |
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
- The camera sees only 34° above a level aim (68° vertical FOV). A flyer that must be on screen to attack needs horizontal distance ≥ 1.8 × (altitude − 1.7 m); see `kb/references/scrap-kite.md`.
- **Weakpoint hitboxes & hitscan rays:** put enemy weakpoint `StaticBody3D` hitboxes on `collision_layer = 4` (layer 3), `collision_mask = 0` so `CharacterBody3D` movement never bumps its own weakpoint while default hitscan rays (`collision_mask = all`, `collide_with_bodies = true`) strike the weakpoint before the body capsule.
- **NavigationAgent3D fallback in bare arenas/tests:** check `NavigationServer3D.map_get_regions(nav_map).is_empty()` before using `NavigationAgent3D.get_next_path_position()` so enemies follow baked level navmeshes when present and fall back cleanly to direct steering in unbaked test arenas or headless tests.
- **GDScript test closures:** lambdas capture primitive locals (`float`, `int`) by value; store mutable test timers/counters in a typed `Array` (e.g., `var sim_clock: Array[float] = [0.0]`) when reading them inside signal callbacks.
- **Amber weakpoint glow under linear tonemapping:** emission > `~0.6` on `#ffb21f` clips the green channel toward yellow in default test environments; keep albedo `#ffb21f` with deeper orange emission `#ff7b00` at `~0.55` so masks read as true hot amber at 10 m.
- **`EnemyBase.apply_damage` is for damage with no shot behind it** (blasts, melee): it forwards to `Damageable` and emits no `hit_landed`. Don't override it. Shots must pass the movement capsule, so `MultiF._passes_through()` has to skip bodies in group `enemy` that have Hurtboxes, even though they have `apply_damage`. Keep all health on the direct child `EnemyDamageable`, attach `Hurtbox` children for every shootable body part (`BodyHurtbox`) and `EnemyWeakpoint` children for every weakpoint, and let shooters emit `Events.hit_landed` once while `Damageable` emits `Events.enemy_killed` once.
- **Concrete `EnemyWeakpoint` (`Area3D`) + `EnemyWeakpointHurtbox` (`Hurtbox` / `CollisionObject3D`) (Godot 4.6):** because `Hurtbox` extends abstract `CollisionObject3D`, never make a `.new()`-constructible script extend `Hurtbox` directly (breaks callers like `test_rage.gd` doing `EnemyWeakpoint.new()`). Keep `EnemyWeakpoint` extending concrete `Area3D` and hosting an internal `EnemyWeakpointHurtbox` (`extends Hurtbox`) child for hitscan queries, while `StaticBody3D` weakpoint hitboxes attach `EnemyWeakpointHurtbox` directly. Inside `Hurtbox` subclasses, upcast through `var obj: Object = self` before `obj is Area3D` / `obj as Area3D` because `Area3D` and `Hurtbox` are sibling subclasses of `CollisionObject3D`.
- **Weakpoint hit-stop in headless tests:** hitting an `EnemyWeakpoint` (`Hurtbox`) lowers `Engine.time_scale` for `Tune.data.weakpoint_hitstop_s` (0.04 s real time); any test that hits a weakpoint before ticking timers/stagger/cleanup must await a real-time timer (`create_timer(s, true, false, true)`).
- **Every `EnemyBase` enemy with weakpoints needs a `BodyHurtbox`:** because `EnemyWeakpoint` registers an internal `Hurtbox` (setting `damageable.has_hurtboxes = true`), `MultiF._passes_through()` skips the enemy's root `CharacterBody3D` movement capsule — always include a non-weakpoint `BodyHurtbox` (`Area3D` with `Hurtbox` script, `is_weakpoint = false`) matching the body capsule so body shots register instead of passing through.
- **Deferred death / custom lethal hooks (`EnemyDamageable`):** never override `EnemyBase.apply_damage()` for special shot reactions (shots go through `Hurtbox` -> `EnemyDamageable.apply_damage()`, bypassing `EnemyBase.apply_damage()`). Instead override `_override_damage_for()`, `_should_defer_death_on_hit()`, and `_on_damaged()`, then complete death via `damageable.call(&"force_kill", source, by_weakpoint)` (see `JackalPouncer` corkscrew).
- **Visual subclass member shadowing (Godot 4.6):** `JackalPouncerVisual` extends `JackalClawVisual`; never re-declare a member variable (like `_body_meshes`) in a subclass if the parent defines it, or Godot fails to compile the subclass script silently leaving `@onready` casts `null`.
- **Off-screen attack checks in headless tests:** `VisibleOnScreenNotifier3D.is_on_screen()` never updates under `--headless` (dummy renderer skips frustum culling). Use `Camera3D.is_position_behind()` + `Camera3D.is_position_in_frustum()` (as in `AttackTokenPool.is_attacker_on_screen`) so off-screen blocking works identically in gameplay and headless tests.
- **Weakpoint amber emission balance:** Keep idle `EnemyWeakpoint.base_emission` around `0.65` (not `1.6+`) so `#ffb21f` stays rich hot amber in idle and leaves clear HDR headroom for hit flashes (`3.8`) and stagger pulsing (`2.1`).
- **Parry tell overlays:** Always apply cyan `#36f0ff` tells via `GeometryInstance3D.material_overlay` (`ParryTell`) rather than mutating base materials or `next_pass`, and cancel active tells immediately inside `apply_stagger()` and death cleanup.
- **`ParryableAttack` + `try_parry()` double-grace trap:** When an enemy uses `ParryableAttack.strike(player)` AND also exposes `is_parryable()`/`try_parry()`, gate `is_parryable()` on `attack.is_live()` — `ParryableAttack.land()` calls `disarm()` before `player.apply_damage()`, preventing `Player/Abilities/Parry.intercept()` from holding an unparried strike a second time.
