extends RefCounted
## #1586: Return Charge still pays when a grapple re-labels a blast jump's flight.

const PLAYER_SCENE := "res://player/player.tscn"
const LimitScript := preload("res://player/skills/satchel_refund_limit.gd")

var _failed: Array[String] = []
var _world: Node3D
var _player: Player


func fail(msg: String) -> void:
	_failed.append(msg)


func test_blast_then_grapple_then_weakpoint_kill_refunds_once_and_landing_ends_it() -> void:
	await _setup()
	var satchel: Node = _player.get_node(^"Abilities/Satchel")
	satchel.call(&"set_satchel_count", 1)
	_player.launch(Vector3(0.0, 30.0, 0.0), &"blast")
	await _ticks(3)
	Events.grapple_started.emit(null)
	if _player.airborne_cause() != &"grapple":
		fail("grapple should relabel the flight, got %s" % _player.airborne_cause())
	Events.enemy_killed.emit(_player, true)
	if satchel.call(&"get_satchel_count") != 2:
		fail("blast then grapple weakpoint kill should refund one satchel")
	LimitScript.reset()
	await _ticks(400)  # land
	if not _player.is_on_floor() or _player.blasted_this_flight():
		fail("should have landed and cleared the blast flag")
	Events.enemy_killed.emit(_player, true)
	if satchel.call(&"get_satchel_count") != 2:
		fail("a kill after landing must not refund")
	await _teardown()


func test_grapple_without_blast_does_not_refund() -> void:
	await _setup()
	var satchel: Node = _player.get_node(^"Abilities/Satchel")
	satchel.call(&"set_satchel_count", 1)
	_player.launch(Vector3(0.0, 30.0, 0.0))
	await _ticks(3)
	Events.grapple_started.emit(null)
	Events.enemy_killed.emit(_player, true)
	if satchel.call(&"get_satchel_count") != 1:
		fail("grapple with no blast must not refund")
	await _teardown()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	Skills.set(&"_owned", {&"return_charge": true})
	LimitScript.reset()
	_world = Node3D.new()
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(body)
	tree.root.add_child(_world)
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate()
	_world.add_child(_player)
	await tree.physics_frame


func _teardown() -> void:
	_world.queue_free()
	await _ticks(2)
	Skills.set(&"_owned", {})
	LimitScript.reset()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
