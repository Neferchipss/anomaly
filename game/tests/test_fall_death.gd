extends RefCounted
## #610: falling far below the last floor stood on is a death through the normal path.

const PLAYER := "res://player/player.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _health: Node
var _deaths: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_depth_is_read_from_tune() -> void:
	if not is_equal_approx(Tune.data.player_fall_death_depth_m, 35.0):
		fail("player_fall_death_depth_m should start at 35, got %s" % Tune.data.player_fall_death_depth_m)


func test_36m_below_last_floor_dies_once_and_restarts_with_saved_state() -> void:
	await _setup()
	var death_screen := Node.new()
	death_screen.add_to_group(&"death_screen")
	_world.add_child(death_screen)
	var start: Vector3 = _player.global_position
	_player.global_position = Vector3(300.0, -36.0, 0.0) # off the floor, 36 m down
	await _ticks(10)
	if _deaths != 1:
		fail("expected exactly one death, got %d" % _deaths)
	if not bool(_health.get("is_dead")):
		fail("player should be dead")
	await _ticks(30)
	if _deaths != 1:
		fail("dying must not repeat while dead, got %d deaths" % _deaths)
	Events.restart_requested.emit()
	await _ticks(3)
	if bool(_health.get("is_dead")):
		fail("restart did not revive the player")
	if _player.global_position.distance_to(start) > 0.5:
		fail("player not back at the checkpoint: %s vs %s" % [_player.global_position, start])
	if absf(float(_health.get("health")) - Tune.data.player_max_health) > 0.01:
		fail("health not restored: %s" % _health.get("health"))
	await _ticks(20)
	if _deaths != 1:
		fail("respawn must not re-trigger a fall death, got %d" % _deaths)
	_done()


func test_20m_fall_that_lands_is_not_a_death() -> void:
	await _setup()
	_player.global_position = Vector3(0.0, 20.0, 0.0)
	await _ticks(120)
	if _deaths != 0:
		fail("a landed 20 m fall killed the player")
	if not _player.is_on_floor():
		fail("player should have landed")
	_done()


func test_blast_jump_arc_is_not_a_death() -> void:
	await _setup()
	_player.launch(Vector3(0.0, sqrt(2.0 * Tune.data.player_gravity_mps2 * 14.0), 0.0))
	await _ticks(150)
	if _deaths != 0:
		fail("a 14 m blast jump killed the player")
	_done()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_deaths = 0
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
	_health = _player.get_node("Health")
	await _ticks(6)
	Events.player_died.connect(_on_died)


func _on_died() -> void:
	_deaths += 1


func _done() -> void:
	Events.player_died.disconnect(_on_died)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
