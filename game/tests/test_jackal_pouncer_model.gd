extends RefCounted
## The Jackal Pouncer wears its rigged glb (#411, #1013): the skinned body and the two bottle meshes
## exist, and each bottle weakpoint rides the `spine_03` bone through a `BoneAttachment3D`.

const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const PARTS: Array[String] = ["body", "bottle_l", "bottle_r"]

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
			var mesh := model.find_child(part, true, false) as MeshInstance3D
			if mesh == null:
				fail("missing glb part %s" % part)
			elif mesh.skin == null or mesh.get_parent() is not Skeleton3D:
				fail("%s is not skinned to the skeleton" % part)
	if visual.find_child("Cranium", true, false) != null:
		fail("placeholder primitives are still built")
	if visual.get_body_meshes().is_empty():
		fail("get_body_meshes() is empty")
	for pair: Array in [["BottleL", "bottle_l"], ["BottleR", "bottle_r"]]:
		var wp := pouncer.find_child(pair[0], true, false) as Node3D
		var mesh := pouncer.find_child(pair[1], true, false) as MeshInstance3D
		if wp == null or mesh == null:
			fail("%s weakpoint or its bottle mesh missing" % pair[0])
			continue
		if wp.get_parent() is not BoneAttachment3D:
			fail("%s weakpoint does not ride a bone" % pair[0])
		# The bottle is skinned wholly to spine_03: where its centre is under the bone's current pose.
		var skeleton := mesh.get_parent() as Skeleton3D
		var bone: int = skeleton.find_bone("spine_03")
		var skinned: Transform3D = skeleton.get_bone_global_pose(bone) * skeleton.get_bone_global_rest(bone).affine_inverse()
		var centre: Vector3 = skeleton.global_transform * (skinned * (mesh.transform * mesh.get_aabb().get_center()))
		if wp.global_position.distance_to(centre) > 0.05:
			fail("%s hitbox is not on its bottle (%s vs %s)" % [pair[0], wp.global_position, centre])
	visual.burst_bottle(&"bottle_left")
	var left := pouncer.find_child("bottle_l", true, false) as Node3D
	if left == null or left.visible:
		fail("a burst bottle must hide its mesh")
	pouncer.queue_free()
