extends SceneTree

const TESTS_ROOT := "res://tests"
# Files that are much slower than the rest get their own shard (index into TEST_SHARDS).
# Filled from the timing table printed at the end of a run; empty = balance by index only.
const PINNED_SHARDS := {}
# Measured run time per test file (ms, from a CI run's timing table). Shards are filled slowest-first into the
# least-loaded shard, so every shard takes about as long; files missing from the table count as the median.
const TIMINGS_PATH := "res://tests/shard_timings.json"

# /root's children before the first test file runs: the autoloads. Anything else on /root after a file
# finishes was left there by that file and is freed before the next one (#1424).
var _root_baseline: Array[Node] = []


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

	for path: String in test_files:
		var file_start: int = Time.get_ticks_msec()
		var rel_path: String = path.trim_prefix(TESTS_ROOT + "/")
		var script_res: Resource = load(path)
		if not (script_res is GDScript):
			failures += 1
			total += 1
			print("FAIL %s — failed to load as GDScript" % rel_path)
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
			continue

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

			await suite.call(method_name)

			failed_list = suite.get("_failed")
			if failed_list is Array and (failed_list as Array).is_empty():
				print("PASS %s::%s" % [rel_path, method_name])
			elif failed_list is Array:
				failures += 1
				var reasons: PackedStringArray = PackedStringArray()
				for item: Variant in (failed_list as Array):
					reasons.append(str(item))
				print("FAIL %s::%s — %s" % [rel_path, method_name, "; ".join(reasons)])
			else:
				failures += 1
				print("FAIL %s::%s — suite missing _failed array" % [rel_path, method_name])

		if not (suite is RefCounted):
			suite.free()
		timings.append([Time.get_ticks_msec() - file_start, rel_path])
		# isolation: no test file may leave an input action held for the next one (#809)
		for action: StringName in InputMap.get_actions():
			Input.action_release(action)
		_free_root_leaks(rel_path)
		_reset_shared_state()

	timings.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("--- test file wall time, slowest first ---")
	for t: Array in timings:
		print("%7d ms  %s" % [t[0], t[1]])
	print("%d/%d passed" % [total - failures, total])
	quit(1 if (failures > 0 or total == 0) else 0)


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
