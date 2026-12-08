extends RefCounted

const ClipRigScript := preload("res://tools/clip_rig.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_clip_rig_scene_loads() -> void:
	var packed: Resource = load("res://tools/clip_rig.tscn")
	if not (packed is PackedScene):
		fail("res://tools/clip_rig.tscn did not load as a PackedScene")
		return
	var inst: Node = (packed as PackedScene).instantiate()
	if inst.get_script() != ClipRigScript:
		fail("clip_rig.tscn root script mismatch")
	inst.free()


func test_resolve_clip_config_shapes() -> void:
	var direct: Dictionary = ClipRigScript.resolve_clip_config({
		"scene": "res://levels/test/test_arena.tscn",
		"duration_s": 1.5,
	}, 0)
	if str(direct.get("scene", "")) != "res://levels/test/test_arena.tscn":
		fail("direct clip spec failed to resolve scene")
	if not ClipRigScript.resolve_clip_config({"scene": "res://a.tscn"}, 1).is_empty():
		fail("direct clip spec should return empty for index 1")

	var nested_single: Dictionary = ClipRigScript.resolve_clip_config({
		"scene": "res://levels/test/test_arena.tscn",
		"width": 640,
		"shots": [{"name": "still"}],
		"clip": {"name": "motion", "duration_s": 2.0},
	}, 0)
	if str(nested_single.get("name", "")) != "motion" or int(nested_single.get("width", 0)) != 640:
		fail("nested single clip did not merge top-level defaults")
	if nested_single.has("shots") or nested_single.has("clip"):
		fail("merged clip config should not carry wrapper keys")

	var nested_list: Dictionary = ClipRigScript.resolve_clip_config({
		"scene": "res://levels/test/test_arena.tscn",
		"fps": 15,
		"clips": [
			{"name": "c0", "duration_s": 1.0},
			{"name": "c1", "fps": 20, "duration_s": 1.5},
		],
	}, 1)
	if str(nested_list.get("name", "")) != "c1" or int(nested_list.get("fps", 0)) != 20:
		fail("clips array index 1 did not override defaults")
	if str(nested_list.get("scene", "")) != "res://levels/test/test_arena.tscn":
		fail("clips array index 1 did not inherit top-level scene")
	if not ClipRigScript.resolve_clip_config({"clips": [{"name": "only"}]}, 2).is_empty():
		fail("clips array should return empty for out-of-range index")
