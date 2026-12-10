extends SceneTree
func _initialize() -> void:
	for path: String in ["test_boss_cable_model", "test_boss_cable", "test_boss_controller", "test_l5_boss_phases"]:
		var t = load("res://tests/%s.gd" % path).new()
		var n := 0
		for m in t.get_method_list():
			if str(m.name).begins_with("test_"):
				t.call(m.name)
				n += 1
		print("RESULT ", path, " ran=", n, " failed=", t._failed)
	quit()
