extends RefCounted
## Level 4's reveal walk (#2157): no stand-in labels, no plain grey join walls, no 15 m+ run of blank trench
## wall, and an exit that is a door frame instead of a white slab. Picture only: nothing here may gain collision.

const SCENE_PATH := "res://levels/level4/level_4.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_stand_in_labels_in_the_assembled_level() -> void:
	var scene: Node3D = await _load()
	for n: Node in scene.find_children("*", "Label3D", true, false):
		var text: String = (n as Label3D).text
		if text.begins_with("[") or text.contains("PLACEHOLDER") or text.contains("STUB"):
			fail("stand-in text in the level: %s" % text)
	_free(scene)


func test_join_walls_and_floors_wear_the_arena_concrete() -> void:
	var scene: Node3D = await _load()
	for group: String in ["TrenchPatch", "GalleryPatch", "YardOverlook", "ExitRun"]:
		for n: Node in scene.get_node(group).find_children("*", "CSGBox3D", false, false):
			var box := n as CSGBox3D
			# "@..." are the overlook's generated steel bars; the exit frame is a light
			var skip: bool = String(box.name).begins_with("ExitFrame") or String(box.name).begins_with("@")
			if not skip and not box.material is ShaderMaterial:
				fail("%s/%s is a flat colour" % [group, box.name])
	_free(scene)


func test_trench_walls_have_no_blank_run_over_15_m() -> void:
	var scene: Node3D = await _load()
	for side: float in [-1.0, 1.0]:
		var marks: Array[float] = [0.0, -232.0]
		for n: Node in scene.find_children("*", "Decal", true, false):
			var at: Vector3 = (n as Decal).global_position
			if absf(at.x - side * 15.5) < 0.6 and at.z <= 0.0 and at.z >= -232.0:
				marks.append(at.z)
		marks.sort()
		for i: int in range(marks.size() - 1):
			if marks[i + 1] - marks[i] > 15.0:
				fail("x=%.1f wall is blank from z %.0f to %.0f" % [side * 15.5, marks[i], marks[i + 1]])
	_free(scene)


func test_exit_is_a_frame_not_a_slab() -> void:
	var scene: Node3D = await _load()
	for n: Node in scene.get_node("ExitRun").find_children("ExitFrame*", "CSGBox3D", false, false):
		var size: Vector3 = (n as CSGBox3D).size
		if size.x > 1.0 and size.y > 1.0:
			fail("%s is a solid glowing slab %s" % [n.name, size])
	_free(scene)


func _load() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await tree.process_frame
	return scene


func _free(scene: Node3D) -> void:
	scene.get_parent().remove_child(scene)
	scene.free()
