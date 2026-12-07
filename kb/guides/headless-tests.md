# Headless tests

Any "Done when" line a machine can check gets a test. The build check runs all tests on every PR, so a broken mechanic is caught before it merges.

Written for Godot 4.6.x, 2026-12-06. **Not yet run against our project** (it doesn't exist yet): the first `lane:core` task adds the runner below and confirms it works, then updates this line.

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
```gdscript
extends SceneTree

func _initialize() -> void:
	var failures := 0
	var total := 0
	var dir := DirAccess.open("res://tests")
	for file in dir.get_files():
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var suite: Object = load("res://tests/" + file).new()
		for m in suite.get_method_list():
			var name: String = m.name
			if not name.begins_with("test_"):
				continue
			total += 1
			suite._failed.clear()
			await suite.call(name)
			if suite._failed.is_empty():
				print("PASS %s::%s" % [file, name])
			else:
				failures += 1
				print("FAIL %s::%s — %s" % [file, name, "; ".join(suite._failed)])
	print("%d/%d passed" % [total - failures, total])
	quit(1 if failures > 0 else 0)
```

## Run it
```
godot --headless --path game --script res://tests/run_all.gd
```
Exit code 0 = all passed. On Windows, also read the last line (`N/N passed`), since headless exit codes there are unreliable.

## Open questions for the first core task
- Whether autoloads are available when running with `--script` on 4.6. If not, tests that need them load the autoload scene themselves; write down what you found here.
