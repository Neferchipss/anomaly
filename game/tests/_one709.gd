extends SceneTree
func _initialize() -> void:
	for f in ["test_main_menu_options", "test_main_menu"]:
		var t = load("res://tests/%s.gd" % f).new()
		for m in t.get_method_list():
			if str(m.name).begins_with("test_"):
				await t.call(m.name)
		print("RESULT ", f, " failed=", t._failed)
	quit()
