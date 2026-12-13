extends SceneTree

const TESTS_ROOT := "res://tests"
# Files that are much slower than the rest get their own shard (index into TEST_SHARDS).
# Filled from the timing table printed at the end of a run; empty = balance by index only.
const PINNED_SHARDS := {}
# Measured run time per test file (ms, from a CI run's timing table). Shards are filled slowest-first into the
# least-loaded shard, so every shard takes about as long; files missing from the table count as the median.
const TIMINGS_PATH := "res://tests/shard_timings.json"

# Script errors that are real bugs in game code outside game/tests/ (each needs its own task, not a fix in the
# runner's PR), keyed by the .gd line that raises them: such an error prints WARN instead of FAIL wherever it shows,
# in a test method or between files (#1667). A key can also be a test name ("file.gd::test_method"): then every
# script error in that test warns.
const COMPOSITOR_PREDELETE := "game bug: CompositorComicOutline/CompositorComicGrain._notification(PREDELETE) calls _cleanup_compute() on a null instance when the effect is freed"
const KNOWN_SCRIPT_ERRORS := {
	"res://shaders/comic/compositor_comic_outline.gd:56": COMPOSITOR_PREDELETE,
	"res://shaders/comic/compositor_comic_grain.gd:28": COMPOSITOR_PREDELETE,
	"res://player/abilities/satchel_charge.gd:166": "game bug: SatchelCharge._follow_stuck_body compares stuck_body.get(&\"is_dead\") == true, but ArenaStandinEnemy.is_dead is a method, so get() returns a Callable and the compare errors every frame",
}

# /root's children before the first test file runs: the autoloads. Anything else on /root after a file
# finishes was left there by that file and is freed before the next one (#1424).
var _root_baseline: Array[Node] = []
# Records engine script errors (#1667): a test method that a script error stopped halfway leaves `_failed`
# empty, so without this it was reported as PASS.
var _script_errors := ScriptErrorRecorder.new()


## Keeps every ERROR_TYPE_SCRIPT the engine reports, with the file, line and message. `_log_error` can be called
## from other threads (resource loading, physics), so the list is behind a Mutex.
class ScriptErrorRecorder extends Logger:
	var _errors: PackedStringArray = PackedStringArray()
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		var where: String = "%s:%d" % [file, line]
		# A script error's file/line can be the engine's; the top script frame names the .gd line that failed.
		for bt: ScriptBacktrace in script_backtraces:
			if bt != null and bt.get_frame_count() > 0:
				where = "%s:%d" % [bt.get_frame_file(0), bt.get_frame_line(0)]
				break
		var what: String = rationale if not rationale.is_empty() else code
		_mutex.lock()
		_errors.append("%s (%s in %s)" % [what, where, function])
		_mutex.unlock()

	## Returns the errors recorded since the last call and clears the record.
	func take() -> PackedStringArray:
		_mutex.lock()
		var out: PackedStringArray = _errors.duplicate()
		_errors.clear()
		_mutex.unlock()
		return out


## The files of shard `shard` out of `shards`: pinned files go to their shard, the rest slowest-first into the
## shard with the least time so far (ties: lowest index). Every shard computes the same split from the same list.
func _balanced_shard(test_files: Array[String], shards: int, shard: int) -> Array[String]:
	var timings: Dictionary = {}
	if FileAccess.file_exists(TIMINGS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TIMINGS_PATH))
		if parsed is Dictionary:
			timings = parsed
	var known: Array[float] = []
	for v: Variant in timings.values():
		known.append(float(v))
	known.sort()
	var median: float = known[known.size() / 2] if not known.is_empty() else 1000.0
	var weighted: Array = []
	for path: String in test_files:
		var rel: String = path.trim_prefix(TESTS_ROOT + "/")
		weighted.append([float(timings.get(rel, median)), path])
	weighted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	var shard_ms: Array[float] = []
	shard_ms.resize(shards)
	shard_ms.fill(0.0)
	var mine: Array[String] = []
	for item: Array in weighted:
		var path: String = item[1]
		var rel: String = path.trim_prefix(TESTS_ROOT + "/")
		var target: int = 0
		if PINNED_SHARDS.has(rel):
			target = int(PINNED_SHARDS[rel]) % shards
		else:
			for i: int in shards:
				if shard_ms[i] < shard_ms[target]:
					target = i
		shard_ms[target] += float(item[0])
		if target == shard:
			mine.append(path)
	mine.sort()
	return mine


