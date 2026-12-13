# Headless tests

Any "Done when" line a machine can check gets a test. The build check runs all tests on every PR, so a broken mechanic is caught before it merges.

Verified for Godot 4.6.2, 2026-12-07 (`game/tests/run_all.gd` + `game/tests/test_boot.gd`).

## What to test, what not to
- Test: numbers and rules. Damage applied, health reaching zero emits `died`, a wave spawns N enemies, a pickup adds ammo, a door opens when its condition is met, a save round-trips.
- Don't test: how it looks or feels. That's proof capture and playtests.
- Tests run with `--headless`, so nothing renders. Don't assert on pixels.

## Layout
```
game/tests/
  run_all.gd          # the runner (added once, lane:core)
  test_health.gd      # one file per thing, name starts with test_
  test_waves.gd
```

## A test file
Each test file extends `RefCounted`, and every method starting with `test_` is a test. Return nothing on success; call `fail("why")` to fail.

```gdscript
extends RefCounted

var _failed: Array[String] = []

func fail(msg: String) -> void:
	_failed.append(msg)

func test_damage_lowers_health() -> void:
	var h := preload("res://core/health.gd").new()
	h.max_health = 100.0
	h.reset()
	h.apply_damage(30.0, null)
	if not is_equal_approx(h.current, 70.0):
		fail("expected 70, got %s" % h.current)
	h.free()

func test_died_emitted_at_zero() -> void:
	var h := preload("res://core/health.gd").new()
	h.max_health = 10.0
	h.reset()
	var died := [false]
	h.died.connect(func(_src): died[0] = true)
	h.apply_damage(10.0, null)
	if not died[0]:
		fail("died was not emitted")
	h.free()
```
(Class and member names above are examples; use what the Contracts issue defines.)

Tests that need a scene tree (physics, navigation, timers) instantiate the scene, add it to the runner's root, and `await` frames. Keep each test under a few seconds.

## The runner (`game/tests/run_all.gd`)
`game/tests/run_all.gd` extends `SceneTree`, recursively collects every `test_*.gd` file under `res://tests` (including subdirectories such as `game/tests/balance/`), sorts files and `test_*` methods deterministically, `await`s each test method, prints `PASS` / `FAIL` lines plus `N/N passed`, and calls `quit(1)` if any test fails or zero tests run.

## Run it
```
godot --headless --path game --script res://tests/run_all.gd
```
Or via the agent tool: `node scripts/agent-tools.mjs test`.

