extends RefCounted
## #1624: a blast needs a clear line to shove an enemy, smash a prop or open a vent. A static wall
## between them stops all three; with no wall, or a charge on the surface, they still work.

const PLAYER := "res://player/player.tscn"
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PocketScene := preload("res://systems/secret/secret_pocket.tscn")
const BreakableScript := preload("res://systems/breakable/breakable.gd")

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_wall_stops_the_shove() -> void:
	for walled: bool in [true, false]:
		await _setup()
		var claw: Node3D = ClawScene.instantiate()
		claw.set("ai_enabled", false)
		claw.position = Vector3(0, 0, 0)
		_world.add_child(claw)
		if walled:
			_wall(Vector3(0, 1.5, 2))
		await _ticks(3)
		Events.explosion.emit(Vector3(0, 1.0, 4), 8.0, 10.0, null)
		var moved: bool = (claw.get("knockback_velocity") as Vector3).length() > 0.01
		if walled and moved:
			fail("a blast behind a wall shoved the Claw")
		if not walled and not moved:
			fail("a blast with no wall did not shove the Claw")
		_done()


func test_wall_stops_the_smash() -> void:
	for walled: bool in [true, false]:
		await _setup()
		var prop: StaticBody3D = BreakableScript.new()
		prop.set(&"kind", "crate")
		prop.set(&"use_kit_art", false)
		prop.position = Vector3(0, 1.0, 0)
		_world.add_child(prop)
		if walled:
			_wall(Vector3(0, 1.5, 2))
		await _ticks(3)
		Events.explosion.emit(Vector3(0, 1.5, 4), 8.0, 10.0, null)
		var broken: bool = prop.get(&"is_broken")
		if walled and broken:
			fail("a blast behind a wall broke the prop")
		if not walled and not broken:
			fail("a blast with no wall did not break the prop")
		if walled:
			# a charge on the prop's own surface still works
			Events.explosion.emit(Vector3(0, 1.5, 0.2), 2.0, 10.0, null)
			if not prop.get(&"is_broken"):
				fail("a charge on the prop's surface did not break it")
		_done()


func test_wall_stops_the_vent() -> void:
	for walled: bool in [true, false]:
		await _setup()
		var unlocks: ToolUnlocks = _player.get_node("ToolUnlocks")
		unlocks.start_with([&"satchel"] as Array[StringName])
		var pocket: SecretPocket = PocketScene.instantiate()
		pocket.level_id = &"level_1"
		pocket.secret_id = &"s"
		pocket.tool = &"satchel"
		pocket.position = Vector3(0, 1.0, 0)
		_world.add_child(pocket)
		await _ticks(3)
		var vent: Node3D = pocket.get_node("Door/VentPlate")
		if walled:
			_wall(vent.global_position + Vector3(0, 0, 1))
		Events.explosion.emit(vent.global_position + Vector3(0, 0, 2), 4.0, 10.0, null)
		if walled and pocket.is_open:
			fail("a blast behind a wall opened the vent")
		if not walled and not pocket.is_open:
			fail("a blast with no wall did not open the vent")
		if walled:
			Events.explosion.emit(vent.global_position + Vector3(0, 0, 0.05), 1.0, 10.0, null)
			if not pocket.is_open:
				fail("a charge on the vent's surface did not open it")
		_done()


func _wall(at: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 10, 0.2)
	shape.shape = box
	wall.add_child(shape)
	wall.position = at
	_world.add_child(wall)


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.name = "level_1"
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_player.position = Vector3(0, 0, 30)
	_player.add_to_group(&"player")
	_world.add_child(_player)
	tree.root.add_child(_world)
	await _ticks(3)


func _done() -> void:
	_player.remove_from_group(&"player")
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
		await tree.process_frame
