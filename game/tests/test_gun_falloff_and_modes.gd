extends RefCounted
## Headless tests for Task #219: gun mode range falloff, reserve caps, stowed reload,
## per-mode fire cooldowns across switches, and Rage shot ignoring falloff.

const PLAYER := "res://player/player.tscn"
const ACTIONS: Array[StringName] = [&"fire", &"reload", &"rage"]

var _failed: Array[String] = []
var _shots: Array = [] # [mode, origin, direction]
var _hits: Array = [] # [target, point, normal, damage, is_weakpoint, is_rage_shot]
var _ammo: Array = [] # [mode, in_mag, reserve]
var _world: Node3D
var _player: Node3D
var _gun: Node
var _wall: StaticBody3D
var _saved_rifle_spread: float = 0.0
var _saved_volley_spread: float = 0.0
var _saved_spreads: bool = false


class TargetWall extends StaticBody3D:
	func apply_damage(_amount: float, _source: Node) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


func test_tuning_has_d002_falloff_reserves_and_stowed_reload() -> void:
	var expected_floats: Dictionary = {
		"pistol_spread_deg": 0.0,
		"rifle_falloff_start_m": 15.0,
		"rifle_falloff_end_m": 30.0,
		"rifle_falloff_min": 0.5,
		"volley_falloff_start_m": 8.0,
		"volley_falloff_end_m": 15.0,
		"volley_falloff_min": 0.25,
		"stowed_reload_s": 2.0,
	}
	for field: String in expected_floats:
		var val: Variant = Tune.data.get(field)
		if val == null or not is_equal_approx(float(val), float(expected_floats[field])):
			fail("Tune.data.%s expected %s, got %s" % [field, expected_floats[field], val])
	if Tune.data.rifle_reserve_max != 160:
		fail("rifle_reserve_max expected 160, got %d" % Tune.data.rifle_reserve_max)
	if Tune.data.volley_reserve_max != 24:
		fail("volley_reserve_max expected 24, got %d" % Tune.data.volley_reserve_max)
	if Tune.data.pistol_reserve_max != -1:
		fail("pistol_reserve_max expected -1, got %d" % Tune.data.pistol_reserve_max)


func test_pistol_has_no_falloff_and_no_spread() -> void:
	if not await _setup():
		return
	for distance: float in [5.0, 20.0, 45.0]:
		_place_wall(distance)
		await _ticks(2)
		_hits.clear()
		_shots.clear()
		await _tap(&"fire")
		if _hits.size() != 1 or not is_equal_approx(float(_hits[0][3]), Tune.data.pistol_damage):
			fail("pistol at %.1f m dealt %s, expected %.1f" % [distance, _hits, Tune.data.pistol_damage])
		if _shots.is_empty():
			fail("pistol did not emit weapon_fired at %.1f m" % distance)
		else:
			var angle_deg: float = rad_to_deg((_shots[0][2] as Vector3).angle_to(Vector3.FORWARD))
			if angle_deg > 0.01:
				fail("pistol shot deviated %.4f deg at %.1f m, expected 0" % [angle_deg, distance])
		await _ticks(22)
	_done()


func test_rifle_falloff_curve_and_far_clamp() -> void:
	if not await _setup():
		return
	_save_and_zero_spreads()
	_gun.call("set_mode", &"rifle")
	var base: float = Tune.data.rifle_damage
	var cases: Array = [
		[5.0, base],
		[15.0, base],
		[22.5, base * 0.75],
		[30.0, base * 0.5],
		[50.0, base * 0.5],
	]
	for entry: Array in cases:
		var distance: float = float(entry[0])
		var expected: float = float(entry[1])
		_place_wall(distance)
		await _ticks(8)
		_hits.clear()
		await _tap(&"fire")
		if _hits.size() != 1 or absf(float(_hits[0][3]) - expected) > 0.05:
			fail("rifle at %.1f m dealt %s, expected %.2f" % [distance, _hits, expected])
	_done()


