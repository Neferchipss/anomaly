extends RefCounted
## Rage Burst needs line of sight to each enemy it hits (DESIGN → Signature mechanic, like the
## satchel): no damage and no stagger through a wall, even when the enemy is inside the 8 m sphere.

const PLAYER := preload("res://player/player.tscn")
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const TICK := 1.0 / 60.0

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _burst: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_claw_in_the_open_takes_damage_and_stagger() -> void:
	var claw: CharacterBody3D = CLAW.instantiate()
	claw.set(&"ai_enabled", false)
	claw.position = Vector3(0.0, 0.0, -3.0)
	await _setup([claw])
	await _burst_now()
	_check(claw.health == claw.max_health - Tune.data.rage_burst_damage,
			"open Claw at %s, expected a hit" % claw.health)
	_check(claw.is_staggered(), "open Claw was not staggered")
	_teardown()


func test_claw_behind_a_wall_inside_radius_takes_nothing() -> void:
	var claw: CharacterBody3D = CLAW.instantiate()
	claw.set(&"ai_enabled", false)
	claw.position = Vector3(0.0, 0.0, -4.0)
	var wall := _wall(Vector3(0.0, 1.2, -2.0))
	await _setup([wall, claw])
	await _burst_now()
	_check(claw.health == claw.max_health, "Claw behind a wall took damage: %s" % claw.health)
	_check(not claw.is_staggered(), "Claw behind a wall was staggered")
	_teardown()


func test_claw_behind_a_wall_with_a_weakpoint_collider_is_still_blocked() -> void:
	var claw: CharacterBody3D = CLAW.instantiate()
	claw.set(&"ai_enabled", false)
	claw.position = Vector3(0.0, 0.0, -4.0)
	var wall := _wall(Vector3(0.0, 1.2, -2.0))
	await _setup([wall, claw])
	_check(_has_weakpoint(claw), "the Claw has no weakpoint collider to test with")
	await _burst_now()
	_check(claw.health == claw.max_health, "weakpoint Claw behind a wall took damage: %s" % claw.health)
	_check(not claw.is_staggered(), "weakpoint Claw behind a wall was staggered")
	_teardown()


## A 2.4 m tall, gap-free wall centred on `at`, 6 m wide, facing the player.
func _wall(at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 2.4, 0.4)
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body


func _has_weakpoint(node: Node) -> bool:
	for child: Node in node.find_children("*", "CollisionObject3D", true, false):
		if child.get(&"is_weakpoint") == true:
			return true
	return false


func _burst_now() -> void:
	# let the Claw settle on the floor, then activate Rage and burst on the next tick
	for i: int in 10:
		await _tick()
	Events.rage_activated.emit()
	await _tick()
	_burst.try_burst()
	for i: int in 20:
		await _tick()


## A floor, the player at the origin facing -Z, and anything extra (positioned beforehand).
func _setup(extra: Array) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100.0, 1.0, 100.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	_player = PLAYER.instantiate()
	_world.add_child(_player)
	for node: Node in extra:
		_world.add_child(node)
	tree.root.add_child(_world)
	_burst = _player.get_node(^"Abilities/RageBurst")
	for i: int in 3:
		await _tick()


func _teardown() -> void:
	Events.rage_ended.emit()
	_world.free()


## Waits until every node has run one physics tick.
func _tick() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	# `physics_frame` fires before the nodes process, `process_frame` after them
	await tree.physics_frame
	await tree.process_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
