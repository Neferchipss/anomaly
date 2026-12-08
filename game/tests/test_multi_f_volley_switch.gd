extends RefCounted

const PLAYER := "res://player/player.tscn"
const DUMMY := "res://weapons/dev/target_dummy.tscn"
const ACTIONS: Array[StringName] = [
	&"fire", &"reload",
	&"mode_next", &"mode_prev", &"mode_pistol", &"mode_rifle", &"mode_volley",
]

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


func test_volley_eight_pellets_damage_and_spread() -> void:
	if not await _setup(3.0):
		return
	_expect_ammo(&"volley", Tune.data.volley_mag_size, Tune.data.volley_reserve_max, "at start")
	await _tap(&"mode_volley")
	await _ticks(22)
	_shots.clear()
	_hits.clear()
	_ammo.clear()

	await _tap(&"fire")
	if _shots.size() != 1 or _shots[0][0] != &"volley":
		fail("expected one volley weapon_fired, got %s" % [_shots])
	var expected_pellets: int = Tune.data.volley_pellets
	var expected_dmg: float = Tune.data.volley_damage
	if _hits.size() != expected_pellets:
		fail("expected %d hit_landed events per volley shot, got %d" % [expected_pellets, _hits.size()])
	if _dummy.get("hit_count") != expected_pellets:
		fail("dummy hit_count was %s, expected %d" % [_dummy.get("hit_count"), expected_pellets])
	if not is_equal_approx(_dummy.get("damage_taken"), expected_pellets * expected_dmg):
		fail("dummy took %s damage, expected %s" % [_dummy.get("damage_taken"), expected_pellets * expected_dmg])

	var origin: Vector3 = _shots[0][1] if not _shots.is_empty() else Vector3(0.0, 1.7, 0.0)
	var max_angle: float = 0.0
	var distinct_points: Array[Vector3] = []
	for hit: Array in _hits:
		if hit[0] != _dummy or not is_equal_approx(hit[3], expected_dmg) or hit[4] or hit[5]:
			fail("volley hit_landed args wrong: %s" % [hit])
			break
		var pt: Vector3 = hit[1]
		var dir: Vector3 = (pt - origin).normalized()
		max_angle = maxf(max_angle, rad_to_deg(dir.angle_to(Vector3.FORWARD)))
		var unique: bool = true
		for seen: Vector3 in distinct_points:
			if seen.distance_to(pt) < 0.001:
				unique = false
				break
		if unique:
			distinct_points.append(pt)
	if max_angle > Tune.data.volley_spread_deg + 0.05:
		fail("pellet angle %.3f deg exceeded volley_spread_deg %.2f" % [max_angle, Tune.data.volley_spread_deg])
	if distinct_points.size() < 4:
		fail("expected spread pellets to land at distinct points, got %d" % distinct_points.size())
	_expect_ammo(&"volley", Tune.data.volley_mag_size - 1, Tune.data.volley_reserve_max, "after one volley")
	if _ammo.is_empty() or _ammo[-1] != [&"volley", Tune.data.volley_mag_size - 1, Tune.data.volley_reserve_max]:
		fail("expected volley ammo_changed, got %s" % [_ammo])
	_done()


func test_volley_semi_auto_fire_rate_and_reload() -> void:
	if not await _setup(3.0):
		return
	await _tap(&"mode_volley")
	await _ticks(22)
	_shots.clear()

	# Holding fire shoots only once (semi-auto).
	Input.action_press(&"fire")
	await _ticks(20)
	Input.action_release(&"fire")
	if _shots.size() != 1:
		fail("holding fire shot volley %d times, expected 1" % _shots.size())

	# Still within 1 / 1.2 s (~50 ticks) fire-rate cooldown: cannot shoot yet.
	await _tap(&"fire")
	if _shots.size() != 1:
		fail("volley fired again before fire-rate cooldown finished (%d shots)" % _shots.size())

	# After cooldown elapses (> 50 ticks from first shot), second shot succeeds.
	await _ticks(35)
	await _tap(&"fire")
	if _shots.size() != 2:
		fail("volley did not fire after cooldown elapsed (%d shots)" % _shots.size())
	_expect_ammo(&"volley", 4, 24, "after 2 volley shots")

	# Reload takes volley_reload_s (2.0 s = 120 ticks).
	await _tap(&"reload")
	await _ticks(110)
	_expect_ammo(&"volley", 4, 24, "before volley reload finishes")
	await _ticks(15)
	_expect_ammo(&"volley", 6, 22, "after volley reload finishes")
	_done()


