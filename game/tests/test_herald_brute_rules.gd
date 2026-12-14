extends RefCounted
## Headless tests for the Herald and Brute rules (Task #1561): the horn blast (trigger and hit) and the
## Brute backhand only reach targets within 2.5 m of height, a cabled Brute takes the full 25% from its
## rear tank burst (its cable does not cut it), and a wall stun, a tank burst and a crown break each
## stagger at exactly x2.5 weakpoint damage (no extra stagger multiplier on top).

const HeraldScene := preload("res://enemies/herald/herald.tscn")
const BruteScene := preload("res://enemies/brute/brute.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var hits: int = 0
	var last_launch: Vector3 = Vector3.ZERO

	func apply_damage(_amount: float, _source: Node = null) -> void:
		hits += 1

	func launch(v: Vector3) -> void:
		last_launch = v


func fail(msg: String) -> void:
	_failed.append(msg)


# --- horn blast -----------------------------------------------------------------------------------

func test_horn_blast_does_not_start_for_player_5m_above() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 5.0, 3.0)) # 3 m flat, 5 m up
	var herald: Node3D = _add_herald(root, true)
	herald.call(&"set_target", target)
	await _frames(2)
	await _real_seconds(1.3)
	if int(herald.call(&"get_blast_tells_started")) != 0 or int(herald.call(&"get_blasts_fired")) != 0:
		fail("the horn must not start for a player 5 m above it")
	if target.hits != 0:
		fail("a player 5 m above must take no horn damage, hits %d" % target.hits)
	_cleanup(root)


func test_horn_blast_still_hits_player_at_level() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, 3.0))
	var herald: Node3D = _add_herald(root, true)
	herald.call(&"set_target", target)
	await _frames(2)
	await _real_seconds(0.25)
	if int(herald.call(&"get_blast_tells_started")) != 1:
		fail("control: a level player 3 m away should start the horn tell")
	await _real_seconds(0.9)
	if int(herald.call(&"get_blasts_fired")) != 1 or target.hits != 1:
		fail("control: the horn should hit a level player once (fired %d, hits %d)"
				% [int(herald.call(&"get_blasts_fired")), target.hits])
	_cleanup(root)


func test_horn_blast_misses_player_who_rises_during_tell() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, 3.0))
	var herald: Node3D = _add_herald(root, true)
	herald.call(&"set_target", target)
	await _frames(2)
	await _real_seconds(0.25)
	if int(herald.call(&"get_blast_tells_started")) != 1:
		fail("setup: the horn tell should have started")
	target.position = Vector3(0.0, 5.0, 3.0) # jumps 5 m up before the blast lands
	await _real_seconds(0.9)
	if int(herald.call(&"get_blasts_fired")) != 1:
		fail("setup: the blast should still go off")
	if target.hits != 0 or target.last_launch != Vector3.ZERO:
		fail("a player 5 m above when the horn lands must not be hit or launched (hits %d)" % target.hits)
	_cleanup(root)


# --- Brute backhand -------------------------------------------------------------------------------

func test_backhand_misses_player_5m_above() -> void:
	var hits: int = await _backhand_hits(5.0)
	if hits != 0:
		fail("a backhand must not reach a player 5 m above the Brute, hits %d" % hits)


func test_backhand_still_hits_player_at_level() -> void:
	var hits: int = await _backhand_hits(0.0)
	if hits != 1:
		fail("control: a backhand should hit a level player once, hits %d" % hits)


func _backhand_hits(height_m: float) -> int:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, height_m, -2.4))
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	var swung: Array[bool] = [false]
	brute.connect(&"backhand_swung", func() -> void: swung[0] = true)
	if not bool(brute.call(&"start_backhand_now")):
		fail("setup: backhand should start with a melee token free")
		_cleanup(root)
		return -1
	brute.set("ai_enabled", true)
	var guard: int = 0
	while not swung[0] and guard < 60 * 2:
		await _physics_frames(1)
		guard += 1
	await _physics_frames(2)
	var hits: int = target.hits
	_cleanup(root)
	return hits


# --- cabled Brute: tank burst is full body damage -------------------------------------------------

