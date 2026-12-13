extends RefCounted
## #1847: a core valve broken in the Phase 1 -> 2 damage window still clears its side of the slag
## once Phase 2 floods the floor (DESIGN -> Final boss, Core Valve: 15 s).

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const DT := 0.1

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_valve_broken_in_the_window_clears_its_side_in_phase_2() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	var heart: BossController = _open_window(stage)
	if heart == null:
		_cleanup(tree, stage)
		return
	heart.core.kill_valve(1)
	# play the window out
	for _i: int in range(100):
		if heart.current_phase() == 2:
			break
		stage.step(DT)
		heart.advance(DT)
	if heart.current_phase() != 2 or not stage.is_slag_active():
		fail("Phase 2 did not start after the window")
		_cleanup(tree, stage)
		return
	var broken: Vector3 = _floor_point(heart, 1)
	if stage.is_slag_at(broken):
		fail("the broken valve's side has slag")
	for other: int in [0, 2]:
		if not stage.is_slag_at(_floor_point(heart, other)):
			fail("valve %d's side must keep its slag" % other)
	var clear_s: float = Tune.data.boss_valve_slag_clear_s
	if absf(stage.get_cleared_left_s(1) - clear_s) > 0.01:
		fail("the %.0f s must start with the slag, got %.2f s left" % [clear_s, stage.get_cleared_left_s(1)])
	stage.step(clear_s - 1.0)
	if stage.is_slag_at(broken):
		fail("the slag came back before %.0f s" % clear_s)
	stage.step(1.1)
	if not stage.is_slag_at(broken):
		fail("the slag did not come back after %.0f s" % clear_s)
	# a checkpoint restart of Phase 2 must not clear the side again by itself
	stage.reset_fight()
	if stage.get_cleared_left_s(1) > 0.0:
		fail("a Phase 2 restart cleared a side by itself")
	_cleanup(tree, stage)


func test_restart_in_the_window_forgets_the_broken_valve() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	var heart: BossController = _open_window(stage)
	if heart == null:
		_cleanup(tree, stage)
		return
	heart.core.kill_valve(1)
	stage.reset_fight() # died before Phase 2: the whole fight starts over
	for _i: int in range(2):
		await tree.physics_frame # the old heart is freed, as after a real respawn
	stage.start_phase(2)
	for i: int in 3:
		if stage.get_cleared_left_s(i) > 0.0:
			fail("a retry carried valve %d over" % i)
	_cleanup(tree, stage)


## Begins the real fight and cuts every arm, so the Phase 1 damage window is open.
func _open_window(stage: BossHeartStage) -> BossController:
	stage.set_process(false)
	var heart: BossController = stage.get_heart()
	heart.auto_advance = false
	stage.begin_fight(stage.get_node("Player"))
	for arm: BossArm in heart.arms:
		arm.kill_weakpoint()
	if heart.current_phase() != 1 or not heart.is_in_window():
		fail("the damage window before Phase 2 did not open")
		return null
	return heart


## A point on the floor ring in front of valve `index`.
func _floor_point(heart: BossController, index: int) -> Vector3:
	var valve: Vector3 = heart.core.get_valve_hitbox(index).global_position
	var bearing: float = atan2(valve.z, valve.x)
	return Vector3(cos(bearing) * 12.0, 0.05, sin(bearing) * 12.0)


func _load_stage(tree: SceneTree) -> BossHeartStage:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % SCENE_PATH)
		return null
	var inst: BossHeartStage = packed.instantiate() as BossHeartStage
	if inst == null:
		fail("root is not a BossHeartStage")
		return null
	tree.root.add_child(inst)
	for _i: int in range(4):
		await tree.physics_frame
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()
