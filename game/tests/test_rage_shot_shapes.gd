extends RefCounted
## Headless tests for Task #251: per-mode Rage shot shapes, falloff bypass, stagger and ammo cost.

const PLAYER := "res://player/player.tscn"
const DUMMY := "res://weapons/dev/target_dummy.tscn"
const DAMAGEABLE_SCRIPT := preload("res://combat/damageable.gd")
const HURTBOX_SCRIPT := preload("res://combat/hurtbox.gd")
const ENEMY_BASE_SCRIPT := preload("res://enemies/base/enemy_base.gd")
const ACTIONS: Array[StringName] = [&"rage", &"fire", &"mode_pistol", &"mode_rifle", &"mode_volley"]

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _camera: Camera3D
var _rage: Node
var _gun: Node
var _hits: Array = [] # [target, point, normal, damage, is_weakpoint, is_rage_shot, frame]
var _shots: Array = [] # [mode, origin, direction, frame]


func fail(msg: String) -> void:
	_failed.append(msg)


func test_rage_shot_tuning_fields_exist_with_expected_defaults() -> void:
	var expected: Dictionary = {
		"rage_shot_damage": 200.0,
		"rage_shot_stagger_s": 1.0,
		"rage_pistol_pierce_count": 3,
		"rage_rifle_burst_rounds": 10,
		"rage_rifle_burst_duration_s": 0.3,
		"rage_rifle_spread_deg": 0.5,
		"rage_volley_pellets": 16,
		"rage_volley_spread_deg": 11.0,
	}
	for field: String in expected:
		var value: Variant = Tune.data.get(field)
		if value == null or not is_equal_approx(float(value), float(expected[field])):
			fail("Tune.data.%s expected %s, got %s" % [field, expected[field], value])
	if Tune.data.rage_volley_spread_deg <= Tune.data.volley_spread_deg:
		fail("rage_volley_spread_deg (%.2f) must exceed volley_spread_deg (%.2f)" % [
			Tune.data.rage_volley_spread_deg, Tune.data.volley_spread_deg])


func test_pistol_rage_pierces_up_to_3_enemies_200_each_and_costs_no_ammo() -> void:
	if not await _setup():
		return
	var dummies: Array[Node3D] = []
	for z: float in [-4.0, -7.0, -10.0, -13.0]:
		dummies.append(_spawn_dummy(Vector3(0.0, 0.0, z)))
	await _ticks(2)

	_gun.call(&"set_mode", &"pistol")
	_gun.call(&"restore_ammo", {&"pistol": Vector2i(0, -1)})
	await _activate_rage()
	_clear_logs()
	await _tap(&"fire")

	if _hits.size() != 3:
		fail("pistol Rage shot expected 3 pierced hits, got %d (%s)" % [_hits.size(), _hits])
	for i: int in 3:
		var dmg: float = float(dummies[i].get(&"damage_taken"))
		var count: int = int(dummies[i].get(&"hit_count"))
		if count != 1 or not is_equal_approx(dmg, 200.0):
			fail("dummy %d took %.1f in %d hits, expected 200.0 in 1" % [i, dmg, count])
	if int(dummies[3].get(&"hit_count")) != 0 or float(dummies[3].get(&"damage_taken")) > 0.0:
		fail("4th dummy behind pierce limit was hit: %.1f" % float(dummies[3].get(&"damage_taken")))
	if int(_gun.call(&"in_mag", &"pistol")) != 0:
		fail("pistol Rage shot spent ammo: mag=%d" % int(_gun.call(&"in_mag", &"pistol")))
	for hit: Array in _hits:
		if not bool(hit[5]):
			fail("pistol Rage pierce hit not flagged is_rage_shot")
	_done()


func test_pistol_rage_pierce_deals_500_on_weakpoints_and_hits_multi_hurtbox_enemy_once() -> void:
	if not await _setup():
		return
	var healths: Array[Node] = []
	for z: float in [-4.0, -7.0, -10.0]:
		healths.append(_spawn_multi_hurtbox_enemy(Vector3(0.0, 1.7, z), 1000.0))
	await _ticks(2)

	_gun.call(&"set_mode", &"pistol")
	await _activate_rage()
	_clear_logs()
	await _tap(&"fire")
	await _settle()

	if _hits.size() != 3:
		fail("expected exactly 3 weakpoint hits (1 per multi-hurtbox enemy), got %d" % _hits.size())
	for i: int in healths.size():
		var hp_left: float = float(healths[i].get(&"health"))
		if not is_equal_approx(hp_left, 500.0):
			fail("enemy %d expected 500.0 hp left after 500 weakpoint hit, got %.1f" % [i, hp_left])
	for hit: Array in _hits:
		if not bool(hit[4]) or not bool(hit[5]) or not is_equal_approx(float(hit[3]), 500.0):
			fail("expected weakpoint Rage hit of 500, got %s" % [hit])
	_done()


