extends RefCounted
## #904: the padlock wears the SAM 3D model, and its amber weakpoint sits on the model's disc.

const PadlockScene := preload("res://systems/secret/secret_padlock.tscn")
## The painted disc's island on the model's texture, as a fraction of the texture size.
const DISC_UV := Vector2(204.0, 123.0) / 512.0
const DISC_UV_RADIUS: float = 30.0 / 512.0
const TOLERANCE_M: float = 0.03

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_weakpoint_is_on_the_models_disc() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var lock: Node3D = PadlockScene.instantiate()
	tree.root.add_child(lock)
	await tree.process_frame

	var meshes: Array[Node] = lock.get_node("Model").find_children("*", "MeshInstance3D", true, false)
	var mi := meshes[0] as MeshInstance3D
	var to_lock: Transform3D = lock.global_transform.affine_inverse() * mi.global_transform
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var box := AABB()
	var count: int = 0
	for i: int in verts.size():
		if uvs[i].distance_to(DISC_UV) > DISC_UV_RADIUS or (to_lock.basis * normals[i]).normalized().z < 0.7:
			continue
		var p: Vector3 = to_lock * verts[i]
		box = AABB(p, Vector3.ZERO) if count == 0 else box.expand(p)
		count += 1
	if count < 8:
		fail("the model's front disc was not found (%d vertices)" % count)
	else:
		var weak: Node3D = lock.get_node("Weakpoint")
		var off: float = weak.position.distance_to(box.get_center())
		if off > TOLERANCE_M:
			fail("weakpoint is %.3f m from the disc centre %s" % [off, box.get_center()])

	if (lock.get_node("Model") as CollisionObject3D).collision_layer != 0:
		fail("the model's own collision box would block shots at the weakpoint")
	lock.queue_free()
