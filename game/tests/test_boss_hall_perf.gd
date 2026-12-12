extends RefCounted
## #1236: the boss hall instances 4 cable chains and the core at once. Draw items and lights stay low,
## the taut tint still hits only the rope, and the parry-tell light exists only while a tell runs.

const Perf := preload("res://tests/test_perf_budget.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn(path: String) -> Node:
	var inst: Node = (load(path) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(inst)
	await (Engine.get_main_loop() as SceneTree).process_frame
	return inst


func _free(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func test_cable_core_and_heart_are_within_their_limits() -> void:
	var limits: Array = [
		["res://enemies/boss/boss_cable.tscn", "draw_items", 16],
		["res://enemies/boss/boss_core.tscn", "draw_items", 18],
		["res://enemies/boss/boss_heart.tscn", "omni_spot", 6],
	]
	for limit: Array in limits:
		var inst: Node = await _spawn(limit[0])
		var value: int = Perf.measure_tree(inst)[limit[1]]
		if value > int(limit[2]):
			fail("%s: %s is %d, over %d" % [limit[0], limit[1], value, limit[2]])
		_free(inst)


func test_taut_repaints_the_rope_and_nothing_else() -> void:
	var cable := await _spawn("res://enemies/boss/boss_cable.tscn") as BossCable
	cable.set_process(false)
	var mat := cable.get_segment_meshes()[0].get_surface_override_material(0) as StandardMaterial3D
	if mat == null or mat.albedo_texture == null:
		fail("segments should share one palette material")
		_free(cable)
		return
	var before: Image = BossCablePalette.pixels(mat).duplicate()
	cable.set_taut(true)
	for i: int in 80:
		cable.advance(0.02)
	var after: Image = BossCablePalette.pixels(mat)
	for i: int in before.get_width():
		var changed: bool = not before.get_pixel(i, 0).is_equal_approx(after.get_pixel(i, 0))
		if changed != (i == BossCablePalette.ROPE):
			fail("palette pixel %d changed=%s when taut" % [i, changed])
	_free(cable)


func test_tell_light_lives_only_during_a_tell() -> void:
	var arm: Node = await _spawn("res://enemies/boss/boss_arm.tscn")
	var cable: Node = await _spawn("res://enemies/boss/boss_cable.tscn")
	for owner: Node in [arm, cable]:
		var tell := owner.find_child("ParryTell", true, false) as ParryTell
		if tell.has_node("ParryLight"):
			fail("%s has a parry light with no tell running" % owner.name)
		tell.start_tell(1.0)
		if not tell.has_node("ParryLight"):
			fail("%s has no parry light during its tell" % owner.name)
		tell.stop_tell()
		if tell.has_node("ParryLight"):
			fail("%s keeps its parry light after the tell" % owner.name)
		_free(owner)


func test_a_broken_valve_still_shows_its_broken_mesh() -> void:
	var core := await _spawn("res://enemies/boss/boss_core.tscn") as BossCore
	core.kill_valve(0)
	var broken := core.get_node("Body/Valve0/VentBroken") as MeshInstance3D
	if broken.mesh == null or not broken.visible:
		fail("a destroyed valve shows no broken mesh")
	core.reset()
	if broken.visible:
		fail("reset left the broken mesh showing")
	_free(core)
