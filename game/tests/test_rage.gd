extends RefCounted

const PLAYER := "res://player/player.tscn"
const RAGE_SCRIPT := "res://player/rage.gd"
const DUMMY := "res://weapons/dev/target_dummy.tscn"
const ACTIONS: Array[StringName] = [&"rage", &"fire"]

var _failed: Array[String] = []
var _changes: Array[float] = []
var _activations: int = 0
var _endings: int = 0
var _hits: Array = []
var _world: Node3D
var _player: Node3D
var _rage: Node
var _dummy: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_rage_is_child_of_player_and_tuning_fields_exist() -> void:
	if not await _setup(false):
		return
	if _rage.get_parent() != _player:
		fail("Rage parent is %s, expected Player" % _rage.get_parent())
	var script_res: Resource = _rage.get_script()
	if script_res == null or script_res.resource_path != RAGE_SCRIPT:
		fail("Rage script path expected %s, got %s" % [RAGE_SCRIPT, script_res.resource_path if script_res else "<null>"])
	if not is_equal_approx(float(_rage.get("meter")), 0.0) or bool(_rage.get("is_active")):
		fail("Rage should start at 0 and inactive")

	var expected_tuning: Dictionary = {
		"rage_max": 100.0,
		"rage_gain_weakpoint_hit": 6.0,
		"rage_gain_volley_pellet": 2.0,
		"rage_gain_volley_shot_max": 8.0,
		"rage_gain_weakpoint_kill": 15.0,
		"rage_gain_parry": 10.0,
		"rage_drain_delay_s": 6.0,
		"rage_drain_per_s": 5.0,
		"rage_drain_floor": 50.0,
		"rage_duration_s": 8.0,
		"rage_shot_multiplier": 5.0,
	}
	for field: String in expected_tuning.keys():
		var val: Variant = Tune.data.get(field)
		if val == null or not is_equal_approx(float(val), float(expected_tuning[field])):
			fail("Tune.data.%s expected %s, got %s" % [field, expected_tuning[field], str(val)])
	_done()


func test_gain_from_weakpoints_kills_parry_and_zero_from_body_hits() -> void:
	if not await _setup(false):
		return
	_rage.set_physics_process(false)

	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 30.0, false, false)
	Events.enemy_killed.emit(_dummy, false)
	_expect_meter(0.0, "after body hit and non-weakpoint kill")
	if not _changes.is_empty():
		fail("body hit / non-weakpoint kill should not emit rage_changed: %s" % [_changes])

	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	_expect_meter(6.0, "after one weakpoint hit")

	Events.enemy_killed.emit(_dummy, true)
	_expect_meter(21.0, "after one weakpoint kill (+15)")

	_rage.call("register_parry")
	_expect_meter(31.0, "after one parry (+10)")

	if _changes.size() != 3 or not is_equal_approx(_changes[0], 6.0) \
			or not is_equal_approx(_changes[1], 21.0) or not is_equal_approx(_changes[2], 31.0):
		fail("unexpected rage_changed sequence: %s" % [_changes])
	_done()


func test_volley_pellets_gain_2_each_and_cap_at_8_per_shot() -> void:
	if not await _setup(false):
		return
	_rage.set_physics_process(false)

	Events.weapon_fired.emit(&"volley", Vector3.ZERO, Vector3.FORWARD)
	# 2 body pellets give nothing
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 14.0, false, false)
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 14.0, false, false)
	_expect_meter(0.0, "after volley body pellets")

	# 6 weakpoint pellets in one volley shot: +2 x 4 = +8 max
	for i: int in 6:
		Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 35.0, true, false)
	_expect_meter(8.0, "after 6 volley weakpoint pellets in one shot")
	if _changes.size() != 4:
		fail("expected 4 rage_changed events for +2/+4/+6/+8, got %s" % [_changes])

	# Next volley shot resets the per-shot cap
	Events.weapon_fired.emit(&"volley", Vector3.ZERO, Vector3.FORWARD)
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 35.0, true, false)
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 35.0, true, false)
	_expect_meter(12.0, "after 2 weakpoint pellets on second volley shot")

	# Switching back to pistol restores +6 per weakpoint hit
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	_expect_meter(18.0, "after pistol weakpoint hit following volley")
	_done()


