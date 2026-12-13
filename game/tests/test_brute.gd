extends RefCounted
## Headless tests for the Brute, part 1 (Task #375): ~1200 HP from tuning, feed drum breaks at ~400
## weakpoint damage and the gatling never fires again, the gatling respects the ranged attack token,
## and a ~1 s white-hot spin-up precedes every sweep.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var hits: int = 0

	func apply_damage(_amount: float, _source: Node = null) -> void:
		hits += 1


class DummyAttacker:
	extends Node3D

	func is_alive() -> bool:
		return true

	func is_staggered() -> bool:
		return false


func fail(msg: String) -> void:
	_failed.append(msg)


func test_hp_from_tuning() -> void:
	var root := _make_arena_root()
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	await _frames(2)
	if not is_equal_approx(float(brute.get("max_health")), Tune.data.brute_max_health):
		fail("expected max_health %s, got %s" % [Tune.data.brute_max_health, brute.get("max_health")])
	if Tune.data.brute_max_health < 1000.0 or Tune.data.brute_max_health > 1400.0:
		fail("Brute HP should be ~1200, tuning says %s" % Tune.data.brute_max_health)
	if bool(brute.call(&"is_parryable")):
		fail("the gatling must not be parryable")
	_cleanup(root)


func test_drum_breaks_at_500_and_gatling_never_fires_again() -> void:
	var root := _make_arena_root()
	var target := _add_target(root)
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)

	var broken_count: Array[int] = [0]
	brute.connect(&"drum_broken", func() -> void: broken_count[0] += 1)
	var drum: Node = brute.call(&"get_drum_hitbox")
	if not bool(drum.get(&"is_weakpoint")):
		fail("drum must be a weakpoint")
	# Raw 60 -> 150 weakpoint damage per hit (x2.5): 300 after two hits, 450 after three, 500 with a final 50.
	var d1: float = float(drum.call(&"hit", 60.0, null))
	await _real_seconds(0.08)
	var d2: float = float(drum.call(&"hit", 60.0, null))
	await _real_seconds(0.08)
	if not is_equal_approx(d1, 150.0) or not is_equal_approx(d2, 150.0):
		fail("expected x2.5 weakpoint hits of 150, got %s and %s" % [d1, d2])
	if bool(brute.call(&"is_drum_broken")) or broken_count[0] != 0:
		fail("drum broke early at %s weakpoint damage" % drum.get(&"weakpoint_damage_taken"))
	drum.call(&"hit", 60.0, null)
	await _real_seconds(0.08)
	if bool(brute.call(&"is_drum_broken")):
		fail("drum broke early at 450 weakpoint damage")
	drum.call(&"hit", 20.0, null)
	await _real_seconds(0.08)
	if not bool(brute.call(&"is_drum_broken")) or broken_count[0] != 1:
		fail("drum should break after 500 weakpoint damage (taken %s, signals %s)" % [
			drum.get(&"weakpoint_damage_taken"), broken_count[0]
		])
	if not bool(drum.get(&"is_weakpoint")):
		fail("the stump must stay a weakpoint")
	var stump_hit: float = float(drum.call(&"hit", 10.0, null))
	await _real_seconds(0.08)
	if not is_equal_approx(stump_hit, 25.0):
		fail("stump should still take x2.5 (25 from 10), got %s" % stump_hit)
	if broken_count[0] != 1:
		fail("drum_broken must emit once, got %s" % broken_count[0])

	# With AI on, the gatling never starts again.
	brute.set("ai_enabled", true)
	var before_spin: int = int(brute.call(&"get_spinups_started"))
	var before_shots: int = int(brute.call(&"get_shots_fired"))
	if bool(brute.call(&"start_gatling_now")):
		fail("start_gatling_now must refuse after the drum broke")
	await _physics_frames(60 * 6)
	if int(brute.call(&"get_spinups_started")) != before_spin or int(brute.call(&"get_shots_fired")) != before_shots:
		fail("gatling started/fired after the drum broke")
	_cleanup(root)


