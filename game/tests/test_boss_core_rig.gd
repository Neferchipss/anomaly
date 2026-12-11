extends RefCounted
## Headless tests for the rigged Core (#1014): the clips of `boss_core_rigged_runtime.glb` play at the
## moments the phase and valve events say, and the colliders and parts the game logic uses stay put.

const CoreScene := preload("res://enemies/boss/boss_core.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _frames(n: int) -> void:
	for _i: int in n:
		await Engine.get_main_loop().physics_frame


func _spawn() -> Array:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var core: BossCore = CoreScene.instantiate()
	root.add_child(core)
	return [root, core]


func _clip(core: BossCore) -> String:
	var player := core.get_node("Body/Rig").find_child("AnimationPlayer", true, false) as AnimationPlayer
	return String(player.current_animation).trim_prefix("v/")


func _free(root: Node) -> void:
	root.get_parent().remove_child(root)
	root.free()


func test_core_shows_the_rigged_model_and_idles() -> void:
	var made: Array = _spawn()
	var core: BossCore = made[1]
	await _frames(3)
	if core.get_node_or_null("Body/Rig") == null:
		fail("the Core has no rigged model under Body/Rig")
		_free(made[0])
		return
	if not _clip(core).begins_with("idle"):
		fail("the Core should idle, plays '%s'" % _clip(core))
	var hidden: int = 0
	for mesh: Node in core.get_node("Body").find_children("*", "MeshInstance3D", true, false):
		if (mesh as MeshInstance3D).layers == 0:
			hidden += 1
	if hidden == 0:
		fail("the core.glb frame meshes should not be drawn under the rig")
	_free(made[0])


func test_petals_fall_clip_plays_when_the_petals_drop_and_idle_keeps_them_down() -> void:
	var made: Array = _spawn()
	var core: BossCore = made[1]
	await _frames(3)
	core.drop_petals()
	await _frames(2)
	if not _clip(core).begins_with("petals_fall"):
		fail("dropping the petals should play petals_fall, plays '%s'" % _clip(core))
	for _i: int in 200:
		await _frames(1)
		if _clip(core).begins_with("idle"):
			break
	if not _clip(core).begins_with("idle"):
		fail("after the fall the Core should idle, plays '%s'" % _clip(core))
	if not _clip(core).contains("petal_0"):
		fail("the idle after the fall must leave the petal bones alone: '%s'" % _clip(core))
	_free(made[0])


func test_iris_glare_plays_at_the_start_of_phase_3() -> void:
	var made: Array = _spawn()
	var core: BossCore = made[1]
	await _frames(3)
	core.drop_petals()
	Events.boss_phase_changed.emit(3)
	await _frames(2)
	if not _clip(core).begins_with("iris_glare"):
		fail("phase 3 should play iris_glare, plays '%s'" % _clip(core))
	_free(made[0])


func test_each_destroyed_valve_vents_and_its_hitbox_stays() -> void:
	var made: Array = _spawn()
	var core: BossCore = made[1]
	await _frames(3)
	var box_before: Vector3 = core.get_valve_hitbox(1).position
	core.kill_valve(1)
	await _frames(3)
	if not _clip(core).begins_with("valve_vent_1"):
		fail("valve 1 dying should play valve_vent_1, plays '%s'" % _clip(core))
	if core.get_valve_hitbox(1).position != box_before:
		fail("the valve hitbox moved")
	if core.valves_alive() != 2:
		fail("valve count wrong after a kill: %d" % core.valves_alive())
	_free(made[0])


func test_a_heavy_hit_braces_the_petals() -> void:
	var made: Array = _spawn()
	var core: BossCore = made[1]
	await _frames(3)
	core.get_valve_health(0).damaged.emit(60.0, core, true)
	await _frames(2)
	if not _clip(core).begins_with("petals_brace"):
		fail("a heavy hit should play petals_brace, plays '%s'" % _clip(core))
	_free(made[0])


func test_a_broken_valve_swaps_its_merged_valve_for_the_stump() -> void:
	var made: Array = _spawn()
	var core: BossCore = made[1]
	await _frames(3)
	var skeleton := core.get_node("Body/Rig").find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton.get_node_or_null(^"valve_2_broken_mesh") != null:
		fail("an intact valve's stump should not be in the scene yet")
	core.kill_valve(2)
	await _frames(3)
	var stump := skeleton.get_node_or_null(^"valve_2_broken_mesh") as MeshInstance3D
	if stump == null or not stump.visible:
		fail("valve 2 dying should show its broken stump")
	var intact := skeleton.get_node_or_null(^"valve_2_mesh") as MeshInstance3D
	if intact == null or intact.visible:
		fail("valve 2 dying should hide its body and cap")
	core.reset()
	await _frames(2)
	if stump.visible or not intact.visible:
		fail("reset should bring the intact valve back")
	_free(made[0])


func test_rig_draws_as_body_frame_and_valves_with_ink_on_the_big_shapes() -> void:
	var made: Array = _spawn()
	var core: BossCore = made[1]
	await _frames(3)
	var skeleton := core.get_node("Body/Rig").find_child("Skeleton3D", true, false) as Skeleton3D
	var names: Array[String] = []
	for node: Node in skeleton.get_children():
		if node is MeshInstance3D:
			names.append(String(node.name))
	names.sort()
	var want: Array[String] = ["body_mesh", "frame_mesh", "valve_0_mesh", "valve_1_mesh", "valve_2_mesh"]
	if names != want:
		fail("rig meshes should be %s, are %s" % [want, names])
	var frame := skeleton.get_node(^"frame_mesh") as MeshInstance3D
	if frame.mesh.get_surface_count() != 2:
		fail("the petals, iris and lids should merge into 2 surfaces, got %d" % frame.mesh.get_surface_count())
	if frame.get_active_material(0).next_pass == null:
		fail("the frame should keep its ink outline")
	if (skeleton.get_node(^"valve_0_mesh") as MeshInstance3D).get_active_material(0).next_pass != null:
		fail("the valves draw without the ink pass")
	_free(made[0])
