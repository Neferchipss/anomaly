extends RefCounted
## The Jackal Claw art asset (#340): named rigid parts, budget, scale and weakpoint placement.

const GLB_PATH := "res://art/enemies/jackal_claw/jackal_claw.glb"
const LOADER := preload("res://art/weapons/glb_loader.gd")
const PART_PARENTS := {
	"head": "body",
	"mask": "head",
	"claw_l": "body",
	"claw_r": "body",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_parts_budget_scale_and_mask() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var model: Node3D = LOADER.new()
	model.glb_path = GLB_PATH
	tree.root.add_child(model)
	await tree.process_frame

	var parts := {}
	for part: String in ["body", "head", "mask", "claw_l", "claw_r", "leg_l", "leg_r"]:
		var node := model.find_child(part, true, false) as MeshInstance3D
		if node == null:
			fail("missing part %s" % part)
		else:
			parts[part] = node

	if parts.size() == 7:
		for child: String in PART_PARENTS:
			if parts[child].get_parent() != parts[PART_PARENTS[child]]:
				fail("%s should hang from %s" % [child, PART_PARENTS[child]])
		var triangles := 0
		var top := 0.0
		var bottom := 10.0
		for node: MeshInstance3D in parts.values():
			for i: int in node.mesh.get_surface_count():
				var indices: PackedInt32Array = node.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
				triangles += indices.size() / 3
			var box: AABB = node.global_transform * node.get_aabb()
			top = maxf(top, box.end.y)
			bottom = minf(bottom, box.position.y)
		if triangles < 8000 or triangles > 15000:
			fail("triangles %d outside the 8k-15k budget" % triangles)
		if absf(bottom) > 0.02 or top < 1.65 or top > 1.85:
			fail("height should run from the floor to ~1.75 m, got %.2f..%.2f" % [bottom, top])
		var mask: MeshInstance3D = parts["mask"]
		var centre: Vector3 = mask.global_transform * mask.get_aabb().get_center()
		# MaskHitbox in jackal_claw.tscn: sphere radius 0.30 at (0, 1.26, -0.50).
		if centre.distance_to(Vector3(0.0, 1.26, -0.50)) > 0.30:
			fail("mask centre %s is outside the weakpoint sphere" % centre)
		if parts["claw_l"].global_position.x >= 0.0 or parts["claw_r"].global_position.x <= 0.0:
			fail("claw_l belongs on -X and claw_r on +X")

	tree.root.remove_child(model)
	model.free()
