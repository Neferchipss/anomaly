extends RefCounted
## #612: the "Camera shake and hit-stop" slider drives `Tune.data.impact_feel_intensity`.

const SettingsScript := preload("res://ui/options/settings.gd")
const OPTIONS_MENU := preload("res://ui/options/options_menu.tscn")
const CameraFeelScene := preload("res://vfx/impact_feel/camera_feel.tscn")
const TEST_PATH := "user://settings_feel_test.cfg"
const KEY := &"impact_feel"
const GAMEPLAY_TAB := 2

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_value_drives_tune_and_is_saved() -> void:
	var original: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 1.0
	var a := _fresh()
	a.load_and_apply()
	if a.get_value(KEY) != 100 or not is_equal_approx(Tune.data.impact_feel_intensity, 1.0):
		fail("default should be 100 with Tune at 1.0, got %s / %s" % [
			a.get_value(KEY), Tune.data.impact_feel_intensity])
	a.set_value(KEY, 0)
	if Tune.data.impact_feel_intensity != 0.0:
		fail("0 should set Tune to 0.0, got %s" % Tune.data.impact_feel_intensity)
	a.set_value(KEY, 50)
	if not is_equal_approx(Tune.data.impact_feel_intensity, 0.5):
		fail("50 should set Tune to 0.5, got %s" % Tune.data.impact_feel_intensity)
	a.set_value(KEY, 180)
	if a.get_value(KEY) != 100 or not is_equal_approx(Tune.data.impact_feel_intensity, 1.0):
		fail("the menu must never go above 100%%, got %s" % a.get_value(KEY))

	a.set_value(KEY, 35)
	Tune.data.impact_feel_intensity = 1.0  # a new game start
	var b := SettingsScript.new(TEST_PATH)
	b.load_and_apply()
	if b.get_value(KEY) != 35 or not is_equal_approx(Tune.data.impact_feel_intensity, 0.35):
		fail("saved 35 not applied on load: %s / %s" % [b.get_value(KEY), Tune.data.impact_feel_intensity])

	var heard: Array[StringName] = []
	b.settings_changed.connect(func(key: StringName) -> void: heard.append(key))
	b.reset_section("gameplay")
	if not heard.has(KEY):
		fail("reset must announce the setting")
	# `b` was made with Tune at 1.0, so that is what reset returns to.
	if b.get_value(KEY) != 100 or not is_equal_approx(Tune.data.impact_feel_intensity, 1.0):
		fail("reset should restore 100, got %s / %s" % [b.get_value(KEY), Tune.data.impact_feel_intensity])
	_cleanup(original)


func test_controller_reaches_and_moves_the_slider() -> void:
	var original: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 1.0
	var tree := Engine.get_main_loop() as SceneTree
	var menu: Node = OPTIONS_MENU.instantiate()
	menu.settings = _fresh()
	tree.root.add_child(menu)
	menu.open(GAMEPLAY_TAB)
	await tree.process_frame

	var slider: HSlider = null
	var shown: String = ""
	for _i: int in range(8):
		await _press_pad(JOY_BUTTON_DPAD_DOWN)
		var focused := tree.root.gui_get_focus_owner() as HSlider
		if focused != null and focused.is_visible_in_tree():
			slider = focused
			break
	if slider == null:
		fail("D-pad down never reached a slider on the Gameplay tab")
	else:
		var row: Node = slider.get_parent()
		if (row.get_child(0) as Label).text != "CAMERA SHAKE AND HIT-STOP":
			fail("wrong row label: %s" % (row.get_child(0) as Label).text)
		await _press_pad(JOY_BUTTON_DPAD_LEFT)
		shown = (row.get_child(2) as Label).text
		if menu.settings.get_value(KEY) != 95 or shown != "95%":
			fail("D-pad left should give 95%%, got %s shown as %s" % [menu.settings.get_value(KEY), shown])
		if not is_equal_approx(Tune.data.impact_feel_intensity, 0.95):
			fail("the change must apply at once, Tune is %s" % Tune.data.impact_feel_intensity)

	tree.root.remove_child(menu)
	menu.free()
	_cleanup(original)


func test_slider_at_zero_stops_shake_and_hit_stop() -> void:
	var original: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 1.0
	var tree := Engine.get_main_loop() as SceneTree
	var s := _fresh()
	var camera := Camera3D.new()
	var feel: CameraFeel = CameraFeelScene.instantiate() as CameraFeel
	camera.add_child(feel)
	tree.root.add_child(camera)
	feel.set_process(false)

	for percent: int in [100, 0]:
		s.set_value(KEY, percent)
		feel.reset_state()
		var stops_before: int = feel.hitstop_trigger_count
		Events.weapon_fired.emit(&"volley", Vector3.ZERO, Vector3.FORWARD)
		Events.explosion.emit(camera.global_position, 5.0, 1000.0, null)
		Events.enemy_killed.emit(null, true)
		var stopped: bool = feel.hitstop_trigger_count > stops_before
		var slowed: bool = Engine.time_scale < 1.0
		feel.step(0.02, 0.0)
		var moved: bool = camera.rotation != Vector3.ZERO or camera.position != Vector3.ZERO
		if percent == 100 and not (stopped and slowed and moved):
			fail("control run at 100%% should shake and stop: stop=%s slow=%s moved=%s" % [stopped, slowed, moved])
		if percent == 0 and (stopped or slowed or moved or feel.trauma != 0.0):
			fail("0%% must give no shake and no hit-stop: stop=%s slow=%s moved=%s trauma=%s" % [
				stopped, slowed, moved, feel.trauma])

	feel.reset_state()
	tree.root.remove_child(camera)
	camera.free()
	Engine.time_scale = 1.0
	_cleanup(original)


func _press_pad(button: JoyButton) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for pressed: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await tree.process_frame


func _fresh() -> SettingsScript:
	DirAccess.remove_absolute(TEST_PATH)
	return SettingsScript.new(TEST_PATH)


func _cleanup(original: float) -> void:
	Tune.data.impact_feel_intensity = original
	DirAccess.remove_absolute(TEST_PATH)
