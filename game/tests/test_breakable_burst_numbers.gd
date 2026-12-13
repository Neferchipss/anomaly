extends RefCounted
## #1726: a bursting drum or lamp announces each enemy it hurts on `Events.hit_landed`, which is what
## the damage numbers listen to: the amount dealt, at the enemy's chest, never a weakpoint hit, and
## nothing for the player or other props.

const PLAYER := preload("res://player/player.tscn")
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const BreakableScript := preload("res://systems/breakable/breakable.gd")
const Damageable := preload("res://combat/damageable.gd")
const STAND_IN := preload("res://levels/arena/arena_standin_enemy.tscn")

var _failed: Array[String] = []
var _world: Node3D
var _hits: Array[Dictionary] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_drum_burst_shows_one_hit_per_enemy() -> void:
	await _burst_beside_two_enemies("drum")


func test_a_lamp_burst_shows_one_hit_per_enemy() -> void:
	await _burst_beside_two_enemies("lamp")


func _burst_beside_two_enemies(kind: String) -> void:
	_make_world()
	var prop: Node = _prop(kind, Vector3.ZERO)
	var crate: Node = _prop("cover_crate", Vector3(0, 0, 2.0))
	var claw: EnemyBase = _claw(Vector3(2.0, 0, 0))
	# a plain Damageable enemy with less health than the burst deals: the number is what was taken
	var weak: Node3D = _plain_enemy(Vector3(-2.0, 0, 0), Tune.data.fun_burst_damage * 0.5)
	var player: Node3D = PLAYER.instantiate()
	player.position = Vector3(0, 0, -2.0)
	_world.add_child(player)
	await _ticks(10)
	var claw_before: float = claw.health
	_hits.clear()
	Events.hit_landed.connect(_on_hit)
	prop.call(&"apply_damage", 5.0, player)
	await _ticks(2)
	Events.hit_landed.disconnect(_on_hit)

	if crate.get(&"is_broken"):
		fail("setup: the burst must not break the cover crate")
	if _hits.size() != 2:
		fail("%s: hit_landed fired %d times, expected once per enemy (2)" % [kind, _hits.size()])
	_expect_hit(claw, claw_before - claw.health)
	_expect_hit(weak, Tune.data.fun_burst_damage * 0.5)
	_done()


func test_a_dead_enemy_gets_no_number() -> void:
	_make_world()
	var drum: Node = _prop("drum", Vector3.ZERO)
	var enemy: Node3D = _plain_enemy(Vector3(2.0, 0, 0), 10.0)
	await _ticks(2)
	Damageable.find_on(enemy).apply_damage(10.0, null)
	_hits.clear()
	Events.hit_landed.connect(_on_hit)
	drum.call(&"apply_damage", 5.0, null)
	await _ticks(2)
	Events.hit_landed.disconnect(_on_hit)
	if not _hits.is_empty():
		fail("a dead enemy got %d hits" % _hits.size())
	_done()


func test_an_enemy_that_reports_no_amount_gets_no_number() -> void:
	_make_world()
	var drum: Node = _prop("drum", Vector3.ZERO)
	# the arena stand-in enemy's `apply_damage` returns nothing
	var stand_in: Node3D = STAND_IN.instantiate()
	stand_in.set(&"max_health_override", Tune.data.fun_burst_damage * 4.0)
	stand_in.position = Vector3(2.0, 0, 0)
	stand_in.add_to_group(&"enemy")
	_world.add_child(stand_in)
	await _ticks(2)
	var before: float = stand_in.get(&"health")
	_hits.clear()
	Events.hit_landed.connect(_on_hit)
	drum.call(&"apply_damage", 5.0, null)
	await _ticks(2)
	Events.hit_landed.disconnect(_on_hit)
	if not stand_in.get(&"health") < before:
		fail("the burst did not hurt the stand-in")
	if not _hits.is_empty():
		fail("an unknown amount was shown %d times" % _hits.size())
	_done()


# --- helpers -----------------------------------------------------------------

func _expect_hit(enemy: Node3D, dealt: float) -> void:
	for hit: Dictionary in _hits:
		if hit["target"] != enemy:
			continue
		if dealt <= 0.0 or not is_equal_approx(hit["damage"], dealt):
			fail("%s: hit_landed damage %s, dealt %s" % [enemy.name, hit["damage"], dealt])
		var rise: float = (hit["point"] as Vector3).y - enemy.global_position.y
		var flat: Vector3 = (hit["point"] as Vector3) - enemy.global_position
		if not is_equal_approx(rise, 1.0) or Vector2(flat.x, flat.z).length() > 0.1:
			fail("%s: hit point %s is not on the chest" % [enemy.name, hit["point"]])
		if hit["weakpoint"] or hit["rage_shot"]:
			fail("%s: a burst is not a weakpoint or Rage shot" % enemy.name)
		return
	fail("no hit_landed for %s" % enemy.name)


func _on_hit(target: Node, point: Vector3, _normal: Vector3, damage: float,
		is_weakpoint: bool, is_rage_shot: bool) -> void:
	_hits.append({"target": target, "point": point, "damage": damage,
			"weakpoint": is_weakpoint, "rage_shot": is_rage_shot})


func _make_world() -> void:
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	(Engine.get_main_loop() as SceneTree).root.add_child(_world)


func _prop(kind: String, at: Vector3) -> Node:
	var prop: StaticBody3D = BreakableScript.new()
	prop.set(&"kind", kind)
	prop.set(&"use_kit_art", false)
	prop.position = at
	_world.add_child(prop)
	return prop


func _claw(at: Vector3) -> EnemyBase:
	var claw: EnemyBase = CLAW.instantiate()
	claw.name = "Claw"
	claw.position = at
	_world.add_child(claw)
	return claw


func _plain_enemy(at: Vector3, health: float) -> Node3D:
	var enemy := StaticBody3D.new()
	enemy.name = "Plain"
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	enemy.add_child(shape)
	enemy.position = at
	enemy.add_to_group(&"enemy")
	var damageable := Damageable.new()
	damageable.max_health = health
	enemy.add_child(damageable)
	_world.add_child(enemy)
	return enemy


func _done() -> void:
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
