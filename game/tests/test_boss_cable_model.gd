extends RefCounted
## Headless tests for the modelled siphon cable (#852): siphon_cable.glb loads, the anchor's weakpoint
## surface is amber, four cables share one mesh resource, and cut() still fires once.

const CableScene := preload("res://enemies/boss/boss_cable.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _make_cables(root: Node3D, count: int) -> Array[BossCable]:
	var out: Array[BossCable] = []
	for i: int in count:
		var cable: BossCable = CableScene.instantiate()
		cable.position = Vector3(float(i) * 6.0, 0.0, 0.0)
		root.add_child(cable)
		cable.set_process(false)
		cable.set_core_point(Vector3(0.0, 3.0, 0.0))
		out.append(cable)
	return out


func _make_root() -> Node3D:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	return root


func _free(root: Node3D) -> void:
	root.get_parent().remove_child(root)
	root.free()


func test_glb_loads_headless() -> void:
	var meshes: Dictionary = BossCable.get_model_meshes()
	for key: String in ["segment", "end_clamp", "anchor", "anchor_broken"]:
		if not meshes.has(key) or not (meshes[key] is Mesh):
			fail("siphon_cable.glb should give a '%s' mesh" % key)


func test_anchor_weakpoint_mesh_is_amber() -> void:
	var root := _make_root()
	var cable: BossCable = _make_cables(root, 1)[0]
	var mi: MeshInstance3D = cable.get_node("Anchor/AnchorMesh")
	if mi.mesh == null or mi.mesh != BossCable.get_model_meshes().get("anchor"):
		fail("AnchorMesh should be the model's anchor")
	else:
		var idx: int = BossCable.surface_index(mi.mesh, "siphon_weakpoint")
		var mat := mi.get_surface_override_material(idx) as StandardMaterial3D
		if idx < 0 or mat == null:
			fail("the anchor has no weakpoint surface with an override")
		elif mat.albedo_color != BossCable.AMBER:
			fail("weakpoint must be amber #ffb21f, got %s" % mat.albedo_color)
	_free(root)


func test_four_cables_share_one_mesh_resource() -> void:
	var root := _make_root()
	var cables := _make_cables(root, 4)
	var seg_mesh: Mesh = cables[0].get_segment_meshes()[0].mesh
	if cables[0]._rig != null:
		# #1015: the rigged glb draws the rope; the procedural segments carry only the chain's pose and draw nothing
		if seg_mesh != null:
			fail("with the rig, the procedural segments draw nothing")
		if (cables[0]._rig_body as MeshInstance3D).mesh != (cables[1]._rig_body as MeshInstance3D).mesh:
			fail("every rig shares one mesh resource")
	elif seg_mesh == null or seg_mesh is CylinderMesh:
		fail("segments should use the glb mesh, not a primitive")
	for cable: BossCable in cables:
		for seg: MeshInstance3D in cable.get_segment_meshes():
			if seg.mesh != seg_mesh:
				fail("every segment of every cable shares one mesh resource")
				break
		if (cable.get_node("Anchor/AnchorMesh") as MeshInstance3D).mesh != \
				(cables[0].get_node("Anchor/AnchorMesh") as MeshInstance3D).mesh:
			fail("the four anchors share one mesh resource")
	_free(root)


func test_cut_fires_once_and_swaps_to_broken_anchor() -> void:
	var root := _make_root()
	var cable: BossCable = _make_cables(root, 1)[0]
	var cuts: Array[int] = [0]
	cable.cut.connect(func() -> void: cuts[0] += 1)
	cable.kill_weakpoint()
	cable.kill_weakpoint()
	cable.get_node("Damageable").apply_damage(500.0, null, true)
	if cuts[0] != 1:
		fail("cut() must fire once, got %d" % cuts[0])
	var mi: MeshInstance3D = cable.get_node("Anchor/AnchorMesh")
	if mi.mesh != BossCable.get_model_meshes().get("anchor_broken"):
		fail("a cut cable shows the broken anchor")
	_free(root)


func test_taut_tints_only_the_rope() -> void:
	var root := _make_root()
	var cable: BossCable = _make_cables(root, 1)[0]
	cable.set_taut(true)
	for i: int in 80:
		cable.advance(0.02)
	if cable._rig != null:
		var tinted: bool = false
		for rig_mat: ShaderMaterial in cable._rig_cable_mats:
			var c: Color = rig_mat.get_shader_parameter(&"albedo_color")
			tinted = tinted or not c.is_equal_approx(BossCable.CABLE_COLOR)
		if not tinted:
			fail("a taut cable should lighten its rope surface")
		_free(root)
		return
	var seg: MeshInstance3D = cable.get_segment_meshes()[0]
	var idx: int = BossCable.surface_index(seg.mesh, "siphon_cable")
	var mat := seg.get_surface_override_material(idx) as StandardMaterial3D
	if mat == null or mat.albedo_color.is_equal_approx(BossCable.CABLE_COLOR):
		fail("a taut cable should lighten its rope surface")
	_free(root)
