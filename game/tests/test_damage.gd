extends RefCounted
## Contract `damage`: Damageable, Hurtbox, and the Multi-F hitting them.

const DAMAGEABLE := "res://combat/damageable.gd"
const HURTBOX := "res://combat/hurtbox.gd"
const PLAYER := "res://player/player.tscn"
const DUMMY := "res://weapons/dev/target_dummy.tscn"

var _failed: Array[String] = []
var _kills: Array = [] # [enemy, by_weakpoint]
var _hits: Array = [] # [target, damage, is_weakpoint]
var _world: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_body_hit() -> void:
	_setup()
	var health: Node = _damageable(_enemy(), 100.0)
	var seen: Array = []
	health.connect(&"damaged", func(amount: float, _source: Node, weak: bool) -> void: seen.append([amount, weak]))
	var dealt: float = health.call(&"apply_damage", 30.0, null)
	if dealt != 30.0 or health.get(&"health") != 70.0 or seen != [[30.0, false]]:
		fail("dealt %s, health %s, damaged %s" % [dealt, health.get(&"health"), seen])
	await _done()


func test_weakpoint_hit_is_multiplied_and_hit_stops() -> void:
	_setup()
	var enemy: Node3D = _enemy()
	var health: Node = _damageable(enemy, 100.0)
	var head: Node = _hurtbox(enemy, true, Vector3.ZERO)
	var dealt: float = head.call(&"hit", 30.0, null)
	if dealt != 75.0 or health.get(&"health") != 25.0:
		fail("dealt %s, health %s, expected 75 and 25" % [dealt, health.get(&"health")])
	if not is_equal_approx(Engine.time_scale, Tune.data.weakpoint_hitstop_time_scale):
		fail("no hit-stop: time_scale %s" % Engine.time_scale)
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.1)
	if Engine.time_scale != 1.0:
		fail("time_scale %s after the hit-stop" % Engine.time_scale)
	await _done()


func test_death_emits_enemy_killed_once() -> void:
	_setup()
	var enemy: Node3D = _enemy()
	var health: Node = _damageable(enemy, 50.0)
	var deaths: Array = []
	health.connect(&"died", func(_source: Node, weak: bool) -> void: deaths.append(weak))
	# a listener that hits again from inside `damaged` must not kill it twice
	health.connect(&"damaged", func(_a: float, _s: Node, _w: bool) -> void: health.call(&"apply_damage", 100.0, null))
	health.call(&"apply_damage", 20.0, null, true)
	health.call(&"apply_damage", 100.0, null)
	if deaths.size() != 1 or _kills.size() != 1 or _kills[0][0] != enemy:
		fail("died %s, enemy_killed %s" % [deaths, _kills])
	await _done()


func test_overkill_does_not_go_negative() -> void:
	_setup()
	var health: Node = _damageable(_enemy(), 40.0)
	var dealt: float = health.call(&"apply_damage", 500.0, null)
	if dealt != 40.0 or health.get(&"health") != 0.0:
		fail("dealt %s, health %s" % [dealt, health.get(&"health")])
	if health.call(&"apply_damage", 10.0, null) != 0.0 or health.get(&"health") != 0.0:
		fail("a dead thing took damage")
	if _kills != [[health.get_parent(), false]]:
		fail("enemy_killed %s" % [_kills])
	await _done()


## The head sits inside the movement capsule, behind a trigger zone: the shot must reach it.
func test_gun_reaches_a_weakpoint_inside_the_movement_body() -> void:
	_setup()
	_player()
	var zone := Area3D.new()
	_add_sphere(zone, 0.5)
	zone.position = Vector3(0, 1.7, -3)
	_world.add_child(zone)
	var enemy: Node3D = _enemy(Vector3(0, 1.7, -6))
	_add_sphere(enemy, 1.0)
	var health: Node = _damageable(enemy, 100.0)
	_hurtbox(enemy, true, Vector3.ZERO)
	await _shoot()
	if _hits != [[enemy, 75.0, true]] or health.get(&"health") != 25.0:
		fail("hit_landed %s, health %s" % [_hits, health.get(&"health")])
	_hits.clear()
	await _shoot()
	if _hits != [[enemy, 25.0, true]] or _kills != [[enemy, true]]:
		fail("killing shot should report the 25 left: %s %s" % [_hits, _kills])
	await _done()


func test_gun_hits_the_dummy_head_and_body() -> void:
	_setup()
	var player: Node3D = _player()
	var dummy: Node3D = (load(DUMMY) as PackedScene).instantiate()
	dummy.position = Vector3(0, 0, -6)
	_world.add_child(dummy)
	await _shoot()
	var camera := player.find_children("*", "Camera3D", true, false)[0] as Camera3D
	var head := dummy.get_node_or_null(^"Head") as Node3D
	if head == null:
		fail("dummy has no Head")
	else:
		var rise: float = head.global_position.y - camera.global_position.y
		player.call(&"look", Vector2(0, rad_to_deg(atan2(rise, 6.0))))
		await _shoot()
		if _hits != [[dummy, 30.0, false], [dummy, 75.0, true]]:
			fail("hit_landed %s" % [_hits])
		if dummy.get("damage_taken") != 105.0 or dummy.get("hit_count") != 2:
			fail("dummy recorded %s in %s hits" % [dummy.get("damage_taken"), dummy.get("hit_count")])
	await _done()


func _setup() -> void:
	_kills.clear()
	_hits.clear()
	_world = Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(_world)
	Events.enemy_killed.connect(_on_kill)
	Events.hit_landed.connect(_on_hit)


func _done() -> void:
	Input.action_release(&"fire")
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.05)
	Events.enemy_killed.disconnect(_on_kill)
	Events.hit_landed.disconnect(_on_hit)
	_world.get_parent().remove_child(_world)
	_world.free()


## Placed before it enters the world: moved afterwards, it would carry off a player standing at the origin.
func _enemy(at := Vector3.ZERO) -> CharacterBody3D:
	var enemy := CharacterBody3D.new()
	enemy.position = at
	_world.add_child(enemy)
	return enemy


func _damageable(parent: Node, max_health: float) -> Node:
	var node: Node = (load(DAMAGEABLE) as GDScript).new()
	node.set(&"max_health", max_health)
	parent.add_child(node)
	return node


func _hurtbox(parent: Node, weak: bool, at: Vector3) -> Area3D:
	var area := Area3D.new()
	area.set_script(load(HURTBOX))
	area.set(&"is_weakpoint", weak)
	area.position = at
	_add_sphere(area, 0.2)
	parent.add_child(area)
	return area


func _add_sphere(body: CollisionObject3D, radius: float) -> void:
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	body.add_child(shape)


func _player() -> Node3D:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(50, 1, 50)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	var player: Node3D = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(player)
	return player


## One pistol shot, after the cooldown and any hit-stop are over.
func _shoot() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.05)
	for i: int in 30:
		await tree.physics_frame
	Input.action_press(&"fire")
	await tree.physics_frame
	Input.action_release(&"fire")
	await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout


func _on_kill(enemy: Node, by_weakpoint: bool) -> void:
	_kills.append([enemy, by_weakpoint])


func _on_hit(target: Node, _point: Vector3, _normal: Vector3, damage: float, weak: bool, _rage: bool) -> void:
	_hits.append([target, damage, weak])
