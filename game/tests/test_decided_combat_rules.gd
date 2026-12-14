extends RefCounted
## Decided combat rules (DESIGN.md, "Decided 2026-12-11"), pinned against the real Jackal Claw,
## the real Player (Parry ability + Multi-F gun) so a change to any of them fails here:
##   1. the first parry of a Claw's 2-swipe combo staggers it and ends the combo (no second swipe);
##   2. a successful parry's hit-stop is 0.15 s: the tuning value and the real freeze match;
##   3. switching gun mode mid-burst cancels the rest of an assault rifle Rage burst, and the
##      Rage shot is spent (not left waiting).

const PLAYER := "res://player/player.tscn"
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const ClawScript := preload("res://enemies/jackal_claw/jackal_claw.gd")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")
const WAIT_LIMIT_S := 2.0
## Real seconds of tolerance on the freeze: one process frame plus the timer's wake-up.
const FREEZE_TOLERANCE_S := 0.05
const RIFLE_SWITCH_S := 0.1
const TICK_S := 1.0 / 60.0

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _parry: Node
var _gun: Node
var _rage: Node
var _shot_count: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_claw_first_parry_staggers_it_and_ends_its_combo() -> void:
	if not await _setup():
		return
	var claw: Node3D = await _claw_at_first_swipe_strike()
	if claw == null:
		_done()
		return

	var tell_started: Array = []
	var struck: Array = []
	var parries: Array = []
	claw.connect(&"swipe_tell_started", func(index: int, _duration_s: float) -> void:
		tell_started.append(index))
	claw.connect(&"swipe_struck", func(index: int, _hit: bool) -> void:
		struck.append(index))
	claw.connect(&"parried", func(parrier: Node, _stagger_s: float) -> void:
		parries.append(parrier))

	var health_before: float = _health()
	if not bool(_parry.call(&"press")):
		fail("Parry.press() was refused while the Claw's first swipe was striking")
	await _ticks(2)

	if not bool(claw.call(&"is_staggered")):
		fail("Claw was not staggered by the parry of its first swipe")
	if parries.size() != 1 or parries[0] != _player:
		fail("expected exactly one parry, by the player, got %s" % [parries])
	if _health() != health_before:
		fail("the parried swipe still hurt the player (%s -> %s)" % [health_before, _health()])
	if int(claw.call(&"get_current_swipe_index")) != 0:
		fail("parried Claw still shows swipe %d" % int(claw.call(&"get_current_swipe_index")))

	# Watch the whole stagger: no second tell and no second strike may start.
	var strikes_before: int = struck.size()
	var tells_before: int = tell_started.size()
	var frames := 0
	var stagger_ended := false
	while frames < 1200:
		await _ticks(1)
		frames += 1
		if not bool(claw.call(&"is_staggered")):
			# The frame the stagger ends, the Claw may start a fresh combo: that is not "during".
			stagger_ended = true
			break
		if tell_started.size() != tells_before or struck.size() != strikes_before:
			fail("Claw swung again during its stagger: tells %s, strikes %s" % [tell_started, struck])
			break
	if not stagger_ended and frames >= 1200:
		fail("Claw stayed staggered for more than 1200 frames")
	_done()


func test_successful_parry_hit_stop_is_0_15_s_as_tuned_and_as_felt() -> void:
	if not await _setup():
		return
	if not is_equal_approx(Tune.data.parry_hitstop_s, 0.15):
		fail("Tune.data.parry_hitstop_s is %s, the decided value is 0.15" % Tune.data.parry_hitstop_s)
	var expected_s: float = Tune.data.parry_hitstop_s \
			* clampf(Tune.data.impact_feel_intensity, 0.0, 1.5)

	# Clock stamped when the parry signal fires, which is after the hit-stop has started.
	var parry_at_usec: Array[int] = [0]
	var slow_scale: Array[float] = [1.0]
	_parry.connect(&"parry_succeeded", func(_attacker: Node) -> void:
		parry_at_usec[0] = Time.get_ticks_usec()
		slow_scale[0] = Engine.time_scale)

	var claw: Node3D = await _claw_at_first_swipe_strike()
	if claw == null:
		_done()
		return
	# #2046: parrying a swipe as it lands is now a perfect parry (0.22 s). This test is about the
	# normal one, so no press counts as perfect while it runs.
	var perfect_window_s: float = Tune.data.parry_perfect_window_s
	Tune.data.parry_perfect_window_s = -1.0
	if not bool(_parry.call(&"press")):
		fail("Parry.press() was refused while the Claw's first swipe was striking")
	for i: int in 30:
		await _ticks(1)
		if parry_at_usec[0] != 0:
			break
	Tune.data.parry_perfect_window_s = perfect_window_s
	if parry_at_usec[0] == 0:
		fail("the parry never succeeded, so there is no hit-stop to measure")
		_done()
		return

	if not is_equal_approx(slow_scale[0], Tune.data.parry_hitstop_time_scale):
		fail("parry hit-stop time scale %s, tuned %s" % [slow_scale[0], Tune.data.parry_hitstop_time_scale])
	var tree := Engine.get_main_loop() as SceneTree
	while Engine.time_scale < 0.999:
		await tree.process_frame
		if (Time.get_ticks_usec() - parry_at_usec[0]) / 1000000.0 > WAIT_LIMIT_S:
			break
	var freeze_s: float = (Time.get_ticks_usec() - parry_at_usec[0]) / 1000000.0
	if Engine.time_scale < 0.999:
		fail("time scale never came back after the parry")
	elif absf(freeze_s - expected_s) > FREEZE_TOLERANCE_S:
		fail("parry froze the game for %.3f s real time, tuned %.3f s" % [freeze_s, expected_s])
	_done()


