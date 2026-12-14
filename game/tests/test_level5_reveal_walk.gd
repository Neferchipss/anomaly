extends RefCounted
## #2158: in the assembled Level 5 no wall that closes a join is a flat placeholder material, and the boss
## hall keys its Heart with a warm-white light that the phases do not touch.

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_join_walls_are_painted_and_the_heart_has_its_own_light() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level := (load("res://levels/level5/level_5.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await tree.process_frame
	await tree.process_frame
	var walls: int = 0
	for path: String in ["IntakeWalls", "CatwalkPatch"]:
		for n: Node in level.get_node(path).find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			walls += 1
			for i: int in mi.mesh.get_surface_count():
				if not mi.get_active_material(i) is ShaderMaterial:
					fail("%s/%s surface %d is a flat material" % [path, mi.name, i])
	if walls < 7:
		fail("only %d join walls found" % walls)
	var key := level.get_node_or_null(^"BossHall/HallDressing/HeartKey") as SpotLight3D
	if key == null:
		fail("the boss hall has no key light on the Heart")
	elif key.is_in_group(&"boss_hall_light") or not key.light_color.is_equal_approx(Color(1.0, 0.93, 0.82)):
		fail("the Heart's key light must be warm white and outside the hall's phase group")
	tree.root.remove_child(level)
	level.free()
