# Lane: Core

## What this lane is
The shared plumbing every other lane builds on: the Godot project settings, autoloads, the event bus, scene loading, save data, input actions, the tuning resource, and the test runner. Nothing the player sees directly.

## Read first
- `kb/guides/godot-rules.md` (typed GDScript, signals up, no god autoloads)
- `kb/guides/headless-tests.md` (the test runner lives here)

## What exists
| Thing | Where | Notes |
|---|---|---|
| Godot 4.6.2 project ("DEADPUMP"; `user://` stays the old `app_userdata/Anomaly` folder so saves load; `.linuxbsd` and `.web` overrides keep the lowercase `godot` there) | `game/project.godot` | Forward+ desktop, `gl_compatibility` web override, main scene `res://core/boot.tscn`, autoloads `Events` + `Tune`, 22 input actions |
| Boot scene | `game/core/boot.tscn` | Minimal `Node3D` with `Camera3D`, `DirectionalLight3D`, and `WorldEnvironment` |
| Event bus autoload (`Events`) | `game/autoload/events.gd` | Declares all 14 signals in contract `event-bus` (#5) |
| Tuning resource + autoload (`Tune`) | `game/core/tuning.gd`, `game/core/tuning.tres`, `game/autoload/tune.gd` | `class_name Tuning` (26 fields with `DESIGN.md` starting values), exposed as `Tune.data` |
| Input map (KBM + gamepad) | `game/project.godot` (`[input]`) | All 22 actions from contract `input-actions` (#5) with bindings from `DESIGN.md` → Controls |
| Headless test runner + suites | `game/tests/run_all.gd`, `test_boot.gd`, `test_core_plumbing.gd` | Recursively runs `game/tests/**/test_*.gd`, exits non-zero on failure |
| Screenshot & clip rigs + proof specs | `game/tools/screenshot_rig.*`, `game/tools/clip_rig.*`, `game/tools/plumbing_proof.*`, `game/tools/shots/` | Used by `node scripts/agent-tools.mjs capture` and `clip` |
| Headless bot balance runner | `game/tools/bot/bot_runner.gd` + `.tscn`, `bot_telemetry.gd` | Drives a bot player through any arena headless, writes `user://telemetry/<run>.json`; invoked via `node scripts/agent-tools.mjs botrun` (see `kb/guides/balance-runs.md`) |
| Arena performance capture | `game/tools/perf/perf_capture.tscn`, `perf_report.gd`, `report.md` | Rendered (not headless) bot fight per arena; avg / 1% low / worst frame ms, draw calls, nodes; worst-first baseline report (see `README.md` there) |
| Combat effects (autoload `CombatFx`) | `game/core/combat_fx.tscn` + `.gd` | One instance of GunfireVfx, ExplosionVfx, GoreVfx, GrappleFx, RageOverlay and CombatAudio for every level (all driven only by `Events`). A proof/dev scene that instances its own copy of one of these wins: CombatFx parks its matching child while the local copy is in the tree. A new effect scene under `vfx/ audio/ ui/ feel/ weapons/` must be wired in (or listed in `ALLOWED_ORPHANS`): `tests/test_no_orphan_scenes.gd` |
| Scripted playtest runner | `game/tools/playtest/playtest_runner.gd` + `.tscn`, `scenarios/*.json` (5 shipped), `game/tests/test_playtest_scenarios.gd` | Rendered (not headless): `godot --path game res://tools/playtest/playtest_runner.tscn -- --scenario res://tools/playtest/scenarios/<name>.json --out <abs dir>`. Plays the real game through `Input.parse_input_event` (actions, fake mouse motion, UI click) from the main menu or a level; writes `frames/`, `events.jsonl` (every `Events` signal + every input), `timings.json`, `errors.log`, `summary.md`. Step kinds are listed at the top of the script. `teleport` / `set_prop` are setup-only and logged. Level 2 starts without the grapple: walk into the pickup at (-6, 1.9, -72) first |
| Full run, splash to title again (#2119) | `game/tools/playtest/full_run.tscn` + `.gd`, `full_run_walker.gd`, `full_run_log.gd` | `godot --path game res://tools/playtest/full_run.tscn -- [--fast] [--watch] [--out=<dir>]`: one row per stage, stops after 60 s without progress; saves to its own folder. Headless: write `fast` into `.swarm/full_run.flag`, then `test --only test_full_run.gd` (~5 min; `off` again afterwards). A walk that a straight route cannot do needs markers in `ROUTES` (`full_run.gd`) |
| Web export preset | `game/export_presets.cfg` | Preset `"Web"`, `variant/thread_support=false` (GitHub Pages compatible) |
| Windows release build | `game/tools/export_windows.mjs`, preset `"Windows Desktop"` | `node game/tools/export_windows.mjs` → `build/windows/DEADPUMP.exe` + `build/DEADPUMP-windows.zip` (git-ignored). Needs the Godot export templates installed; never downloads them |
| Windows export smoke test | `game/tools/smoke_windows.mjs`, `game/core/smoke_boot.tscn` | `node game/tools/export_windows.mjs --smoke` runs `DEADPUMP.exe -- --smoke` (the `Tune` autoload switches to the smoke scene): title, then Level 1 for ~10 s. PASS/FAIL, exit 0/1; log in `build/smoke.log` |
| Scene flow (start, arena, next level, restart on death) | `game/ui/menu/main_menu.gd`, `game/ui/level_clear/level_clear_screen.gd`, `game/ui/death/death_screen.gd` | No loader file: each screen calls `change_scene_to_file`. Death restarts the arena: `game/tests/test_arena_restart.gd` |
| Level loading cover + shader warm-up (#788) | `game/core/shader_warmup.tscn` + `.gd` (`ShaderWarmup`) | Start a level with `ShaderWarmup.go_to_level(tree, path)`, never a bare `change_scene_to_file`. Draws every material of the level, `CombatFx`, the waves' enemies and `shaders/vfx/*` behind the cover, tree paused. A no-op on headless or with `ShaderWarmup.enabled = false`. A new effect material is covered only if it is in the level, on `CombatFx`, on a wave enemy or in `shaders/vfx/` |
| Save data: level progress and best times | `game/player/progress.gd` (`user://progress.cfg`) | Saves on `Events.level_completed`. Headless runs use `user://progress_headless.cfg` |
| Save data: player settings | `game/ui/options/settings.gd` (`user://settings.cfg`) | Headless runs use `user://settings_headless.cfg` |
| Balance math tests: TTK, DPS, Rage gain vs. the targets | `game/tests/balance/test_balance_targets.gd` | Fails a PR whose numbers break a target; `KNOWN_GAPS` warn instead |
| Lane file path check | `game/tests/test_lane_file_paths.gd` | Every game path cited in `swarm/lanes/*.md` must exist |
| Telemetry autoload (`Telemetry`) | `game/autoload/telemetry.gd` | One JSON line per hit/kill/damage/Rage/ammo/satchel/death/arena/wave event in `user://telemetry/<session>.jsonl` (Windows: `%APPDATA%\Godot\app_userdata\Anomaly\telemetry\`). On in debug and editor runs; in an export or headless run pass `--telemetry`. Release builds stay off without the flag |

## Rules
- Only change `game/project.godot`, `game/core/**`, `game/autoload/**` (plus `game/tests/` for new tests, `game/tools/` for the rig).
- An autoload does one job. A new autoload needs a contract first.
- Changing an existing signal or the tuning resource's fields breaks other lanes: that's a contract change, with a migration task (PROTOCOL → Contracts).

## Contracts this lane provides (implemented per #5)
- `event-bus`: `Events` (`res://autoload/events.gd`) — 14 signals (player health/damage/death, weapon fire/mode/ammo, hit/kill, arena/wave, M2 Rage).
- `tuning`: `Tune.data` (`res://autoload/tune.gd` → `res://core/tuning.tres` / `Tuning`) — player, pistol, rifle, volley, and combat fields.
- `input-actions`: 22 actions in `game/project.godot` (`move_*`, `look_*`, `jump`, `fire`, `reload`, `mode_*`, `parry`, `grapple`, `satchel`, `rage`, `dash`, `pause`).

## Gotchas
- Quality picks itself (#2140): `ui/options/auto_quality.gd` is added under the root by `Settings.shared()` (not headless, not for `tools/` or proof runs). A value the game picks is saved with `Settings.set_auto`, so it never counts as chosen by hand. Enemies build their models in `_ready`, so a stand-in that strips scripts shows none: instance them with `process_mode` disabled and the `prewarm` meta, as `ShaderWarmup` does.
- `game/tests/test_tuning_fields_used.gd` fails on any `@export` of `Tuning` that no `.gd`/`.tscn`/`.tres` outside `core/tuning.*` and `tests/` mentions. Weapon modes build names at runtime (`"%s_%s" % [id, field]`), so `pistol_`/`rifle_`/`volley_` fields count as used when `weapons/multi_f/weapon_mode.gd` quotes the key. A knob kept for later goes in `ALLOWED_UNUSED` with a reason.
- `game/tests/test_level_wiring.gd` checks every `level_N.tscn` and `lN_aK_*` / boss scene for the player, HUD, screens, pause, music, combat audio and VFX. A new global part goes in its `REQUIRED`; an unmerged one in `KNOWN_PENDING` with the open issue and a file that issue's fix adds (the exception ends when that file exists).
- The full suite no longer finishes inside the 480 s limit of `agent-tools.mjs test` on NEFER's laptop (2026-12-10); CI runs it in 4 shards. Locally run only the tests your change touches: `agent-tools.mjs test --changed` (picks them from the diff vs origin/main) or `test --only test_a.gd,test_b*.gd` (sets `TEST_ONLY` for `run_all.gd`).
- `Skills` (`game/autoload/skills.gd`, data in `game/core/skill_tree.gd`) saves to `user://skills_headless.cfg` in headless runs, deleted at start. A test that needs its own state sets `save_path` on a fresh instance before adding it to the tree. A new level arena named `l<level>_a<n>_*` pays 1 point automatically; still add it to `SkillTree.ARENA_POINTS`.
- `export_windows.mjs` (its import step) rewrites many tracked `game/art/**.import` files: `git checkout -- game/art` before committing.
- Autoloads in `project.godot` ARE loaded on `SceneTree.root` when running `godot --headless --path game --script res://tests/run_all.gd` (verified on Godot 4.6.2).
- `Tuning` property checks: `Tuning.get_script_property_list()` on the class name fails to parse ("non-static function"); load it into a `var script: Script = TuningScript` first (`game/tests/test_tuning_values_legal.gd`). `aim_assist_slowdown` is a non-exported old alias, so it is not in the stored-key checks.
- On a fresh checkout without `.godot/global_script_class_cache.cfg` (e.g. CI running `--headless --script`), an autoload script typing a property directly with a custom `class_name` (e.g. `var data: Tuning`) fails to parse. Use `const TuningScript := preload("res://core/tuning.gd")` for the type annotation instead.
- `game/project.godot` sets `renderer/rendering_method.web="gl_compatibility"` so desktop stays Forward+ while the Web export builds cleanly for GitHub Pages.
- Gamepad `rage` binds both `JOY_BUTTON_LEFT_STICK` (L3) and `JOY_BUTTON_RIGHT_STICK` (R3) for UI prompt discovery, but Godot's `InputMap` ORs events in an action — M2 gameplay code must require both L3 and R3 held simultaneously when activating Rage from a gamepad.
- Semi-auto Multi-F modes (`pistol`, `volley`) poll `Input.is_action_just_pressed(&"fire")` while `rifle` polls `Input.is_action_pressed(&"fire")`: scripted/bot input drivers must alternate release/press on semi-auto modes and release all pressed actions on teardown so later headless tests never inherit stuck inputs.
- A test that adds its own `Skills` or `Ledger` to `root` must `await` a physics frame before it uses them: `is_inside_tree()` is false right after `add_child` in a `RefCounted` suite, so Borrowed Time checks fail silently (`game/tests/test_borrowed_time_best_time.gd`). Also, Bad Ideas' active list was seen emptied during physics frames in that suite; the test sets Mercy after the wait.
- A test that spawns its own `Skills` node must mute the real autoload's `Events` handlers (`_set_real_listening` in `game/tests/test_skills.gd`), or every signal and point is counted twice.
- An autoload scene's script must not use a `class_name` equal to the autoload name (`Class "X" hides an autoload singleton`). Effects that live on an autoload outlive levels: never keep a typed reference to a level node (camera, muzzle) without an `is_instance_valid` check before passing it on.
- A test that needs an autoload ready must wait whole frames (`while not fx.is_node_ready(): await tree.process_frame`), not `await fx.ready`: right after `ready` the root is still setting up children and refuses `add_child`. Targeted runs (`test --only`) reach such tests before the first frame; the full suite hides it.
- `CREDITS.md` exists twice (repo root and `game/CREDITS.md`) and `test_credits_screen.gd` requires them byte-identical: edit `game/CREDITS.md`, then copy it over the root file. Every new shipped asset folder goes in `ASSET_FOLDERS` in `game/tests/test_credits_cover_assets.gd` with its row.
- The boss fight sends no `Events.arena_started` / `arena_cleared`, only `boss_started` / `boss_defeated`: anything that must treat it as a fight (the `Skills` lock, #1112) connects both pairs.
- Perf budget numbers (the scenes known to be over budget) live one JSON file per scene in `game/tests/perf_budgets/`, read by `test_perf_budget.gd`: to lower or delete an entry, edit the scene's file there, never the .gd (so perf PRs for different scenes don't conflict). `PERF_MEASURE=1` prints each file's name and JSON.
- A test that writes its own `progress.cfg` must write `[meta] format=2` (`Progress.FORMAT`): without it the file reads as a 5-level save, ids are remapped and best times dropped (#1507). The same goes for `[skills] format` in a skills save.