func test_mode_switch_mid_rifle_rage_burst_cancels_the_rest_and_spends_the_shot() -> void:
	if not await _setup():
		return
	_gun.call(&"set_mode", &"rifle")
	await _activate_rage()
	if not bool(_gun.call(&"is_rage_shot_ready")):
		fail("Rage did not load the rifle shot")
		_done()
		return
	if not is_equal_approx(Engine.time_scale, 1.0):
		fail("time scale %s before firing; the burst timing needs 1.0" % Engine.time_scale)

	_shot_count = 0
	Input.action_press(&"fire")
	await _ticks(1)
	Input.action_release(&"fire")
	# Measure the 0.1 s in simulated time (one physics tick each at time scale 1.0).
	var elapsed_s := 0.0
	while elapsed_s < RIFLE_SWITCH_S - TICK_S * 0.5:
		await _ticks(1)
		elapsed_s += TICK_S
	var fired_at_switch: int = _shot_count
	_gun.call(&"switch_mode", &"pistol")
	await _ticks(30)

	if fired_at_switch < 2:
		fail("the burst had only fired %d round(s) by the switch; the test needs it running" % fired_at_switch)
	if fired_at_switch >= Tune.data.rage_rifle_burst_rounds:
		fail("the whole burst fired before the 0.1 s switch (%d rounds)" % fired_at_switch)
	if _shot_count != fired_at_switch:
		fail("rounds still fired after the mode switch: %d at switch, %d later" % [fired_at_switch, _shot_count])
	if bool(_gun.call(&"is_rage_burst_active")):
		fail("the Rage burst is still active after the mode switch")
	if bool(_gun.call(&"is_rage_shot_ready")):
		fail("the Rage shot is still waiting after the mode switch; it should be spent")
	_done()


## A Claw in front of the player, facing it, stepped until its first swipe is striking.
## Returns null (after a fail) if the Claw never reaches that state.
func _claw_at_first_swipe_strike() -> Node3D:
	var pool := AttackTokenPoolScript.new()
	pool.allow_when_no_camera = true
	_world.add_child(pool)
	# Inside the swipe's 2.7 m reach, and in view: the camera looks down 15 deg so the feet
	# (37.7 deg below level at 2.2 m) sit inside the 34 deg half-FOV the token pool checks.
	_player.call(&"look", Vector2(0.0, -15.0))
	var claw: Node3D = CLAW.instantiate()
	claw.position = Vector3(0.0, 0.0, -2.2)
	claw.rotation.y = PI
	_world.add_child(claw)
	claw.call(&"set_attack_token_pool", pool)
	claw.call(&"set_target", _player)
	await _ticks(2)
	for i: int in 240:
		if int(claw.call(&"get_state")) == ClawScript.State.SWIPE_1_ACTIVE:
			return claw
		await _ticks(1)
	fail("the Claw never reached its first swipe strike")
	return null


func _activate_rage() -> void:
	Events.hit_landed.emit(_player, Vector3.ZERO, Vector3.UP, 1000.0, true, false)
	await _tap(&"rage")


func _on_weapon_fired(_mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	_shot_count += 1


func _setup() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.add_child(_make_box(Vector3(200.0, 1.0, 200.0), Vector3(0.0, -0.5, 0.0)))
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_parry = _player.get_node_or_null(^"Abilities/Parry")
	_gun = _player.get_node_or_null(^"Camera/MultiF")
	_rage = _player.get_node_or_null(^"Rage")
	if _parry == null or _gun == null or _rage == null:
		fail("Player scene is missing Abilities/Parry, Camera/MultiF or Rage")
		_done()
		return false
	await _ticks(4)
	Events.weapon_fired.connect(_on_weapon_fired)
	return true


func _done() -> void:
	Input.action_release(&"fire")
	Input.action_release(&"rage")
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if _world != null:
		_world.free()
		_world = null


func _make_box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body


func _health() -> float:
	return _player.get_node(^"Health").health


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)
