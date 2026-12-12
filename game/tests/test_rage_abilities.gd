extends RefCounted
## Rage dash and Rage Burst (#149). The dash runs on real physics ticks, so its distance and time
## are what the game does.

const PLAYER := preload("res://player/player.tscn")
const DUMMY := preload("res://weapons/dev/target_dummy.tscn")
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const BOLT := preload("res://combat/dev/parry_bolt.tscn")
const POINT := preload("res://levels/props/grapple_point.tscn")
const TICK := 1.0 / 60.0


## Stands in for an enemy that can stagger.
class Staggerable:
	extends StaticBody3D

	var taken: float = 0.0
	var stagger_s: float = 0.0

	func _init() -> void:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		add_child(shape)

	func apply_damage(amount: float, _source: Node) -> void:
		taken += amount

	func apply_stagger(duration_s: float, _mult: float) -> void:
		stagger_s = duration_s


var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _dash: Node
var _burst: Node
var _bursts: Array = []
var _bus_bursts: Array = []
var _bus_cb: Callable


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_dash_without_rage() -> void:
	await _setup()
	await _tap(&"dash")
	_check(not _dash.is_dashing() and not _player.motion_locked, "dashed without Rage")
	_teardown()


func test_dash_goes_the_distance_in_the_time_and_keeps_momentum() -> void:
	await _setup()
	Events.rage_activated.emit()
	var from: Vector3 = _player.global_position
	await _tap(&"dash")
	_check(_player.motion_locked, "the dash did not lock motion")
	var ticks: int = 0
	while _dash.is_dashing() and ticks < 60:
		await _tick()
		ticks += 1
	var moved: Vector3 = _player.global_position - from
	_check(absf(ticks * TICK - Tune.data.rage_dash_time_s) <= TICK * 1.5, "took %d ticks" % ticks)
	_check(absf(-moved.z - Tune.data.rage_dash_distance_m) < 0.3, "moved %s" % moved)
	_check(absf(moved.x) < 0.05 and absf(moved.y) < 0.05, "drifted off the view direction: %s" % moved)
	_check(not _player.motion_locked, "motion_locked left on")
	_check(is_equal_approx(-_player.velocity.z, Tune.data.rage_dash_exit_speed_mps),
			"no momentum: %s" % _player.velocity)
	_teardown()


func test_dash_follows_move_input_and_ignores_pitch() -> void:
	await _setup()
	Events.rage_activated.emit()
	_player.look(Vector2(0.0, 60.0))
	Input.action_press(&"move_right")
	_check(_dash.try_dash(), "did not dash")
	for i: int in 12:
		await _tick()
	_check(_player.global_position.x > 6.0, "did not go right: %s" % _player.global_position)
	Input.action_release(&"move_right")
	_dash.rearm()
	var height: float = _player.global_position.y
	_dash.try_dash()
	for i: int in 9:
		await _tick()
	_check(_player.global_position.y <= height + 0.05, "a pitched view lifted the dash")
	_teardown()


func test_dash_cooldown_and_rage_end() -> void:
	await _setup()
	Events.rage_activated.emit()
	_dash.set_physics_process(false)
	_check(_dash.try_dash(), "first dash refused")
	_dash.step(Tune.data.rage_dash_cooldown_s - 0.02)
	_check(not _dash.can_dash(), "ready before the cooldown ran out")
	_dash.step(0.03)
	_check(_dash.can_dash(), "not ready after the cooldown")
	Events.rage_ended.emit()
	_check(not _dash.try_dash(), "dashed after Rage ended")
	_teardown()


func test_death_mid_dash_releases_motion() -> void:
	await _setup()
	Events.rage_activated.emit()
	_dash.try_dash()
	Events.player_died.emit()
	_check(not _dash.is_dashing() and not _player.motion_locked, "still dashing after death")
	_teardown()


func test_burst_only_once_per_activation() -> void:
	await _setup()
	await _tap(&"rage")
	_check(_bursts.is_empty(), "burst without Rage")
	Events.rage_activated.emit()
	await _tick()
	await _tap(&"rage")
	await _tap(&"rage")
	_check(_bursts.size() == 1, "expected one burst, got %d" % _bursts.size())
	Events.rage_ended.emit()
	Events.rage_activated.emit()
	await _tick()
	await _tap(&"rage")
	_check(_bursts.size() == 2, "a new activation gave no new burst")
	_teardown()


