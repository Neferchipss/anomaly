extends RefCounted
## Only level geometry shields a target from the satchel, Rage Burst and melee (DESIGN → Decided
## 2026-12-11, `combat/blast_sight.gd`): an enemy or crate in front never covers the one behind.

const PLAYER := preload("res://player/player.tscn")
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const CRATE := preload("res://systems/breakable/cover_crate.tscn")
## A Claw killed by the blast stops colliding, so whether it shields would depend on hit order.
const TOUGH_HEALTH := 1000.0

var _failed: Array[String] = []
var _world: Node3D
var _player: Player


func fail(msg: String) -> void:
	_failed.append(msg)


func test_satchel_hits_both_claws_in_a_line() -> void:
	var front := _claw(-2.0)
	var back := _claw(-3.2)
	await _setup([front, back])
	await _detonate_at(Vector3(0.0, 1.0, -0.8))
	_check(_hurt(front), "satchel missed the front Claw")
	_check(_hurt(back), "satchel: the front Claw shielded the one behind")
	_teardown()


func test_satchel_stuck_on_the_front_claw_hurts_the_one_behind() -> void:
	var front := _claw(-3.0)
	var back := _claw(-4.2)
	await _setup([front, back])
	await _detonate_at(Vector3(0.0, 1.0, -2.55), front)
	_check(_hurt(front), "stuck satchel missed the Claw it was on")
	_check(_hurt(back), "stuck satchel: the Claw it was on shielded the one behind")
	_teardown()


func test_satchel_hits_the_claw_behind_a_crate() -> void:
	var crate := _crate(-2.0)
	var claw := _claw(-3.4)
	await _setup([crate, claw])
	await _detonate_at(Vector3(0.0, 0.5, -0.8))
	_check(_hurt(claw), "satchel: a crate shielded the Claw behind it")
	_teardown()


func test_enemy_between_the_charge_and_you_keeps_the_blast_jump() -> void:
	var claw := _claw(-1.0)
	await _setup([claw])
	# low, so the blast pushes up as well as back
	await _detonate_at(Vector3(0.0, 0.2, -2.0))
	_check(_player.velocity.y > 0.0, "a Claw cancelled the blast jump (vy %.2f)" % _player.velocity.y)
	_teardown()


func test_rage_burst_hits_both_claws_in_a_line() -> void:
	var front := _claw(-3.0)
	var back := _claw(-4.2)
	await _setup([front, back])
	await _burst()
	_check(_hurt(front), "Burst missed the front Claw")
	_check(_hurt(back), "Burst: the front Claw shielded the one behind")
	_teardown()


func test_melee_hits_both_claws_in_a_line() -> void:
	var front := _claw(-1.1)
	var back := _claw(-2.1)
	await _setup([front, back])
	await _swing()
	_check(_hurt(front), "melee missed the front Claw")
	_check(_hurt(back), "melee: the front Claw shielded the one behind")
	_teardown()


func test_a_wall_still_blocks_the_satchel() -> void:
	var front := _claw(-3.0)
	var back := _claw(-4.2)
	await _setup([_wall(-2.0), front, back])
	await _detonate_at(Vector3(0.0, 1.0, -0.8))
	_check(not _hurt(front) and not _hurt(back), "satchel reached through a wall")
	_teardown()


func test_a_wall_still_blocks_the_rage_burst() -> void:
	var front := _claw(-3.0)
	var back := _claw(-4.2)
	await _setup([_wall(-2.0), front, back])
	await _burst()
	_check(not _hurt(front) and not _hurt(back), "Burst reached through a wall")
	_teardown()


func test_a_wall_still_blocks_melee() -> void:
	var front := _claw(-1.4)
	var back := _claw(-2.2)
	await _setup([_wall(-0.7), front, back])
	await _swing()
	_check(not _hurt(front) and not _hurt(back), "melee reached through a wall")
	_teardown()


func _claw(z: float) -> CharacterBody3D:
	var claw: CharacterBody3D = CLAW.instantiate()
	claw.set(&"ai_enabled", false)
	claw.position = Vector3(0.0, 0.0, z)
	claw.set(&"max_health", TOUGH_HEALTH)
	return claw


func _crate(z: float) -> Node3D:
	var crate: Node3D = CRATE.instantiate()
	crate.position = Vector3(0.0, 0.0, z)
	return crate


## 6 m wide, 3 m tall, thinner than the gap to the Claws.
func _wall(z: float) -> StaticBody3D:
	var body := _box(Vector3(6.0, 3.0, 0.2))
	body.position = Vector3(0.0, 1.5, z)
	return body


func _box(size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body


func _hurt(claw: Variant) -> bool:
	return not is_instance_valid(claw) or claw.health < claw.max_health


func _detonate_at(at: Vector3, stuck_on: Node3D = null) -> void:
	var satchel: Node = _player.get_node(^"Abilities/Satchel")
	_check(satchel.throw_charge(), "no satchel to throw")
	var charge: Node3D = satchel.get_live_charge()
	charge.stick_at(at, Vector3.BACK, stuck_on)
	_check(satchel.detonate(), "satchel did not detonate")
	await _tick()


func _burst() -> void:
	Events.rage_activated.emit()
	await _tick()
	_check(_player.get_node(^"Abilities/RageBurst").try_burst(), "no Burst")
	await _tick()


func _swing() -> void:
	_check(_player.get_node(^"Abilities/Parry").press(), "no swing")
	for i: int in 20:
		await _tick()


## A floor, the player at the origin facing -Z, and `extra` (positioned beforehand).
func _setup(extra: Array) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := _box(Vector3(60.0, 1.0, 60.0))
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	_player = PLAYER.instantiate()
	_world.add_child(_player)
	for node: Node in extra:
		_world.add_child(node)
	tree.root.add_child(_world)
	for i: int in 10:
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