func test_cannot_fire_during_mode_switch_delay() -> void:
	if not await _setup(3.0):
		return
	# Switch pistol -> rifle via direct key.
	await _tap(&"mode_rifle")
	if _gun.call("current_mode") != &"rifle":
		fail("expected mode rifle after mode_rifle tap")
	if _modes != [&"rifle"]:
		fail("expected weapon_mode_changed rifle, got %s" % [_modes])
	if not _gun.call("is_switching"):
		fail("expected is_switching() to be true right after switching")

	# Try holding fire during the 0.35 s delay (19 ticks after 1 elapsed tick = 20 ticks = 0.333 s).
	Input.action_press(&"fire")
	await _ticks(19)
	Input.action_release(&"fire")
	if not _shots.is_empty():
		fail("fired %d shots during the %.2f s switch delay" % [_shots.size(), Tune.data.mode_switch_s])

	# Finish remaining switch delay and verify firing works again.
	await _ticks(2)
	if _gun.call("is_switching"):
		fail("expected switch delay to finish after 0.35 s")
	await _tap(&"fire")
	if _shots.size() != 1 or _shots[0][0] != &"rifle":
		fail("expected rifle to fire once switch delay finished, got %s" % [_shots])

	# Also verify mode_next into volley enforces the switch delay.
	_shots.clear()
	await _tap(&"mode_next")
	if _gun.call("current_mode") != &"volley":
		fail("expected mode_next from rifle to select volley")
	await _tap(&"fire")
	await _ticks(14)
	await _tap(&"fire")
	if not _shots.is_empty():
		fail("volley fired during mode_next switch delay")
	await _ticks(6)
	await _tap(&"fire")
	if _shots.size() != 1 or _shots[0][0] != &"volley":
		fail("expected volley to fire after mode_next delay, got %s" % [_shots])
	_done()


func test_mode_next_prev_and_direct_keys_cycle_all_three() -> void:
	if not await _setup(3.0):
		return
	await _tap(&"mode_next")
	await _tap(&"mode_next")
	await _tap(&"mode_next")
	await _tap(&"mode_prev")
	await _tap(&"mode_prev")
	await _tap(&"mode_prev")
	await _tap(&"mode_volley")
	await _tap(&"mode_rifle")
	await _tap(&"mode_pistol")
	var expected: Array[StringName] = [
		&"rifle", &"volley", &"pistol",
		&"volley", &"rifle", &"pistol",
		&"volley", &"rifle", &"pistol",
	]
	if _modes != expected:
		fail("mode sequence %s, expected %s" % [_modes, expected])

	# Wait out delay, then press current mode key: must not re-emit or re-trigger switch delay.
	await _ticks(22)
	_modes.clear()
	await _tap(&"mode_pistol")
	if not _modes.is_empty():
		fail("pressing already-equipped mode emitted weapon_mode_changed: %s" % [_modes])
	if _gun.call("is_switching"):
		fail("pressing already-equipped mode triggered switch delay")
	_done()


func test_switching_cancels_reload_and_blocks_reload_mid_switch() -> void:
	if not await _setup(3.0):
		return
	var stowed_s: float = Tune.data.stowed_reload_s
	Tune.data.stowed_reload_s = 1000.0 # covered in test_multi_f_gun_modes.gd
	await _tap(&"fire")
	_expect_ammo(&"pistol", 11, -1, "after 1 pistol shot")
	await _tap(&"reload")
	if not _gun.call("is_reloading"):
		fail("expected pistol to be reloading")
	await _ticks(15)

	# Switching via input cancels reload and prevents starting another reload during switch delay.
	await _tap(&"mode_volley")
	if _gun.call("is_reloading"):
		fail("switching mode did not cancel reload")
	await _ticks(22)
	await _tap(&"fire") # spend 1 volley shell so volley is eligible to reload
	await _tap(&"mode_rifle")
	await _tap(&"mode_volley")
	await _tap(&"reload") # attempted during 0.35 s switch delay
	if _gun.call("is_reloading"):
		fail("reload started during switch delay")

	# Wait longer than pistol's 1.0 s reload to confirm cancelled reload never completed.
	await _ticks(90)
	_expect_ammo(&"pistol", 11, -1, "after cancelled reload")
	Tune.data.stowed_reload_s = stowed_s
	_done()


