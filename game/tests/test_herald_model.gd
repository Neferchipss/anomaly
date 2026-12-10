extends RefCounted
## The Herald wears NEFER's glb (#849): parts, 8k-tri budget, crown hitbox on the crown, broken crown swap.

const HERALD_SCENE := preload("res://enemies/herald/herald.tscn")
const GLB_PATH := "res://art/enemies/herald/herald.glb"
const LOADER := preload("res://art/weapons/glb_loader.gd")
const MAX_TRIS := 8000

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tris(node: MeshInstance3D) -> int:
	var total := 0
	for i: int in node.mesh.get_surface_count():
		var indices: PackedInt32Array = node.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
		total += indices.size() / 3
	return total


func test_glb_parts_and_budget() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var model: Node3D = LOADER.new()
	model.glb_path = GLB_PATH
	tree.root.add_child(model)
	await tree.process_frame
	var shown := 0
	for part: String in ["body", "stilt_l", "stilt_r", "horn_crown", "horn_crown_broken"]:
		var node := model.find_child(part, true, false) as MeshInstance3D
		if node == null:
			fail("missing part %s" % part)
			continue
		if node.mesh.get_surface_count() != 1:
			fail("%s should be one surface, has %d" % [part, node.mesh.get_surface_count()])
		if part != "horn_crown_broken":
			shown += _tris(node)
	if shown > MAX_TRIS:
		fail("%d tris shown, budget %d" % [shown, MAX_TRIS])
	model.queue_free()


func test_visual_crown_hitbox_and_break() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var herald: Node3D = HERALD_SCENE.instantiate()
	tree.root.add_child(herald)
	await tree.process_frame
	var visual: HeraldVisual = herald.call(&"get_visual")
	if visual.get_model() == null or visual.horn_crown == null or visual.horn_crown_broken == null:
		fail("the visual did not build from the glb")
		herald.queue_free()
		return
	if visual.get_body_meshes().is_empty():
		fail("body meshes empty")
	if not visual.horn_crown.visible or visual.horn_crown_broken.visible:
		fail("the broken crown must be hidden until the crown breaks")
	visual.update_pose(0.016, 1.0)
	var hitbox: Node3D = herald.call(&"get_crown_hitbox")
	var crown_centre: Vector3 = visual.get_crown_world_position()
	if hitbox.global_position.distance_to(crown_centre) > 0.05:
		fail("crown hitbox %s is not on horn_crown %s" % [hitbox.global_position, crown_centre])
	if crown_centre.y < 2.7 or crown_centre.y > 3.6:
		fail("crown should sit at the top of the 3.5 m model, got %s" % crown_centre)
	if herald.call(&"get_cable_origin").distance_to(crown_centre) > 0.05:
		fail("cables must leave from the crown")
	# Stilts swing while walking.
	var before: float = visual.stilt_l.rotation.x
	for i: int in 30:
		visual.update_pose(0.016, 1.0)
		await tree.process_frame
	if is_equal_approx(before, visual.stilt_l.rotation.x) and is_equal_approx(visual.stilt_r.rotation.x, 0.0):
		fail("stilts did not swing")
	visual.break_crown()
	if visual.horn_crown.visible or not visual.horn_crown_broken.visible:
		fail("break_crown should swap to horn_crown_broken")
	herald.queue_free()
