extends RefCounted
## Task #1836: retrying a boss phase starts clean. The retry goes the real way
## (`Events.restart_requested` to the controller), with the feel layer listening: no slow motion
## (D-004: it marks a phase end) and no plasma bolt left in the air. A real phase end still slows time.

const HeartScene := preload("res://enemies/boss/boss_heart.tscn")
const FeelScript := preload("res://vfx/boss/boss_feel.gd")

var _failed: Array[String] = []


class DummyPlayer:
	extends Node3D
	var hits: int = 0

	func apply_damage(_amount: float, _source: Node = null) -> void:
		hits += 1


func fail(msg: String) -> void:
	_failed.append(msg)


func test_phase_2_retry_has_no_slow_motion_and_no_bolt() -> void:
	await _check_retry(2)


func test_phase_3_retry_has_no_slow_motion_and_no_bolt() -> void:
	await _check_retry(3)


func test_retry_during_the_slow_motion_is_back_at_normal_speed() -> void:
	var rig: Array = await _make_fight()
	var heart: BossController = rig[0]
	var feel: Node = rig[1]
	_reach_phase(heart, feel, 2, false)
	feel.call(&"step", 0.3)
	if Engine.time_scale > 0.5:
		fail("the phase end should be in slow motion, time scale %s" % Engine.time_scale)
	Events.restart_requested.emit()
	if not is_equal_approx(Engine.time_scale, 1.0):
		fail("a retry during the slow motion should run at normal speed, got %s" % Engine.time_scale)
	_drop(rig)


func test_a_new_fight_slows_time_at_its_phase_ends_again() -> void:
	var rig: Array = await _make_fight()
	var heart: BossController = rig[0]
	var feel: Node = rig[1]
	_reach_phase(heart, feel, 2, true)
	Events.boss_started.emit([4, 3, 4] as Array[int])
	Events.boss_phase_changed.emit(2)
	feel.call(&"step", 0.3)
	if Engine.time_scale > 0.5:
		fail("Phase 2 of a new fight should slow time, time scale %s" % Engine.time_scale)
	_drop(rig)


func _check_retry(phase: int) -> void:
	var rig: Array = await _make_fight()
	var heart: BossController = rig[0]
	var feel: Node = rig[1]
	var player: DummyPlayer = rig[2]
	_reach_phase(heart, feel, phase, true)

	# one bolt on its way to the player, and one parried on its way back to the Core
	var flying: BossPlasmaBolt = await _fire_bolt(heart)
	var parried: BossPlasmaBolt = await _fire_bolt(heart)
	if flying == null or parried == null:
		fail("Phase %d: the Core fired no plasma bolt" % phase)
		_drop(rig)
		return
	parried.attack.parried.emit(null)
	var hits_before: int = player.hits

	Events.restart_requested.emit()
	feel.call(&"step", 0.05)
	if heart.current_phase() != phase:
		fail("the retry should resume Phase %d, got %d" % [phase, heart.current_phase()])
	if not is_equal_approx(Engine.time_scale, 1.0) or float(feel.get("slowmo_left_s")) > 0.0:
		fail("Phase %d retry played slow motion (time scale %s)" % [phase, Engine.time_scale])
	await _frames(1)
	if is_instance_valid(flying) or is_instance_valid(parried):
		fail("Phase %d retry left a plasma bolt in the air" % phase)
	await _frames(120)
	if player.hits != hits_before:
		fail("Phase %d: a bolt from before the retry hit the player" % phase)
	_drop(rig)


## A fight with the feel layer listening and a player far enough for the bolt to be in the air a while.
func _make_fight() -> Array:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var feel: Node = FeelScript.new()
	feel.set("auto_step", false)
	tree.root.add_child(feel)
	var heart: BossController = HeartScene.instantiate()
	heart.auto_advance = false
	tree.root.add_child(heart)
	while not heart.is_node_ready():
		await tree.process_frame
	var player := DummyPlayer.new()
	player.position = Vector3(0.0, 0.0, 30.0)
	tree.root.add_child(player)
	heart.core.set_target(player)
	return [heart, feel, player]


## Plays the fight to `phase` through real phase ends, each of which must slow time for one second.
func _reach_phase(heart: BossController, feel: Node, phase: int, finish_slowmo: bool) -> void:
	heart.begin()
	for n: int in range(2, phase + 1):
		if n == 2:
			for arm: BossArm in heart.arms:
				arm.kill_weakpoint()
		else:
			for i: int in 3:
				heart.core.kill_valve(i)
		for _i: int in 41: # the 4 s damage window
			heart.advance(0.1)
		if heart.current_phase() != n:
			fail("expected Phase %d, got %d" % [n, heart.current_phase()])
		if n == phase and not finish_slowmo:
			return
		feel.call(&"step", 0.5)
		if Engine.time_scale > 0.5:
			fail("the end of Phase %d did not slow time (%s)" % [n - 1, Engine.time_scale])
		feel.call(&"step", 0.52)
		if not is_equal_approx(Engine.time_scale, 1.0):
			fail("the slow motion lasted more than one second (%s)" % Engine.time_scale)


func _fire_bolt(heart: BossController) -> BossPlasmaBolt:
	var bolts: Array[Node3D] = []
	var on_fired := func(b: Node3D) -> void: bolts.append(b)
	heart.core.bolt_fired.connect(on_fired)
	if heart.core.attack(&"plasma"):
		for _i: int in 90:
			await _frames(1)
			if not bolts.is_empty():
				break
	heart.core.bolt_fired.disconnect(on_fired)
	return null if bolts.is_empty() else bolts[0] as BossPlasmaBolt


func _drop(rig: Array) -> void:
	for node: Node in rig:
		node.get_parent().remove_child(node)
		node.free()
	Engine.time_scale = 1.0


func _frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