func test_pistol_rage_pierce_stops_on_solid_wall() -> void:
	if not await _setup():
		return
	var front: Node3D = _spawn_dummy(Vector3(0.0, 0.0, -4.0))
	var wall: StaticBody3D = _spawn_box(Vector3(6.0, 6.0, 1.0), Vector3(0.0, 3.0, -7.0))
	var behind: Node3D = _spawn_dummy(Vector3(0.0, 0.0, -10.0))
	await _ticks(2)

	_gun.call(&"set_mode", &"pistol")
	await _activate_rage()
	_clear_logs()
	await _tap(&"fire")

	if not is_equal_approx(float(front.get(&"damage_taken")), 200.0):
		fail("front dummy expected 200.0, got %.1f" % float(front.get(&"damage_taken")))
	if float(behind.get(&"damage_taken")) > 0.0:
		fail("dummy behind solid wall should not be pierced: %.1f" % float(behind.get(&"damage_taken")))
	if _hits.size() != 2 or _hits[1][0] != wall or float(_hits[1][3]) != 0.0:
		fail("expected pierce to stop on wall with 0 damage hit, got %s" % [_hits])
	_done()


func test_rifle_rage_fires_10_rounds_of_20_within_0_3s_tracks_aim_and_costs_no_ammo() -> void:
	if not await _setup():
		return
	var dummy_a: Node3D = _spawn_dummy(Vector3(0.0, 0.0, -6.0))
	var dummy_b: Node3D = _spawn_dummy(Vector3(2.0, 0.0, -6.0))
	await _ticks(2)

	_gun.call(&"set_mode", &"rifle")
	_gun.call(&"restore_ammo", {&"rifle": Vector2i(0, 200)})
	await _activate_rage()
	_clear_logs()

	Input.action_press(&"fire")
	await _ticks(1)
	Input.action_release(&"fire")
	# Mid-burst sweep to the second target verifies tracking-friendly aim re-sampling.
	await _ticks(6)
	_player.call(&"look", Vector2(rad_to_deg(atan2(2.0, 6.0)), 0.0))
	await _ticks(20)

	if _shots.size() != 10:
		fail("rifle Rage burst expected 10 weapon_fired events, got %d" % _shots.size())
	if _hits.size() != 10:
		fail("rifle Rage burst expected 10 hits, got %d" % _hits.size())
	if _shots.size() >= 2:
		var span_frames: int = int(_shots[-1][3]) - int(_shots[0][3])
		var span_s: float = float(span_frames) / float(Engine.physics_ticks_per_second)
		if span_s > Tune.data.rage_rifle_burst_duration_s + 0.02:
			fail("rifle Rage burst took %.3f s, expected <= %.3f s" % [span_s, Tune.data.rage_rifle_burst_duration_s])
	var total: float = 0.0
	for hit: Array in _hits:
		if not bool(hit[5]) or not is_equal_approx(float(hit[3]), 20.0):
			fail("rifle Rage round expected 20.0 damage with is_rage_shot=true, got %s" % [hit])
		total += float(hit[3])
	if not is_equal_approx(total, 200.0):
		fail("rifle Rage burst total %.1f, expected 200.0" % total)
	if float(dummy_a.get(&"damage_taken")) <= 0.0 or float(dummy_b.get(&"damage_taken")) <= 0.0:
		fail("rifle Rage burst did not track aim across targets (A=%.1f, B=%.1f)" % [
			float(dummy_a.get(&"damage_taken")), float(dummy_b.get(&"damage_taken"))])
	if int(_gun.call(&"in_mag", &"rifle")) != 0:
		fail("rifle Rage burst spent ammo: mag=%d" % int(_gun.call(&"in_mag", &"rifle")))
	_done()


