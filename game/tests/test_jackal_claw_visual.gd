extends RefCounted
## The in-game Jackal Claw wears `jackal_claw.glb` (#341): parts present and wired to the
## hit flash, parry tells, mask pop and weakpoint hitbox.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PARTS: Array[String] = ["body", "head", "mask", "claw_l", "claw_r"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_claw_wears_the_glb() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	tree.root.add_child(claw)
	await tree.process_frame

	var visual: Node3D = claw.get_node(^"VisualRoot") as Node3D
	var parts := {}
	for part: String in PARTS:
		var mesh := visual.find_child(part, true, false) as MeshInstance3D
		if mesh == null or not mesh.mesh is ArrayMesh:
			fail("glb part %s did not load" % part)
		else:
			parts[part] = mesh

	if parts.size() == PARTS.size():
		var body_meshes: Array = visual.call(&"get_body_meshes")
		if not body_meshes.has(parts["body"]) or not body_meshes.has(parts["head"]) or body_meshes.has(parts["mask"]):
			fail("hit flash should cover body and head, not the mask")
		if visual.call(&"get_left_claw_meshes") != [parts["claw_l"]]:
			fail("left parry tell should glint on claw_l")
		if visual.call(&"get_right_claw_meshes") != [parts["claw_r"]]:
			fail("right parry tell should glint on claw_r")
		var mask: MeshInstance3D = parts["mask"]
		var centre: Vector3 = claw.to_local(_posed_centre(mask))
		var hitbox: Node3D = claw.get_node(^"MaskHitbox") as Node3D
		if centre.distance_to(hitbox.position) > 0.08:
			fail("MaskHitbox %s is not centred on the mask %s" % [hitbox.position, centre])
		var gore_was: bool = Tune.data.gore_enabled
		Tune.data.gore_enabled = true
		visual.call(&"play_death", true)
		Tune.data.gore_enabled = gore_was
		if mask.visible or (parts["head"] as MeshInstance3D).visible:
			fail("a mask kill should pop the mask and gib the head")

	tree.root.remove_child(claw)
	claw.free()


## World centre of a skinned mesh as its skeleton poses it (the mesh's own AABB is the rest pose).
func _posed_centre(mi: MeshInstance3D) -> Vector3:
	var skeleton := mi.get_node(mi.skeleton) as Skeleton3D
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per_vertex: int = bones.size() / verts.size()
	var binds: Array[Transform3D] = []
	for i: int in mi.skin.get_bind_count():
		var bone: int = skeleton.find_bone(mi.skin.get_bind_name(i))
		if bone < 0:
			bone = mi.skin.get_bind_bone(i)
		binds.append(skeleton.get_bone_global_pose(bone) * mi.skin.get_bind_pose(i))
	var box := AABB()
	for v: int in verts.size():
		var at := Vector3.ZERO
		for k: int in per_vertex:
			at += (binds[bones[v * per_vertex + k]] * verts[v]) * weights[v * per_vertex + k]
		box = AABB(at, Vector3.ZERO) if v == 0 else box.expand(at)
	return skeleton.global_transform * box.get_center()
