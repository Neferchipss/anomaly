extends RefCounted

const SettingsScript := preload("res://ui/options/settings.gd")
const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")
const TEST_PATH := "user://settings_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_save_load_round_trip() -> void:
	var tune: Array = _snapshot()
	var a: SettingsScript = _fresh()
	var heard: Array[StringName] = []
	a.settings_changed.connect(func(key: StringName) -> void: heard.append(key))
	var wanted: Dictionary = {
		&"mouse_sensitivity": 0.3, &"invert_y": true, &"stick_look_speed": 240.0,
		&"response_curve": "exponential", &"deadzone_inner": 0.2, &"deadzone_outer": 0.1,
		&"aim_assist": 75, &"vibration": false, &"gore": false, &"damage_numbers": false,
		&"damage_number_size": "l", &"fov": 80.0,
	}
	for key: StringName in wanted:
		a.set_value(key, wanted[key])
	a.rebind(&"jump", SettingsScript.decode_event("key:%d" % KEY_J))
	if heard.size() != wanted.size() + 1 or heard.back() != &"bindings":
		fail("settings_changed not emitted per change: %s" % str(heard))
	InputMap.load_from_project_settings()
	_restore(tune)

	var b := SettingsScript.new(TEST_PATH)
	b.load_and_apply()
	for key: StringName in wanted:
		var got: Variant = b.get_value(key)
		var same: bool = is_equal_approx(got, wanted[key]) if got is float else got == wanted[key]
		if not same:
			fail("%s: expected %s, got %s" % [key, wanted[key], got])
	if not is_equal_approx(Tune.data.player_fov_deg, 80.0):
		fail("loading must apply FOV to Tune")
	if _codes(&"jump", &"kbm") != ["key:%d" % KEY_J]:
		fail("rebind not restored on load: %s" % str(_codes(&"jump", &"kbm")))
	if _codes(&"jump", &"pad") != ["joy:0"]:
		fail("keyboard rebind must leave the gamepad binding alone")
	_cleanup(tune)


func test_rebinding_conflict_detection_and_swap() -> void:
	var tune: Array = _snapshot()
	var s: SettingsScript = _fresh()
	var q: InputEvent = SettingsScript.decode_event("key:%d" % KEY_Q)
	if s.find_conflicts(&"jump", q) != [&"rage"]:
		fail("Q on jump should clash with rage, got %s" % str(s.find_conflicts(&"jump", q)))
	if not s.find_conflicts(&"rage", q).is_empty():
		fail("an action's own binding is not a conflict")
	s.rebind(&"jump", q)
	if _codes(&"jump", &"kbm") != ["key:%d" % KEY_Q] or _codes(&"rage", &"kbm") != ["key:%d" % KEY_SPACE]:
		fail("swap failed: jump=%s rage=%s" % [_codes(&"jump", &"kbm"), _codes(&"rage", &"kbm")])
	# No default binding clashes with another, on either device.
	s.reset_bindings()
	for action: StringName in SettingsScript.ACTIONS:
		for device: StringName in [&"kbm", &"pad"]:
			for ev: InputEvent in SettingsScript.get_events(action, device):
				if not s.find_conflicts(action, ev).is_empty():
					fail("default conflict on %s %s" % [action, device])
	_cleanup(tune)


func test_reset_to_defaults() -> void:
	var tune: Array = _snapshot()
	var s: SettingsScript = _fresh()
	s.rebind(&"fire", SettingsScript.decode_event("key:%d" % KEY_F))
	s.rebind(&"rage", SettingsScript.decode_event("joy:4"))
	s.set_value(&"aim_assist", 10)
	s.set_value(&"mouse_sensitivity", 0.9)
	s.reset_bindings()
	if _codes(&"fire", &"kbm") != ["mouse:1"] or _codes(&"rage", &"pad") != ["joy:7", "joy:8"]:
		fail("reset_bindings did not restore defaults")
	s.reset_section("controls")
	if s.get_value(&"aim_assist") != 50:
		fail("aim assist default should be 50, got %s" % s.get_value(&"aim_assist"))
	if not is_equal_approx(Tune.data.player_mouse_sensitivity_deg, tune[0]):
		fail("reset must restore default sensitivity")
	var reloaded := SettingsScript.new(TEST_PATH)
	reloaded.load_and_apply()
	if _codes(&"fire", &"kbm") != ["mouse:1"] or reloaded.get_value(&"aim_assist") != 50:
		fail("reset was not saved")
	_cleanup(tune)


