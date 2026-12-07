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
| Multi-F Gun: pistol and rifle (hitscan, ammo, reload, ×5 Rage shot) | `game/weapons/multi_f/` | Child of `Player/Camera`. A mode is a `.tres` (id + automatic); numbers are `Tune.data.<id>_*`. `set_mode(id)` switches at once; switch input and delay are #15. Listens to `Events.rage_activated`/`rage_ended` for the next-shot `is_rage_shot` multiplier |
| Rage meter (0–100, drain + 50 floor, 8 s active) | `game/player/rage.gd` (`Rage`) | Child `Rage` of `Player`. Events-only gain (+6 weakpoint hit, volley +2/pellet max +8/shot, +15 weakpoint kill, +10 parry TODO); activates at 100 on `&"rage"` |
| Dev target, shooting range, and Rage demo | `game/weapons/dev/target_dummy.tscn`, `range_demo.tscn`, `game/player/dev/rage_demo.tscn` | Dummy records `damage_taken`, `hit_count`; both demos support `-- --autoplay` |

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
- New `Tune.data` fields: add them to `game/core/tuning.gd` and `tuning.tres` in your own PR and say so there (contract `tuning`). Renaming or removing one is a `lane:core` task.
- In a fresh checkout, run `godot --headless --path game --import` before running a scene directly, or scripts fail with `Could not find type "Player"` (the `class_name` cache isn't built yet). The tests don't catch this.
- Jump apex: plain `velocity.y -= g * delta` before `move_and_slide()` undershoots 1.6 m by 8 cm at 60 Hz. Apply half the gravity before the move and half after.
- Disconnect `Events` signals in `_exit_tree()` on player/weapon components so headless tests removing scenes from the tree never leak listeners into later tests.
- The contract `input-actions` action for activating Rage is `&"rage"` (in `game/project.godot`), not `activate_rage`.
