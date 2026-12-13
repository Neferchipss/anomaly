extends RefCounted

const PLAYER := "res://player/player.tscn"
const DUMMY := "res://weapons/dev/target_dummy.tscn"
const PROJECTILE_SCRIPT := preload("res://combat/parryable_projectile.gd")
const ATTACK_SCRIPT := preload("res://combat/parryable_attack.gd")
const ENEMY_SCRIPT := preload("res://enemies/base/enemy_base.gd")
const WEAKPOINT_SCRIPT := preload("res://enemies/base/enemy_weakpoint.gd")
const ACTIONS: Array[StringName] = [&"rage", &"fire"]
## Drops the dummy so its head weakpoint sits at eye height.
const HEAD_AT_EYE_Y := -0.7

var _failed: Array[String] = []
var _changes: Array[float] = []
var _activations: int = 0
var _endings: int = 0
var _hits: Array = []
var _world: Node3D
var _player: Node3D
var _rage: Node
var _gun: Node
var _dummy: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_tuning_matches_design_and_rage_is_child_of_player() -> void:
	if not await _setup():
		return
	if _rage.get_parent() != _player:
		fail("Rage parent is %s, expected Player" % _rage.get_parent())
	var expected: Dictionary = {
		"rage_max": 100.0,
		"rage_gain_per_weakpoint_damage": 0.1,
		"rage_gain_parry": 8.0,
		"rage_drain_delay_s": 6.0,
		"rage_drain_per_s": 5.0,
		"rage_drain_floor": 50.0,
		"rage_duration_s": 8.0,
		"rage_shot_damage": 200.0,
	}
	for field: String in expected:
		var value: Variant = Tune.data.get(field)
		if value == null or not is_equal_approx(float(value), float(expected[field])):
			fail("Tune.data.%s expected %s, got %s" % [field, expected[field], value])
	_expect_meter(0.0, "at start")
	_done()


func test_gain_is_a_tenth_of_weakpoint_damage_plus_8_per_parry() -> void:
	if not await _setup():
		return
	_rage.set_physics_process(false)
	_weak(0.0)
	_hit(30.0, false)
	Events.enemy_killed.emit(_dummy, false)
	_expect_meter(0.0, "after a body hit, a zero-damage hit and a body kill")
	_weak(75.0)
	_expect_meter(7.5, "after 75 weakpoint damage")
	_weak(35.0)
	_expect_meter(11.0, "after 35 more")
	_rage.call("register_parry")
	_expect_meter(19.0, "after a parry")
	if _changes.size() != 3:
		fail("expected 3 rage_changed, got %s" % [_changes])
	_done()


func test_meter_caps_at_100() -> void:
	if not await _setup():
		return
	_rage.set_physics_process(false)
	_weak(2000.0)
	_expect_meter(100.0, "after 2000 weakpoint damage")
	_weak(75.0)
	if _changes.size() != 1:
		fail("rage_changed emitted again at the cap: %s" % [_changes])
	_done()


func test_drain_starts_after_6s_and_reaches_0_below_50() -> void:
	if not await _setup():
		return
	_rage.set_physics_process(false)
	_weak(300.0)
	_rage.call("step", 3.0)
	_hit(30.0, false)
	_rage.call("step", 3.0)
	_expect_meter(30.0, "at 6 s (a body hit doesn't restart the delay)")
	_rage.call("step", 1.0)
	_expect_meter(25.0, "after 1 s of drain")
	_rage.call("step", 10.0)
	_expect_meter(0.0, "after draining out")
	_done()


func test_drain_stops_at_50_once_past_it() -> void:
	if not await _setup():
		return
	_rage.set_physics_process(false)
	_weak(600.0)
	_rage.call("step", 7.0)
	_expect_meter(55.0, "after 1 s of drain")
	_rage.call("step", 20.0)
	_expect_meter(50.0, "at the floor")
	_weak(60.0)
	_rage.call("step", 5.9)
	_expect_meter(56.0, "a new gain restarts the delay")
	_rage.call("step", 3.0)
	_expect_meter(50.0, "back at the floor")
	_done()


