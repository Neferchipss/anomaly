extends RefCounted

const PLAYER := "res://player/player.tscn"
const Damageable := preload("res://combat/damageable.gd")

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _drops: Node
var _chance: float


func fail(msg: String) -> void:
	_failed.append(msg)


func test_default_chance_and_heal() -> void:
	if not is_equal_approx(Tune.data.health_drop_weakpoint_chance, 0.35):
		fail("drop chance %s, expected 0.35" % Tune.data.health_drop_weakpoint_chance)
	if not is_equal_approx(Tune.data.health_small_heal, 15.0):
		fail("small heal %s, expected 15" % Tune.data.health_small_heal)


func test_chance_one_drops_at_the_enemy() -> void:
	await _setup(1.0)
	await _kill(Vector3(6, 0, 0), true)
	_expect_one_drop_at(Vector3(6, 0, 0))
	_done()


func test_chance_zero_never_drops() -> void:
	await _setup(0.0)
	for i: int in 20:
		await _kill(Vector3(6, 0, 0), true)
	_expect_no_drop("with chance 0")
	_done()


func test_body_kills_never_drop() -> void:
	await _setup(1.0)
	for i: int in 20:
		await _kill(Vector3(6, 0, 0), false)
	_expect_no_drop("from body kills")
	_done()


func test_airborne_kill_rests_on_the_floor() -> void:
	await _setup(1.0)
	await _kill(Vector3(6, 9, -3), true)
	_expect_one_drop_at(Vector3(6, 0, -3))
	_done()


func test_floor_is_found_past_other_bodies_and_on_ledges() -> void:
	await _setup(1.0)
	_world.add_child(_box(StaticBody3D.new(), Vector3(4, 1, 4), Vector3(10, 1.5, 0)))
	var bystander := _box(CharacterBody3D.new(), Vector3(1, 2, 1), Vector3(10, 4, 0))
	_world.add_child(bystander)
	await _ticks(2)
	await _kill(Vector3(10, 8, 0), true)
	_expect_one_drop_at(Vector3(10, 2, 0))
	_done()


func test_real_jackal_claw_killed_in_the_air() -> void:
	await _setup(1.0)
	var claw: Node3D = (load("res://enemies/jackal_claw/jackal_claw.tscn") as PackedScene).instantiate()
	claw.position = Vector3(20, 4, 0)
	claw.process_mode = Node.PROCESS_MODE_DISABLED # hang it there
	_world.add_child(claw)
	await _ticks(2)
	claw.call("apply_damage", 10000.0, null, true)
	await _ticks(1)
	Engine.time_scale = 1.0
	_expect_one_drop_at(Vector3(20, 0, 0))
	_done()


func test_no_floor_no_drop() -> void:
	await _setup(1.0)
	await _kill(Vector3(500, 3, 0), true)
	_expect_no_drop("over a pit")
	_done()


func test_drop_heals_the_player_and_goes_on_death() -> void:
	await _setup(1.0)
	_player.call("apply_damage", 40.0, null)
	await _kill(_player.position, true)
	await _ticks(5)
	var health: float = _player.get_node("Health").get("health")
	if not is_equal_approx(health, 75.0):
		fail("health %s after walking over a drop, expected 75" % health)
	await _kill(Vector3(6, 0, 0), true)
	_player.call("apply_damage", 500.0, null)
	await _ticks(3)
	_expect_no_drop("left after the player died")
	_done()


func _setup(chance: float) -> void:
	_chance = Tune.data.health_drop_weakpoint_chance
	Tune.data.health_drop_weakpoint_chance = chance
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.add_child(_box(StaticBody3D.new(), Vector3(100, 1, 100), Vector3(0, -0.5, 0)))
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_drops = _player.get_node("HealthDrops")
	await _ticks(10)


func _done() -> void:
	Tune.data.health_drop_weakpoint_chance = _chance
	_world.get_parent().remove_child(_world)
	_world.free()


func _box(body: CollisionObject3D, size: Vector3, at: Vector3) -> CollisionObject3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body


## A real kill through `Damageable`, which is what announces `enemy_killed`.
func _kill(at: Vector3, by_weakpoint: bool) -> void:
	var enemy := Node3D.new()
	enemy.position = at
	var damageable := Damageable.new()
	enemy.add_child(damageable)
	_world.add_child(enemy)
	damageable.apply_damage(10000.0, null, by_weakpoint)
	enemy.free()
	await _ticks(1)
	# a weakpoint kill may leave the game in hit-stop (feel listeners)
	Engine.time_scale = 1.0


func _expect_one_drop_at(expected: Vector3) -> void:
	if _drops.get_child_count() != 1:
		fail("%d drops, expected 1" % _drops.get_child_count())
		return
	var at: Vector3 = (_drops.get_child(0) as Node3D).global_position
	if at.distance_to(expected) > 0.02:
		fail("drop at %s, expected %s" % [at, expected])


func _expect_no_drop(why: String) -> void:
	if _drops.get_child_count() != 0:
		fail("%d drops %s, expected none" % [_drops.get_child_count(), why])


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
