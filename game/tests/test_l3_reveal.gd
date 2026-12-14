extends RefCounted
## #2156: the reveal pass on the assembled Level 3 (slag surface, readable Foundry steel, lighter Rampart, exit door).

const SCENE_PATH := "res://levels/level3/level_3.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_reveal_pass_paints_the_level_and_adds_no_collision() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level := (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await tree.process_frame

	var slag: Array[Node] = level.get_node(^"A1Foundry").find_children("BakedMesh_*m_slag", "MeshInstance3D", true, false)
	if slag.is_empty():
		fail("the Foundry has no slag mesh")
	for node: Node in slag:
		if not (node as MeshInstance3D).material_override is ShaderMaterial:
			fail("slag is still one flat slab: %s" % node.name)

	for node: Node in level.get_node(^"A1Foundry").find_children("BakedMesh_*m_truss", "MeshInstance3D", true, false):
		var steel := (node as MeshInstance3D).material_override as ShaderMaterial
		if steel == null or (steel.get_shader_parameter(&"albedo_color") as Color).r < 0.4:
			fail("truss %s is still near-black" % node.get_parent().name)

	var wall := level.get_node(^"A1CheckpointRampart/Geometry/Walls/BakedMeshes/BakedMesh_0_m_wallLo") as MeshInstance3D
	var was := wall.mesh.surface_get_material(0) as ShaderMaterial
	var now := wall.material_override as ShaderMaterial
	if now == null or (now.get_shader_parameter(&"albedo_color") as Color).r <= (was.get_shader_parameter(&"albedo_color") as Color).r:
		fail("the Rampart wall is not lighter than the piece's own paint")

	var doors: Array[Node] = level.get_node(^"ExitRun").find_children("RevealDoor*", "MeshInstance3D", false, false)
	if doors.size() != 8:
		fail("expected the 8 parts of the exit door, got %d" % doors.size())
	for node: Node in doors:
		if node.get_child_count() != 0:
			fail("the exit door must be picture only, %s has children" % node.name)

	level.free()
