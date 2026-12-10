extends SceneTree

const TESTS_ROOT := "res://tests"
# Files that are much slower than the rest get their own shard (index into TEST_SHARDS).
# Filled from the timing table printed at the end of a run; empty = balance by index only.
const PINNED_SHARDS := {}


func _initialize() -> void:
	var test_files: Array[String] = []
	_collect_test_files(TESTS_ROOT, test_files)
	test_files.sort()

	var shards: int = maxi(1, int(OS.get_environment("TEST_SHARDS")))
	var shard: int = int(OS.get_environment("TEST_SHARD"))
	if shards > 1:
		var mine: Array[String] = []
		for i: int in test_files.size():
			var rel: String = test_files[i].trim_prefix(TESTS_ROOT + "/")
			var target: int = int(PINNED_SHARDS[rel]) % shards if PINNED_SHARDS.has(rel) else i % shards
			if target == shard:
				mine.append(test_files[i])
		print("Shard %d/%d: %d of %d test files" % [shard, shards, mine.size(), test_files.size()])
		test_files = mine

	var failures: int = 0
	var total: int = 0
	var timings: Array = []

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