func test_the_activating_press_does_not_burst() -> void:
	await _setup()
	var rage: Node = _player.get_node(^"Rage")
	rage.register_parry()
	rage.meter = Tune.data.rage_max
	await _tap(&"rage")
	await _tick()
	_check(rage.is_active, "Rage did not start")
	_check(_bursts.is_empty() and not _burst.used, "the activating press also burst")
	_teardown()


func test_second_stick_of_the_pad_chord_does_not_burst() -> void:
	await _setup()
	var rage: Node = _player.get_node(^"Rage")
	rage.meter = Tune.data.rage_max
	_pad(JOY_BUTTON_LEFT_STICK, true)
	await _tick()
	_pad(JOY_BUTTON_RIGHT_STICK, true)
	await _tick()
	await _tick()
	_check(rage.is_active, "L3 then R3 did not start Rage")
	_check(_bursts.is_empty(), "L3 then R3 burst at once")
	_pad(JOY_BUTTON_LEFT_STICK, false)
	_pad(JOY_BUTTON_RIGHT_STICK, false)
	await _tick()
	_teardown()


func test_single_stick_click_does_nothing_on_the_pad() -> void:
	await _setup()
	var rage: Node = _player.get_node(^"Rage")
	rage.meter = Tune.data.rage_max
	_pad(JOY_BUTTON_LEFT_STICK, true)
	await _tick()
	await (Engine.get_main_loop() as SceneTree).create_timer(1.0).timeout
	await _tick()
	_check(not rage.is_active, "L3 alone for 1 s started Rage")
	_pad(JOY_BUTTON_LEFT_STICK, false)
	await _tick()
	_teardown()


func test_pad_chord_needs_the_second_click_within_the_window() -> void:
	await _setup()
	var tree := Engine.get_main_loop() as SceneTree
	var rage: Node = _player.get_node(^"Rage")
	rage.meter = Tune.data.rage_max
	# R3 then L3 too late: nothing
	_pad(JOY_BUTTON_RIGHT_STICK, true)
	await tree.create_timer(0.3).timeout
	_pad(JOY_BUTTON_LEFT_STICK, true)
	await _tick()
	await _tick()
	_check(not rage.is_active, "R3 then L3 at 0.3 s started Rage")
	_pad(JOY_BUTTON_LEFT_STICK, false)
	_pad(JOY_BUTTON_RIGHT_STICK, false)
	await _tick()
	# L3 then R3 within 0.1 s: Rage starts
	_pad(JOY_BUTTON_LEFT_STICK, true)
	await tree.create_timer(0.1).timeout
	_pad(JOY_BUTTON_RIGHT_STICK, true)
	await _tick()
	await _tick()
	_check(rage.is_active, "L3 then R3 within 0.1 s did not start Rage")
	_check(_bursts.is_empty(), "the activating chord also burst")
	_pad(JOY_BUTTON_LEFT_STICK, false)
	_pad(JOY_BUTTON_RIGHT_STICK, false)
	await _tick()
	# a later second chord bursts
	_pad(JOY_BUTTON_LEFT_STICK, true)
	await _tick()
	_pad(JOY_BUTTON_RIGHT_STICK, true)
	await _tick()
	await _tick()
	_check(_bursts.size() == 1, "a second chord while Rage was active did not burst")
	_pad(JOY_BUTTON_LEFT_STICK, false)
	_pad(JOY_BUTTON_RIGHT_STICK, false)
	await _tick()
	_teardown()


func test_burst_damages_and_staggers_only_in_radius() -> void:
	var radius: float = Tune.data.rage_burst_radius_m
	var near := Staggerable.new()
	near.position = Vector3(0.0, 1.0, -(radius - 1.0))
	var far := Staggerable.new()
	far.position = Vector3(0.0, 1.0, radius + 2.0)
	var dummy: Node3D = DUMMY.instantiate()
	dummy.position = Vector3(4.0, 0.0, 0.0)
	await _setup([near, far, dummy])
	Events.rage_activated.emit()
	await _tick()
	_check(_burst.try_burst(), "no burst")
	_check(near.taken == Tune.data.rage_burst_damage, "near took %s" % near.taken)
	_check(near.stagger_s == Tune.data.rage_burst_stagger_s, "no stagger")
	_check(dummy.damage_taken == Tune.data.rage_burst_damage, "dummy took %s" % dummy.damage_taken)
	_check(dummy.hit_count == 1, "dummy hit %d times" % dummy.hit_count)
	_check(far.taken == 0.0 and far.stagger_s == 0.0, "hit something out of range")
	_check(_bursts.size() == 1 and _bursts[0] == radius, "burst signal wrong: %s" % [_bursts])
	_check(_bus_bursts.size() == 1 and _bus_bursts[0] == radius, "Events.rage_burst wrong: %s" % [_bus_bursts])
	_teardown()


