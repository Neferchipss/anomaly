extends RefCounted
## D-005 Redline nodes (#533): Slow Burn, Riposte, Blood Rush, Aftershock. Each is tested with the
## node owned and without it. The numbers asserted are proposal A's (§3), not read back from `Tune`.

const PLAYER := preload("res://player/player.tscn")
const HERALD := preload("res://enemies/herald/herald.tscn")


## A hurtable body that records what it took.
class Target:
	extends StaticBody3D

	var taken: float = 0.0

	func _init() -> void:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		add_child(shape)

	func apply_damage(amount: float, _source: Node) -> void:
		taken += amount


var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _rage: Rage
var _dash: Node
var _burst: Node
var _saved_owned: Dictionary


func fail(msg: String) -> void:
	_failed.append(msg)


func test_slow_burn_drains_after_10_s_only_when_owned() -> void:
	for owned: bool in [false, true]:
		await _setup([&"slow_burn"] if owned else [])
		_rage.restore(40.0)
		_rage.step(5.9)
		_check(_rage.meter == 40.0, "drained before 6 s (owned %s)" % owned)
		_rage.step(1.1)  # 7 s idle
		_check((_rage.meter == 40.0) == owned, "at 7 s owned %s the meter is %s" % [owned, _rage.meter])
		_rage.step(2.9)  # 9.9 s
		_check(not owned or _rage.meter == 40.0, "Slow Burn drained before 10 s: %s" % _rage.meter)
		_rage.step(1.1)  # 11 s, draining at 5/s
		var want: float = 35.0 if owned else 15.0
		_check(is_equal_approx(_rage.meter, want), "at 11 s owned %s: %s, wanted %s" % [owned, _rage.meter, want])
		_teardown()


func test_riposte_gives_12_rage_per_parry_only_when_owned() -> void:
	for owned: bool in [false, true]:
		await _setup([&"riposte"] if owned else [])
		_rage.register_parry()
		var want: float = 12.0 if owned else 8.0
		_check(is_equal_approx(_rage.meter, want), "owned %s: parry gave %s" % [owned, _rage.meter])
		_teardown()


func test_slow_burn_and_riposte_do_not_gain_or_extend_active_rage() -> void:
	await _setup([&"slow_burn", &"riposte"])
	_rage.restore(Tune.data.rage_max)
	_check(_rage.try_activate(), "did not activate")
	_rage.step(1.0)
	var left: float = _rage.active_time_left
	_rage.register_parry()
	_check(_rage.meter == Tune.data.rage_max, "meter moved: %s" % _rage.meter)
	_check(_rage.active_time_left == left, "a parry extended Rage")
	_rage.step(Tune.data.rage_duration_s - 1.0)
	_check(not _rage.is_active and _rage.meter == 0.0, "Rage did not end on time")
	_teardown()


func test_blood_rush_resets_the_dash_on_a_weakpoint_kill_only_when_owned() -> void:
	for owned: bool in [false, true]:
		await _setup([&"blood_rush"] if owned else [])
		_dash_and_finish()
		Events.enemy_killed.emit(_world, false)
		_check(not _dash.can_dash(), "a body kill reset the dash (owned %s)" % owned)
		Events.enemy_killed.emit(_world, true)
		_check(_dash.can_dash() == owned, "owned %s: can_dash is %s" % [owned, _dash.can_dash()])
		_teardown()


func test_blood_rush_does_nothing_outside_rage() -> void:
	await _setup([&"blood_rush"])
	_dash_and_finish()
	Events.rage_ended.emit()
	var cooldown: float = _dash.get(&"_cooldown_left")
	Events.enemy_killed.emit(_world, true)
	_check(cooldown > 0.0 and _dash.get(&"_cooldown_left") == cooldown, "reset the dash without Rage")
	_teardown()


func test_aftershock_widens_the_burst_to_10_m_only_when_owned() -> void:
	for owned: bool in [false, true]:
		await _setup([&"aftershock"] if owned else [])
		var target := Target.new()
		target.position = Vector3(0.0, 1.0, -9.5)  # near face at 9 m
		_world.add_child(target)
		await _tick()
		var radii: Array[float] = []
		var seen := func(_pos: Vector3, radius: float) -> void: radii.append(radius)
		Events.rage_burst.connect(seen)
		_use_burst()
		Events.rage_burst.disconnect(seen)
		var want: float = 10.0 if owned else 8.0
		_check(radii.size() == 1 and radii[0] == want, "owned %s: radius %s" % [owned, radii])
		_check((target.taken > 0.0) == owned, "owned %s: a target 9 m away took %s" % [owned, target.taken])
		_teardown()


func test_aftershock_keeps_herald_cables_snapped_6_s_only_when_owned() -> void:
	for owned: bool in [false, true]:
		await _setup([&"aftershock"] if owned else [])
		# Max 1 Herald alive: one leaked by an earlier test in this process would make ours a
		# rejected duplicate that never hears the Burst. Clear strays first.
		for stray: Node in _tree().get_nodes_in_group(&"herald"):
			if is_instance_valid(stray):
				stray.get_parent().remove_child(stray)
				stray.free()
		var herald: Node3D = HERALD.instantiate()
		herald.set(&"ai_enabled", false)
		herald.set(&"apply_gravity", false)
		# Inside the Burst's 8 m so the shockwave reaches it (#1583).
		herald.position = Vector3(0.0, 0.0, -5.0)
		_world.add_child(herald)
		herald.set_physics_process(false)
		_check(not bool(herald.call(&"is_rejected_duplicate")), "the Herald was rejected as a duplicate")
		_use_burst()
		var want: float = 6.0 if owned else 4.0
		var left: float = herald.get(&"_burst_snap_left")
		_check(is_equal_approx(left, want), "owned %s: cables snapped for %s s" % [owned, left])
		_check(Tune.data.herald_burst_snap_s == 4.0, "the Burst left the Herald's tuning changed")
		_teardown()


## A dash that has ended with its cooldown still running.
func _dash_and_finish() -> void:
	Events.rage_activated.emit()
	_check(_dash.try_dash(), "did not dash")
	_dash.step(Tune.data.rage_dash_time_s)
	_check(not _dash.is_dashing() and not _dash.can_dash(), "expected a cooling-down dash")


func _use_burst() -> void:
	Events.rage_activated.emit()
	_burst.set(&"_activated_frame", -1)
	_check(_burst.try_burst(), "did not burst")


func _setup(nodes: Array) -> void:
	_saved_owned = Skills.get(&"_owned")
	var owned: Dictionary = {}
	for id: StringName in nodes:
		owned[id] = true
	Skills.set(&"_owned", owned)
	_world = Node3D.new()
	_tree().root.add_child(_world)
	_player = PLAYER.instantiate()
	_world.add_child(_player)
	_player.set_physics_process(false)
	_rage = _player.get_node(^"Rage")
	_dash = _player.get_node(^"Abilities/RageDash")
	_burst = _player.get_node(^"Abilities/RageBurst")
	_rage.set_physics_process(false)
	_dash.set_physics_process(false)
	_burst.set_physics_process(false)
	await _tick()


func _teardown() -> void:
	Events.rage_ended.emit()
	Skills.set(&"_owned", _saved_owned)
	_tree().root.remove_child(_world)
	_world.free()


func _tick() -> void:
	await _tree().physics_frame
	await _tree().process_frame


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
