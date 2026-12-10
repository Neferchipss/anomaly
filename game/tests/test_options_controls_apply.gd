extends RefCounted
## #713: the Controls options reach Tune, mouse pitch and vibration.

const SettingsScript := preload("res://ui/options/settings.gd")
const PlayerScene := preload("res://player/player.tscn")
const TEST_PATH := "user://settings_controls_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_each_key_sets_its_tune_field() -> void:
	var saved: Dictionary = {}
	for f: String in ["look_invert_y", "look_stick_deadzone_inner", "look_stick_deadzone_outer",
			"aim_assist_strength", "vibration_strength", "look_stick_curve"]:
		saved[f] = Tune.data.get(f)
	var s := _fresh()
	s.set_value(&"invert_y", true)
	if not Tune.data.look_invert_y:
		fail("invert_y did not set look_invert_y")
	s.set_value(&"deadzone_inner", 0.3)
	if not is_equal_approx(Tune.data.look_stick_deadzone_inner, 0.3):
		fail("deadzone_inner not applied")
	s.set_value(&"deadzone_outer", 0.2)
	if not is_equal_approx(Tune.data.look_stick_deadzone_outer, 0.2):
		fail("deadzone_outer not applied")
	s.set_value(&"aim_assist", 80)
	if not is_equal_approx(Tune.data.aim_assist_strength, 0.8):
		fail("aim_assist 80 should be 0.8, got %s" % Tune.data.aim_assist_strength)
	s.set_value(&"vibration", false)
	if Tune.data.vibration_strength != 0.0:
		fail("vibration off should be 0")
	s.set_value(&"vibration", true)
	if not is_equal_approx(Tune.data.vibration_strength, 1.0):
		fail("vibration on should be 1.0")
	s.set_value(&"response_curve", "linear")
	if Tune.data.look_stick_curve != 0:
		fail("linear should be curve 0")
	s.set_value(&"response_curve", "exponential")
	if Tune.data.look_stick_curve != 1:
		fail("exponential should be curve 1")
	# applied at launch
	s.set_value(&"invert_y", true)
	Tune.data.look_invert_y = false
	var b := SettingsScript.new(TEST_PATH)
	b.load_and_apply()
	if not Tune.data.look_invert_y:
		fail("invert_y not applied on load")
	b.reset_section("controls")
	if Tune.data.look_invert_y or not is_equal_approx(Tune.data.aim_assist_strength, 0.5):
		fail("reset should restore control defaults")
	for f: String in saved:
		Tune.data.set(f, saved[f])
	DirAccess.remove_absolute(TEST_PATH)


func test_invert_y_flips_mouse_pitch() -> void:
	var player: Player = await _player()
	var cam: Node3D = player.get_node("Camera")
	var saved: bool = Tune.data.look_invert_y
	Tune.data.look_invert_y = false
	cam.rotation.x = 0.0
	player.mouse_look(Vector2(0, -10))
	var normal: float = cam.rotation.x
	cam.rotation.x = 0.0
	Tune.data.look_invert_y = true
	player.mouse_look(Vector2(0, -10))
	var inverted: float = cam.rotation.x
	if normal <= 0.0 or not is_equal_approx(inverted, -normal):
		fail("invert should flip pitch: %s vs %s" % [normal, inverted])
	Tune.data.look_invert_y = saved
	player.get_parent().free()


func test_vibration_off_starts_nothing() -> void:
	var player: Player = await _player()
	var look: Node = player.get_node("Look")
	look.using_gamepad = true
	var vib: Node = look.get_node("Vibration")
	var saved: float = Tune.data.vibration_strength
	var count: Array[int] = [0]
	vib.rumbled.connect(func(_p: StringName) -> void: count[0] += 1)
	Tune.data.vibration_strength = 0.0
	vib.rumble(&"strong")
	if count[0] != 0:
		fail("vibration off must not rumble")
	Tune.data.vibration_strength = 1.0
	vib.rumble(&"strong")
	if count[0] != 1:
		fail("vibration on should rumble")
	Tune.data.vibration_strength = saved
	player.get_parent().free()


func _fresh() -> Settings:
	DirAccess.remove_absolute(TEST_PATH)
	return SettingsScript.new(TEST_PATH)


func _player() -> Player:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var player: Player = PlayerScene.instantiate()
	world.add_child(player)
	tree.root.add_child(world)
	player.set_physics_process(false)
	player.get_node("Look").set_process(false)
	await tree.process_frame
	return player