func test_volley_rage_fires_16_pellets_of_12_5_in_wider_cone_and_costs_no_ammo() -> void:
	if not await _setup():
		return
	# At z = -6.0 (front face 5.5 m), 5.5 * tan(11 deg) = 1.07 m < 1.7 m eye height so no pellet clips the floor.
	var target: StaticBody3D = _spawn_damageable_wall(Vector3(12.0, 8.0, 1.0), Vector3(0.0, 2.0, -6.0), 1000.0)
	await _ticks(2)

	_gun.call(&"set_mode", &"volley")
	_gun.call(&"restore_ammo", {&"volley": Vector2i(0, 36)})
	await _activate_rage()
	_clear_logs()
	await _tap(&"fire")

	if _hits.size() != 16:
		fail("volley Rage shot expected 16 pellet hits, got %d" % _hits.size())
	var total: float = 0.0
	var widest_deg: float = 0.0
	# Measure the cone from where the shot left and where it aimed (`weapon_fired`), not from the camera now:
	# the shot's own shake (CameraFeel, #650) has moved the camera by a few cm, which reads as ~0.3 deg here.
	var origin: Vector3 = _shots[0][1] if not _shots.is_empty() else Vector3.ZERO
	var aim: Vector3 = _shots[0][2] if not _shots.is_empty() else Vector3.FORWARD
	if _shots.size() != 1:
		fail("volley Rage shot expected 1 weapon_fired event, got %d" % _shots.size())
	for hit: Array in _hits:
		if hit[0] != target or not bool(hit[5]) or not is_equal_approx(float(hit[3]), 12.5):
			fail("volley Rage pellet expected 12.5 damage on target with is_rage_shot=true, got %s" % [hit])
		total += float(hit[3])
		var dir: Vector3 = ((hit[1] as Vector3) - origin).normalized()
		widest_deg = maxf(widest_deg, rad_to_deg(dir.angle_to(aim)))
	if not is_equal_approx(total, 200.0):
		fail("volley Rage total %.1f, expected 200.0" % total)
	if widest_deg <=Tune.data.volley_spread_deg + 0.5:
		fail("volley Rage widest angle %.2f deg is not wider than normal volley %.2f deg" % [
			widest_deg, Tune.data.volley_spread_deg])
	if widest_deg > Tune.data.rage_volley_spread_deg + 0.15:
		fail("volley Rage widest angle %.2f deg exceeded rage_volley_spread_deg %.2f deg" % [
			widest_deg, Tune.data.rage_volley_spread_deg])
	if int(_gun.call(&"in_mag", &"volley")) != 0:
		fail("volley Rage shot spent ammo: mag=%d" % int(_gun.call(&"in_mag", &"volley")))
	_done()


func test_all_three_rage_shapes_ignore_range_falloff_at_long_range() -> void:
	if not await _setup():
		return
	# Pitch up 20 deg so downward Volley pellets stay well above the floor at 40 m (beyond all DESIGN.md falloff ranges).
	var pitch_deg: float = 20.0
	var pitch_rad: float = deg_to_rad(pitch_deg)
	var wall_center := Vector3(0.0, Tune.data.player_eye_height_m + 40.0 * sin(pitch_rad), -40.0 * cos(pitch_rad))
	var wall: StaticBody3D = _spawn_damageable_wall(Vector3(30.0, 24.0, 1.0), wall_center, 5000.0)
	var health: Node = DAMAGEABLE_SCRIPT.find_on(wall)
	_player.call(&"look", Vector2(0.0, pitch_deg))
	await _ticks(2)

	# Pistol at 40 m -> 200.0
	_gun.call(&"set_mode", &"pistol")
	await _activate_rage()
	_clear_logs()
	await _tap(&"fire")
	if _hits.size() != 1 or not is_equal_approx(float(_hits[0][3]), 200.0):
		fail("pistol Rage at 40 m expected 200.0, got %s" % [_hits])

	# End Rage, re-trigger for Rifle at 40 m -> 10 x 20.0 = 200.0
	_end_rage()
	_gun.call(&"set_mode", &"rifle")
	await _activate_rage()
	_clear_logs()
	await _tap(&"fire")
	await _ticks(22)
	var rifle_total: float = _sum_hit_damage()
	if _hits.size() != 10 or not is_equal_approx(rifle_total, 200.0):
		fail("rifle Rage at 40 m expected 10 hits totaling 200.0, got %d totaling %.1f" % [_hits.size(), rifle_total])

	# End Rage, re-trigger for Volley at 40 m -> 16 x 12.5 = 200.0
	_end_rage()
	_gun.call(&"set_mode", &"volley")
	await _activate_rage()
	_clear_logs()
	await _tap(&"fire")
	var volley_total: float = _sum_hit_damage()
	if _hits.size() != 16 or not is_equal_approx(volley_total, 200.0):
		fail("volley Rage at 40 m expected 16 hits totaling 200.0, got %d totaling %.1f" % [_hits.size(), volley_total])
	if not is_equal_approx(float(health.get(&"health")), 4400.0):
		fail("long-range wall expected 4400.0 hp left after 600 total damage, got %.1f" % float(health.get(&"health")))
	_done()