func test_per_mode_ammo_kept_across_switches() -> void:
	if not await _setup(3.0):
		return
	var stowed_s: float = Tune.data.stowed_reload_s
	Tune.data.stowed_reload_s = 1000.0 # covered in test_multi_f_gun_modes.gd
	# Spend 2 pistol rounds -> 10 / -1.
	await _tap(&"fire")
	await _ticks(22)
	await _tap(&"fire")
	_expect_ammo(&"pistol", 10, -1, "after 2 pistol shots")

	# Switch to rifle, fire 5 rounds, reload, fire 1 more -> 39 / 195.
	await _tap(&"mode_rifle")
	await _ticks(22)
	Input.action_press(&"fire")
	await _ticks(30)
	Input.action_release(&"fire")
	var rifle_after_burst: int = _gun.call("in_mag", &"rifle")
	if rifle_after_burst >= 40:
		fail("rifle did not spend ammo")
	await _tap(&"reload")
	await _ticks(100)
	var rifle_reserve_after_reload: int = _gun.call("reserve", &"rifle")
	if rifle_reserve_after_reload != 160 - (40 - rifle_after_burst):
		fail("unexpected rifle reserve after reload: %d" % rifle_reserve_after_reload)
	await _tap(&"fire")
	var rifle_mag: int = _gun.call("in_mag", &"rifle")
	var rifle_res: int = _gun.call("reserve", &"rifle")

	# Switch to volley, fire 1 shell, reload, fire 1 more -> 5 / 35.
	await _tap(&"mode_volley")
	await _ticks(22)
	await _tap(&"fire")
	_expect_ammo(&"volley", 5, 24, "after 1 volley shot")
	await _tap(&"reload")
	await _ticks(125)
	_expect_ammo(&"volley", 6, 23, "after volley reload")
	await _tap(&"fire")
	_expect_ammo(&"volley", 5, 23, "after second volley shot")

	# Switch across all three modes and confirm each kept its magazine and reserve.
	await _tap(&"mode_pistol")
	_expect_ammo(&"pistol", 10, -1, "returning to pistol")
	if _ammo.is_empty() or _ammo[-1] != [&"pistol", 10, -1]:
		fail("ammo_changed not emitted for pistol on switch: %s" % [_ammo])

	await _tap(&"mode_rifle")
	_expect_ammo(&"rifle", rifle_mag, rifle_res, "returning to rifle")
	if _ammo.is_empty() or _ammo[-1] != [&"rifle", rifle_mag, rifle_res]:
		fail("ammo_changed not emitted for rifle on switch: %s" % [_ammo])

	await _tap(&"mode_volley")
	_expect_ammo(&"volley", 5, 23, "returning to volley")
	if _ammo.is_empty() or _ammo[-1] != [&"volley", 5, 23]:
		fail("ammo_changed not emitted for volley on switch: %s" % [_ammo])
	Tune.data.stowed_reload_s = stowed_s
	_done()


func test_mouse_wheel_event_cycles_once_and_range_demo_loads() -> void:
	if not await _setup(3.0):
		return
	var wheel_up := InputEventMouseButton.new()
	wheel_up.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_up.pressed = true
	_gun.call("_unhandled_input", wheel_up)
	await _ticks(2)
	if _gun.call("current_mode") != &"rifle" or _modes != [&"rifle"]:
		fail("wheel up did not cycle once to rifle: mode=%s events=%s" % [_gun.call("current_mode"), _modes])
	var wheel_down := InputEventMouseButton.new()
	wheel_down.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_down.pressed = true
	_gun.call("_unhandled_input", wheel_down)
	await _ticks(2)
	if _gun.call("current_mode") != &"pistol" or _modes != [&"rifle", &"pistol"]:
		fail("wheel down did not cycle once back to pistol: mode=%s events=%s" % [_gun.call("current_mode"), _modes])
	_done()

	var tree := Engine.get_main_loop() as SceneTree
	var demo_scene := load("res://weapons/dev/range_demo.tscn") as PackedScene
	if demo_scene == null:
		fail("range_demo.tscn failed to load")
		return
	var demo: Node = demo_scene.instantiate()
	tree.root.add_child(demo)
	await _ticks(5)
	tree.root.remove_child(demo)
	demo.free()


func _setup(dummy_distance: float) -> bool:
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
	_dummy.position = Vector3(0, 0, -dummy_distance)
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


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)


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
