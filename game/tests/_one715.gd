extends SceneTree
func _initialize() -> void:
	for f in ["test_parry_satchel_drop", "test_ammo_drops"]:
		var t = load("res://tests/%s.gd" % f).new()
		for m in t.get_method_list():
			if str(m.name).begins_with("test_"):
				t._failed.clear()
				await t.call(m.name)
				print(f, "::", m.name, " ", "PASS" if t._failed.is_empty() else "FAIL %s" % [t._failed])
	quit()
