extends RefCounted

const WRECK := preload("res://levels/props/wreck_backdrop.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_scale_factor_sets_share_of_sky() -> void:
	var wreck: Node3D = WRECK.instantiate()
	var half_fov_tan: float = tan(deg_to_rad(wreck.view_fov_deg) * 0.5)
	for share: float in [0.2, 0.35, 0.5, 0.75]:
		wreck.scale_factor = share
		var height: float = wreck.scale.y * wreck.MODEL_HEIGHT_M
		var got: float = height / (wreck.view_distance_m * half_fov_tan)
		if not is_equal_approx(got, share):
			fail("scale_factor %.2f fills %.3f of the sky" % [share, got])
	wreck.free()


func test_model_is_in_budget_and_ignores_fog() -> void:
	var wreck: Node3D = WRECK.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(wreck)
	var meshes: Array[Node] = wreck.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		fail("no mesh loaded from wreck_backdrop.glb")
	var triangles := 0
	var bounds := AABB()
	var first := true
	for node: Node in meshes:
		var mesh_node := node as MeshInstance3D
		for i: int in mesh_node.mesh.get_surface_count():
			var arrays: Array = mesh_node.mesh.surface_get_arrays(i)
			triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var material := mesh_node.get_surface_override_material(i) as ShaderMaterial
			if material == null or not material.shader.code.contains("fog_disabled"):
				fail("surface %d does not use the fog-exempt shader" % i)
		bounds = mesh_node.mesh.get_aabb() if first else bounds.merge(mesh_node.mesh.get_aabb())
		first = false
	# The model is joined per material zone, so the height is that of all zones together.
	if absf(bounds.size.y - wreck.MODEL_HEIGHT_M) > 0.5:
		fail("model is %.1f m tall, the sky share assumes %.1f" % [bounds.size.y, wreck.MODEL_HEIGHT_M])
	# Horizon hero budget (#947): the team robot, 25k-35k triangles.
	if triangles > 35000 or triangles < 25000:
		fail("%d triangles, budget is 25000-35000" % triangles)
	wreck.get_parent().remove_child(wreck)
	wreck.free()
