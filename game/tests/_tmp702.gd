extends SceneTree
func _initialize() -> void:
	for p in ["res://tests/test_no_orphan_scenes.gd", "res://tests/test_level1_audio_placed.gd", "res://tests/test_combat_audio.gd"]:
		var t = load(p).new()
		for m in t.get_method_list():
			if str(m.name).begins_with("test_"):
				t._failed.clear()
				await t.call(m.name)
				print(("PASS " if t._failed.is_empty() else "FAIL "), p.get_file(), "::", m.name, " ", t._failed)
	quit()
