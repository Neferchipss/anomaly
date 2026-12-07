# Lane: Player and weapons

## What this lane is
Everything the player is and holds: the first-person controller and camera, health, the Multi-F Gun and its three modes, parry/melee, Rage, the grapple, the satchel charge, and pickups. The core of how the game feels.

## Read first
- `design/DESIGN.md` → Signature mechanic, Controls, Mechanics, Weapons and tools (decided by council D-002; until then the orchestrator draft)
- `kb/guides/godot-rules.md`, `kb/guides/headless-tests.md`

## What exists
| Thing | Where | Notes |
|---|---|---|
| Player: run, jump, air control, mouse and right-stick look | `game/player/player.tscn` + `player.gd` (`Player`) | Origin at the feet. Yaw on the body, pitch on `%Camera`. `look(Vector2 degrees)` turns it. |
| Playable demo with a 1.6 m step | `game/player/dev/step_demo.tscn` | `-- --autoplay` drives it for clips |
| Multi-F Gun: pistol and rifle (hitscan, ammo, reload) | `game/weapons/multi_f/` | Child of `Player/Camera`. A mode is a `.tres` (id + automatic); numbers are `Tune.data.<id>_*`. `set_mode(id)` switches at once; switch input and delay are #15 |
| Damage: `Damageable` + `Hurtbox` (contract `damage`) | `game/combat/` | Any enemy or prop. Multi-F hits Hurtboxes, plain `apply_damage` targets and bare Damageables |
| Dev target and shooting range | `game/weapons/dev/target_dummy.tscn`, `range_demo.tscn` | Dummy records `damage_taken`, `hit_count`, has an amber head weakpoint; the range takes `-- --autoplay` |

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
- `event-bus`, `tuning`, `input-actions` (core); `damage`, `weakpoint` (shared with enemies); `grapple-point` (with levels).

## Gotchas
- Shots pass through the collision body of anything whose Damageable has Hurtboxes (so weakpoints inside a movement capsule work): such an enemy needs a Hurtbox for **every** shootable part, not just the weakpoint.
- Weakpoint hits lower `Engine.time_scale` for `weakpoint_hitstop_s`. A test that hits one must wait it out on a real-time timer (`create_timer(s, true, false, true)`).
- In tests, set a body's position **before** `add_child`: added at the origin and moved afterwards, it carries the player standing there along with it.
- New `Tune.data` fields: add them to `game/core/tuning.gd` and `tuning.tres` in your own PR and say so there (contract `tuning`). Renaming or removing one is a `lane:core` task.
- In a fresh checkout or after switching branches, `.godot/global_script_class_cache.cfg` may lack newly added `class_name`s until `--import` runs; alias cross-script references (`Damageable`, `Hurtbox`) via `const Foo := preload(...)` so headless tests pass without a prebuilt class cache.
- Jump apex: plain `velocity.y -= g * delta` before `move_and_slide()` undershoots 1.6 m by 8 cm at 60 Hz. Apply half the gravity before the move and half after.