func test_all_three_rage_shapes_stagger_what_they_hit() -> void:
	if not await _setup():
		return
	var e1: Node3D = _spawn_staggerable_enemy(Vector3(0.0, 0.0, -4.0), 600.0)
	var e2: Node3D = _spawn_staggerable_enemy(Vector3(0.0, 0.0, -7.0), 600.0)
	var e3: Node3D = _spawn_staggerable_enemy(Vector3(0.0, 0.0, -10.0), 600.0)
	await _ticks(2)

	# Normal pistol shot must NOT stagger.
	_gun.call(&"set_mode", &"pistol")
	await _tap(&"fire")
	if bool(e1.call(&"is_staggered")):
		fail("normal pistol shot should not stagger enemy")

	# Pistol Rage pierce staggers all 3 enemies hit along the line.
	await _ticks(25)
	await _activate_rage()
	await _tap(&"fire")
	for idx: int in 3:
		var enemy: Node3D = [e1, e2, e3][idx]
		if not bool(enemy.call(&"is_staggered")):
			fail("pistol Rage pierce did not stagger enemy %d" % idx)
		var rem: float = float(enemy.call(&"get_stagger_remaining_s"))
		if rem < Tune.data.rage_shot_stagger_s - 0.15:
			fail("pistol Rage stagger remaining %.2f s too short" % rem)
	for enemy: Node3D in [e1, e2, e3]:
		enemy.call(&"end_stagger")

	# Rifle Rage burst staggers what it hits.
	_end_rage()
	_gun.call(&"set_mode", &"rifle")
	await _activate_rage()
	await _tap(&"fire")
	await _ticks(22)
	if not bool(e1.call(&"is_staggered")):
		fail("rifle Rage burst did not stagger hit enemy")
	e1.call(&"end_stagger")

	# Volley Rage wide cone staggers multiple side-by-side enemies.
	e1.position = Vector3(40.0, 0.0, 0.0)
	e2.position = Vector3(-0.7, 0.0, -5.0)
	e3.position = Vector3(0.7, 0.0, -5.0)
	await _ticks(2)
	_end_rage()
	_gun.call(&"set_mode", &"volley")
	await _activate_rage()
	await _tap(&"fire")
	if not bool(e2.call(&"is_staggered")) or not bool(e3.call(&"is_staggered")):
		fail("volley Rage wide cone did not stagger both targets (e2=%s, e3=%s)" % [
			e2.call(&"is_staggered"), e3.call(&"is_staggered")])
	_done()


func test_switching_mode_waits_for_in_flight_rifle_rage_burst() -> void:
	if not await _setup():
		return
	_spawn_dummy(Vector3(0.0, 0.0, -6.0))
	await _ticks(2)

	_gun.call(&"set_mode", &"rifle")
	await _activate_rage()
	_clear_logs()
	Input.action_press(&"fire")
	await _ticks(1)
	Input.action_release(&"fire")
	await _ticks(4)
	_gun.call(&"switch_mode", &"pistol")
	await _ticks(25)

	if _shots.size() < 10:
		fail("switching mode mid-burst cancelled rounds (%d fired, want 10)" % _shots.size())
	if bool(_gun.call(&"is_rage_burst_active")):
		fail("rage burst still active after the burst finished")
	if _gun.call(&"current_mode") != &"pistol":
		fail("pending mode switch did not complete after the burst")
	_done()