func test_activation_only_at_100_lasts_8s_then_empties() -> void:
	if not await _setup():
		return
	_weak(960.0)
	await _tap(&"rage")
	if _activations != 0:
		fail("activated at 96")
	_weak(40.0)
	await _tap(&"rage")
	await _tap(&"rage")
	if _activations != 1 or not bool(_rage.get("is_active")):
		fail("expected exactly one activation at 100, got %d" % _activations)
	var changes_before: int = _changes.size()
	_weak(75.0)
	_rage.call("register_parry")
	if _changes.size() != changes_before:
		fail("meter moved during Rage")

	var before: float = _rage.get("active_time_left")
	await _ticks(60)
	var elapsed: float = before - float(_rage.get("active_time_left"))
	if absf(elapsed - 1.0) > 0.08:
		fail("60 physics ticks took %.3f s of Rage" % elapsed)
	_rage.set_physics_process(false)
	_rage.call("step", float(_rage.get("active_time_left")) - 0.1)
	if _endings != 0:
		fail("Rage ended early")
	_rage.call("step", 0.15)
	if _endings != 1 or bool(_rage.get("is_active")):
		fail("Rage did not end at 8 s")
	_expect_meter(0.0, "after Rage")

	_weak(120.0)
	_rage.call("step", 10.0)
	_expect_meter(0.0, "the 50 floor must not outlive Rage")
	_done()


func test_gun_weakpoint_hit_fills_by_damage_dealt() -> void:
	if not await _setup(HEAD_AT_EYE_Y):
		return
	await _tap(&"fire")
	var dealt: float = Tune.data.pistol_damage * Tune.data.weakpoint_multiplier
	_expect_meter(dealt * Tune.data.rage_gain_per_weakpoint_damage, "after one pistol headshot")
	await _settle()
	_done()


func test_rage_shot_deals_200_once_and_costs_no_ammo() -> void:
	if not await _setup():
		return
	_gun.call("restore_ammo", {&"pistol": Vector2i(0, -1)})
	_weak(1000.0)
	await _tap(&"rage")
	_hits.clear()
	await _tap(&"fire")
	_expect_shot(Tune.data.rage_shot_damage, true, "Rage shot on an empty magazine")
	if int(_gun.call("in_mag", &"pistol")) != 0:
		fail("Rage shot changed the magazine: %s" % _gun.call("in_mag", &"pistol"))

	_gun.call("restore_ammo", {&"pistol": Vector2i(5, -1)})
	await _ticks(25)
	_hits.clear()
	await _tap(&"fire")
	_expect_shot(Tune.data.pistol_damage, false, "second shot during Rage")

	# an unused Rage shot expires with Rage
	_rage.call("step", Tune.data.rage_duration_s + 1.0)
	_weak(1000.0)
	await _tap(&"rage")
	_rage.call("step", Tune.data.rage_duration_s + 1.0)
	await _ticks(25)
	_hits.clear()
	await _tap(&"fire")
	_expect_shot(Tune.data.pistol_damage, false, "shot after Rage ended")
	_done()


func test_rage_shot_on_weakpoint_deals_500() -> void:
	if not await _setup(HEAD_AT_EYE_Y):
		return
	_weak(1000.0)
	await _tap(&"rage")
	_hits.clear()
	await _tap(&"fire")
	_expect_shot(500.0, true, "Rage shot on a weakpoint")
	await _settle()
	_done()


func test_volley_rage_shot_splits_200_across_its_pellets() -> void:
	if not await _setup():
		return
	_gun.call("set_mode", &"volley")
	_dummy.position.z = -2.0
	_weak(1000.0)
	await _tap(&"rage")
	_hits.clear()
	await _tap(&"fire")
	var total: float = 0.0
	for hit: Array in _hits:
		if not bool(hit[5]):
			fail("volley pellet not flagged is_rage_shot")
		total += float(hit[3])
	if _hits.size() != Tune.data.rage_volley_pellets or not is_equal_approx(total, Tune.data.rage_shot_damage):
		fail("volley Rage shot: %d pellets, %.1f damage" % [_hits.size(), total])
	_done()


