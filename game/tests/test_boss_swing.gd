extends RefCounted
## Headless tests for Phase 3's pendulum swing (Task #566, DESIGN -> Final boss): the cables on the
## threatened side go taut and groan for 1.2 s before every swing, the core passes at head height on
## a scripted arc, going over it or to the far side avoids it, and every cut shortens the arc.

const HeartScene := preload("res://enemies/boss/boss_heart.tscn")
const DT := 0.05
const TELL_S := 1.2 # D-008 (c): the heavy step tops out at 1.2 s

var _failed: Array[String] = []


class Victim:
	extends Node3D
	var hits: int = 0

	func apply_damage(_amount: float, _source: Node) -> void:
		hits += 1


func fail(msg: String) -> void:
	_failed.append(msg)


## A heart in Phase 3 with `cuts` cables already cut and the player at `at`.
func _phase_3(at: Vector3, cuts: int = 0) -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var victim := Victim.new()
	tree.root.add_child(victim)
	victim.position = at
	var heart: BossController = HeartScene.instantiate()
	heart.auto_advance = false
	tree.root.add_child(heart)
	while not heart.is_node_ready():
		await tree.process_frame
	for cable: BossCable in heart.cables:
		cable.set_process(false)
	heart.core.set_physics_process(false) # stepped by `_step`, on the same clock as the controller
	heart.begin(victim)
	heart.start_phase(3)
	for i: int in cuts:
		heart.cables[i].kill_weakpoint()
	return [heart, victim]


## One tick of the whole fight: the controller's clock and the core's own.
func _step(heart: BossController) -> void:
	heart.advance(DT)
	heart.core._physics_process(DT)


func _free(pair: Array) -> void:
	for node: Node in pair:
		node.get_parent().remove_child(node)
		node.free()


## The hall floor's height (the cables stand on it; the core sits on the 1.5 m plinth above it).
func _floor_y(heart: BossController) -> float:
	return heart.cables[0].global_position.y


func _offset(heart: BossController) -> Vector3:
	return (heart.core.get_node("Body") as Node3D).global_position - heart.global_position


## Runs one whole swing. Returns what was seen: {tell_s, taut, side, reach, low, moved_in_tell, attacked}.
## `move_to` (world space) is where the player stands, decided once the tell names the side.
func _one_swing(heart: BossController, victim: Victim, stand: Callable = Callable()) -> Dictionary:
	var clock: float = 0.0
	var tell_at: float = -1.0
	var swing_at: float = -1.0
	var seen: Dictionary = {"tell_s": -1.0, "taut": [], "side": Vector3.ZERO, "reach": 0.0,
			"low": INF, "moved_in_tell": 0.0, "attacked": false, "done": false}
	while clock < 40.0:
		clock += DT
		_step(heart)
		if tell_at < 0.0:
			if not heart.core.is_swinging():
				continue
			tell_at = clock - DT
			seen["side"] = heart.core.swing_direction()
			for cable: BossCable in heart.cables:
				if cable.is_taut():
					(seen["taut"] as Array).append(cable)
			if stand.is_valid():
				victim.position = stand.call(seen["side"]) + Vector3.UP * _floor_y(heart)
				victim.hits = 0
			continue
		var off: Vector3 = _offset(heart)
		var flat := Vector2(off.x, off.z).length()
		if heart.core.is_swing_telegraphing():
			seen["moved_in_tell"] = maxf(seen["moved_in_tell"], flat)
		else:
			if swing_at < 0.0:
				swing_at = clock - DT
				seen["tell_s"] = swing_at - tell_at
			seen["reach"] = maxf(seen["reach"], flat)
			seen["low"] = minf(seen["low"], heart.global_position.y + off.y - _floor_y(heart))
		for cable: BossCable in heart.cables:
			if cable.is_lashing():
				seen["attacked"] = true
		if heart.core.is_busy():
			seen["attacked"] = true
		if not heart.core.is_swinging():
			seen["done"] = true
			break
	return seen


