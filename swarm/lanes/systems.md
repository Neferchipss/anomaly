# Lane: Player and weapons

## What this lane is
Everything the player is and holds: the first-person controller and camera, health, the Multi-F Gun and its three modes, parry/melee, Rage, the grapple, the satchel charge, and pickups. The core of how the game feels.

## Read first
- `design/DESIGN.md` → Signature mechanic, Controls, Mechanics, Weapons and tools (decided by council D-002; until then the orchestrator draft)
- `kb/guides/godot-rules.md`, `kb/guides/headless-tests.md`

## What exists
| Thing | Where | Notes |
|---|---|---|
| Player: run, jump, air control, launches, momentum, mouse look | `game/player/player.tscn` + `player.gd` (`Player`) | Origin at the feet. Yaw on the body, pitch on `%Camera`. `look(Vector2 degrees)` turns it. Contract `player-motion`: `launch(velocity)` sets velocity and leaves the floor; `motion_locked` pauses WASD/gravity/`move_and_slide()` (look still works); `Player/Abilities` holds ability nodes. |
| Controller: right-stick look, aim assist, vibration | `game/player/look/` (`Player/Look`, children `AimAssist`, `Vibration`) | `Look.using_gamepad` is the last device used. Numbers are `Tune.data.look_*`, `aim_assist_*`, `vibration_*`, read live (an options screen just writes them). Aim assist sees any collider with `is_weakpoint` + `hit()`. Overlay demo: `look/dev/aim_demo.tscn` |
| Playable demo with a 1.6 m step | `game/player/dev/step_demo.tscn` | `-- --autoplay` drives it for clips |
| Launch pad momentum demo | `game/player/dev/launch_demo.tscn` | Walk onto the pad to launch across `test_arena`; used by `game/tools/shots/task-98.json` |
| Multi-F Gun: pistol, rifle, volley (hitscan, pellets, ammo, reload, mode switching) | `game/weapons/multi_f/` | Child of `Player/Camera`. A mode is a `.tres` (id + automatic); numbers are `Tune.data.<id>_*` (optional `_pellets`, default 1). Input actions (`mode_next`/`mode_prev`/`mode_pistol`/`mode_rifle`/`mode_volley`) and `switch_mode`/`cycle_mode` apply `mode_switch_s` (0.35 s) delay and cancel reloads; `set_mode(id)` equips immediately (tests/reset); `add_reserve(mode, amount) -> bool` refills reserve without wasting at max or infinite. Optional `<id>_falloff_start_m` / `_end_m` / `_min` scale damage by range (none = no falloff; Rage shots ignore falloff). Each mode has its own fire cooldown; a put-away mode refills from reserve after `stowed_reload_s` and emits `ammo_changed` for itself, so listeners must check `mode`. `dev/falloff_demo.tscn` logs damage by distance. |
| Damage: `Damageable` + `Hurtbox` (contract `damage`) | `game/combat/` | Any enemy or prop. Multi-F hits Hurtboxes, plain `apply_damage` targets and bare Damageables |
| Dev target and shooting range | `game/weapons/dev/target_dummy.tscn`, `range_demo.tscn` | Dummy records `damage_taken`, `hit_count`, has an amber head weakpoint; the range takes `-- --autoplay` |
| Health, death, restart | `game/player/player_health.gd` (child `Player/Health`) | `Player.apply_damage()` forwards to it; `heal()` returns false at full. The checkpoint (place, health, ammo) is saved at spawn and on `Events.arena_started`. Contract `restart`: with a node in group `death_screen` it waits for `Events.restart_requested` instead of fading and counting down; `Events.player_respawned` follows every respawn |
| Pickups (health, rifle ammo, volley shells, satchel) & dev demos | `game/pickups/` (`pickup.gd`, `health_small/large.tscn`, `ammo_rifle_pickup.tscn`, `ammo_volley_pickup.tscn`, `satchel_pickup.tscn`), `game/pickups/dev/pickups_demo.tscn`, `game/player/dev/health_demo.tscn` | Shared `Pickup` base handles bob/spin, dead-player guard, and `Events.pickup_collected(kind, amount)`. Amounts live in `Tune.data`. `SatchelPickup` delegates to `Player/Abilities/Satchel` (`add_satchels`/`add_satchel`) when present. |
| Parry / melee | `game/player/abilities/parry.gd` (`Player/Abilities/Parry`) | RMB / RB. Window, late grace, front arc, melee fallback; numbers are `Tune.data.parry_*`, `melee_*` |
| Parryable attacks | `game/combat/parryable_attack.gd`, `parryable_projectile.gd` | Contract `parryable`: attackers `arm()` with the cyan tell and call `strike(player)` instead of `apply_damage` (the Jackal Claw uses the bridge `Parry.intercept`: `is_parryable()` + `try_parry()`). Dev attackers and demo (`-- --autoplay`) in `game/combat/dev/` |
| Health pickups, dev hazard | `game/pickups/health_*.tscn`, `game/player/dev/health_demo.tscn` | Demo takes `-- --autoplay` |
| Weakpoint-kill health drops | `game/pickups/health_drops.gd` (`Player/HealthDrops`) | Listens to `enemy_killed`; `Tune.data.health_drop_*`. Drops are its children (world space) and are cleared on player death. Demo: `game/player/dev/health_drop_demo.tscn` |
| Rage meter and Rage shot (D-002) | `game/player/rage.gd` (child `Player/Rage`), shot shapes in `multi_f.gd`; demos `game/player/dev/rage_demo.tscn`, `game/weapons/dev/rage_shapes_demo.tscn` | Fills from weakpoint `hit_landed` damage; parry calls `register_parry()` (don't also connect `parry_succeeded`); `rage` activates at 100. First shot per Rage ignores falloff, staggers hit enemies (`rage_shot_stagger_s`), costs no ammo, and takes the held mode's shape: pistol pierces up to `rage_pistol_pierce_count` (3) enemies for 200 each (500 weakpoint), rifle fires `rage_rifle_burst_rounds` (10) × 20 tracking rounds over `rage_rifle_burst_duration_s` (0.3 s), volley fires `rage_volley_pellets` (16) × 12.5 in a wider `rage_volley_spread_deg` (11°) cone. The meter lives on the player node (carries between arenas, 0 on a new level); `Player/Health` checkpoints it with `snapshot()`/`restore()`; active Rage ends on death. HUD proof: `dev/rage_hud_demo.tscn`. |
| Rage dash and Rage Burst (D-002) | `game/player/abilities/rage_dash.gd`, `rage_burst.gd`; demo `game/player/dev/rage_abilities_demo.tscn` | `dash` while Rage is active (flat, move direction or facing); `rage` again bursts once per activation. `RageDash.started` fires before it takes `motion_locked` (a grapple lets go on it); `RageDash.rearm()` clears the cooldown. The Burst damages everything in range, staggers what has `apply_stagger`, knocks back via `Events.explosion` (source = the player), destroys enemy projectiles in range, and emits `Events.rage_burst(position, radius)` |
| Area damage targets | `game/combat/damage_targets.gd` | `DamageTargets.of(collider)`: the node to hurt for a collider, used by melee and the Burst |
| Grapple (Sekiro-style, D-002) | `game/player/abilities/grapple.gd` (`Player/Abilities/Grapple`), demo `game/player/dev/grapple_demo.tscn` | E / LB. Scans group `grapple_point` within `grapple_range_m` (25 m) and aim cone (12° KB / 18° gamepad) with LOS, updates `set_highlighted()` every tick, and emits `grapple_target_changed` / `grapple_started` / `grapple_ended`. Pulls along a collision-checked arc under `motion_locked`, exits via `launch()` with arrival velocity × `grapple_exit_speed_scale` (0.8) + arrival hop, supports `jump` early-release, re-arms `Abilities/RageDash`, and locks the same point for `grapple_same_point_cooldown_s` (2 s; global `grapple_cooldown_s` defaults to 0 s per D-002). Demo takes `-- --autoplay`. |

## Planned structure
| Thing | Where |
|---|---|
| Player scene: CharacterBody3D, camera, input | `game/player/player.tscn` |
| Health component (reused by enemies through the contract) | `game/player/health.gd` |
| Multi-F Gun: one scene, three mode resources (pistol, assault rifle, volley gun), transform animation | `game/weapons/multi_f/` |
| Parry/melee, Rage, dash | `game/player/abilities/` |
| Grapple (to grapple points only) and satchel charge | `game/player/abilities/` |
| Pickups: health, ammo per mode, satchels | `game/pickups/` |
| Skill tree effects: each node changes tuning values or adds an ability flag (D-005) | `game/player/skills/` |

## Rules
- Only change `game/player/**`, `game/weapons/**`, `game/pickups/**`, `game/combat/**` (plus `game/core/tuning.gd`/`.tres` when adding tuning fields).
- Balance targets live in `design/BALANCE.md`; a number change that breaks one fails the balance math tests.
- **Every number comes from the tuning resource** (`lane:core`), never a literal in code: that's how balance changes without code changes.
- Controller support is part of done for every input feature from milestone 3: aim assist (controllers only, adjustable), grapple snap-targeting, look curves (DESIGN → Controls).
- Hits go through the `damage` contract; weakpoint hits through the `weakpoint` contract. Never call enemy code directly.
- Feel matters more than anything here: each task's proof for a feel change is a short clip (GIF), not a still.
- Tests: what a machine can check (damage numbers, cooldowns, ammo per mode, Rage gain rules) gets a headless test. Feel goes to the milestone playtest.

## Contracts this lane uses (to be defined by the orchestrator)
- `event-bus`, `tuning`, `input-actions` (core); `player-motion` (systems); `damage`, `weakpoint` (shared with enemies); `grapple-point` (with levels).

## Gotchas
- Tests on real physics ticks: `physics_frame` fires **before** nodes process, so also await `process_frame` to see that tick's result (`test_rage_abilities.gd` `_tick`).
- Scripted input: `Input.action_release()` then `action_press()` in the same tick delays `is_action_just_pressed` until the script stops doing it. Press once, release when done.
- Test worlds have no floor: an `EnemyBase` falls unless its physics is switched off.
- `--import` leaves untracked `*.uid` and `icon.svg.import` files across other lanes, and `agent-tools.mjs checkpoint` commits everything: delete them first or the PR guard fails.
- Shots pass through the collision body of anything whose Damageable has Hurtboxes when it is in group `enemy` (even if the body also defines `apply_damage`) or lacks `apply_damage`; a plain target with `apply_damage` and Hurtboxes (like `TargetDummy`, not in group `enemy`) still takes hits on its own body. Such an enemy needs a Hurtbox for **every** shootable part, not just the weakpoint.
- Weakpoint hits lower `Engine.time_scale` for `weakpoint_hitstop_s`. A test that hits one must wait it out on a real-time timer (`create_timer(s, true, false, true)`).
- In tests, set a body's position **before** `add_child`: added at the origin and moved afterwards, it carries the player standing there along with it (about 1 m; this applies to dev scenes too).
- New `Tune.data` fields: add them to `game/core/tuning.gd` and `tuning.tres` in your own PR and say so there (contract `tuning`). Renaming or removing one is a `lane:core` task.
- In a fresh checkout or after switching branches, `.godot/global_script_class_cache.cfg` may lack newly added `class_name`s until `--import` runs; alias cross-script references (`Damageable`, `Hurtbox`) via `const Foo := preload(...)` so headless tests pass without a prebuilt class cache.
- Jump apex: plain `velocity.y -= g * delta` before `move_and_slide()` undershoots 1.6 m by 8 cm at 60 Hz. Apply half the gravity before the move and half after.
- Weakpoint damage reaches `hit_landed` from several emitters (the gun for Hurtboxes, the enemy itself for `EnemyWeakpoint` and the Claw mask), and the signal has no source: anything that must not fill Rage (reflected shots) sets `Rage.gain_blocked` around its hit.
- Launch momentum (`player-motion`): `move_toward(wish * top, step)` on overspeed vectors cuts across the chord and bleeds horizontal speed when strafing; rotate the horizontal vector around `Vector3.UP` instead. Upward `launch()` must also mark the player airborne for that tick and zero `floor_snap_length` during `move_and_slide()`, otherwise `is_on_floor()` stays true until after the move and applies ground braking on the launch frame.
- `motion_locked = true` skips WASD, jump, gravity and `move_and_slide()` in `Player._physics_process` so the active ability under `Player/Abilities` drives motion cleanly without double-stepping; the ability must clear `motion_locked` when done (`player_health.gd` also clears it on death/respawn).
- Mouse wheel actions (`mode_next`/`mode_prev`) press and release within a single poll: handle `InputEventMouseButton` in `_unhandled_input` and skip `_physics_process` polling on that same `Engine.get_physics_frames()` tick so high-FPS scrolling never drops and `Input.action_press()` tests never double-cycle.
- Proof stills of shots (`game/tools/shots/task-15.json` is an example): tracers last 0.05 s, so use `settle_frames` 3 after a single shot. An `input_hold` longer than `settle_frames` is never released, and `screenshot_rig.gd` truncates `input_hold` durations with `int(seconds * 60)` physics frames (at 180°/s stick look, each frame is 3°, so pad slightly above `N / 60.0` when aiming at a small weakpoint).
- Stick input: `Input.get_vector` applies the 0.2 per-axis deadzone from `project.godot`; use `Input.get_action_raw_strength` when the code has its own deadzone.
- Proof stills of shots (`game/tools/shots/task-15.json` is an example): tracers last 0.05 s, so use `settle_frames` 3 after a single shot. An `input_hold` longer than `settle_frames` is never released.
- Add tests in a new `game/tests/test_*.gd` file: the PR guard fails any change to an existing test file, even one that only appends.
- Subclassing a custom script inside `game/pickups/` via `extends "res://pickups/pickup.gd"` (instead of `extends Pickup`) prevents fresh-checkout parse errors before `--import` builds the `class_name` cache.
- `player.tscn` already owns an `Abilities` child node (`Player/Abilities`); tests attaching mock abilities (e.g., `Abilities/Satchel`) must reuse `_player.get_node_or_null(^"Abilities")` instead of adding a new `Node` named `"Abilities"` (Godot auto-renames duplicate sibling names, hiding children from `get_node_or_null(^"Abilities/...")`).
- Proof stills of shots (`game/tools/shots/task-15.json` is an example): tracers last 0.05 s, so use `settle_frames` 3 after a single shot. An `input_hold` longer than `settle_frames` is never released.
- Headless wide-cone pellet & long-range tests: with `Player` eye height at 1.7 m above a `y = 0` floor, pellets angled downward past `atan(1.7 / dist)` hit the floor before reaching a distant wall (already at 9.5 m for an 11° cone); keep level target walls within ~6 m or pitch the camera upward when testing long-range wide cones.
- Multi-shot `screenshot_rig.gd` captures with `input_hold`: a `0.02 s` (`int(0.02 * 60) = 1` frame) hold can be missed by `Input.is_action_just_pressed()` on shot 2+ after `save_png()` stalls into multi-tick catch-up frames; use `input_hold >= 0.05` (3 frames) and edge-detect `Input.is_action_pressed()` in demo scripts.
- Proof GIFs under exact-command allow rules: put `"clip"` inside `game/tools/shots/task-<n>.json` and run `node scripts/agent-tools.mjs capture` (it invokes `runClips` directly when `clip` isn't in the worker's allow list). Also, for grapple arcs using `6.75 * u * (1 - u)^2`, the vertical derivative is zero at `u = 1`, keeping arrival velocity clean along the point chord before `grapple_exit_speed_scale` and hop apply.