func test_burst_hurts_and_knocks_back_a_claw() -> void:
	var claw: CharacterBody3D = CLAW.instantiate()
	claw.set(&"ai_enabled", false)
	claw.position = Vector3(0.0, 0.0, -3.0)
	await _setup([claw])
	for i: int in 10:
		await _tick()
	var from: float = claw.global_position.z
	Events.rage_activated.emit()
	await _tick()
	_burst.try_burst()
	for i: int in 20:
		await _tick()
	_check(claw.health == claw.max_health - Tune.data.rage_burst_damage, "claw at %s" % claw.health)
	_check(claw.global_position.z < from - 0.5, "claw not knocked back: %s" % claw.global_position)
	_teardown()


func test_burst_destroys_enemy_projectiles_in_radius() -> void:
	await _setup()
	var shooter := Node3D.new()
	_world.add_child(shooter)
	var near: Node3D = BOLT.instantiate()
	var far: Node3D = BOLT.instantiate()
	_world.add_child(near)
	_world.add_child(far)
	near.call(&"fire", shooter, Vector3(0.0, 1.2, -5.0), _player, 0.1)
	far.call(&"fire", shooter, Vector3(0.0, 1.2, -20.0), _player, 0.1)
	Events.rage_activated.emit()
	await _tick()
	_burst.try_burst()
	await _tick()
	_check(not is_instance_valid(near), "near projectile survived")
	_check(is_instance_valid(far), "far projectile destroyed")
	_teardown()


func test_dash_cuts_the_grapple_and_a_grapple_ends_the_dash() -> void:
	var point: Node3D = POINT.instantiate()
	point.position = Vector3(0.0, 4.0, -12.0)
	await _setup([point])
	var grapple: Node = _player.get_node(^"Abilities/Grapple")
	_player.look(Vector2(0.0, rad_to_deg(atan2(2.3, 12.0))))
	await _tick()
	Events.rage_activated.emit()
	_check(grapple.try_grapple(), "no grapple")
	_check(_dash.try_dash(), "no dash out of a grapple")
	_check(not grapple.is_pulling(), "the dash did not cut the rope")
	_check(_player.motion_locked, "the dash does not hold motion after cutting the rope")
	grapple.reset()
	_player.motion_locked = true
	await _tick()
	_check(_dash.is_dashing(), "dash ended too early")
	_check(grapple.try_grapple(), "no grapple during a dash")
	_check(not _dash.is_dashing(), "the dash kept running under a grapple")
	_check(grapple.is_pulling() and _player.motion_locked, "the grapple lost the player")
	_check(_dash.can_dash(), "the grapple did not re-arm the dash")
	grapple.reset()
	_teardown()


## A floor, the player at the origin facing -Z, and anything extra (positioned beforehand).
func _setup(extra: Array = []) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100.0, 1.0, 100.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	_player = PLAYER.instantiate()
	_world.add_child(_player)
	for node: Node in extra:
		_world.add_child(node)
	tree.root.add_child(_world)
	_dash = _player.get_node(^"Abilities/RageDash")
	_burst = _player.get_node(^"Abilities/RageBurst")
	_bursts = []
	_bus_bursts = []
	_burst.burst.connect(func(_at: Vector3, radius: float) -> void: _bursts.append(radius))
	_bus_cb = func(_at: Vector3, radius: float) -> void: _bus_bursts.append(radius)
	Events.rage_burst.connect(_bus_cb)
	for i: int in 3:
		await _tick()


func _teardown() -> void:
	if _bus_cb.is_valid() and Events.rage_burst.is_connected(_bus_cb):
		Events.rage_burst.disconnect(_bus_cb)
	for action: StringName in [&"dash", &"rage", &"move_right"]:
		Input.action_release(action)
	_world.free()


## Waits until every node has run one physics tick.
func _tick() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	# `physics_frame` fires before the nodes process, `process_frame` after them
	await tree.physics_frame
	await tree.process_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _tick()
	Input.action_release(action)
	await _tick()


func _pad(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
