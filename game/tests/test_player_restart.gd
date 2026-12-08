extends RefCounted
## Contract `restart`: with a death screen the player waits for `restart_requested`.

const PLAYER := "res://player/player.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _health: Node
var _gun: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_death_screen_holds_the_player_dead_until_restart_is_requested() -> void:
	await _setup()
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	_world.add_child(screen)
	var respawns: Array = [] # health at each player_respawned
	var on_respawned := func() -> void: respawns.append(_health.get("health"))
	Events.player_respawned.connect(on_respawned)
	var at: Vector3 = _player.position
	_player.position += Vector3(5, 0, 5)
	_player.call("apply_damage", 500.0, null)
	await _ticks(150) # well past the 1.2 s delay
	_expect_health(0.0, "while the death screen waits")
	if not _health.get("is_dead") or not respawns.is_empty():
		fail("restarted without being asked")
	if _fade_alpha() > 0.0:
		fail("faded to %s behind the death screen" % _fade_alpha())
	Events.restart_requested.emit()
	_expect_health(100.0, "right after restart_requested")
	if _health.get("is_dead") or _player.position.distance_to(at) > 0.05:
		fail("not back at the checkpoint")
	if respawns != [100.0]:
		fail("player_respawned: %s" % [respawns])
	await _tap(&"fire")
	if _gun.call("in_mag", &"pistol") != 11:
		fail("gun still disabled after restarting")
	Events.player_respawned.disconnect(on_respawned)
	_done()


func test_restart_requested_is_ignored_while_alive() -> void:
	await _setup()
	var respawns: Array = []
	var on_respawned := func() -> void: respawns.append(true)
	Events.player_respawned.connect(on_respawned)
	_player.call("apply_damage", 30.0, null)
	_player.position += Vector3(5, 0, 5)
	var at: Vector3 = _player.position
	Events.restart_requested.emit()
	_expect_health(70.0, "after restart_requested while alive")
	if _player.position.distance_to(at) > 0.05 or not respawns.is_empty():
		fail("restart_requested moved a living player")
	Events.player_respawned.disconnect(on_respawned)
	_done()


func test_without_a_death_screen_it_fades_and_restarts_by_itself() -> void:
	await _setup()
	var respawns: Array = []
	var on_respawned := func() -> void: respawns.append(_health.get("health"))
	Events.player_respawned.connect(on_respawned)
	_player.call("apply_damage", 500.0, null)
	await _ticks(60) # 1 s of 1.2
	if _fade_alpha() <= 0.0:
		fail("did not fade out")
	await _ticks(20)
	_expect_health(100.0, "after the delay")
	if respawns != [100.0]:
		fail("player_respawned: %s" % [respawns])
	Events.player_respawned.disconnect(on_respawned)
	_done()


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
	_health = _player.get_node("Health")
	_gun = _player.get_node("Camera/MultiF")
	await _ticks(10)


func _done() -> void:
	Input.action_release(&"fire")
	_world.get_parent().remove_child(_world)
	_world.free()


func _fade_alpha() -> float:
	return (_health.get("_fade") as ColorRect).modulate.a


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)


func _expect_health(expected: float, when: String) -> void:
	if not is_equal_approx(_health.get("health"), expected):
		fail("health %s %s, expected %s" % [_health.get("health"), when, expected])
