extends RefCounted
## The machine band seen through the boss hall ceiling (#1116): boss_machine.glb loads and stays in budget,
## boss_machine.tscn loops (set_time(0) == set_time(period)), and nothing in it can collide.

const GLB_PATH := "res://art/env/level5/boss_machine/boss_machine.glb"
const SCENE_PATH := "res://art/env/level5/boss_machine/boss_machine.tscn"
const MAX_TRIS := 30000

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _load_glb() -> Node:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(GLB_PATH)
	if bytes.is_empty() or doc.append_from_buffer(bytes, GLB_PATH.get_base_dir(), state) != OK:
		return null
	return doc.generate_scene(state)


func _make_machine() -> Node3D:
	if not ResourceLoader.exists(SCENE_PATH):
		fail("missing " + SCENE_PATH)
		return null
	var machine := (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(machine)
	return machine


func _free(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _pose(machine: Node3D) -> Dictionary:
	var out: Dictionary = {}
	for n: Node in machine.find_children("*", "Node3D", true, false):
		out[String(machine.get_path_to(n))] = (n as Node3D).transform
	return out


func _differing(a: Dictionary, b: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in a:
		if not b.has(key) or not (a[key] as Transform3D).is_equal_approx(b[key]):
			out.append(key)
	return out


func test_glb_loads_with_one_material_and_in_budget() -> void:
	var inst := _load_glb()
	if inst == null:
		fail("boss_machine.glb does not load")
		return
	var tris: int = 0
	var materials: Dictionary = {}
	for n: Node in inst.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(s)
			tris += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			materials[mesh.surface_get_material(s).resource_name] = true
	if tris <= 0 or tris > MAX_TRIS:
		fail("band must be 1..%d triangles, got %d" % [MAX_TRIS, tris])
	if materials.keys() != ["boss_machine_palette"]:
		fail("one palette material expected, got %s" % [materials.keys()])
	inst.free()


func test_set_time_loops_and_scrolls() -> void:
	var machine := _make_machine()
	if machine == null:
		return
	var period: float = machine.get("PERIOD_S")
	machine.call("set_time", 0.0)
	var at_zero := _pose(machine)
	machine.call("set_time", 7.3)
	var moved := _differing(at_zero, _pose(machine))
	for node_name: String in ["copy_0", "copy_0/gear_0", "copy_0/gear_1", "copy_0/chain", "copy_0/piston_0"]:
		if not _has_suffix(moved, node_name):
			fail("%s should move between t=0 and t=7.3" % node_name)
	machine.call("set_time", period)
	var off := _differing(at_zero, _pose(machine))
	if at_zero.is_empty() or not off.is_empty():
		fail("set_time(0) and set_time(%s) must be the same pose, differ at %s" % [period, off])
	_free(machine)


func _has_suffix(paths: Array[String], suffix: String) -> bool:
	for p: String in paths:
		if p == suffix or p.ends_with("/" + suffix):
			return true
	return false


func test_two_copies_stay_end_to_end() -> void:
	var machine := _make_machine()
	if machine == null:
		return
	var tile: float = machine.get("TILE_M")
	for t: float in [0.0, 11.0, 23.5, 39.9]:
		machine.call("set_time", t)
		var a := machine.get_node("copy_0") as Node3D
		var b := machine.get_node("copy_1") as Node3D
		if not is_equal_approx(a.position.x - b.position.x, tile):
			fail("copies must sit one tile apart at t=%s" % t)
		# the 20 m window under the root is always covered
		if b.position.x - tile * 0.5 > -tile * 0.5 + 0.001 or a.position.x + tile * 0.5 < tile * 0.5 - 0.001:
			fail("the middle %s m must stay covered at t=%s" % [tile, t])
	_free(machine)


func test_no_collision_anywhere() -> void:
	var machine := _make_machine()
	if machine == null:
		return
	var nodes: Array[Node] = [machine]
	nodes.append_array(machine.find_children("*", "", true, false))
	for n: Node in nodes:
		if n is CollisionObject3D or n is CollisionShape3D or n is CollisionPolygon3D or n is CSGShape3D:
			fail("%s must not collide" % n.name)
	_free(machine)
