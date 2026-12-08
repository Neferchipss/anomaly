extends RefCounted

const PLAYER := "res://player/player.tscn"

var _failed: Array[String] = []
var _damaged: Array = [] # [amount, health_left, source]
var _changed: Array = [] # [health, max_health]
var _deaths: int = 0
var _world: Node3D
var _player: CharacterBody3D
var _health: Node
var _gun: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_damage_lowers_health_and_announces_it() -> void:
	await _setup()
	_player.call("apply_damage", 30.0, _world)
	_expect_health(70.0, "after 30 damage")
	if _damaged != [[30.0, 70.0, _world]]:
		fail("player_damaged: %s" % [_damaged])
	if _changed != [[70.0, 100.0]]:
		fail("player_health_changed: %s" % [_changed])
	await _ticks(120)
	_expect_health(70.0, "2 s later (no regen)")
	_done()


func test_healing_clamps_at_max() -> void:
	await _setup()
	_player.call("apply_damage", 10.0, null)
	if not _health.call("heal", 50.0):
		fail("heal refused while hurt")
	_expect_health(100.0, "after overhealing")
	if _health.call("heal", 15.0):
		fail("heal accepted at full health")
	_done()


func test_dies_once_and_loses_input() -> void:
	await _setup()
	_player.call("apply_damage", 250.0, null)
	_player.call("apply_damage", 10.0, null)
	_expect_health(0.0, "when dead")
	if _deaths != 1 or _damaged.size() != 1:
		fail("%d deaths, %d damage events, expected 1 and 1" % [_deaths, _damaged.size()])
	if _health.call("heal", 50.0):
		fail("healed while dead")
	var at: Vector3 = _player.position
	var rounds: int = _gun.call("in_mag", &"pistol")
	Input.action_press(&"move_forward")
	Input.action_press(&"fire")
	await _ticks(30)
	if _player.position.distance_to(at) > 0.05 or _gun.call("in_mag", &"pistol") != rounds:
		fail("a dead player could still move or shoot")
	_done()


func test_restart_restores_place_health_and_ammo_of_the_checkpoint() -> void:
	await _setup()
	_player.call("apply_damage", 20.0, null)
	await _tap(&"fire")
	Events.arena_started.emit(&"test")
	var at: Vector3 = _player.position
	await _ticks(30)
	await _tap(&"fire")
	_player.position += Vector3(5, 0, 5)
	_player.call("apply_damage", 500.0, null)
	await _ticks(60) # 1 s of 1.2
	_expect_health(0.0, "before the delay is up")
	await _ticks(20)
	_expect_health(80.0, "after restarting")
	if _player.position.distance_to(at) > 0.05:
		fail("restarted at %s, expected %s" % [_player.position, at])
	if _gun.call("in_mag", &"pistol") != 11:
		fail("pistol has %d rounds, expected 11" % _gun.call("in_mag", &"pistol"))
	await _tap(&"fire")
	if _gun.call("in_mag", &"pistol") != 10:
		fail("gun still disabled after restarting")
	_done()


func test_pickups_heal_but_are_left_at_full_health() -> void:
	for entry: Array in [["res://pickups/health_small.tscn", 15.0], ["res://pickups/health_large.tscn", 50.0]]:
		await _setup()
		var pickup: Node3D = (load(entry[0]) as PackedScene).instantiate()
		_world.add_child(pickup)
		await _ticks(10)
		if not is_instance_valid(pickup):
			fail("%s was taken at full health" % entry[0])
		else:
			_player.call("apply_damage", 60.0, null)
			await _ticks(5)
			_expect_health(40.0 + entry[1], "after %s" % entry[0])
			if is_instance_valid(pickup):
				fail("%s stayed after being used" % entry[0])
		_done()


func test_hazard_deals_ten_per_second() -> void:
	await _setup()
	_world.add_child((load("res://player/dev/hazard_box.tscn") as PackedScene).instantiate())
	await _ticks(115) # 5 damage at about 0, 0.5, 1.0 and 1.5 s
	_expect_health(80.0, "after 2 s in the hazard")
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
	_damaged.clear()
	_changed.clear()
	_deaths = 0
	Events.player_damaged.connect(_on_damaged)
	Events.player_health_changed.connect(_on_changed)
	Events.player_died.connect(_on_died)


func _done() -> void:
	for action: StringName in [&"move_forward", &"fire"]:
		Input.action_release(action)
	Events.player_damaged.disconnect(_on_damaged)
	Events.player_health_changed.disconnect(_on_changed)
	Events.player_died.disconnect(_on_died)
	_world.get_parent().remove_child(_world)
	_world.free()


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


func _on_damaged(amount: float, left: float, source: Node) -> void:
	_damaged.append([amount, left, source])


func _on_changed(health: float, max_health: float) -> void:
	_changed.append([health, max_health])


func _on_died() -> void:
	_deaths += 1
