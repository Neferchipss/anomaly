extends RefCounted
## #714: a satchel pickup placed in the level returns 20 s after it is taken.

const PLAYER := "res://player/player.tscn"
const SATCHEL := "res://pickups/satchel_pickup.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _satchel: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_tuning_has_respawn_delay() -> void:
	if not is_equal_approx(Tune.data.satchel_pickup_respawn_s, 20.0):
		fail("satchel_pickup_respawn_s should default to 20.0")


func test_returns_after_delay_not_before() -> void:
	await _setup()
	_set_count(1)
	var pickup: Node3D = _spawn()
	await _ticks(3)
	if is_instance_valid(pickup) and pickup.visible:
		fail("pickup was not taken by a player with room")
	if not is_instance_valid(pickup):
		fail("level-placed satchel pickup was freed instead of hiding")
		_done()
		return
	if pickup.is_available():
		fail("taken pickup still available")
	pickup.tick_respawn(19.9)
	if pickup.is_available():
		fail("pickup came back at 19.9 s")
	_set_count(0)
	await _ticks(3)
	if _count() != 0:
		fail("hidden pickup was collected at 19.9 s")
	pickup.tick_respawn(0.2)
	if not pickup.is_available() or not pickup.visible:
		fail("pickup did not return at 20.1 s")
	await _ticks(3)
	if _count() != 1:
		fail("returned pickup was not collectable, count %d" % _count())
	_done()


func test_not_consumed_at_max() -> void:
	await _setup()
	_set_count(Tune.data.satchel_max)
	var pickup: Node3D = _spawn()
	await _ticks(3)
	if not is_instance_valid(pickup) or not pickup.is_available():
		fail("pickup was consumed at max satchels")
	_done()


func test_restart_brings_it_back_at_once() -> void:
	await _setup()
	_set_count(1)
	var pickup: Node3D = _spawn()
	await _ticks(3)
	if pickup.is_available():
		fail("pickup should be taken before restart")
	Events.player_respawned.emit()
	if not pickup.is_available():
		fail("restart did not bring the pickup back")
	_done()


func test_drop_does_not_return() -> void:
	await _setup()
	_set_count(1)
	var pickup: Node3D = (load(SATCHEL) as PackedScene).instantiate()
	pickup.set(&"respawns", false)
	_world.add_child(pickup)
	await _ticks(3)
	if is_instance_valid(pickup) and not pickup.is_queued_for_deletion():
		fail("a drop (respawns=false) should be freed when taken")
	_done()


func _count() -> int:
	return int(_satchel.get(&"satchel_count"))


func _set_count(n: int) -> void:
	_satchel.set(&"satchel_count", n)


func _spawn() -> Node3D:
	var inst: Node3D = (load(SATCHEL) as PackedScene).instantiate()
	_world.add_child(inst)
	return inst


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_satchel = _player.get_node(^"Abilities/Satchel")
	await _ticks(10)


func _done() -> void:
	if _world != null and _world.get_parent() != null:
		_world.get_parent().remove_child(_world)
		_world.free()
	_world = null


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