func _initialize() -> void:
	# nodes added before the first frame never get `_ready`, so whichever file ran first would fail
	await process_frame
	var test_files: Array[String] = []
	_collect_test_files(TESTS_ROOT, test_files)
	test_files.sort()

	# TEST_ONLY: comma-separated test file names or globs (e.g. "test_boot.gd,test_enemy_*.gd" or
	# "enemies/test_*.gd"), matched against the file name and the path under res://tests. For targeted local
	# runs (`node scripts/agent-tools.mjs test --changed|--only`); CI leaves it empty and runs everything.
	var only_raw: String = OS.get_environment("TEST_ONLY").strip_edges()
	if not only_raw.is_empty():
		var patterns: PackedStringArray = PackedStringArray()
		for p: String in only_raw.split(",", false):
			var pat: String = p.strip_edges().trim_prefix(TESTS_ROOT + "/").trim_prefix("game/tests/")
			if not pat.is_empty():
				patterns.append(pat if (pat.ends_with(".gd") or pat.contains("*")) else pat + ".gd")
		var picked: Array[String] = []
		for path: String in test_files:
			var rel: String = path.trim_prefix(TESTS_ROOT + "/")
			for pat: String in patterns:
				if rel.matchn(pat) or rel.get_file().matchn(pat):
					picked.append(path)
					break
		print("TEST_ONLY: %d of %d test files (%s)" % [picked.size(), test_files.size(), ", ".join(patterns)])
		test_files = picked

	var shards: int = maxi(1, int(OS.get_environment("TEST_SHARDS")))
	var shard: int = int(OS.get_environment("TEST_SHARD"))
	if shards > 1:
		var mine: Array[String] = []
		for path: String in _balanced_shard(test_files, shards, shard):
			mine.append(path)
		print("Shard %d/%d: %d of %d test files" % [shard, shards, mine.size(), test_files.size()])
		test_files = mine

	var failures: int = 0
	var total: int = 0
	var timings: Array = []
	_root_baseline.assign(root.get_children())
	OS.add_logger(_script_errors)
	_script_errors.take()

	for path: String in test_files:
		var file_start: int = Time.get_ticks_msec()
		var rel_path: String = path.trim_prefix(TESTS_ROOT + "/")
		# a script error between files (the previous file's cleanup, a deferred call) is one failure
		if _fail_outside_test("before %s" % rel_path):
			failures += 1
			total += 1
		var script_res: Resource = load(path)
		if not (script_res is GDScript):
			failures += 1
			total += 1
			print("FAIL %s — failed to load as GDScript" % rel_path)
			_script_errors.take()
			continue

		if not (script_res as GDScript).can_instantiate():
			failures += 1
			total += 1
			print("FAIL %s — script has compile/parse errors (cannot instantiate)" % rel_path)
			continue

		var suite: Object = (script_res as GDScript).new()
		if suite == null:
			failures += 1
			total += 1
			print("FAIL %s — failed to instantiate suite" % rel_path)
			_script_errors.take()
			continue
		# a script error while loading the file or in its _init is one failure
		if _fail_outside_test("%s (load or _init)" % rel_path):
			failures += 1
			total += 1

		var method_names: Array[String] = []
		for method_info: Dictionary in suite.get_method_list():
			var method_name: String = str(method_info.get("name", ""))
			if method_name.begins_with("test_"):
				method_names.append(method_name)
		method_names.sort()

		for method_name: String in method_names:
			total += 1
			var failed_list: Variant = suite.get("_failed")
			if failed_list is Array:
				(failed_list as Array).clear()

			if _fail_outside_test("before %s::%s" % [rel_path, method_name]):
				failures += 1
				total += 1

			await suite.call(method_name)

			var test_name: String = "%s::%s" % [rel_path, method_name]
			var script_errors: PackedStringArray = _unknown_errors(_script_errors.take(), test_name)
			var script_error: String = ""
			if not script_errors.is_empty():
				var first: String = "script error: %s" % script_errors[0]
				if script_errors.size() > 1:
					first += " (+%d more)" % (script_errors.size() - 1)
				if KNOWN_SCRIPT_ERRORS.has(test_name):
					print("WARN %s — known %s — %s" % [test_name, first, KNOWN_SCRIPT_ERRORS[test_name]])
				else:
					script_error = first
			failed_list = suite.get("_failed")
			if failed_list is Array and (failed_list as Array).is_empty() and script_error.is_empty():
				print("PASS %s" % test_name)
			elif failed_list is Array:
				failures += 1
				var reasons: PackedStringArray = PackedStringArray()
				if not script_error.is_empty():
					reasons.append(script_error)
				for item: Variant in (failed_list as Array):
					reasons.append(str(item))
				print("FAIL %s — %s" % [test_name, "; ".join(reasons)])
			else:
				failures += 1
				print("FAIL %s — suite missing _failed array" % test_name)

		if not (suite is RefCounted):
			suite.free()
		timings.append([Time.get_ticks_msec() - file_start, rel_path])
		# isolation: no test file may leave an input action held for the next one (#809)
		for action: StringName in InputMap.get_actions():
			Input.action_release(action)
		_free_root_leaks(rel_path)
		_reset_shared_state()
		# let the frame end so nodes this file queue_free()d are deleted before the next file runs: a queued
		# level out of the tree still hears the next file's Events and errors (#1667)
		await process_frame

	if _fail_outside_test("after the last test file"):
		failures += 1
		total += 1
	OS.remove_logger(_script_errors)

	timings.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("--- test file wall time, slowest first ---")
	for t: Array in timings:
		print("%7d ms  %s" % [t[0], t[1]])
	print("%d/%d passed" % [total - failures, total])
	quit(1 if (failures > 0 or total == 0) else 0)


