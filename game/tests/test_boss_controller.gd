extends RefCounted
## Headless tests for the final boss controller (Task #553, contract `boss`): phase order with stub
## kills, the boss_* events and their values, one arm attacking at a time in Phase 1, the 4 s damage
## window, the stage hand-off and checkpoint resume. Time is stepped by hand (`auto_advance = false`).

const HeartScene := preload("res://enemies/boss/boss_heart.tscn")

var _failed: Array[String] = []
var _log: Array = []


class FakeStage:
	extends Node
	var phases: Array[int] = []

	func start_phase(n: int) -> void:
		phases.append(n)


func fail(msg: String) -> void:
	_failed.append(msg)


func _make_heart() -> BossController:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var heart: BossController = HeartScene.instantiate()
	heart.auto_advance = false
	tree.root.add_child(heart)
	return heart


## Run alone (or first), the file starts before the tree has processed a frame, so a heart added in
## `_make_heart` may not have run `_ready` yet (#1663). Wait until it has.
func _wait_ready(heart: Node) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	while not heart.is_node_ready():
		await tree.process_frame


func _free(heart: Node) -> void:
	heart.get_parent().remove_child(heart)
	heart.free()


## Steps the clock in 0.1 s ticks.
func _run(heart: BossController, seconds: float) -> void:
	var ticks: int = roundi(seconds / 0.1)
	for _i: int in ticks:
		heart.advance(0.1)


func _kill_arms(heart: BossController) -> void:
	for arm: BossArm in heart.arms:
		arm.kill_weakpoint()


func _kill_valves(heart: BossController) -> void:
	for i: int in 3:
		heart.core.kill_valve(i)


func _kill_cables(heart: BossController) -> void:
	for cable: BossCable in heart.cables:
		cable.kill_weakpoint()


func _listen() -> void:
	_log.clear()
	Events.boss_started.connect(func(w: Array[int]) -> void: _log.append(["started", w]))
	Events.boss_phase_changed.connect(func(p: int) -> void: _log.append(["phase", p]))
	Events.boss_weakpoint_destroyed.connect(
			func(id: StringName, left: int) -> void: _log.append(["weak", id, left]))
	Events.boss_window.connect(func(s: float) -> void: _log.append(["window", s]))
	Events.boss_defeated.connect(func() -> void: _log.append(["defeated"]))


func _unlisten() -> void:
	for sig: Signal in [Events.boss_started, Events.boss_phase_changed,
			Events.boss_weakpoint_destroyed, Events.boss_window, Events.boss_defeated]:
		for conn: Dictionary in sig.get_connections():
			sig.disconnect(conn["callable"])


func _events(kind: String) -> Array:
	return _log.filter(func(e: Array) -> bool: return e[0] == kind)


func test_phase_order_events_and_values() -> void:
	_listen()
	var heart := _make_heart()
	if heart.current_phase() != 0:
		fail("a new boss starts at phase 0 (intro), got %d" % heart.current_phase())
	heart.begin()
	var started: Array = _events("started")
	if started.size() != 1 or started[0][1] != [4, 3, 4]:
		fail("boss_started must fire once with [4, 3, 4], got %s" % str(started))
	if heart.current_phase() != 1:
		fail("begin() should start Phase 1 (Strip), got %d" % heart.current_phase())

	# Phase 1: four joints
	for i: int in 4:
		heart.arms[i].kill_weakpoint()
	if not heart.is_in_window():
		fail("the 4th joint should open the damage window")
	var weak: Array = _events("weak")
	var expect: Array = [[&"arm_0", 3], [&"arm_1", 2], [&"arm_2", 1], [&"arm_3", 0]]
	for i: int in 4:
		if weak.size() <= i or weak[i][1] != expect[i][0] or weak[i][2] != expect[i][1]:
			fail("weakpoint event %d should be %s, got %s" % [i, str(expect[i]), str(weak[i] if weak.size() > i else null)])
	_run(heart, 4.1)
	if heart.current_phase() != 2:
		fail("after the window Phase 2 (Climb) should run, got %d" % heart.current_phase())

	# Phase 2: three valves
	for i: int in 3:
		heart.core.kill_valve(i)
	_run(heart, 4.1)
	if heart.current_phase() != 3:
		fail("after the second window Phase 3 (Cut) should run, got %d" % heart.current_phase())

	# Phase 3: four anchors, then the iris
	for i: int in 4:
		heart.cables[i].kill_weakpoint()
	if not heart.is_iris_stage() or not heart.core.is_iris_open():
		fail("the 4th cut should open the iris")
	if not _events("defeated").is_empty():
		fail("the boss must not be defeated before the iris dies")
	heart.core.kill_iris()
	if heart.current_phase() != 4:
		fail("killing the iris should end at phase 4, got %d" % heart.current_phase())

	var phases: Array = _events("phase").map(func(e: Array) -> int: return e[1])
	if phases != [1, 2, 3, 4]:
		fail("boss_phase_changed order should be [1, 2, 3, 4], got %s" % str(phases))
	if _events("defeated").size() != 1:
		fail("boss_defeated should fire exactly once, got %d" % _events("defeated").size())
	var ids: Array = _events("weak").map(func(e: Array) -> StringName: return e[1])
	var want: Array = [&"arm_0", &"arm_1", &"arm_2", &"arm_3", &"valve_0", &"valve_1",
			&"valve_2", &"anchor_0", &"anchor_1", &"anchor_2", &"anchor_3", &"iris"]
	if ids != want:
		fail("destroyed part ids should be %s, got %s" % [str(want), str(ids)])
	var last_valve: Array = _events("weak")[6]
	if last_valve[2] != 0:
		fail("the last valve should report 0 remaining, got %d" % last_valve[2])
	_unlisten()
	_free(heart)


func test_window_lasts_four_seconds() -> void:
	_listen()
	var heart := _make_heart()
	await _wait_ready(heart)
	heart.begin()
	_kill_arms(heart)
	var windows: Array = _events("window")
	if windows.size() != 1 or not is_equal_approx(float(windows[0][1]), 4.0):
		fail("boss_window should fire once with 4.0, got %s" % str(windows))
	if not is_equal_approx(Tune.data.boss_window_s, 4.0) or not is_equal_approx(Tune.data.boss_iris_open_s, 6.0):
		fail("tuning window should be 4.0 s and iris open 6.0 s")
	_run(heart, 3.8)
	if not heart.is_in_window() or heart.current_phase() != 1:
		fail("still inside the window at 3.8 s (phase %d)" % heart.current_phase())
	if heart.arms_attacking() != 0:
		fail("no arm attacks during the window")
	_run(heart, 0.3)
	if heart.is_in_window() or heart.current_phase() != 2:
		fail("the window should be over by 4.1 s (phase %d)" % heart.current_phase())
	# the iris stays open for 6 s
	_kill_valves(heart)
	_run(heart, 4.1)
	_kill_cables(heart)
	_run(heart, 5.8)
	if not heart.core.is_iris_open():
		fail("iris still open at 5.8 s")
	_run(heart, 0.3)
	# it was never shot, so it opens again rather than soft-locking the fight
	if not heart.core.is_iris_open() or heart.current_phase() != 3:
		fail("a missed iris should open again (phase %d)" % heart.current_phase())
	_unlisten()
	_free(heart)


func test_only_one_arm_attacks_at_a_time_in_phase_1() -> void:
	var heart := _make_heart()
	await _wait_ready(heart)
	var started: Array[StringName] = []
	for arm: BossArm in heart.arms:
		arm.attack_started.connect(func(kind: StringName) -> void: started.append(kind))
	heart.begin()
	var worst: int = 0
	var t: float = 0.0
	while t < 40.0:
		heart.advance(0.1)
		t += 0.1
		worst = maxi(worst, heart.arms_attacking())
	if worst != 1:
		fail("exactly one arm should attack at a time early in Phase 1, peak was %d" % worst)
	if started.size() < 4:
		fail("arms should keep attacking over 40 s, saw %d attacks" % started.size())
	for kind: StringName in started:
		if not [&"slam", &"sweep", &"jab"].has(kind):
			fail("unknown arm attack kind %s" % kind)
	# arms alone retire: a destroyed arm never attacks again
	heart.arms[0].kill_weakpoint()
	heart.arms[1].kill_weakpoint()
	heart.arms[2].kill_weakpoint()
	for step: int in 100:
		heart.advance(0.1)
		for i: int in 3:
			if heart.arms[i].is_attacking():
				fail("destroyed arm %d must never attack again" % i)
				break
	_free(heart)