func test_tell_precedes_every_swing_by_1_5_s() -> void:
	var pair: Array = await _phase_3(Vector3(12.0, 0.0, 0.0))
	var heart: BossController = pair[0]
	for n: int in 2:
		var seen: Dictionary = _one_swing(heart, pair[1])
		if not seen["done"]:
			fail("swing %d never happened" % n)
			break
		if absf(float(seen["tell_s"]) - TELL_S) > DT + 0.001:
			fail("swing %d: the tell led by %.2f s, expected %.1f s" % [n, seen["tell_s"], TELL_S])
		if (seen["taut"] as Array).is_empty():
			fail("swing %d: no cable went taut for the tell" % n)
		if float(seen["moved_in_tell"]) > 0.01:
			fail("swing %d: the core moved %.2f m during the tell" % [n, seen["moved_in_tell"]])
		if seen["attacked"]:
			fail("swing %d: another boss attack ran over the swing" % n)
		var side: Vector3 = seen["side"]
		for cable: BossCable in seen["taut"]:
			var to: Vector3 = cable.global_position - heart.global_position
			if Vector3(to.x, 0.0, to.z).normalized().dot(side) < 0.5:
				fail("swing %d: a cable on the wrong side went taut (%s)" % [n, cable.name])
		for cable: BossCable in heart.cables:
			if cable.is_taut():
				fail("swing %d: %s stayed taut after the swing" % [n, cable.name])
	_free(pair)


func test_swing_arc_shortens_with_every_cut() -> void:
	var reaches: Array[float] = []
	for cuts: int in 4:
		var pair: Array = await _phase_3(Vector3(12.0, 0.0, 0.0), cuts)
		var heart: BossController = pair[0]
		var seen: Dictionary = _one_swing(heart, pair[1])
		if not seen["done"]:
			fail("no swing with %d cables cut" % cuts)
		reaches.append(seen["reach"])
		_free(pair)
	for i: int in range(1, reaches.size()):
		if reaches[i] > reaches[i - 1] - 1.0:
			fail("cut %d did not shorten the arc: %s" % [i, str(reaches)])
	if reaches[0] < 10.0:
		fail("with no cut the core should swing across the hall, reached %.1f m" % reaches[0])
	if reaches[3] > 2.0:
		fail("with one cable left the core should barely move, reached %.1f m" % reaches[3])


func test_swing_hits_at_head_height_and_over_or_far_side_avoids_it() -> void:
	var cases: Array = [
		["standing in the arc", func(side: Vector3) -> Vector3: return side * 9.0, 1],
		["over the core", func(side: Vector3) -> Vector3: return side * 9.0 + Vector3.UP * 8.0, 0],
		["on the far side", func(side: Vector3) -> Vector3: return side * -9.0, 0],
	]
	for c: Array in cases:
		var pair: Array = await _phase_3(Vector3(12.0, 0.0, 0.0))
		var victim: Victim = pair[1]
		var seen: Dictionary = _one_swing(pair[0], victim, c[1])
		if victim.hits != int(c[2]):
			fail("%s: %d hits, expected %d" % [c[0], victim.hits, c[2]])
		var head: float = float(seen["low"])
		if head < 1.0 or head > 2.2:
			fail("%s: the core bottomed out at %.1f m, not head height" % [c[0], head])
		_free(pair)


func test_cut_cancels_the_swing_and_lets_the_cables_go() -> void:
	var pair: Array = await _phase_3(Vector3(12.0, 0.0, 0.0))
	var heart: BossController = pair[0]
	for _i: int in 800:
		_step(heart)
		if heart.core.is_swinging():
			break
	heart.cables[0].kill_weakpoint()
	if heart.core.is_swinging():
		fail("a cut must cancel the swing")
	for cable: BossCable in heart.cables:
		if cable.is_taut():
			fail("%s stayed taut after the cancelled swing" % cable.name)
	_free(pair)


func test_cut_mid_swing_brings_the_core_home_without_a_jump() -> void:
	var pair: Array = await _phase_3(Vector3(12.0, 0.0, 0.0))
	var heart: BossController = pair[0]
	var victim: Victim = pair[1]
	var out: float = 0.0
	for _i: int in 800:
		_step(heart)
		var off: Vector3 = _offset(heart)
		out = Vector2(off.x, off.z).length()
		if heart.core.is_swinging() and out > 10.0:
			break
	if out <= 10.0:
		fail("the core never got well out on the arc (%.1f m)" % out)
	var side: Vector3 = heart.core.swing_direction()
	var last: Vector3 = _offset(heart)
	heart.cables[0].kill_weakpoint()
	victim.position = side * 4.0 + Vector3.UP * _floor_y(heart) # on the way home
	victim.hits = 0
	var biggest: float = last.distance_to(_offset(heart))
	for _i: int in 40:
		last = _offset(heart)
		_step(heart)
		biggest = maxf(biggest, last.distance_to(_offset(heart)))
	if biggest > 1.0:
		fail("the cancelled swing jumped %.1f m in one step" % biggest)
	var home: Vector3 = _offset(heart)
	if Vector2(home.x, home.z).length() > 0.01:
		fail("the core is still %.1f m off its hang position after 2 s" % Vector2(home.x, home.z).length())
	if victim.hits != 0:
		fail("a cancelled swing hit the player on its way home")
	_free(pair)
