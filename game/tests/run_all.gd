extends SceneTree

const TESTS_ROOT := "res://tests"


func _initialize() -> void:
	var test_files: Array[String] = []
	_collect_test_files(TESTS_ROOT, test_files)
	test_files.sort()

	var failures: int = 0
	var total: int = 0

	for path: String in test_files:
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