## Prints one WARN per KNOWN_SCRIPT_ERRORS line that raised errors in `context`, and returns the other errors.
func _unknown_errors(errors: PackedStringArray, context: String) -> PackedStringArray:
	var rest: PackedStringArray = PackedStringArray()
	var known_counts: Dictionary = {}
	for e: String in errors:
		var known: String = ""
		for key: String in KNOWN_SCRIPT_ERRORS:
			if not key.contains("::") and e.contains("(%s in " % key):
				known = key
				break
		if known.is_empty():
			rest.append(e)
		elif not known_counts.has(known):
			known_counts[known] = [e, 1]
		else:
			known_counts[known][1] += 1
	for key: String in known_counts:
		var first: String = known_counts[key][0]
		var count: int = known_counts[key][1]
		print("WARN %s — known script error (x%d): %s — %s" % [context, count, first, KNOWN_SCRIPT_ERRORS[key]])
	return rest


## A script error recorded outside any test method (loading a file, `_init`, cleanup between files): prints one
## FAIL with the first error and returns true, so the caller counts it as one failed test.
func _fail_outside_test(where: String) -> bool:
	var errors: PackedStringArray = _unknown_errors(_script_errors.take(), "outside a test, %s" % where)
	if errors.is_empty():
		return false
	var more: String = (" (+%d more)" % (errors.size() - 1)) if errors.size() > 1 else ""
	print("FAIL script error outside a test, %s — %s%s" % [where, errors[0], more])
	return true


func _collect_test_files(dir_path: String, results: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return

	dir.include_hidden = false
	dir.include_navigational = false

	for file_name: String in dir.get_files():
		if file_name.begins_with("test_") and file_name.ends_with(".gd"):
			results.append(dir_path.path_join(file_name))

	for sub_dir: String in dir.get_directories():
		_collect_test_files(dir_path.path_join(sub_dir), results)


## Between test files: a node a test file added under /root and never freed must not reach the next file.
## A leaked StaticBody3D, for example, blocks every later file's physics queries. Each leak is printed so the
## file that left it is named in the CI log, then freed.
func _free_root_leaks(rel_path: String) -> void:
	for child: Node in root.get_children():
		if child in _root_baseline or child == current_scene:
			continue
		if not child.is_queued_for_deletion():
			print("LEAK %s: %s" % [rel_path, child.get_path()])
		root.remove_child(child)
		child.free()


## Between test files: autoload state a test changed must not reach the next file (#816).
## Tune.data is the cached tuning.tres, so a test that sets a field changes it for everyone after it.
func _reset_shared_state() -> void:
	var tune: Node = root.get_node_or_null(^"Tune")
	if tune != null:
		tune.set("data", ResourceLoader.load("res://core/tuning.tres", "", ResourceLoader.CACHE_MODE_IGNORE))
	var skills: Node = root.get_node_or_null(^"Skills")
	if skills != null:
		(skills.get("_owned") as Dictionary).clear()
		(skills.get("_paid") as Dictionary).clear()
		(skills.get("_arena_picks") as Array).clear()
		skills.set("_arena_picks_valid", false)
		skills.set("_open", true)
		skills.set("_level_reached", 1)
	# An attack-token pool belongs to one arena. One left in the tree (AttackTokenPool.get_for_tree()
	# puts it on /root when there is no current scene) would be found first by every later file's enemies.
	for pool: Node in get_nodes_in_group(&"enemy_attack_token_pool"):
		if pool.get_parent() != null:
			pool.get_parent().remove_child(pool)
		pool.free()
	Engine.time_scale = 1.0
	paused = false
