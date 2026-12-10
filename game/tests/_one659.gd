extends SceneTree
func _initialize() -> void:
	var t = load("res://tests/test_signs_tableaus.gd").new()
	for m in t.get_method_list():
		if str(m.name).begins_with("test_"):
			t.call(m.name)
	print("RESULT failed=", t._failed)
	quit()
