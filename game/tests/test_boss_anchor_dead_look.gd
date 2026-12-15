extends RefCounted
## #2392: a retired cable's anchor goes dark like a shot-out one. The boss's death snaps each cable with
## `reset()` then `retire()`, and no anchor may glow amber after that; Retry's `reset()` brings back the
## intact, amber anchor.

const CableScene := preload("res://enemies/boss/boss_cable.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _make_cable() -> Array:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var cable: BossCable = CableScene.instantiate()
	root.add_child(cable)
	cable.set_process(false)
	cable.set_core_point(Vector3(0.0, 3.0, 0.0))
	return [root, cable]


func _free(root: Node3D) -> void:
	root.get_parent().remove_child(root)
	root.free()


func _anchor_mat(cable: BossCable) -> StandardMaterial3D:
	return cable.get(&"_anchor_mat") as StandardMaterial3D


func _mesh(cable: BossCable) -> Mesh:
	return (cable.get_node("Anchor/AnchorMesh") as MeshInstance3D).mesh


func test_a_retired_anchor_is_dark_and_broken() -> void:
	var made: Array = _make_cable()
	var cable: BossCable = made[1]
	cable.reset()
	cable.retire()
	var mat: StandardMaterial3D = _anchor_mat(cable)
	if cable.is_weakpoint_lit():
		fail("a retired anchor still reads as lit")
	if mat == null or mat.emission_enabled:
		fail("a retired anchor still glows")
	elif mat.albedo_color != BossCable.DEAD_ANCHOR:
		fail("a retired anchor should be the dead colour %s, got %s" % [BossCable.DEAD_ANCHOR, mat.albedo_color])
	var broken: Variant = BossCable.get_model_meshes().get("anchor_broken")
	if broken != null and _mesh(cable) != broken:
		fail("a retired anchor should show the broken housing")
	_free(made[0])


func test_reset_after_retire_brings_the_intact_amber_anchor_back() -> void:
	var made: Array = _make_cable()
	var cable: BossCable = made[1]
	cable.reset()
	cable.retire()
	cable.reset()
	var mat: StandardMaterial3D = _anchor_mat(cable)
	if not cable.is_weakpoint_lit() or mat == null or not mat.emission_enabled:
		fail("after Retry's reset the anchor should glow again")
	elif mat.albedo_color != BossCable.AMBER:
		fail("after reset the anchor should be amber, got %s" % mat.albedo_color)
	var intact: Variant = BossCable.get_model_meshes().get("anchor")
	if intact != null:
		if _mesh(cable) != intact:
			fail("after reset the anchor should show the intact housing")
		else:
			var mi: MeshInstance3D = cable.get_node("Anchor/AnchorMesh")
			var idx: int = BossCable.surface_index(intact, "siphon_weakpoint")
			if idx < 0 or mi.get_surface_override_material(idx) != mat:
				fail("after reset the weakpoint surface should carry the amber material again")
	_free(made[0])
