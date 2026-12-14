extends RefCounted

const WRECK := preload("res://levels/props/wreck_backdrop.tscn")
## The shares of the sky the three levels ask for (#2065).
const LEVELS := {
	"res://levels/level1/level_1.tscn": 0.35,
	"res://levels/level2/level_2.tscn": 0.50,
	"res://levels/level3/level_3.tscn": 0.65,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_scale_factor_sets_share_of_sky() -> void:
	var wreck: Node3D = WRECK.instantiate()
	var half_fov_tan: float = tan(deg_to_rad(wreck.view_fov_deg) * 0.5)
	for share: float in [0.2, 0.35, 0.5, 0.65]:
		wreck.scale_factor = share
		var height: float = wreck.scale.y * wreck.MODEL_HEIGHT_M
		var got: float = height / (wreck.view_distance_m * half_fov_tan)
		if not is_equal_approx(got, share):
			fail("scale_factor %.2f fills %.3f of the sky" % [share, got])
	wreck.free()


func test_levels_fill_35_50_65_percent_of_the_sky() -> void:
	for path: String in LEVELS:
		var level: Node = (load(path) as PackedScene).instantiate()
		var wreck: Node3D = level.get_node("WreckBackdrop") as Node3D
		if not is_equal_approx(wreck.get("scale_factor"), LEVELS[path]):
			fail("%s: the wreck fills %.2f, want %.2f" % [path, wreck.get("scale_factor"), LEVELS[path]])
		level.free()


func test_model_is_in_budget_grounded_and_ignores_fog() -> void:
	var wreck: Node3D = _spawn()
	var meshes: Array[Node] = wreck.get_node("Model").find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		fail("no mesh loaded from wreck_backdrop.glb")
	var triangles := 0
	var body := AABB()
	var first := true
	for node: Node in meshes:
		var mesh_node := node as MeshInstance3D
		var is_cable := false
		for i: int in mesh_node.mesh.get_surface_count():
			var arrays: Array = mesh_node.mesh.surface_get_arrays(i)
			triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var material := mesh_node.get_surface_override_material(i) as ShaderMaterial
			if material == null or not material.shader.code.contains("fog_disabled"):
				fail("surface %d does not use the fog-exempt shader" % i)
			var source: Material = mesh_node.mesh.surface_get_material(i)
			is_cable = is_cable or (source != null and source.resource_name == "wreck_cable")
		if not is_cable:
			body = mesh_node.mesh.get_aabb() if first else body.merge(mesh_node.mesh.get_aabb())
			first = false
	# The body is the tallest thing: the sky share is its height above the ground.
	if absf(body.end.y - wreck.MODEL_HEIGHT_M) > 0.5:
		fail("the model reaches %.1f m, the sky share assumes %.1f" % [body.end.y, wreck.MODEL_HEIGHT_M])
	# Fallen: it lies wide rather than tall, with parts sunk in the sand but not lost under it.
	if body.position.y > -1.0 or body.position.y < -9.0:
		fail("the model's lowest point is %.1f, want parts part-sunk in the ground" % body.position.y)
	if body.size.x < 1.6 * wreck.MODEL_HEIGHT_M:
		fail("the fallen machine and its arm span only %.0f across" % body.size.x)
	if triangles >= 45000 or triangles < 25000:
		fail("%d triangles, budget is 25000-45000" % triangles)
	_despawn(wreck)


func test_four_to_six_black_cables_run_towards_the_viewer() -> void:
	var wreck: Node3D = _spawn(true)
	var cables: MeshInstance3D = wreck.get_node_or_null("Cables") as MeshInstance3D
	if cables == null:
		fail("no cables over the ridge")
	elif wreck.CABLES < 4 or wreck.CABLES > 6:
		fail("%d cables, want 4 to 6" % wreck.CABLES)
	_despawn(wreck)


func test_spine_is_amber_and_double_beats_every_2_4_s() -> void:
	var wreck: Node3D = _spawn()
	if not (wreck.COLOURS["wreck_core"][0] as Color).is_equal_approx(Color("ffb21f")):
		fail("the spine is not Amber #ffb21f")
	if not is_equal_approx(wreck.BEAT_PERIOD_S, 2.4):
		fail("the pump beats every %.2f s" % wreck.BEAT_PERIOD_S)
	var second: float = wreck.BEAT_SECOND_S
	if wreck.pulse_at(0.0) < 0.95 or wreck.pulse_at(second) < 0.7:
		fail("the two thuds are not bright")
	if wreck.pulse_at(second - 0.02) > 0.5 or wreck.pulse_at(1.8) > 0.3:
		fail("it does not dim between the thuds and the beats")
	if not is_equal_approx(wreck.pulse_at(2.4), wreck.pulse_at(0.0)):
		fail("the beat does not repeat every 2.4 s")
	_despawn(wreck)


func test_beat_signal_and_set_alive() -> void:
	var wreck: Node3D = _spawn()
	var beats: Array[int] = [0]
	wreck.beat.connect(func() -> void: beats[0] += 1)
	for i: int in 73:
		wreck.advance(0.1)
	if beats[0] != 3:
		fail("%d beats in 7.2 s, want 3" % beats[0])
	var core: ShaderMaterial = wreck._core_materials[0]
	wreck.set_alive(false)
	for i: int in 73:
		wreck.advance(0.1)
	if beats[0] != 3 or core.get_shader_parameter("glow") != 0.0:
		fail("the dead pump still beats or glows")
	wreck.set_alive(true)
	if beats[0] != 4 or float(core.get_shader_parameter("glow")) < 0.95:
		fail("coming alive does not start with a beat")
	_despawn(wreck)


func _spawn(with_ridge: bool = false) -> Node3D:
	var wreck: Node3D = WRECK.instantiate()
	wreck.ridge = with_ridge
	(Engine.get_main_loop() as SceneTree).root.add_child(wreck)
	return wreck


func _despawn(wreck: Node3D) -> void:
	wreck.get_parent().remove_child(wreck)
	wreck.free()
