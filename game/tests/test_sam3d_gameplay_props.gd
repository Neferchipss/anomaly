extends RefCounted
## #928: the Secret hatch, the grapple anchor and the sealed vent wear their SAM 3D models, and the
## grapple point's origin (the snap point) sits at the ring's centre.

const PocketScene := preload("res://systems/secret/secret_pocket.tscn")
const GrappleScene := preload("res://levels/props/grapple_point.tscn")
const MODEL_DIR := "res://art/props/sam3d/"
const TOLERANCE_M: float = 0.03
## The anchor's block ends at 0.52 m on the model; everything above it is the ring (and its studs).
const RING_FROM_Y: float = 0.52

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _uses_model(root: Node, model_name: String) -> bool:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		# The lift's own mesh, or a low-poly copy of it (tools/proof/sam3d_lowpoly.gd tags it with its source).
		if mesh.resource_path.begins_with(MODEL_DIR + model_name) or str(mesh.get_meta(&"sam3d_source", "")) == model_name:
			return true
	return false


func test_grapple_point_uses_anchor_and_snaps_to_ring() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var point: Node3D = GrappleScene.instantiate()
	tree.root.add_child(point)
	await tree.process_frame
	if not _uses_model(point, "grapple_anchor"):
		fail("grapple point does not use grapple_anchor.glb")
	var meshes: Array[Node] = point.get_node("VisualRoot/Model").find_children("*", "MeshInstance3D", true, false)
	var mi := meshes[0] as MeshInstance3D
	var to_point: Transform3D = point.global_transform.affine_inverse() * mi.global_transform
	var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ring := AABB()
	var count: int = 0
	for v: Vector3 in verts:
		var m: Vector3 = v
		if m.y < RING_FROM_Y:
			continue
		var p: Vector3 = to_point * v
		ring = AABB(p, Vector3.ZERO) if count == 0 else ring.expand(p)
		count += 1
	if count < 8:
		fail("the anchor's ring was not found (%d vertices)" % count)
	else:
		var off: float = ring.get_center().length()
		if off > TOLERANCE_M:
			fail("snap point is %.3f m from the ring centre %s" % [off, ring.get_center()])
	point.queue_free()


func test_pocket_door_and_vent_use_models() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var pocket: Node3D = PocketScene.instantiate()
	pocket.set("tool", &"satchel")
	tree.root.add_child(pocket)
	await tree.process_frame
	if not _uses_model(pocket.get_node("Door"), "hatch"):
		fail("pocket door does not use hatch.glb")
	if not _uses_model(pocket.get_node("Door/VentPlate"), "sealed_vent"):
		fail("vent plate does not use sealed_vent.glb")
	pocket.queue_free()
