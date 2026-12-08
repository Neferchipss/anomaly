# Lane: Player and weapons

## What this lane is
Everything the player is and holds: the first-person controller and camera, health, the Multi-F Gun and its three modes, parry/melee, Rage, the grapple, the satchel charge, and pickups. The core of how the game feels.

## Read first
- `design/DESIGN.md` → Signature mechanic, Controls, Mechanics, Weapons and tools (decided by council D-002; until then the orchestrator draft)
- `kb/guides/godot-rules.md`, `kb/guides/headless-tests.md`

## What exists
| Thing | Where | Notes |
|---|---|---|
| Player: run, jump, air control, launches, momentum, mouse and right-stick look | `game/player/player.tscn` + `player.gd` (`Player`) | Origin at the feet. Yaw on the body, pitch on `%Camera`. `look(Vector2 degrees)` turns it. Contract `player-motion`: `launch(velocity)` sets velocity and leaves the floor; `motion_locked` pauses WASD/gravity/`move_and_slide()` (look still works); `Player/Abilities` holds ability nodes. |
| Playable demo with a 1.6 m step | `game/player/dev/step_demo.tscn` | `-- --autoplay` drives it for clips |
| Launch pad momentum demo | `game/player/dev/launch_demo.tscn` | Walk onto the pad to launch across `test_arena`; used by `game/tools/shots/task-98.json` |
| Multi-F Gun: pistol, rifle, volley (hitscan, pellets, ammo, reload, mode switching) | `game/weapons/multi_f/` | Child of `Player/Camera`. A mode is a `.tres` (id + automatic); numbers are `Tune.data.<id>_*` (optional `_pellets`, default 1). Input actions (`mode_next`/`mode_prev`/`mode_pistol`/`mode_rifle`/`mode_volley`) and `switch_mode`/`cycle_mode` apply `mode_switch_s` (0.35 s) delay and cancel reloads; `set_mode(id)` equips immediately (tests/reset). |
| Dev target and shooting range | `game/weapons/dev/target_dummy.tscn`, `range_demo.tscn` | Dummy records `damage_taken`, `hit_count`; the range takes `-- --autoplay` |
| Health, death, restart | `game/player/player_health.gd` (child `Player/Health`) | `Player.apply_damage()` forwards to it; `heal()` returns false at full. The checkpoint (place, health, ammo) is saved at spawn and on `Events.arena_started` |
| Health pickups, dev hazard | `game/pickups/health_*.tscn`, `game/player/dev/health_demo.tscn` | Demo takes `-- --autoplay` |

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
- Only change `game/player/**`, `game/weapons/**`, `game/pickups/**`.
- Balance targets live in `design/BALANCE.md`; a number change that breaks one fails the balance math tests.
- **Every number comes from the tuning resource** (`lane:core`), never a literal in code: that's how balance changes without code changes.
- Controller support is part of done for every input feature from milestone 3: aim assist (controllers only, adjustable), grapple snap-targeting, look curves (DESIGN → Controls).
- Hits go through the `damage` contract; weakpoint hits through the `weakpoint` contract. Never call enemy code directly.
- Feel matters more than anything here: each task's proof for a feel change is a short clip (GIF), not a still.
- Tests: what a machine can check (damage numbers, cooldowns, ammo per mode, Rage gain rules) gets a headless test. Feel goes to the milestone playtest.

## Contracts this lane uses (to be defined by the orchestrator)
- `event-bus`, `tuning`, `input-actions` (core); `player-motion` (systems); `damage`, `weakpoint` (shared with enemies); `grapple-point` (with levels).

## Gotchas
- `--import` leaves untracked `*.uid` and `icon.svg.import` files across other lanes, and `agent-tools.mjs checkpoint` commits everything: delete them first or the PR guard fails.
- New `Tune.data` fields: add them to `game/core/tuning.gd` and `tuning.tres` in your own PR and say so there (contract `tuning`). Renaming or removing one is a `lane:core` task.
- In a fresh checkout, run `godot --headless --path game --import` before running a scene directly, or scripts fail with `Could not find type "Player"` (the `class_name` cache isn't built yet). The tests don't catch this.
- Jump apex: plain `velocity.y -= g * delta` before `move_and_slide()` undershoots 1.6 m by 8 cm at 60 Hz. Apply half the gravity before the move and half after.
- Launch momentum (`player-motion`): `move_toward(wish * top, step)` on overspeed vectors cuts across the chord and bleeds horizontal speed when strafing; rotate the horizontal vector around `Vector3.UP` instead. Upward `launch()` must also mark the player airborne for that tick and zero `floor_snap_length` during `move_and_slide()`, otherwise `is_on_floor()` stays true until after the move and applies ground braking on the launch frame.
- `motion_locked = true` skips WASD, jump, gravity and `move_and_slide()` in `Player._physics_process` so the active ability under `Player/Abilities` drives motion cleanly without double-stepping; the ability must clear `motion_locked` when done (`player_health.gd` also clears it on death/respawn).
- Mouse wheel actions (`mode_next`/`mode_prev`) press and release within a single poll: handle `InputEventMouseButton` in `_unhandled_input` and skip `_physics_process` polling on that same `Engine.get_physics_frames()` tick so high-FPS scrolling never drops and `Input.action_press()` tests never double-cycle.
- Proof stills of shots (`game/tools/shots/task-15.json` is an example): tracers last 0.05 s, so use `settle_frames` 3 after a single shot. An `input_hold` longer than `settle_frames` is never released.