func test_cabled_brute_takes_25_percent_from_tank_burst() -> void:
	var root := _make_arena_root()
	var herald: Node3D = _add_herald(root, false)
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	brute.position = Vector3(0.0, 0.0, 8.0)
	root.add_child(brute)
	await _frames(2)
	herald.call(&"refresh_cables_now")
	if not bool(herald.call(&"is_cabled", brute)):
		fail("setup: the Brute should be cabled")
		_cleanup(root)
		return
	var tank: Node = brute.call(&"get_tank_hitbox")
	var blasts: Array[float] = []
	brute.connect(&"tank_detonated", func(d: float) -> void: blasts.append(d))
	for _i: int in 5: # as many shots as the tank takes; its health is a balance number
		if blasts.is_empty():
			tank.call(&"hit", 60.0, null)
			await _real_seconds(0.08)
	if blasts.size() != 1:
		fail("the cabled Brute's tank should detonate once, got %d" % blasts.size())
		_cleanup(root)
		return
	var expected: float = float(brute.call(&"get_effective_max_health")) * Tune.data.brute_tank_blast_fraction
	if absf(blasts[0] - expected) > 1.0:
		fail("a cabled Brute should take 25%% of effective max health (%s), took %s" % [expected, blasts[0]])
	if absf(float(brute.get("body_damage_scale")) - 0.25) > 0.001:
		fail("body_damage_scale should be restored to 0.25 after the burst, got %s"
				% brute.get("body_damage_scale"))
	if absf(float(brute.call(&"get_weakpoint_multiplier")) - 2.5) > 0.001:
		fail("the tank stagger should be x2.5, got %s" % brute.call(&"get_weakpoint_multiplier"))
	_cleanup(root)


# --- stagger multiplier stays x2.5 ----------------------------------------------------------------

func test_wall_stun_staggers_at_x2_5() -> void:
	var root := _make_arena_root()
	_add_wall(root, Vector3(0.0, 1.1, -8.0), Vector3(12.0, 2.2, 1.0))
	var target := _add_target(root, Vector3(0.0, 0.0, -14.0))
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	await _break_drum(brute)
	var ended: Array = []
	brute.connect(&"charge_ended", func(w: bool, d: float) -> void: ended.append([w, d]))
	if not bool(brute.call(&"start_charge_now")):
		fail("setup: the Brute should charge once the drum is broken")
		_cleanup(root)
		return
	brute.set("ai_enabled", true)
	var guard: int = 0
	while ended.is_empty() and guard < 60 * 6:
		await _physics_frames(1)
		guard += 1
	await _physics_frames(2)
	if ended.is_empty() or not bool(ended[0][0]):
		fail("setup: the charge should end against the wall")
	elif not bool(brute.call(&"is_staggered")):
		fail("the wall stun should stagger the Brute")
	elif absf(float(brute.call(&"get_weakpoint_multiplier")) - 2.5) > 0.001:
		fail("wall stun weakpoint multiplier should be x2.5, got %s" % brute.call(&"get_weakpoint_multiplier"))
	_cleanup(root)


func test_crown_break_staggers_allies_at_x2_5() -> void:
	var root := _make_arena_root()
	var herald: Node3D = _add_herald(root, false)
	var claw: Node3D = _add_claw(root, Vector3(0.0, 0.0, 6.0))
	await _frames(2)
	herald.call(&"refresh_cables_now")
	if not bool(herald.call(&"is_cabled", claw)):
		fail("setup: the Claw should be cabled")
		_cleanup(root)
		return
	var crown: Node = herald.call(&"get_crown_hitbox")
	for _i: int in 5: # five pistol shots
		crown.call(&"hit", Tune.data.pistol_damage, null)
		await _real_seconds(0.08)
	if not bool(herald.call(&"is_crown_broken")):
		fail("setup: the crown should break past its weakpoint damage threshold")
	elif not bool(claw.call(&"is_staggered")):
		fail("the crown break should stagger the cabled ally")
	elif absf(float(claw.call(&"get_weakpoint_multiplier")) - 2.5) > 0.001:
		fail("crown break weakpoint multiplier should be x2.5, got %s" % claw.call(&"get_weakpoint_multiplier"))
	_cleanup(root)


# --- helpers --------------------------------------------------------------------------------------

func _break_drum(brute: Node) -> void:
	var drum: Node = brute.call(&"get_drum_hitbox")
	for _i: int in 3:
		drum.call(&"hit", 50.0, null)
		await _real_seconds(0.06)
	if not bool(brute.call(&"is_drum_broken")):
		fail("test setup: drum should be broken")
	brute.call(&"end_stagger")


func _add_herald(root: Node3D, ai: bool) -> Node3D:
	var herald: Node3D = HeraldScene.instantiate()
	herald.set("ai_enabled", ai)
	herald.set("apply_gravity", false)
	root.add_child(herald)
	return herald


func _add_claw(root: Node3D, pos: Vector3) -> Node3D:
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.set("apply_gravity", false)
	claw.position = pos
	root.add_child(claw)
	return claw


func _add_wall(root: Node3D, pos: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.position = pos
	wall.add_child(shape)
	root.add_child(wall)


func _add_target(root: Node3D, pos: Vector3) -> DummyTarget:
	var target := DummyTarget.new()
	target.position = pos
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
	box.size = Vector3(120.0, 1.0, 120.0)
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
