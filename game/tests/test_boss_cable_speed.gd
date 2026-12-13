extends RefCounted
## #1819: a cable under a running `BossController` is stepped once per frame, not twice (its own
## `_process` plus the controller's), so the cyan lash tell lasts the designed 0.5 s. A cable on its
## own still animates itself.

const HeartScene := preload("res://enemies/boss/boss_heart.tscn")
const CableScene := preload("res://enemies/boss/boss_cable.tscn")
const DELTA := 0.1

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _wait_ready(node: Node) -> void:
	while not node.is_node_ready():
		await _tree().process_frame


## One frame of a running fight: the controller's `_process`, then the cable's own (parents first).
func _frame(heart: BossController, cable: BossCable) -> void:
	heart._process(DELTA)
	if cable.is_processing():
		cable._process(DELTA)


func test_controlled_cable_steps_once_per_frame() -> void:
	var heart: BossController = HeartScene.instantiate()
	_tree().root.add_child(heart)
	await _wait_ready(heart)
	heart.set_process(false) # the test makes the frames
	heart.begin()
	var cable: BossCable = heart.cables[0]
	_frame(heart, cable)
	var before: float = cable._time
	_frame(heart, cable)
	var stepped: float = cable._time - before
	if not is_equal_approx(stepped, DELTA):
		fail("one frame of %.2f s should advance the cable %.2f s, got %.2f s" % [DELTA, DELTA, stepped])

	# the task's numbers: the 0.5 s cyan tell is still showing after 0.4 s and over by 0.5 s
	cable.lash()
	for i: int in 4:
		_frame(heart, cable)
	if cable.state != BossCable.State.TELL:
		fail("0.4 s into the lash the cyan tell should still show, state is %d" % cable.state)
	_frame(heart, cable)
	_frame(heart, cable) # one spare frame for float rounding at exactly 0.5 s
	if cable.state == BossCable.State.TELL:
		fail("0.6 s into the lash the whip should have started")
	_tree().root.remove_child(heart)
	heart.free()


## The iris can die while the last cable is still falling: phase 4 must not freeze it mid-air.
func test_cut_cable_still_lands_after_the_boss_dies() -> void:
	var heart: BossController = HeartScene.instantiate()
	_tree().root.add_child(heart)
	await _wait_ready(heart)
	heart.set_process(false)
	heart.start_phase(3)
	_frame(heart, heart.cables[0])
	for cable: BossCable in heart.cables:
		cable.kill_weakpoint()
	heart.core.kill_iris()
	if heart.current_phase() != 4:
		fail("killing the iris should end the fight, phase is %d" % heart.current_phase())
	var frames: int = ceili(Tune.data.boss_cable_fall_s / DELTA) + 2
	for i: int in frames:
		heart._process(DELTA)
		for cable: BossCable in heart.cables:
			cable._process(DELTA)
	for cable: BossCable in heart.cables:
		if cable.state != BossCable.State.SLACK:
			fail("%s should lie slack after the fall, state is %d" % [cable.name, cable.state])
	_tree().root.remove_child(heart)
	heart.free()


func test_lone_cable_still_animates() -> void:
	var cable: BossCable = CableScene.instantiate()
	_tree().root.add_child(cable)
	await _wait_ready(cable)
	var before: float = cable._time
	if cable.is_processing():
		cable._process(DELTA)
	var stepped: float = cable._time - before
	if not is_equal_approx(stepped, DELTA):
		fail("a lone cable should advance itself by %.2f s, got %.2f s" % [DELTA, stepped])
	_tree().root.remove_child(cable)
	cable.free()