func _setup() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.add_child(_make_box(Vector3(200.0, 1.0, 200.0), Vector3(0.0, -0.5, 0.0)))
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_camera = _player.get_node_or_null(^"Camera") as Camera3D
	_rage = _player.get_node_or_null(^"Rage")
	_gun = _player.get_node_or_null(^"Camera/MultiF")
	if _camera == null or _rage == null or _gun == null:
		fail("Player scene missing Camera, Rage, or MultiF")
		_done()
		return false
	await _ticks(4)
	_clear_logs()
	Events.hit_landed.connect(_on_hit_landed)
	Events.weapon_fired.connect(_on_weapon_fired)
	return true


func _done() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if _world != null:
		_world.free()
		_world = null


func _activate_rage() -> void:
	Events.hit_landed.emit(_player, Vector3.ZERO, Vector3.UP, 1000.0, true, false)
	await _tap(&"rage")


func _end_rage() -> void:
	_rage.call(&"step", Tune.data.rage_duration_s + 1.0)


func _clear_logs() -> void:
	_hits.clear()
	_shots.clear()


func _sum_hit_damage() -> float:
	var total: float = 0.0
	for hit: Array in _hits:
		total += float(hit[3])
	return total


func _spawn_dummy(at: Vector3) -> Node3D:
	var dummy: Node3D = (load(DUMMY) as PackedScene).instantiate()
	dummy.position = at
	_world.add_child(dummy)
	return dummy


func _spawn_box(size: Vector3, at: Vector3) -> StaticBody3D:
	var box: StaticBody3D = _make_box(size, at)
	_world.add_child(box)
	return box


func _make_box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body


func _spawn_damageable_wall(size: Vector3, at: Vector3, max_hp: float) -> StaticBody3D:
	var body: StaticBody3D = _make_box(size, at)
	var health: Node = DAMAGEABLE_SCRIPT.new()
	health.set(&"max_health", max_hp)
	body.add_child(health)
	_world.add_child(body)
	return body


## Enemy with a movement capsule + front weakpoint Hurtbox + rear body Hurtbox along the same ray.
func _spawn_multi_hurtbox_enemy(at: Vector3, max_hp: float) -> Node:
	var enemy := CharacterBody3D.new()
	enemy.position = at
	var capsule_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.8
	capsule_shape.shape = sphere
	enemy.add_child(capsule_shape)

	var health: Node = DAMAGEABLE_SCRIPT.new()
	health.set(&"max_health", max_hp)
	enemy.add_child(health)

	var wp_area := Area3D.new()
	wp_area.set_script(HURTBOX_SCRIPT)
	wp_area.set(&"is_weakpoint", true)
	wp_area.position = Vector3(0.0, 0.0, 0.35)
	var wp_shape := CollisionShape3D.new()
	var wp_sphere := SphereShape3D.new()
	wp_sphere.radius = 0.22
	wp_shape.shape = wp_sphere
	wp_area.add_child(wp_shape)
	enemy.add_child(wp_area)

	var body_area := Area3D.new()
	body_area.set_script(HURTBOX_SCRIPT)
	body_area.set(&"is_weakpoint", false)
	body_area.position = Vector3(0.0, 0.0, -0.35)
	var body_shape := CollisionShape3D.new()
	var body_sphere := SphereShape3D.new()
	body_sphere.radius = 0.3
	body_shape.shape = body_sphere
	body_area.add_child(body_shape)
	enemy.add_child(body_area)

	_world.add_child(enemy)
	return health


func _spawn_staggerable_enemy(at: Vector3, max_hp: float) -> Node3D:
	var enemy: Node3D = ENEMY_BASE_SCRIPT.new()
	enemy.set(&"max_health", max_hp)
	enemy.set(&"apply_gravity", false)
	enemy.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 2.2, 0.6)
	shape.shape = box
	shape.position = Vector3(0.0, 1.1, 0.0)
	enemy.add_child(shape)
	_world.add_child(enemy)
	enemy.set_physics_process(false)
	return enemy


func _settle() -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(0.2, true, false, true).timeout


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)


func _on_hit_landed(
	target: Node,
	point: Vector3,
	normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	_hits.append([target, point, normal, damage, is_weakpoint, is_rage_shot, Engine.get_physics_frames()])


func _on_weapon_fired(mode: StringName, origin: Vector3, direction: Vector3) -> void:
	_shots.append([mode, origin, direction, Engine.get_physics_frames()])
