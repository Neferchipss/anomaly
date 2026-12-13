extends RefCounted
## Headless tests for the Core's model (Task #850): `core.glb` loads, the glb's petal, valve and
## iris parts are the ones BossCore moves, the three valve hitboxes sit on the valves, and petals can
## be hidden one by one. The primitive greybox is gone.

const CoreScene := preload("res://enemies/boss/boss_core.tscn")
const GLB_PATH := "res://art/enemies/boss/core.glb"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_glb_loads_headless_with_every_named_part() -> void:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(GLB_PATH)
	if bytes.is_empty():
		fail("core.glb is missing or empty")
		return
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, GLB_PATH.get_base_dir(), state) != OK:
		fail("core.glb did not parse")
		return
	var scene: Node = doc.generate_scene(state)
	var names: Array[String] = ["body", "iris", "iris_lid_up", "iris_lid_down"]
	for i: int in 4:
		names.append("petal_%d" % i)
	for i: int in 3:
		names.append("valve_%d" % i)
		names.append("valve_%d_broken" % i)
	for part_name: String in names:
		if scene.find_child(part_name, true, false) == null:
			fail("core.glb has no part %s" % part_name)
	scene.free()


func test_core_uses_the_glb_parts_not_primitives() -> void:
	var root := _arena()
	var core: BossCore = CoreScene.instantiate()
	root.add_child(core)
	# the core builds its petals in _ready, which runs on the next frame when
	# this file is the first one in a run
	await Engine.get_main_loop().process_frame
	if core.get_petals().size() != 4:
		fail("expected 4 petals")
	for i: int in 4:
		var petal: Node3D = core.get_petals()[i]
		var mesh := _first_mesh(petal)
		if mesh == null or mesh.name != "petal_%d" % i:
			fail("Petal%d does not carry the glb's petal_%d" % [i, i])
		elif mesh.mesh is PrimitiveMesh:
			fail("Petal%d is a primitive mesh" % i)
	for i: int in 3:
		var valve: Node3D = core.get_node("Body/Valve%d" % i)
		var vent := valve.get_node_or_null(^"Vent") as MeshInstance3D
		if vent == null or vent.mesh is PrimitiveMesh or vent.mesh.get_surface_count() < 2:
			fail("Valve%d has no glb Vent" % i)
		# the hitbox sits on the valve: within 2 m of the vent mesh's centre
		var centre: Vector3 = vent.global_transform * vent.get_aabb().get_center()
		if core.get_valve_hitbox(i).global_position.distance_to(centre) > 2.0:
			fail("valve %d hitbox is %.2f m from its valve" % [i,
					core.get_valve_hitbox(i).global_position.distance_to(centre)])
	if core.find_child("Iris", true, false) == null:
		fail("no Iris node")
	_cleanup(root)


func test_valves_swap_to_broken_and_back() -> void:
	var root := _arena()
	var core: BossCore = CoreScene.instantiate()
	root.add_child(core)
	# the core builds its petals in _ready, which runs on the next frame when
	# this file is the first one in a run
	await Engine.get_main_loop().process_frame
	core.kill_valve(1)
	var valve: Node3D = core.get_node("Body/Valve1")
	if (valve.get_node(^"Vent") as Node3D).visible or not (valve.get_node(^"VentBroken") as Node3D).visible:
		fail("a destroyed valve did not swap to its broken mesh")
	core.reset()
	if not (valve.get_node(^"Vent") as Node3D).visible or (valve.get_node(^"VentBroken") as Node3D).visible:
		fail("reset did not restore the intact valve")
	_cleanup(root)


func test_petals_hide_one_by_one_and_the_iris_lids_open() -> void:
	var root := _arena()
	var core: BossCore = CoreScene.instantiate()
	root.add_child(core)
	# the core builds its petals in _ready, which runs on the next frame when
	# this file is the first one in a run
	await Engine.get_main_loop().process_frame
	for i: int in 4:
		core.get_petals()[i].visible = false
		for j: int in 4:
			if core.get_petals()[j].visible != (j > i):
				fail("hiding petal %d changed petal %d wrongly" % [i, j])
	var up := core.find_child("iris_lid_up", true, false) as Node3D
	var down := core.find_child("iris_lid_down", true, false) as Node3D
	core.open_iris(5.0)
	for _n: int in 90:
		await Engine.get_main_loop().physics_frame
	if up.rotation.x < deg_to_rad(90.0) or down.rotation.x > -deg_to_rad(90.0):
		fail("the iris lids did not swing open (up %.1f, down %.1f deg)" % [
				rad_to_deg(up.rotation.x), rad_to_deg(down.rotation.x)])
	_cleanup(root)


func _first_mesh(node: Node) -> MeshInstance3D:
	for child: Node in node.get_children():
		if child is MeshInstance3D:
			return child as MeshInstance3D
	return null


func _arena() -> Node3D:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	return root


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()