**Workers don't run the whole suite locally** (2026-12-11): run `node scripts/agent-tools.mjs test --changed`, which picks the tests related to the branch's diff vs `origin/main` (changed/added `test_*.gd`, and tests whose file name holds a changed file's name or folder, or whose text holds its `res://` path or `class_name`) and prints why it chose each. Add `--only test_a.gd,test_b*.gd` for tests the task names (agy: `.swarm/test-only.txt`). Both set `TEST_ONLY` (comma-separated names or globs) for `run_all.gd`; by hand: `TEST_ONLY=test_boot.gd godot --headless --path game --script res://tests/run_all.gd`. CI runs the whole suite in 4 shards on every PR; a CI failure on your PR is yours to fix.
Exit code 0 = all passed. On Windows, also read the last line (`N/N passed`), since headless exit codes there can be unreliable.

## Verified behaviour (Godot 4.6.2)
- **Autoloads are available** under `--headless --script res://tests/run_all.gd`: Godot 4.6.2 loads `[autoload]` singletons onto `SceneTree.root` before `_initialize()` runs.
- **Async tests work** inside `RefCounted` test suites: use `var tree := Engine.get_main_loop() as SceneTree`, attach test nodes to `tree.root`, `await tree.process_frame`, and always `remove_child` + `free()` before returning so there are no orphan leaks.
- **`agent-tools.mjs test` stops a run after 480 s.** Do not run the whole suite locally: use `test --changed`, plus `--only <file,...>` for tests the task names. CI runs everything.
- **A crash on exit after every test passed (3221225477 or 139) means a coroutine was left suspended** (#1998, verified Godot 4.6.2, 2026-12-13). `await` in a method of a node that is freed before the signal fires is never completed, so the caller's coroutine that awaits it stays alive, with everything it holds, until engine shutdown crashes on it. Signs: `Resumed function '...' after await, but class instance is gone`, and with `--verbose` `Leaked instance: GDScriptFunctionState`. Fix it where the `await` is: await a signal that `_exit_tree` / the cancel method emits (`SpawnChute.spawn`), never a loop on `physics_frame` that only notices the cancel a frame later. One test file alone usually reproduces it (`test --only`).
- **A script error fails the test (#1667, verified Godot 4.6.2, 2026-12-12).** `run_all.gd` records every `ERROR_TYPE_SCRIPT` with a `Logger`; a test method that hits one prints `FAIL ... script error: <message> (<file>:<line> in <function>)`, even after an `await`, and one outside any method (load, `_init`, between files) is one failure. A test that triggers a script error on purpose must not; a real game bug it trips goes in `KNOWN_SCRIPT_ERRORS` in `run_all.gd`, keyed by the `.gd` line that raises it (prints WARN wherever it shows), with its own task. The runner lets one frame pass between files, so a node a file `queue_free()`d is gone before the next file starts. `push_error` is not a script error.
- **A test can catch engine errors** with a `Logger` subclass and `OS.add_logger` / `OS.remove_logger` (see `test_scene_smoke.gd`, which loads every scene under `levels`, `enemies`, `ui`, `pickups`, `vfx`; put screenshot drivers in `proof/` or `dev/` to stay out of it).
- **Read a scene without instancing it** with `load(path).get_state()`: node properties and sub-resources (materials, their `shader_parameter/*`) come back as live `Resource` objects, so a `get_property_list()` walk finds the colours a level saved (see `test_reserved_colours.gd`). Skip the `"script"` property and cap the depth.
- **`ConfigFile.load` prints an engine error on a damaged file.** Where a bad file is expected input (save data), set `Engine.print_error_messages = false` around the load and restore it.

- `FileAccess.file_exists` is false for folders. A test that checks a path named in a doc must accept a folder too: `FileAccess.file_exists(p) or DirAccess.dir_exists_absolute(p)` (`game/tests/test_release_guide.gd`).
- Singleton-ish nodes leak across test files in one process. The Herald allows one alive at a time, so a Herald left in the tree by an earlier test makes yours a rejected duplicate that never hears signals (`Events.rage_burst`). Free strays in the `herald` group before instantiating, and assert `is_rejected_duplicate()` is false. Which file ran earlier depends on the CI shard split (#995).
- **A node added in a test reads its `_ready` on the next frame, not at `add_child`.** Test methods that call a freshly added node (a save loaded in `_ready`, `Skills`) must `await (Engine.get_main_loop() as SceneTree).process_frame` first, or the node looks empty. Running one file alone (`--only`) shows it; a shard that ran frame-yielding files earlier hides it (#1216).
- **Physics ray hits on CSG floors** (2026-12-12, #1324): a `CSGShape3D` with `use_collision` comes back as `result["collider"]` itself, but other hits are `StaticBody3D`, `AnimatableBody3D`, etc.: `Array[CSGShape3D].has(collider)` prints a typed-array error for those, so compare `result["collider_id"]` with `get_instance_id()`. To read a floor under walls and props, add each non-floor hit's `result["rid"]` to `exclude` and cast again; set `hit_back_faces = false` so a ray starting inside a CSG shell's wall skips the wall's own bottom face (`game/tests/test_arena_design_table.gd`).
- **A ray that starts inside a baked `ConcavePolygonShape3D` solid reports no hit** (#1984), which looks like a hole in the level. To check a hall is closed, cast only from places the player can stand (scan the floors first), not from a ring of hand-picked points (`game/tests/test_boss_hall_reach.gd`).
- **A dummy player without a collider hides wall-check bugs** (#1818): the player is on physics layer 1, like walls, so a line-of-sight ray to their chest hits their own body unless the query excludes their RID. Give the dummy a `CharacterBody3D` capsule when the code under test casts rays at the player.
- **Tapping an action in a test** (#729): `Input.action_press(a)`, `await tree.physics_frame` **twice**, then `action_release`. `physics_frame` fires before nodes' `_physics_process`, so after one await from a coroutine that was already resumed by it, `is_action_just_pressed` may not have been seen yet (`game/tests/test_grapple_jump_buffer.gd`).