func test_meter_caps_at_100() -> void:
	if not await _setup(false):
		return
	_rage.set_physics_process(false)

	for i: int in 7:
		Events.enemy_killed.emit(_dummy, true)
	_expect_meter(100.0, "after 7 weakpoint kills (105 raw)")
	var count_at_cap: int = _changes.size()
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	_expect_meter(100.0, "after extra hit while capped")
	if _changes.size() != count_at_cap:
		fail("rage_changed emitted again while meter stayed at 100")
	_done()


func test_drain_after_6s_at_5_per_s_down_to_0_when_below_50() -> void:
	if not await _setup(false):
		return
	_rage.set_physics_process(false)

	for i: int in 5:
		Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	_expect_meter(30.0, "after 5 weakpoint hits")

	# Body hits during the 6 s idle window must NOT reset the drain delay.
	_rage.call("step", 3.0)
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 30.0, false, false)
	_rage.call("step", 3.0)
	_expect_meter(30.0, "at exactly 6.0 s with no gain")

	_rage.call("step", 1.0)
	_expect_meter(25.0, "after 1 s of draining at 5/s")

	_rage.call("step", 10.0)
	_expect_meter(0.0, "after draining completely below 50")
	var changes_at_zero: int = _changes.size()
	_rage.call("step", 2.0)
	if _changes.size() != changes_at_zero:
		fail("rage_changed emitted while already at 0")
	_done()


func test_drain_floor_locks_at_50_once_past_50() -> void:
	if not await _setup(false):
		return
	_rage.set_physics_process(false)

	for i: int in 4:
		Events.enemy_killed.emit(_dummy, true)
	_expect_meter(60.0, "after 4 weakpoint kills")

	_rage.call("step", 6.0)
	_expect_meter(60.0, "at 6.0 s before drain starts")
	_rage.call("step", 1.0)
	_expect_meter(55.0, "after 1 s of drain")
	_rage.call("step", 5.0)
	_expect_meter(50.0, "clamped at the 50 drain floor")

	var changes_at_floor: int = _changes.size()
	_rage.call("step", 5.0)
	_expect_meter(50.0, "still at 50 after extra idle time")
	if _changes.size() != changes_at_floor:
		fail("rage_changed emitted while clamped at 50 floor")

	# Gaining above 50 resets the 6 s delay before draining back to 50.
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	_expect_meter(56.0, "after +6 gain from floor")
	_rage.call("step", 5.9)
	_expect_meter(56.0, "before 6 s delay elapses after new gain")
	_rage.call("step", 3.0)
	_expect_meter(50.0, "drains back down to 50 floor only")
	_done()


func test_activation_only_at_100_and_duration_8s_resets_meter_and_floor() -> void:
	if not await _setup(false):
		return

	# Cannot activate at 0
	await _tap(&"rage")
	if _activations != 0 or bool(_rage.get("is_active")):
		fail("activated Rage at 0 meter")

	# Cannot activate at 96
	for i: int in 16:
		Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	_expect_meter(96.0, "before attempting activation below 100")
	await _tap(&"rage")
	if _activations != 0 or bool(_rage.get("is_active")):
		fail("activated Rage at 96 meter")

	# Reach 100 and activate via `rage` input action
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	_expect_meter(100.0, "at full meter")
	await _tap(&"rage")
	if _activations != 1 or not bool(_rage.get("is_active")):
		fail("did not activate Rage at 100 via `rage` input")

	# Re-pressing input or landing weakpoint hits during Rage does nothing
	await _tap(&"rage")
	if _activations != 1:
		fail("re-triggered rage_activated while already active")
	var changes_before: int = _changes.size()
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	Events.enemy_killed.emit(_dummy, true)
	if _changes.size() != changes_before:
		fail("meter changed from combat events while Rage was active")

	# Verify physics ticks actually advance the 8 s timer (~1 s elapsed over 60 ticks)
	var before_ticks: float = float(_rage.get("active_time_left"))
	await _ticks(60)
	var after_ticks: float = float(_rage.get("active_time_left"))
	if absf((before_ticks - after_ticks) - 1.0) > 0.08:
		fail("expected ~1.0 s elapsed over 60 physics ticks, got %.3f" % (before_ticks - after_ticks))

	# Advance to just before 8 s total -> still active
	_rage.set_physics_process(false)
	var remaining: float = float(_rage.get("active_time_left"))
	_rage.call("step", remaining - 0.1)
	if not bool(_rage.get("is_active")) or _endings != 0:
		fail("Rage ended early before 8 s elapsed")

	# Finish the 8 s -> ends, resets meter to 0, emits rage_changed(0) and rage_ended
	_rage.call("step", 0.15)
	if bool(_rage.get("is_active")) or _endings != 1:
		fail("Rage did not end after 8 s (active=%s, endings=%d)" % [_rage.get("is_active"), _endings])
	_expect_meter(0.0, "after Rage ended")
	if _changes.is_empty() or not is_equal_approx(_changes[-1], 0.0):
		fail("rage_changed(0.0) was not emitted on Rage end: %s" % [_changes])

	# Floor lock must reset when Rage ends: building to 12 now drains all the way to 0.
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	_expect_meter(12.0, "after rebuilding 12 Rage post-activation")
	_rage.call("step", 10.0)
	_expect_meter(0.0, "floor lock should have cleared after Rage ended")
	_done()


