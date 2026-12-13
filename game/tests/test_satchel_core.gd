extends RefCounted
## Satchel core (#1554): full damage inside `satchel_core_radius_m`, straight-line falloff from
## there to 0 at `satchel_radius_m`, so a charge in the middle of a Claw ring kills the ring.

const PLAYER_SCENE := preload("res://player/player.tscn")
const CLAW_SCENE := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const BRUTE_SCENE := preload("res://enemies/brute/brute.tscn")
const DAMAGEABLE_SCRIPT := preload("res://combat/damageable.gd")

const ORIGIN := Vector3(0.0, 0.3, 0.0)
const RING_RADIUS_M := 2.8
const RING_CLAWS := 8

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_charge_in_a_claw_ring_kills_the_ring() -> void:
	var world: Node3D = await _make_world()
	var claws: Array[Damageable] = []
	for i: int in RING_CLAWS:
		var angle: float = TAU * float(i) / float(RING_CLAWS)
		var claw: EnemyBase = CLAW_SCENE.instantiate() as EnemyBase
		claw.position = Vector3(cos(angle) * RING_RADIUS_M, 0.05, sin(angle) * RING_RADIUS_M)
		world.add_child(claw)
		claws.append(DAMAGEABLE_SCRIPT.find_on(claw))
	await _ticks(5)
	for health: Damageable in claws:
		_check(is_equal_approx(health.health, 60.0), "setup: Claw should have 60 HP, has %.1f" % health.health)

	await _blast(world, ORIGIN)
	var alive: int = 0
	for health: Damageable in claws:
		if health.health > 0.0:
			alive += 1
	_check(alive == 0, "%d of %d Claws in the %.1f m ring survived" % [alive, RING_CLAWS, RING_RADIUS_M])

	# Play on past the corpses being freed: nothing may still be holding on to them.
	var cleanup_s: float = Tune.data.enemy_death_cleanup_delay_s
	await _ticks(int(ceil(cleanup_s * float(Engine.physics_ticks_per_second))) + 30)
	var left: int = 0
	for i: int in claws.size():
		if is_instance_valid(claws[i]):
			left += 1
	_check(left == 0, "%d dead Claws were never freed" % left)
	_teardown(world)


func test_damage_by_distance() -> void:
	var world: Node3D = await _make_world()
	var expected: Dictionary = {0.0: 80.0, 1.0: 80.0, 2.0: 80.0, 2.8: 80.0, 3.0: 80.0, 4.0: 40.0, 5.0: 0.0}
	var origin := Vector3(0.0, 1.0, 0.0)
	for distance: float in expected:
		var target: StaticBody3D = _make_box_body(Vector3(0.2, 0.2, 0.2), origin + Vector3(distance, 0.0, 0.0))
		var health: Damageable = DAMAGEABLE_SCRIPT.new()
		health.name = "Damageable"
		health.max_health = 200.0
		target.add_child(health)
		world.add_child(target)
		await _ticks(3)
		await _blast(world, origin)
		var taken: float = 200.0 - health.health
		print("satchel damage at %.1f m: %.1f" % [distance, taken])
		_check(absf(taken - float(expected[distance])) < 0.5,
				"damage at %.1f m was %.2f, expected %.1f" % [distance, taken, expected[distance]])
		world.remove_child(target)
		target.free()
	_teardown(world)


func test_brute_takes_at_most_80() -> void:
	var world: Node3D = await _make_world()
	var brute: EnemyBase = BRUTE_SCENE.instantiate() as EnemyBase
	brute.position = Vector3(1.0, 0.05, 0.0)
	world.add_child(brute)
	await _ticks(5)
	var health: Damageable = DAMAGEABLE_SCRIPT.find_on(brute)
	var before: float = health.health
	await _blast(world, ORIGIN)
	var taken: float = before - health.health
	print("satchel damage to a Brute at 1.0 m: %.1f" % taken)
	_check(taken > 0.0 and taken <= 80.0, "Brute took %.2f, expected more than 0 and at most 80" % taken)
	_teardown(world)


func _blast(world: Node3D, origin: Vector3) -> void:
	var satchel: Node = world.get_node(^"Player/Abilities/Satchel")
	satchel.set_satchel_count(Tune.data.satchel_max)
	var saved_cd: float = Tune.data.satchel_throw_cooldown_s
	Tune.data.satchel_throw_cooldown_s = 0.0
	_check(satchel.throw_charge(), "failed to throw a satchel")
	var charge: Node3D = satchel.get_live_charge()
	charge.stick_at(origin - Vector3.UP * 0.05, Vector3.UP, null)
	charge.global_position = origin
	_check(satchel.detonate(), "detonate() failed")
	Tune.data.satchel_throw_cooldown_s = saved_cd
	await _ticks(2)


func _make_world() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	world.add_child(_make_box_body(Vector3(200.0, 1.0, 200.0), Vector3(0.0, -0.5, 0.0)))
	var player: Node3D = PLAYER_SCENE.instantiate()
	player.name = "Player"
	# Far away, so neither the blast nor the Claws reach it.
	player.position = Vector3(0.0, 0.05, 40.0)
	world.add_child(player)
	tree.root.add_child(world)
	await _ticks(8)
	return world


func _make_box_body(size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	body.position = pos
	return body


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _teardown(world: Node3D) -> void:
	world.get_parent().remove_child(world)
	world.free()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
