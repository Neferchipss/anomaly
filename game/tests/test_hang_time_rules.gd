extends RefCounted
## #1563: Hang Time stops a fall, never a rise ("a weakpoint hit while airborne stops your fall"), and
## it comes back with each new grapple in the same flight ("once per jump or grapple").

const PLAYER_SCENE := "res://player/player.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _prev_owned: Variant


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_hit_on_the_way_up_does_not_cut_the_jump() -> void:
	await _setup()
	_player.launch(Vector3(0.0, 40.0, 0.0))
	await _ticks(10) # still rising
	if _player.velocity.y <= 0.0:
		fail("setup: expected to be rising")
	var vy: float = _player.velocity.y
	if _player.try_hang_time():
		fail("Hang Time started while rising")
	if not is_equal_approx(_player.velocity.y, vy):
		fail("a rising hit changed velocity.y (%.2f -> %.2f)" % [vy, _player.velocity.y])
	if _player.air_actions_used.has(&"hang_time"):
		fail("a rising hit must not spend Hang Time")
	await _ticks(100) # past the apex, falling
	if _player.velocity.y >= 0.0:
		fail("setup: expected to be falling")
	if not _player.try_hang_time():
		fail("Hang Time should start while falling")
	if _player.try_hang_time():
		fail("a second hit in the same fall must not hang again")
	await _teardown()


func test_each_new_grapple_gives_a_new_hang() -> void:
	await _setup()
	_player.launch(Vector3(0.0, 40.0, 0.0))
	await _ticks(100)
	if not _player.try_hang_time():
		fail("setup: first hang should start while falling")
	await _ticks(25) # the hang is over, falling again
	_player.call(&"_on_grapple_started", null)
	_player.velocity.y = minf(_player.velocity.y, -1.0)
	if not _player.try_hang_time():
		fail("a new grapple in the same flight should give a new hang")
	if _player.try_hang_time():
		fail("only one hang per grapple")
	await _teardown()


func _setup() -> void:
	_prev_owned = Skills.get(&"_owned")
	Skills.set(&"_owned", {&"hang_time": true})
	var tree := Engine.get_main_loop() as SceneTree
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
	Skills.set(&"_owned", _prev_owned if _prev_owned is Dictionary else {})


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
