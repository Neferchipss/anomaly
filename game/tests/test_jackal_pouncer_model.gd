extends RefCounted
## The Jackal Pouncer wears its glb (#411): the model loaded and the eight named parts exist.

const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const PARTS: Array[String] = ["body", "head", "arm_l", "arm_r", "leg_l", "leg_r", "bottle_l", "bottle_r"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_glb_loaded_with_all_parts_and_hitboxes_on_bottles() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var pouncer: Node3D = PouncerScene.instantiate()
	pouncer.set("ai_enabled", false)
	tree.root.add_child(pouncer)
	await tree.process_frame
	var visual := pouncer.get_node(^"VisualRoot") as JackalPouncerVisual
	var model: Node = visual.find_child("Model", true, false)
	if model == null or model.get_child_count() == 0:
		fail("the Pouncer glb did not load under VisualRoot/Model")
	else:
		for part: String in PARTS:
			if not model.find_child(part, true, false) is MeshInstance3D:
				fail("missing glb part %s" % part)
	if visual.find_child("Cranium", true, false) != null:
		fail("placeholder primitives are still built")
	if visual.get_body_meshes().is_empty():
		fail("get_body_meshes() is empty")
	for pair: Array in [["BottleL", "bottle_l"], ["BottleR", "bottle_r"]]:
		var wp := pouncer.find_child(pair[0], true, false) as Node3D
		var mesh := pouncer.find_child(pair[1], true, false) as Node3D
		if wp == null or mesh == null:
			fail("%s weakpoint or its bottle mesh missing" % pair[0])
		elif wp.global_position.distance_to(mesh.global_position) > 0.01:
			fail("%s hitbox is not on its bottle mesh" % pair[0])
	visual.burst_bottle(&"bottle_left")
	var left := pouncer.find_child("bottle_l", true, false) as Node3D
	if left == null or left.visible:
		fail("a burst bottle must hide its mesh")
	pouncer.queue_free()