func test_save_keeps_other_content_in_the_file() -> void:
	var tune: Array = _snapshot()
	var s: SettingsScript = _fresh()
	var other := ConfigFile.new()
	other.set_value("controls", "aim_assist", true)
	other.set_value("audio", "master", 0.8)
	other.save(TEST_PATH)
	s.load_and_apply()
	if s.get_value(&"aim_assist") != 50:
		fail("foreign sections must not be read as our settings")
	s.set_value(&"aim_assist", 20)
	s.reset_section("controls")
	var after := ConfigFile.new()
	after.load(TEST_PATH)
	if after.get_value("controls", "aim_assist", null) != true or after.get_value("audio", "master", null) != 0.8:
		fail("save must keep sections it does not own")
	_cleanup(tune)


func test_menu_rebind_prompt_and_pause_integration() -> void:
	var tune: Array = _snapshot()
	var tree := Engine.get_main_loop() as SceneTree
	var pause: Node = PAUSE_MENU.instantiate()
	tree.root.add_child(pause)
	await tree.process_frame
	SettingsScript.shared().reset_bindings()
	var options: Node = pause.get_node("%OptionsMenu")
	pause.pause()
	(pause.get_node("%OptionsButton") as Button).pressed.emit()
	await tree.process_frame
	if not options.is_open() or (pause.get_node("%Root") as Control).visible:
		fail("Options button must open options and hide the pause card")

	options.show_tab(1)
	options.start_rebind(&"jump", &"kbm")
	await _press_key(KEY_Q)
	if _codes(&"jump", &"kbm") != ["key:%d" % KEY_SPACE]:
		fail("a conflicting key must warn before binding")
	options.confirm_swap()
	if _codes(&"jump", &"kbm") != ["key:%d" % KEY_Q]:
		fail("swap from the menu did not bind")

	options.start_rebind(&"jump", &"kbm")
	await _press_key(KEY_ESCAPE)
	if options.is_listening() or not options.is_open() or not tree.paused:
		fail("Escape in the prompt must only cancel the prompt")
	await _press_key(KEY_ESCAPE)
	if options.is_open() or not tree.paused or not (pause.get_node("%Root") as Control).visible:
		fail("Escape in options must go back to the pause menu, still paused")

	tree.root.remove_child(pause)
	pause.free()
	SettingsScript.shared().reset_bindings()
	_cleanup(tune)


func _press_key(code: Key) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await tree.process_frame


func _codes(action: StringName, device: StringName) -> Array:
	var out: Array = []
	for ev: InputEvent in SettingsScript.get_events(action, device):
		out.append(SettingsScript.encode_event(ev))
	return out


func _fresh() -> SettingsScript:
	DirAccess.remove_absolute(TEST_PATH)
	InputMap.load_from_project_settings()
	return SettingsScript.new(TEST_PATH)


func _snapshot() -> Array:
	return [Tune.data.player_mouse_sensitivity_deg, Tune.data.player_stick_look_speed_deg, Tune.data.player_fov_deg]


func _restore(tune: Array) -> void:
	Tune.data.player_mouse_sensitivity_deg = tune[0]
	Tune.data.player_stick_look_speed_deg = tune[1]
	Tune.data.player_fov_deg = tune[2]


func _cleanup(tune: Array) -> void:
	_restore(tune)
	InputMap.load_from_project_settings()
	DirAccess.remove_absolute(TEST_PATH)
