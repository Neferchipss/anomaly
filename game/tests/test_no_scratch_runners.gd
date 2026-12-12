extends RefCounted
## #1444: game/tests/ holds real tests only. A leftover debugging runner (`_one.gd`, `_x.gd`) is a SceneTree
## scratch script, not a test, and nothing calls it. No file directly in res://tests/ may start with `_`.

const TESTS_DIR := "res://tests"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_scratch_runners() -> void:
	var names: PackedStringArray = DirAccess.get_files_at(TESTS_DIR)
	_check(names.size() > 0, "found no files in %s" % TESTS_DIR)
	_check(names.has("run_all.gd"), "run_all.gd missing from %s" % TESTS_DIR)
	for file_name: String in names:
		if file_name.ends_with(".gd") and file_name.begins_with("_"):
			fail("%s/%s is a scratch runner. Delete it; game/tests/ holds real tests only." % [TESTS_DIR, file_name])


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fail(msg)
