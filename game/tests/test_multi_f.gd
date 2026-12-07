extends RefCounted

const PLAYER := "res://player/player.tscn"
const DUMMY := "res://weapons/dev/target_dummy.tscn"
const ACTIONS: Array[StringName] = [&"fire", &"reload"]

var _failed: Array[String] = []
var _shots: Array = [] # [mode, origin, direction]
var _hits: Array = [] # [target, point, normal, damage, is_weakpoint, is_rage_shot]
var _ammo: Array = [] # [mode, in_mag, reserve]
var _modes: Array[StringName] = []
var _world: Node3D
var _player: Node3D
var _gun: Node
var _dummy: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_gun_sits_on_the_player_camera() -> void:
	if not await _setup():
		return
	if not _gun.get_parent() is Camera3D:
		fail("MultiF parent is %s, expected the camera" % _gun.get_parent())
	if _gun.call("current_mode") != &"pistol":
		fail("should start on the pistol")
	_expect_ammo(&"pistol", 12, -1, "at start")
	_expect_ammo(&"rifle", 40, 200, "at start")
	_done()


func test_pistol_damage_per_hit() -> void:
	if not await _setup():
		return
	await _tap(&"fire")
	if _shots.size() != 1 or _shots[0][0] != &"pistol":
		fail("expected one pistol weapon_fired, got %s" % [_shots])
	if _dummy.get("hit_count") != 1 or not is_equal_approx(_dummy.get("damage_taken"), 30.0):
		fail("dummy took %s in %s hits, expected 30 in 1" % [_dummy.get("damage_taken"), _dummy.get("hit_count")])
	if _dummy.get("last_source") != _player:
		fail("damage source is %s, expected the player" % _dummy.get("last_source"))
	if _hits.size() != 1:
		fail("expected one hit_landed, got %d" % _hits.size())
	else:
		var hit: Array = _hits[0]
		if hit[0] != _dummy or not is_equal_approx(hit[3], 30.0) or hit[4] or hit[5]:
			fail("hit_landed args wrong: %s" % [hit])
		if (hit[2] as Vector3).z < 0.9 or absf((hit[1] as Vector3).y - 1.7) > 0.02:
			fail("hit point/normal wrong: %s %s" % [hit[1], hit[2]])
	if _ammo.is_empty() or _ammo[-1] != [&"pistol", 11, -1]:
		fail("expected ammo_changed pistol 11/-1, got %s" % [_ammo])
	_done()


func test_pistol_is_semi_auto_and_rate_limited() -> void:
	if not await _setup():
		return
	Input.action_press(&"fire")
	await _ticks(60)
	Input.action_release(&"fire")
	if _shots.size() != 1:
		fail("holding fire shot the pistol %d times, expected 1" % _shots.size())
	await _ticks(30)
	_shots.clear()
	for i: int in 15: # a click every 4 ticks for 1 s
		await _tap(&"fire")
		await _ticks(2)
	if _shots.size() < 3 or _shots.size() > 4:
		fail("fast clicking for 1 s shot %d times, expected 3 per second" % _shots.size())
	_done()


func test_rifle_shots_per_second_while_held() -> void:
	if not await _setup():
		return
	_gun.call("set_mode", &"rifle")
	if _modes != [&"rifle"]:
		fail("expected weapon_mode_changed rifle, got %s" % [_modes])
	Input.action_press(&"fire")
	await _ticks(120)
	Input.action_release(&"fire")
	if _shots.size() != 20:
		fail("rifle fired %d shots in 2 s, expected 20" % _shots.size())
	if not is_equal_approx(_dummy.get("damage_taken"), 20 * 12.0):
		fail("dummy took %s, expected 240" % _dummy.get("damage_taken"))
	await _ticks(30)
	if _shots.size() != 20:
		fail("kept firing after release")
	_done()


func test_spread_comes_from_tuning() -> void:
	if not await _setup():
		return
	await _tap(&"fire")
	if _shots.is_empty() or _angle(0) > 0.05:
		fail("pistol should shoot exactly along the aim")
	_gun.call("set_mode", &"rifle")
	_shots.clear()
	Input.action_press(&"fire")
	await _ticks(180)
	Input.action_release(&"fire")
	var widest: float = 0.0
	for i: int in _shots.size():
		widest = maxf(widest, _angle(i))
	if widest > Tune.data.rifle_spread_deg + 0.05 or widest < Tune.data.rifle_spread_deg * 0.3:
		fail("widest rifle shot %.3f deg, expected spread up to %.2f" % [widest, Tune.data.rifle_spread_deg])
	_done()


func test_magazine_empties_then_reload_refills() -> void:
	if not await _setup():
		return
	_gun.call("set_mode", &"rifle")
	Input.action_press(&"fire")
	await _ticks(300) # 40 rounds take 4 s
	Input.action_release(&"fire")
	if _shots.size() != 40:
		fail("fired %d rounds from a 40 round magazine" % _shots.size())
	_expect_ammo(&"rifle", 0, 200, "when empty")
	await _tap(&"reload")
	await _ticks(90) # about 1.5 s of 1.6
	_expect_ammo(&"rifle", 0, 200, "before the reload time is up")
	await _ticks(8)
	_expect_ammo(&"rifle", 40, 160, "after reloading")
	if _ammo.is_empty() or _ammo[-1] != [&"rifle", 40, 160]:
		fail("reload did not announce ammo_changed: %s" % [_ammo])
	_done()