func test_volley_falloff_curve_and_far_clamp() -> void:
	if not await _setup():
		return
	_save_and_zero_spreads()
	_gun.call("set_mode", &"volley")
	var base: float = Tune.data.volley_damage
	var pellets: int = Tune.data.volley_pellets
	var cases: Array = [
		[4.0, base],
		[8.0, base],
		[11.5, base * 0.625],
		[15.0, base * 0.25],
		[30.0, base * 0.25],
	]
	for entry: Array in cases:
		var distance: float = float(entry[0])
		var expected_pellet: float = float(entry[1])
		_place_wall(distance)
		await _ticks(55)
		_hits.clear()
		await _tap(&"fire")
		if _hits.size() != pellets:
			fail("volley at %.1f m landed %d pellets, expected %d" % [distance, _hits.size(), pellets])
			continue
		for hit: Array in _hits:
			if absf(float(hit[3]) - expected_pellet) > 0.05:
				fail("volley pellet at %.1f m dealt %.3f, expected %.3f" % [distance, float(hit[3]), expected_pellet])
				break
	_done()


func test_stowed_mode_reloads_from_reserve_after_2s_and_emits_ammo_changed() -> void:
	if not await _setup():
		return
	_gun.call("set_mode", &"rifle")
	Input.action_press(&"fire")
	await _ticks(30) # 5 rounds
	Input.action_release(&"fire")
	await _ticks(2)
	var mag_before: int = int(_gun.call("in_mag", &"rifle"))
	var reserve_before: int = int(_gun.call("reserve", &"rifle"))
	var spent: int = Tune.data.rifle_mag_size - mag_before
	if spent <= 0:
		fail("rifle did not spend any rounds before stowing")
		_done()
		return

	_gun.call("set_mode", &"pistol")
	_ammo.clear()
	await _ticks(100) # ~1.67 s < 2.0 s
	if int(_gun.call("in_mag", &"rifle")) != mag_before:
		fail("rifle stowed reload happened too early: %d/%d" % [
			_gun.call("in_mag", &"rifle"), _gun.call("reserve", &"rifle")
		])
	await _ticks(26) # total ~2.1 s > 2.0 s
	var expected_reserve: int = reserve_before - spent
	if int(_gun.call("in_mag", &"rifle")) != Tune.data.rifle_mag_size \
			or int(_gun.call("reserve", &"rifle")) != expected_reserve:
		fail("rifle after stowed reload is %d/%d, expected %d/%d" % [
			_gun.call("in_mag", &"rifle"), _gun.call("reserve", &"rifle"),
			Tune.data.rifle_mag_size, expected_reserve
		])
	var reported: bool = false
	for entry: Array in _ammo:
		if entry == [&"rifle", Tune.data.rifle_mag_size, expected_reserve]:
			reported = true
			break
	if not reported:
		fail("ammo_changed did not report rifle stowed reload: %s" % [_ammo])

	# Switching back before 2 s cancels the stowed reload.
	_gun.call("set_mode", &"volley")
	await _tap(&"fire") # 6 -> 5
	_gun.call("set_mode", &"pistol")
	await _ticks(90) # 1.5 s
	_gun.call("set_mode", &"volley")
	await _ticks(60) # well past 2 s from original stow
	if int(_gun.call("in_mag", &"volley")) != Tune.data.volley_mag_size - 1:
		fail("switching back before 2 s did not cancel volley stowed reload: %d" % _gun.call("in_mag", &"volley"))
	_done()


func test_switching_cannot_skip_volley_cooldown_and_modes_keep_own_timers() -> void:
	if not await _setup():
		return
	_gun.call("set_mode", &"volley")
	_shots.clear()
	await _tap(&"fire")
	if _shots.size() != 1:
		fail("volley did not fire initial shot")
		_done()
		return

	# Pistol has its own cooldown, so switching to pistol lets pistol fire right away.
	_gun.call("set_mode", &"pistol")
	await _tap(&"fire")
	if _shots.size() != 2 or _shots[1][0] != &"pistol":
		fail("pistol was blocked by volley's cooldown: %s" % [_shots])

	# Switching back to volley before 1 / 1.2 s (~50 ticks) must NOT allow an early shot.
	_gun.call("set_mode", &"volley")
	await _ticks(10)
	await _tap(&"fire")
	if _shots.size() != 2:
		fail("switching skipped volley's fire cooldown: %s" % [_shots])

	# Once volley's own cooldown finishes (~50 ticks total), it fires again.
	await _ticks(45)
	await _tap(&"fire")
	if _shots.size() != 3 or _shots[2][0] != &"volley":
		fail("volley failed to fire after its own cooldown elapsed: %s" % [_shots])
	_done()