func test_stage_is_told_each_phase() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var stage := FakeStage.new()
	stage.add_to_group(&"boss_stage")
	tree.root.add_child(stage)
	var heart := _make_heart()
	await _wait_ready(heart)
	heart.begin()
	_kill_arms(heart)
	_run(heart, 4.1)
	_kill_valves(heart)
	_run(heart, 4.1)
	if stage.phases != [1, 2, 3]:
		fail("stage.start_phase should get 1, 2, 3, got %s" % str(stage.phases))
	_free(heart)
	tree.root.remove_child(stage)
	stage.free()


func test_checkpoint_resume_lands_in_the_right_phase() -> void:
	var heart := _make_heart()
	heart.begin()
	# Phase 1: no checkpoint, the normal arena restart handles it
	Events.restart_requested.emit()
	if heart.current_phase() != 0 or heart.remaining_in_phase(1) != 4:
		fail("a restart in Phase 1 resets the controller to the intro (phase %d)" % heart.current_phase())
	heart.begin()

	_kill_arms(heart)
	_run(heart, 4.1)
	heart.core.kill_valve(0)
	heart.core.kill_valve(1)
	Events.restart_requested.emit()
	if heart.current_phase() != 2:
		fail("a restart in Phase 2 resumes Phase 2, got %d" % heart.current_phase())
	if heart.remaining_in_phase(2) != 3:
		fail("Phase 2 valves come back at full count, got %d left" % heart.remaining_in_phase(2))
	for arm: BossArm in heart.arms:
		if not arm.is_destroyed():
			fail("arms stay gone after a Phase 2 resume")

	_kill_valves(heart)
	_run(heart, 4.1)
	heart.cables[0].kill_weakpoint()
	heart.cables[1].kill_weakpoint()
	Events.restart_requested.emit()
	if heart.current_phase() != 3 or heart.remaining_in_phase(3) != 4:
		fail("a restart in Phase 3 resumes Phase 3 with 4 anchors (phase %d, %d left)" % [heart.current_phase(), heart.remaining_in_phase(3)])
	if heart.cables[0].is_cut() or heart.cables[1].is_cut():
		fail("cut cables are restored on a Phase 3 resume")
	if heart.core.is_iris_open():
		fail("the iris is shut again on a Phase 3 resume")

	# a restart while the window after Phase 2 is open resumes Phase 2 (the checkpoint held)
	heart.start_phase(2)
	_kill_valves(heart)
	if not heart.is_in_window():
		fail("window expected after the valves")
	Events.restart_requested.emit()
	if heart.current_phase() != 2 or heart.is_in_window():
		fail("restart inside the window resumes Phase 2 (phase %d)" % heart.current_phase())

	# after defeat a restart does nothing
	heart.start_phase(3)
	_kill_cables(heart)
	heart.core.kill_iris()
	Events.restart_requested.emit()
	if heart.current_phase() != 4:
		fail("a defeated boss stays defeated, got phase %d" % heart.current_phase())
	_free(heart)


## A bare stand-in for the player, so the core has someone to aim at.
func _add_player() -> Node3D:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var player := Node3D.new()
	player.position = Vector3(0.0, 0.0, 24.0)
	player.add_to_group(&"player")
	tree.root.add_child(player)
	return player


## Steps the core's own physics (its wind-ups and stagger tick there, not in `advance`).
func _run_core(heart: BossController, seconds: float) -> void:
	var ticks: int = roundi(seconds / 0.1)
	for _i: int in ticks:
		heart.core._physics_process(0.1)


## The heart's `_ready` (arms, core, cables) only runs once it is in the tree: wait one frame.
func _make_ready_heart() -> BossController:
	var heart := _make_heart()
	await (Engine.get_main_loop() as SceneTree).process_frame
	return heart


func test_cable_cut_staggers_the_core() -> void:
	var player := _add_player()
	var heart := await _make_ready_heart()
	if heart.core == null:
		fail("the heart did not build its core")
		return
	heart.start_phase(3)
	if not heart.core.attack(&"breath"):
		fail("the core should start a breath before the cut")
	heart.cables[0].kill_weakpoint()
	if heart.core.is_attacking():
		fail("a cable cut should cancel the breath wind-up")
	if not heart.core.is_staggered():
		fail("a cable cut should stagger the core")
	# 1.5 s stagger: no attack starts for that long
	_run_core(heart, 1.4)
	if heart.core.attack(&"breath") or heart.core.is_attacking():
		fail("the core must start no attack during the 1.5 s stagger")
	_run_core(heart, 0.2)
	if not heart.core.attack(&"breath"):
		fail("the core should attack again after the 1.5 s stagger")
	heart.core.cancel_wind_up()
	_free(heart)
	player.get_parent().remove_child(player)
	player.free()