func test_next_shot_during_rage_is_flagged_is_rage_shot_and_deals_5x_damage() -> void:
	if not await _setup(true):
		return

	# Fill Rage to 100 and activate
	for i: int in 7:
		Events.enemy_killed.emit(_dummy, true)
	await _tap(&"rage")
	if _activations != 1:
		fail("failed to activate Rage before shooting")
		_done()
		return

	_hits.clear()
	await _tap(&"fire")
	if _hits.size() != 1:
		fail("expected 1 hit_landed for Rage shot, got %d" % _hits.size())
	else:
		var first_hit: Array = _hits[0]
		var expected_dmg: float = Tune.data.pistol_damage * Tune.data.rage_shot_multiplier
		if not is_equal_approx(float(first_hit[3]), expected_dmg) or not bool(first_hit[5]):
			fail("first shot during Rage expected damage=%.1f is_rage_shot=true, got %s" % [expected_dmg, first_hit])
		if not is_equal_approx(float(_dummy.get("damage_taken")), expected_dmg):
			fail("dummy took %s, expected %.1f" % [_dummy.get("damage_taken"), expected_dmg])

	# Second shot during the same Rage is normal damage and NOT flagged is_rage_shot
	await _ticks(25)
	await _tap(&"fire")
	if _hits.size() != 2:
		fail("expected 2 total hits, got %d" % _hits.size())
	else:
		var second_hit: Array = _hits[1]
		if not is_equal_approx(float(second_hit[3]), Tune.data.pistol_damage) or bool(second_hit[5]):
			fail("second shot during Rage should be normal damage & is_rage_shot=false, got %s" % [second_hit])

	# Unused Rage shot expires when Rage ends
	_rage.call("step", Tune.data.rage_duration_s + 1.0)
	for i: int in 7:
		Events.enemy_killed.emit(_dummy, true)
	await _tap(&"rage")
	_rage.call("step", Tune.data.rage_duration_s + 1.0)
	await _ticks(25)
	_hits.clear()
	await _tap(&"fire")
	if _hits.size() != 1 or bool(_hits[0][5]) or not is_equal_approx(float(_hits[0][3]), Tune.data.pistol_damage):
		fail("shot after Rage ended should not be a Rage shot: %s" % [_hits])
	_done()


func _setup(with_world_collision: bool) -> bool:
	for path: String in [PLAYER, DUMMY]:
		if not ResourceLoader.exists(path):
			fail("%s does not exist" % path)
			return false
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	if with_world_collision:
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
	_dummy.position = Vector3(0, 0, -6)
	_world.add_child(_dummy)
	tree.root.add_child(_world)
	_rage = _player.get_node_or_null("Rage")
	if _rage == null:
		fail("Player scene has no child node named Rage")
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
	if _world != null and _world.get_parent() != null:
		_world.get_parent().remove_child(_world)
	if _world != null:
		_world.free()
		_world = null
	_player = null
	_rage = null
	_dummy = null


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)


func _expect_meter(expected: float, when: String) -> void:
	var got: float = float(_rage.get("meter"))
	if absf(got - expected) > 0.05:
		fail("meter %.3f %s, expected %.3f" % [got, when, expected])


func _on_rage_changed(value: float) -> void:
	_changes.append(value)


func _on_rage_activated() -> void:
	_activations += 1


func _on_rage_ended() -> void:
	_endings += 1


func _on_hit_landed(
	target: Node,
	point: Vector3,
	normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	_hits.append([target, point, normal, damage, is_weakpoint, is_rage_shot])