func test_reflected_weakpoint_damage_gives_nothing() -> void:
	if not await _setup():
		return
	_rage.set_physics_process(false)
	var enemy: Node3D = ENEMY_SCRIPT.new()
	var weakpoint: Area3D = WEAKPOINT_SCRIPT.new()
	enemy.add_child(weakpoint)
	enemy.position = Vector3(20.0, 0.0, 0.0)
	_world.add_child(enemy)
	enemy.set_physics_process(false)
	# survives the reflection, so the ordinary hit afterwards still deals damage
	enemy.set("health", 10000.0)

	var shot: Node3D = PROJECTILE_SCRIPT.new()
	var attack: Node = ATTACK_SCRIPT.new()
	attack.name = "Attack"
	shot.add_child(attack)
	_world.add_child(shot)
	shot.set_physics_process(false)
	shot.set("_shooter", enemy)
	shot.set("_holder", _player)
	shot.set("velocity", Vector3.RIGHT)
	shot.global_position = weakpoint.global_position
	var health_before: float = enemy.get("health")
	shot.call("_fly_back", 0.1)
	if float(enemy.get("health")) >= health_before:
		fail("the reflected shot never hit the enemy")
	_expect_meter(0.0, "after a reflected weakpoint hit")

	weakpoint.call("hit", 10.0, _player)
	if float(_rage.get("meter")) <= 0.0:
		fail("an ordinary weakpoint hit should fill again after the reflection")
	await _settle()
	_done()


func _setup(dummy_y: float = 0.0) -> bool:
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
	_dummy = (load(DUMMY) as PackedScene).instantiate()
	_dummy.position = Vector3(0, dummy_y, -6)
	_world.add_child(_dummy)
	tree.root.add_child(_world)
	_rage = _player.get_node_or_null("Rage")
	_gun = _player.get_node_or_null("Camera/MultiF")
	if _rage == null or _gun == null:
		fail("Player scene is missing Rage or MultiF")
		_done()
		return false
	await _ticks(4)
	_changes.clear()
	_activations = 0
	_endings = 0
	_hits.clear()
	Events.rage_changed.connect(_on_rage_changed)
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)
	Events.hit_landed.connect(_on_hit_landed)
	return true


func _done() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	for pair: Array in [
		[Events.rage_changed, _on_rage_changed],
		[Events.rage_activated, _on_rage_activated],
		[Events.rage_ended, _on_rage_ended],
		[Events.hit_landed, _on_hit_landed],
	]:
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		if sig.is_connected(handler):
			sig.disconnect(handler)
	if _world != null:
		_world.free()
		_world = null


## Waits out a weakpoint hit-stop on a real-time timer.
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


func _hit(damage: float, is_weakpoint: bool) -> void:
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, damage, is_weakpoint, false)


func _weak(damage: float) -> void:
	_hit(damage, true)


func _expect_meter(expected: float, when: String) -> void:
	var got: float = _rage.get("meter")
	if absf(got - expected) > 0.05:
		fail("meter %.3f %s, expected %.3f" % [got, when, expected])


func _expect_shot(damage: float, is_rage_shot: bool, what: String) -> void:
	if _hits.size() != 1 or not is_equal_approx(float(_hits[0][3]), damage) \
			or bool(_hits[0][5]) != is_rage_shot:
		fail("%s: expected %.1f rage=%s, got %s" % [what, damage, is_rage_shot, _hits])


func _on_rage_changed(value: float) -> void:
	_changes.append(value)


func _on_rage_activated() -> void:
	_activations += 1


func _on_rage_ended() -> void:
	_endings += 1


func _on_hit_landed(target: Node, point: Vector3, normal: Vector3, damage: float,
		is_weakpoint: bool, is_rage_shot: bool) -> void:
	_hits.append([target, point, normal, damage, is_weakpoint, is_rage_shot])