func test_damage_window_cancels_the_core_wind_up() -> void:
	var player := _add_player()
	var heart := await _make_ready_heart()
	if heart.core == null:
		fail("the heart did not build its core")
		return
	heart.start_phase(2)
	if not heart.core.attack(&"plasma"):
		fail("the core should start a plasma bolt in Phase 2")
	_kill_valves(heart)
	if not heart.is_in_window():
		fail("the valves should open the damage window")
	if heart.core.is_attacking():
		fail("opening a damage window should cancel the core's wind-up")
	_free(heart)
	player.get_parent().remove_child(player)
	player.free()


func test_restart_in_phase_1_restarts_the_fight() -> void:
	var heart := await _make_ready_heart()
	heart.begin()
	heart.arms[0].kill_weakpoint()
	heart.arms[1].kill_weakpoint()
	_run(heart, 2.0)
	Events.restart_requested.emit()
	if heart.current_phase() != 0:
		fail("a death in Phase 1 puts the boss back to the intro, got phase %d" % heart.current_phase())
	if heart.remaining_in_phase(1) != 4:
		fail("all 4 joints come back, got %d" % heart.remaining_in_phase(1))
	for arm: BossArm in heart.arms:
		if arm.is_destroyed() or arm.state != BossArm.State.IDLE:
			fail("%s should be alive and idle, state %d" % [arm.name, arm.state])
		if not arm.fist_mesh.visible or arm.torn_mesh.is_inside_tree():
			fail("%s should show its fist, not torn cables" % arm.name)
	_run(heart, 5.0)
	if heart.arms_attacking() != 0:
		fail("no arm attacks in the intro")
	heart.begin()
	if heart.current_phase() != 1:
		fail("begin() should start Phase 1 again, got %d" % heart.current_phase())
	await (Engine.get_main_loop() as SceneTree).process_frame # the hurtbox layer is set deferred
	if heart.arms[0].joint_hurtbox.collision_layer == 0:
		fail("a revived joint can be hit again")
	# a revived arm takes damage and can be destroyed again
	var before: float = heart.arms[0].joint_damageable.health
	if heart.arms[0].joint_damageable.apply_damage(1.0, null) <= 0.0 \
			or heart.arms[0].joint_damageable.health >= before:
		fail("a revived joint takes damage")
	heart.arms[0].kill_weakpoint()
	if not heart.arms[0].is_destroyed() or heart.remaining_in_phase(1) != 3:
		fail("a revived arm can be destroyed again (%d left)" % heart.remaining_in_phase(1))
	_free(heart)


func test_start_phase_debug_jump() -> void:
	var heart := _make_heart()
	heart.start_phase(3)
	if heart.current_phase() != 3 or heart.remaining_in_phase(3) != 4:
		fail("start_phase(3) should start Phase 3 with 4 anchors")
	if heart.checkpoint_phase() != 3:
		fail("start_phase(3) sets the checkpoint to 3, got %d" % heart.checkpoint_phase())
	_free(heart)


## True when the valve or anchor can be hit at all: a shootable collider, health that takes damage
## and the amber glow on. A part that is not live yet must be none of these.
func _valve_live(heart: BossController, i: int) -> bool:
	var box: Node3D = heart.core.get_valve_hitbox(i)
	return int(box.get(&"collision_layer")) != 0 or heart.core.get_valve_health(i).damage_for(100.0, true) > 0.0 \
			or heart.core.is_valve_lit(i)


func _anchor_live(cable: BossCable) -> bool:
	return cable.anchor.collision_layer != 0 or cable.is_weakpoint_lit()


## A full-strength shot straight into the part's hurtbox (what a hitscan ray that reached it does).
func _shoot(hurtbox: Node) -> float:
	return float(hurtbox.call(&"hit", 100000.0, null))


