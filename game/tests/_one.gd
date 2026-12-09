extends SceneTree
func _initialize() -> void:
	var t = load("res://tests/test_perf_report.gd").new()
	var n := 0
	for m in t.get_method_list():
		if str(m.name).begins_with("test_"):
			t.call(m.name)
			n += 1
	print("PERF TESTS ran=", n, " failed=", t._failed)
	quit()
