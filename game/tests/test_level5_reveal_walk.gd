extends RefCounted
## #2158: in the assembled Level 5 no wall that closes a join is a flat placeholder material, and the boss
## hall's brick is turned down so the Heart stands out.

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_join_walls_are_painted_and_the_hall_brick_is_calmed() -> void:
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
	var shell := level.get_node(^"BossHall/BakedMeshes/Baked_Hall") as MeshInstance3D
	var mat := shell.get_surface_override_material(0) as ShaderMaterial
	if mat == null or float(mat.get_shader_parameter("paint_strength")) > 0.25:
		fail("the boss hall walls still carry the full brick paint behind the Heart")
	tree.root.remove_child(level)
	level.free()