func test_cannot_fire_while_reloading_and_full_magazine_does_not_reload() -> void:
	if not await _setup():
		return
	await _tap(&"reload")
	await _tap(&"fire")
	if _shots.size() != 1:
		fail("reload with a full magazine blocked the gun")
	await _ticks(30)
	await _tap(&"reload")
	await _tap(&"fire")
	if _shots.size() != 1:
		fail("fired while reloading")
	await _ticks(65)
	await _tap(&"fire")
	if _shots.size() != 2:
		fail("could not fire after reloading")
	_done()


func test_pistol_reserve_never_decreases() -> void:
	if not await _setup():
		return
	for cycle: int in 3:
		for i: int in 12:
			await _tap(&"fire")
			await _ticks(22)
		_expect_ammo(&"pistol", 0, -1, "after emptying, cycle %d" % cycle)
		await _tap(&"reload")
		await _ticks(65)
		_expect_ammo(&"pistol", 12, -1, "after reload, cycle %d" % cycle)
	for entry: Array in _ammo:
		if entry[2] != -1:
			fail("pistol reserve changed: %s" % [entry])
			break
	_done()


func test_reserve_runs_out() -> void:
	var normal: int = Tune.data.rifle_reserve_max
	Tune.data.rifle_reserve_max = 5
	var ready: bool = await _setup()
	Tune.data.rifle_reserve_max = normal
	if not ready:
		return
	_gun.call("set_mode", &"rifle")
	Input.action_press(&"fire")
	await _ticks(60) # 10 rounds
	Input.action_release(&"fire")
	await _tap(&"reload")
	await _ticks(100)
	_expect_ammo(&"rifle", 35, 0, "reloading with less than needed")
	await _tap(&"reload")
	await _tap(&"fire")
	_expect_ammo(&"rifle", 34, 0, "firing after an empty-reserve reload press")
	_done()


func test_changing_mode_cancels_reload() -> void:
	if not await _setup():
		return
	await _tap(&"fire")
	await _tap(&"reload")
	_gun.call("set_mode", &"rifle")
	await _ticks(90)
	_expect_ammo(&"pistol", 11, -1, "after switching away mid reload")
	_done()


func test_wall_hit_is_announced_with_no_damage() -> void:
	if not await _setup():
		return
	_dummy.position = Vector3(50, 0, 0)
	var wall: StaticBody3D = _box(Vector3(6, 6, 1), Vector3(0, 3, -10))
	_world.add_child(wall)
	await _ticks(2)
	await _tap(&"fire")
	if _hits.size() != 1 or _hits[0][0] != wall or _hits[0][3] != 0.0:
		fail("expected one 0 damage hit on the wall, got %s" % [_hits])
	_done()


func _setup() -> bool:
	for path: String in [PLAYER, DUMMY]:
		if not ResourceLoader.exists(path):
			fail("%s does not exist" % path)
			return false
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.add_child(_box(Vector3(200, 1, 200), Vector3(0, -0.5, 0)))
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	_dummy = (load(DUMMY) as PackedScene).instantiate()
	_dummy.position = Vector3(0, 0, -6)
	_world.add_child(_dummy)
	tree.root.add_child(_world)
	var found: Array = _player.find_children("MultiF", "", true, false)
	if found.is_empty():
		fail("player has no MultiF node")
		_done()
		return false
	_gun = found[0]
	await _ticks(10)
	_shots.clear()
	_hits.clear()
	_ammo.clear()
	_modes.clear()
	Events.weapon_fired.connect(_on_fired)
	Events.hit_landed.connect(_on_hit)
	Events.ammo_changed.connect(_on_ammo)
	Events.weapon_mode_changed.connect(_on_mode)
	return true


func _done() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	for pair: Array in [[Events.weapon_fired, _on_fired], [Events.hit_landed, _on_hit],
			[Events.ammo_changed, _on_ammo], [Events.weapon_mode_changed, _on_mode]]:
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		if sig.is_connected(handler):
			sig.disconnect(handler)
	_world.get_parent().remove_child(_world)
	_world.free()


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body


## Returns at the start of a physics step, after `count` full steps have run.
func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)


## Degrees between shot `i` and straight ahead.
func _angle(i: int) -> float:
	return rad_to_deg((_shots[i][2] as Vector3).angle_to(Vector3.FORWARD))


func _expect_ammo(mode: StringName, in_mag: int, reserve: int, when: String) -> void:
	var got: Array = [_gun.call("in_mag", mode), _gun.call("reserve", mode)]
	if got != [in_mag, reserve]:
		fail("%s ammo %s %s, expected %d/%d" % [mode, got, when, in_mag, reserve])


func _on_fired(mode: StringName, origin: Vector3, direction: Vector3) -> void:
	_shots.append([mode, origin, direction])


func _on_hit(target: Node, point: Vector3, normal: Vector3, damage: float, weak: bool, rage: bool) -> void:
	_hits.append([target, point, normal, damage, weak, rage])


func _on_ammo(mode: StringName, in_mag: int, reserve: int) -> void:
	_ammo.append([mode, in_mag, reserve])


func _on_mode(mode: StringName) -> void:
	_modes.append(mode)
