# Lane: Core

## What this lane is
The shared plumbing every other lane builds on: the Godot project settings, autoloads, the event bus, scene loading, save data, input actions, the tuning resource, and the test runner. Nothing the player sees directly.

## Read first
- `kb/guides/godot-rules.md` (typed GDScript, signals up, no god autoloads)
- `kb/guides/headless-tests.md` (the test runner lives here)

## What exists
| Thing | Where | Notes |
|---|---|---|
| _(nothing yet: milestone 1 creates the project)_ | | |

## Planned structure (milestone 1)
| Thing | Where | Why |
|---|---|---|
| Project file, renderer **Forward+** (desktop target) | `game/project.godot` | FMF2-style screen effects need Forward+; the web build is a preview only |
| Event bus autoload | `game/autoload/events.gd` | lanes talk through signals here, never by reaching into each other's nodes |
| Scene loader + arena flow (start, restart arena, next level) | `game/core/` | death restarts the current arena (DESIGN → Mechanics) |
| **Tuning resource**: every number in DESIGN.md (damage, cooldowns, Rage values) | `game/core/tuning.tres` + `tuning.gd` | numbers change from playtests without code changes; other lanes read, never hard-code |
| Input map: every action in DESIGN → Controls, keyboard + gamepad | `game/project.godot` | one place; UI shows prompts from it |
| Save data (level progress, settings) | `game/core/save.gd` | |
| Test runner | `game/tests/run_all.gd` | CI runs it on every PR |
| **Telemetry** (dev/playtest builds only): event bus → `user://telemetry/<session>.jsonl` | `game/core/telemetry.gd` | the balance loop reads it (`design/BALANCE.md`) |
| Balance math tests: TTK, DPS, Rage gain vs. the targets | `game/tests/balance/` | fail a PR whose numbers break a target |
| Screenshot rig | `game/tools/screenshot_rig.*` | copied from the `godot-screenshot-rig` skill; used by `agent-tools capture` |

## Rules
- Only change `game/project.godot`, `game/core/**`, `game/autoload/**` (plus `game/tests/` for new tests, `game/tools/` for the rig).
- An autoload does one job. A new autoload needs a contract first.
- Changing an existing signal or the tuning resource's fields breaks other lanes: that's a contract change, with a migration task (PROTOCOL → Contracts).

## Contracts this lane provides (to be defined by the orchestrator in the Contracts thread)
- `event-bus`: signal names and payloads (player damaged/died, enemy killed, weakpoint hit, Rage changed/activated, arena started/cleared, wave started).
- `tuning`: field names and units.
- `input-actions`: action names.

## Gotchas
- _(add what you learn here, in the same PR)_