func test_rage_shot_ignores_range_falloff() -> void:
	if not await _setup():
		return
	_save_and_zero_spreads()
	_gun.call("set_mode", &"rifle")
	_place_wall(45.0) # well beyond rifle_falloff_end_m (30 m)
	await _ticks(4)
	Events.hit_landed.emit(_wall, Vector3.ZERO, Vector3.UP, 1000.0, true, false)
	await _tap(&"rage")
	_hits.clear()
	await _tap(&"fire")
	await _ticks(30) # wait out the 0.3 s rifle burst (#251: 10 rounds of 20)
	var rounds: int = Tune.data.rage_rifle_burst_rounds
	var per_round: float = Tune.data.rage_shot_damage / float(rounds)
	if _hits.size() != rounds:
		fail("rifle Rage burst at 45 m expected %d hits, got %s" % [rounds, _hits])
	for hit: Array in _hits:
		if not is_equal_approx(float(hit[3]), per_round) or not bool(hit[5]):
			fail("rifle Rage round at 45 m expected %.1f (rage=true), got %s" % [per_round, hit])
			break
	_done()


func _setup() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	_wall = TargetWall.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(12, 8, 1)
	wall_shape.shape = wall_box
	_wall.add_child(wall_shape)
	_wall.position = Vector3(0.0, 1.7, -10.5)
	_world.add_child(_wall)
	tree.root.add_child(_world)
	_gun = _player.get_node_or_null("Camera/MultiF")
	if _gun == null:
		fail("Player scene missing Camera/MultiF")
		_done()
		return false
	await _ticks(6)
	_shots.clear()
	_hits.clear()
	_ammo.clear()
	Events.weapon_fired.connect(_on_fired)
	Events.hit_landed.connect(_on_hit)
	Events.ammo_changed.connect(_on_ammo)
	return true


func _done() -> void:
	if _saved_spreads:
		Tune.data.rifle_spread_deg = _saved_rifle_spread
		Tune.data.volley_spread_deg = _saved_volley_spread
		_saved_spreads = false
	for action: StringName in ACTIONS:
		Input.action_release(action)
	for pair: Array in [
		[Events.weapon_fired, _on_fired],
		[Events.hit_landed, _on_hit],
		[Events.ammo_changed, _on_ammo],
	]:
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		if sig.is_connected(handler):
			sig.disconnect(handler)
	if _world != null:
		_world.get_parent().remove_child(_world)
		_world.free()
		_world = null


func _save_and_zero_spreads() -> void:
	_saved_rifle_spread = Tune.data.rifle_spread_deg
	_saved_volley_spread = Tune.data.volley_spread_deg
	_saved_spreads = true
	Tune.data.rifle_spread_deg = 0.0
	Tune.data.volley_spread_deg = 0.0


func _place_wall(distance_m: float) -> void:
	var eye: Vector3 = (_gun.get_parent() as Node3D).global_position
	_wall.position = Vector3(0.0, eye.y, eye.z - distance_m - 0.5)


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)


func _on_fired(mode: StringName, origin: Vector3, direction: Vector3) -> void:
	_shots.append([mode, origin, direction])


func _on_hit(target: Node, point: Vector3, normal: Vector3, damage: float,
		is_weakpoint: bool, is_rage_shot: bool) -> void:
	_hits.append([target, point, normal, damage, is_weakpoint, is_rage_shot])


func _on_ammo(mode: StringName, in_mag: int, reserve: int) -> void:
	_ammo.append([mode, in_mag, reserve])
