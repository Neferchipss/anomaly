extends RefCounted
## #699: Claws and Pouncers fan out over the shared pool's bearing slots instead of queuing.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D

	func apply_damage(_amount: float, _source: Node = null) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


func test_line_of_claws_takes_spread_slots() -> void:
	var rig := _make_rig()
	var claws: Array[Node3D] = _spawn_line(rig, 5)
	await _physics_frames(45)
	var pool: AttackTokenPoolScript = rig["pool"]
	var slots: Dictionary = {}
	for c: Node3D in claws:
		var s: int = pool.get_slot(c)
		if s < 0:
			fail("a Claw has no slot")
		slots[s] = true
	if slots.size() < 4:
		fail("expected at least 4 distinct slots, got %d (%s)" % [slots.size(), slots.keys()])
	var span: float = _slot_span_deg(slots.keys())
	if span < 180.0:
		fail("slots spread over only %.0f deg of bearing" % span)
	_cleanup(rig["root"])


func test_reassignment_never_twice_inside_half_a_second() -> void:
	var rig := _make_rig()
	_spawn_line(rig, 5)
	await _physics_frames(240)
	var pool: AttackTokenPoolScript = rig["pool"]
	var times: Array[float] = pool.reassign_times
	if times.size() < 3:
		fail("expected several reassignments in 4 s, got %d" % times.size())
	for i: int in range(1, times.size()):
		if times[i] - times[i - 1] < AttackTokenPoolScript.REASSIGN_INTERVAL_S - 0.001:
			fail("reassigned twice within %.3f s" % (times[i] - times[i - 1]))
	_cleanup(rig["root"])


func test_lone_claw_still_reaches_the_player() -> void:
	var rig := _make_rig()
	var claws: Array[Node3D] = _spawn_line(rig, 1)
	var target: Node3D = rig["target"]
	var reached: bool = false
	for _i: int in 360:
		await _physics_frames(1)
		if _flat_dist(claws[0], target) <= Tune.data.jackal_claw_attack_range_m:
			reached = true
			break
	if not reached:
		fail("a lone Claw never reached melee range (dist %.2f)" % _flat_dist(claws[0], target))
	_cleanup(rig["root"])


func test_all_five_reach_melee_range_within_12_s() -> void:
	var rig := _make_rig()
	var claws: Array[Node3D] = _spawn_line(rig, 5)
	var target: Node3D = rig["target"]
	var reached: Array[bool] = [false, false, false, false, false]
	for _i: int in 720:
		await _physics_frames(1)
		for k: int in claws.size():
			if _flat_dist(claws[k], target) <= Tune.data.jackal_claw_attack_range_m:
				reached[k] = true
	for k: int in claws.size():
		if not reached[k]:
			fail("Claw %d never reached melee range in 12 s (dist %.2f)" % [k, _flat_dist(claws[k], target)])
	_cleanup(rig["root"])


func _slot_span_deg(slots: Array) -> float:
	var sorted: Array = slots.duplicate()
	sorted.sort()
	var step: float = 360.0 / float(AttackTokenPoolScript.SLOT_COUNT)
	var largest_gap: float = 0.0
	for i: int in sorted.size():
		var next: float = float(sorted[(i + 1) % sorted.size()]) + (float(AttackTokenPoolScript.SLOT_COUNT) if i == sorted.size() - 1 else 0.0)
		largest_gap = maxf(largest_gap, (next - float(sorted[i])) * step)
	return 360.0 - largest_gap if sorted.size() > 1 else 0.0


func _flat_dist(a: Node3D, b: Node3D) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()


func _spawn_line(rig: Dictionary, count: int) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for i: int in count:
		var claw: Node3D = ClawScene.instantiate()
		# A line down one side of the player (+X), 11 m out.
		claw.position = Vector3(11.0, 0.0, -4.0 + 2.0 * float(i) if count > 1 else 0.0)
		(rig["root"] as Node3D).add_child(claw)
		claw.call(&"set_attack_token_pool", rig["pool"])
		claw.call(&"set_target", rig["target"])
		out.append(claw)
	return out


func _make_rig() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var pool := AttackTokenPoolScript.new()
	pool.name = "AttackTokenPool"
	pool.allow_when_no_camera = true
	root.add_child(pool)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	floor_shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	var target := DummyTarget.new()
	root.add_child(target)
	tree.root.add_child(root)
	return {"root": root, "pool": pool, "target": target}


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.free()


func _physics_frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
