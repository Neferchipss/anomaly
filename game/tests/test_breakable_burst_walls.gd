extends RefCounted
## #1659: a bursting drum or lamp only hurts enemies it can see. A Claw behind a static wall takes
## nothing; a Claw in the open takes `fun_burst_damage`. Other props and weakpoints never block.

const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const BreakableScript := preload("res://systems/breakable/breakable.gd")

var _failed: Array[String] = []
var _world: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_wall_shields_a_claw_from_a_drum_burst() -> void:
	_make_world()
	_add_wall(Vector3(1.2, 2.0, 0.0))
	var drum: Node = _prop("drum", Vector3.ZERO)
	var hidden: EnemyBase = _claw(Vector3(2.2, 0.0, 0.0))
	var open: EnemyBase = _claw(Vector3(-2.2, 0.0, 0.0))
	await _ticks(10)
	drum.call(&"apply_damage", 5.0, null)
	await _ticks(2)
	for claw: EnemyBase in [hidden, open]:
		if claw.get_hit_center().distance_to(Vector3(0, 0.4, 0)) > Tune.data.fun_burst_radius_m:
			fail("setup: a Claw is outside the burst radius at %s" % claw.global_position)
	if not is_equal_approx(hidden.health, hidden.max_health):
		fail("the Claw behind the wall has %s of %s HP" % [hidden.health, hidden.max_health])
	if not is_equal_approx(open.health, open.max_health - Tune.data.fun_burst_damage):
		fail("the Claw in the open has %s of %s HP" % [open.health, open.max_health])
	_done()


func test_another_prop_in_between_does_not_block_a_lamp_burst() -> void:
	_make_world()
	var lamp: Node = _prop("lamp", Vector3(0, 1.5, 0))
	var cover: Node = _prop("cover_crate", Vector3(1.1, 0.0, 0.0))
	var claw: EnemyBase = _claw(Vector3(2.4, 0.0, 0.0))
	await _ticks(10)
	lamp.call(&"apply_damage", 5.0, null)
	await _ticks(2)
	if cover.get(&"is_broken"):
		fail("setup: the burst must not break the cover crate")
	if not is_equal_approx(claw.health, claw.max_health - Tune.data.fun_burst_damage):
		fail("the Claw behind a prop has %s of %s HP" % [claw.health, claw.max_health])
	_done()


# --- helpers -----------------------------------------------------------------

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


func _add_wall(at: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 4.0, 6.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = at
	_world.add_child(wall)


func _prop(kind: String, at: Vector3) -> Node:
	var prop: StaticBody3D = BreakableScript.new()
	prop.set(&"kind", kind)
	prop.set(&"marked", false)
	prop.set(&"use_kit_art", false)
	prop.position = at
	_world.add_child(prop)
	return prop


func _claw(at: Vector3) -> EnemyBase:
	var claw: EnemyBase = CLAW.instantiate()
	claw.set(&"ai_enabled", false)
	claw.position = at
	_world.add_child(claw)
	return claw


func _done() -> void:
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