func _check_later_phases_dark(heart: BossController, where: String, valves_too: bool) -> void:
	if valves_too:
		for i: int in 3:
			if _valve_live(heart, i):
				fail("%s: valve %d is shootable or amber before the Phase 2 window" % [where, i])
			if _shoot(heart.core.get_valve_hitbox(i)) > 0.0:
				fail("%s: a hit on valve %d did damage before its window" % [where, i])
		if heart.core.valves_alive() != 3 or heart.remaining_in_phase(2) != 3:
			fail("%s: an early hit destroyed a valve (%d alive)" % [where, heart.core.valves_alive()])
	for cable: BossCable in heart.cables:
		if _anchor_live(cable):
			fail("%s: %s is shootable or amber before the Phase 3 window" % [where, cable.part_id])
		if cable.anchor.collision_layer == 0 and cable.get_anchor_health() < Tune.data.boss_anchor_hp:
			fail("%s: %s lost health before its window" % [where, cable.part_id])
		_shoot(cable.anchor)
		if cable.is_cut():
			fail("%s: a hit cut %s before its window" % [where, cable.part_id])
	if heart.remaining_in_phase(3) != 4:
		fail("%s: an early hit counted an anchor (%d left)" % [where, heart.remaining_in_phase(3)])


## #1568: no part of a later phase can be damaged before the window that leads into it, so it can
## never be destroyed early and soft-lock the fight. The fight is then finished with real hits.
func test_later_weakpoints_are_dark_until_their_window() -> void:
	var heart := _make_heart()
	heart.begin()
	_check_later_phases_dark(heart, "Phase 1 start", true)
	_run(heart, 10.0)
	_check_later_phases_dark(heart, "Phase 1 after 10 s", true)

	# the Phase 2 window lights the valves, the anchors stay dark
	_kill_arms(heart)
	if not heart.is_in_window():
		fail("the 4th joint should open the damage window")
	for i: int in 3:
		if not heart.core.is_valve_lit(i) or int(heart.core.get_valve_hitbox(i).get(&"collision_layer")) == 0:
			fail("valve %d should be lit and shootable in the window before Phase 2" % i)
	_check_later_phases_dark(heart, "Phase 1 -> 2 window", false)
	_run(heart, 4.1)
	_check_later_phases_dark(heart, "Phase 2", false)

	# Phase 2 with real hits on the valves
	for i: int in 3:
		if _shoot(heart.core.get_valve_hitbox(i)) <= 0.0:
			fail("a hit on live valve %d did no damage" % i)
	if heart.core.valves_alive() != 0 or not heart.is_in_window():
		fail("three valve hits should clear Phase 2 (%d alive)" % heart.core.valves_alive())
	for cable: BossCable in heart.cables:
		if not _anchor_live(cable) or not cable.is_weakpoint_lit():
			fail("%s should be lit and shootable in the window before Phase 3" % cable.part_id)
	_run(heart, 4.1)
	if heart.current_phase() != 3:
		fail("Phase 3 should follow the second window, got %d" % heart.current_phase())

	# Phase 3 with real hits on the anchors, then the iris
	for cable: BossCable in heart.cables:
		_shoot(cable.anchor)
		if not cable.is_cut():
			fail("a hit on live %s did not cut it" % cable.part_id)
	if not heart.is_iris_stage():
		fail("four cut anchors should open the iris")
	heart.core.kill_iris()
	if heart.current_phase() != 4:
		fail("the fight should end at phase 4, got %d" % heart.current_phase())
	_free(heart)


## #1568: a Phase 2 checkpoint resume brings the valves back live and keeps the anchors dark until
## the Phase 3 window.
func test_phase_2_resume_keeps_anchors_dark() -> void:
	var heart := _make_heart()
	heart.begin()
	_kill_arms(heart)
	_run(heart, 4.1)
	heart.core.kill_valve(0)
	heart._on_restart_requested()
	if heart.current_phase() != 2:
		fail("a restart in Phase 2 resumes Phase 2, got %d" % heart.current_phase())
	for i: int in 3:
		if not heart.core.is_valve_lit(i) or int(heart.core.get_valve_hitbox(i).get(&"collision_layer")) == 0:
			fail("valve %d should be live again after the Phase 2 resume" % i)
	_check_later_phases_dark(heart, "after a Phase 2 resume", false)

	# a debug jump to Phase 2 does the same
	heart.start_phase(3)
	heart.start_phase(2)
	_check_later_phases_dark(heart, "start_phase(2)", false)
	for i: int in 3:
		_shoot(heart.core.get_valve_hitbox(i))
	_run(heart, 4.1)
	if heart.current_phase() != 3:
		fail("the resumed Phase 2 should still lead to Phase 3, got %d" % heart.current_phase())
	for cable: BossCable in heart.cables:
		_shoot(cable.anchor)
	if not heart.is_iris_stage():
		fail("the resumed fight should still reach the iris")
	_free(heart)
