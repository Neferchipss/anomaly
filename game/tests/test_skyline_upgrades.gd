extends RefCounted
## Headless tests for #531: Skyline's Hang Time, Quick Winch, Wind Loader and Return Charge.
## Skills are granted by writing the real autoload's owned set.

const PLAYER_SCENE := "res://player/player.tscn"
const LimitScript := preload("res://player/skills/satchel_refund_limit.gd")

var _failed: Array[String] = []
var _world: Node3D
var _player: Player


func fail(msg: String) -> void:
	_failed.append(msg)


func test_hang_time_holds_the_fall_once_per_airborne_stretch() -> void:
	_own([&"hang_time"])
	await _setup()
	_player.launch(Vector3(0.0, 40.0, 0.0))
	await _ticks(100)  # past the apex (1.4 s), falling
	if _player.velocity.y >= 0.0:
		fail("expected to be falling before the hit")
	_weak_hit()
	await _ticks(2)
	if absf(_player.velocity.y) > 0.01:
		fail("Hang Time should hold the fall, vy=%s" % _player.velocity.y)
	var y0: float = _player.global_position.y
	await _ticks(8)
	if absf(_player.global_position.y - y0) > 0.01:
		fail("player should not fall during the hang")
	await _ticks(20)  # 0.25 s is 15 ticks, so gravity is back
	if _player.velocity.y >= -0.1:
		fail("fall should resume after the hang, vy=%s" % _player.velocity.y)
	var vy: float = _player.velocity.y
	_weak_hit()  # second hit in the same stretch
	await _ticks(2)
	if _player.velocity.y > vy - 0.01:
		fail("Hang Time must fire only once per airborne stretch")
	await _teardown()


func test_hang_time_unowned_or_grounded_does_nothing() -> void:
	_own([])
	await _setup()
	_player.launch(Vector3(0.0, 40.0, 0.0))
	await _ticks(100)
	var vy: float = _player.velocity.y
	_weak_hit()
	await _ticks(2)
	if _player.velocity.y > vy - 0.01:
		fail("without the node the fall must continue")
	await _teardown()
	_own([&"hang_time"])
	await _setup()
	await _ticks(5)
	_weak_hit()
	if _player.air_actions_used.has(&"hang_time"):
		fail("a grounded hit must not spend Hang Time")
	await _teardown()


func test_quick_winch_relocks_in_0_8_s_only_when_owned() -> void:
	for owned: bool in [true, false]:
		_own([&"quick_winch"] if owned else [])
		await _setup()
		var grapple: Node = _player.get_node(^"Abilities/Grapple")
		var point := Node3D.new()
		_world.add_child(point)
		grapple.call(&"_start_cooldowns", point)
		var left: float = float(grapple.call(&"point_cooldown_left", point))
		var want: float = Tune.data.skill_quick_winch_relock_s if owned else Tune.data.grapple_same_point_cooldown_s
		if absf(left - want) > 0.001:
			fail("owned=%s relock should be %s, got %s" % [owned, want, left])
		await _teardown()


## #1598: right after a pull ends, a just-used hook shows a full lock ring (1 = just used),
## with Quick Winch's 0.8 s relock as much as with the plain 2 s one.
func test_used_hook_shows_a_full_lock_ring_with_or_without_quick_winch() -> void:
	for owned: bool in [true, false]:
		_own([&"quick_winch"] if owned else [])
		await _setup()
		var grapple: Node = _player.get_node(^"Abilities/Grapple")
		var point: Node3D = (load("res://levels/props/grapple_point.tscn") as PackedScene).instantiate()
		point.position = Vector3(0.0, 4.0, -30.0)
		_world.add_child(point)
		await _ticks(1)
		grapple.call(&"_start_cooldowns", point)
		grapple.call(&"refresh_target")
		if point.call(&"get_state") != &"locked":
			fail("owned=%s: setup: the used hook should be locked, is %s" % [owned, point.call(&"get_state")])
		var ring: float = float(point.get(&"_drain"))
		if absf(ring - 1.0) > 0.02:
			fail("owned=%s: the used hook's ring should be full (1.0), got %.2f" % [owned, ring])
		await _teardown()


func test_wind_loader_speeds_stowed_reload_only_in_a_grapple_or_blast_flight() -> void:
	_own([&"wind_loader"])
	await _setup()
	var gun: Node = _player.get_node(^"Camera/MultiF")
	var cases := {&"jump": false, &"grapple": true, &"blast": true}
	for cause: StringName in cases:
		_player.set(&"_cause", cause)
		var speed: float = float(gun.call(&"_stow_speed"))
		var want: float = Tune.data.stowed_reload_s / Tune.data.skill_wind_loader_reload_s if cases[cause] else 1.0
		if absf(speed - want) > 0.001:
			fail("%s: stow speed %s, want %s" % [cause, speed, want])
	_own([])
	_player.set(&"_cause", &"blast")
	if float(gun.call(&"_stow_speed")) != 1.0:
		fail("unowned Wind Loader must not change reload")
	await _teardown()


func test_return_charge_pays_on_blast_weakpoint_kill_and_shares_the_15s_limit() -> void:
	_own([&"return_charge"])
	await _setup()
	LimitScript.reset()
	var satchel: Node = _player.get_node(^"Abilities/Satchel")
	satchel.call(&"set_satchel_count", 1)
	_player.set(&"_cause", &"jump")
	Events.enemy_killed.emit(_player, true)
	if satchel.call(&"get_satchel_count") != 1:
		fail("a plain jump must not refund")
	_player.set(&"_cause", &"blast")
	_player.set(&"_blast_in_flight", true)
	Events.enemy_killed.emit(_player, false)
	if satchel.call(&"get_satchel_count") != 1:
		fail("a body kill must not refund")
	Events.enemy_killed.emit(_player, true)
	if satchel.call(&"get_satchel_count") != 2:
		fail("blast weakpoint kill should refund one satchel")
	Events.enemy_killed.emit(_player, true)
	if satchel.call(&"get_satchel_count") != 2:
		fail("second refund inside 15 s must not pay")
	LimitScript.advance(Tune.data.skill_return_charge_limit_s + 0.1)
	Events.enemy_killed.emit(_player, true)
	if satchel.call(&"get_satchel_count") != 3:
		fail("after 15 s it pays again")
	# the parry drop claims the same limit, so Return Charge must not pay inside it
	satchel.call(&"set_satchel_count", 1)
	LimitScript.advance(Tune.data.skill_return_charge_limit_s + 0.1)
	if not LimitScript.try_claim():
		fail("parry drop should be able to claim")
	Events.enemy_killed.emit(_player, true)
	if satchel.call(&"get_satchel_count") != 1:
		fail("Return Charge must not pay inside the parry drop's 15 s")
	_own([])
	LimitScript.reset()
	Events.enemy_killed.emit(_player, true)
	if satchel.call(&"get_satchel_count") != 1:
		fail("unowned Return Charge must not pay")
	LimitScript.reset()
	await _teardown()


# helpers

func _own(ids: Array) -> void:
	var owned: Dictionary = {}
	for id: Variant in ids:
		owned[id] = true
	Skills.set(&"_owned", owned)


func _weak_hit() -> void:
	Events.hit_landed.emit(_player, Vector3.ZERO, Vector3.UP, 10.0, true, false)


func _setup() -> void:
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
	_own([])


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