func test_drum_break_mid_sweep_stops_fire() -> void:
	var root := _make_arena_root()
	var target := _add_target(root)
	var brute: Node3D = BruteScene.instantiate()
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	var guard: int = 0
	while not bool(brute.call(&"is_sweeping")) and guard < 60 * 5:
		await _physics_frames(1)
		guard += 1
	if not bool(brute.call(&"is_sweeping")):
		fail("Brute never began a sweep")
		_cleanup(root)
		return
	var drum: Node = brute.call(&"get_drum_hitbox")
	for _i: int in 4:
		drum.call(&"hit", 60.0, null)
		await _real_seconds(0.06)
	var shots: int = int(brute.call(&"get_shots_fired"))
	await _physics_frames(60)
	if int(brute.call(&"get_shots_fired")) != shots:
		fail("tracers kept firing after the drum broke mid-sweep")
	var pool: Node = AttackTokenPoolScript.get_for_node(brute)
	if pool.call(&"has_token", brute):
		fail("token not released after the drum broke")
	_cleanup(root)


func test_gatling_respects_ranged_token() -> void:
	var root := _make_arena_root()
	var target := _add_target(root)
	var pool: Node = root.get_node(^"AttackTokenPool")
	var squatter := DummyAttacker.new()
	root.add_child(squatter)
	if not bool(pool.call(&"request_token", squatter, AttackTokenPoolScript.AttackKind.RANGED, null)):
		fail("test setup: squatter should get the ranged token")
	var brute: Node3D = BruteScene.instantiate()
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	await _physics_frames(60 * 3)
	if int(brute.call(&"get_spinups_started")) != 0 or int(brute.call(&"get_shots_fired")) != 0:
		fail("Brute spun up or fired without the ranged token")
	pool.call(&"release_token", squatter)
	var guard: int = 0
	while int(brute.call(&"get_spinups_started")) == 0 and guard < 60 * 3:
		await _physics_frames(1)
		guard += 1
	if int(brute.call(&"get_spinups_started")) == 0:
		fail("Brute should spin up once the token is free")
	if not bool(brute.call(&"has_attack_token", AttackTokenPoolScript.AttackKind.RANGED)):
		fail("Brute should hold the ranged token while the gatling works")
	_cleanup(root)


func test_spinup_precedes_every_sweep() -> void:
	var root := _make_arena_root()
	var target := _add_target(root)
	var brute: Node3D = BruteScene.instantiate()
	brute.call(&"set_target", target)
	var events: Array[String] = []
	var spin_s: Array[float] = []
	brute.connect(&"gatling_spinup_started", func(d: float) -> void:
		events.append("spinup")
		spin_s.append(d))
	brute.connect(&"gatling_sweep_started", func(_d: float) -> void: events.append("sweep"))
	brute.connect(&"gatling_fired", func(_y: float, _h: bool) -> void: events.append("fire"))
	root.add_child(brute)
	var heat_seen: Array[float] = [0.0]
	var visual: Node = brute.call(&"get_visual")
	for _f: int in 60 * 14:
		await _physics_frames(1)
		if bool(brute.call(&"is_spinning_up")):
			heat_seen[0] = maxf(heat_seen[0], float(visual.call(&"get_heat")))
	var sweeps: int = events.count("sweep")
	if sweeps < 2:
		fail("expected at least 2 sweeps in 14 s, got %s (%s events)" % [sweeps, events.size()])
	var prev: String = ""
	for e: String in events:
		if e == "sweep" and prev != "spinup":
			fail("a sweep started without a spin-up right before it")
		if e == "fire" and prev != "sweep" and prev != "fire":
			fail("a tracer fired outside a sweep")
		prev = e
	for d: float in spin_s:
		if d < 0.8 or d > 1.3:
			fail("spin-up should last ~1 s, got %s" % d)
	if heat_seen[0] < 0.8:
		fail("barrels should be nearly white-hot by the end of the spin-up, heat %s" % heat_seen[0])
	_cleanup(root)


func _add_target(root: Node3D) -> DummyTarget:
	var target := DummyTarget.new()
	target.position = Vector3(0.0, 1.0, -12.0)
	root.add_child(target)
	return target


func _make_arena_root() -> Node3D:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var pool := AttackTokenPoolScript.new()
	pool.name = "AttackTokenPool"
	pool.allow_when_no_camera = true
	root.add_child(pool)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	floor_shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	tree.root.add_child(root)
	return root


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.free()


func _frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.process_frame


func _physics_frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout
