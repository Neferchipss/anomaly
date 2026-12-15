extends RefCounted
## Options: gamepad rebinding through the menu's capture path (#1191).
## Capture, conflict swap, save + reload, Reset, and trigger axes. Leaves the InputMap as defaults.

const SettingsScript := preload("res://ui/options/settings.gd")
const OPTIONS := preload("res://ui/options/options_menu.tscn")
const TEST_PATH := "user://settings_gamepad_rebind_test.cfg"
const BINDINGS := 1
const GAMEPLAY := 2

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_capture_replaces_the_pad_binding_and_keeps_the_keyboard_one() -> void:
	var menu: OptionsMenu = await _open_menu()
	var kbm_before: Array = _codes(&"reload", &"kbm")
	menu.start_rebind(&"reload", SettingsScript.PAD)
	menu._capture(_button(JOY_BUTTON_PADDLE1))
	if _codes(&"reload", &"pad") != ["joy:%d" % JOY_BUTTON_PADDLE1]:
		fail("pad binding not replaced: %s" % str(_codes(&"reload", &"pad")))
	if _codes(&"reload", &"kbm") != kbm_before:
		fail("keyboard binding changed: %s" % str(_codes(&"reload", &"kbm")))
	if menu.is_listening():
		fail("the prompt must close after a free button is captured")
	_close_menu(menu)


func test_capture_of_a_used_button_asks_then_swaps() -> void:
	var menu: OptionsMenu = await _open_menu()
	# jump = A, reload = X by default. Give jump the X button.
	menu.start_rebind(&"jump", SettingsScript.PAD)
	menu._capture(_button(JOY_BUTTON_X))
	if _codes(&"jump", &"pad") != ["joy:%d" % JOY_BUTTON_A]:
		fail("a clash must warn before binding, jump is %s" % str(_codes(&"jump", &"pad")))
	if not menu.is_listening() and menu._pending_event == null:
		fail("the conflict prompt should stay open")
	menu.confirm_swap()
	if _codes(&"jump", &"pad") != ["joy:%d" % JOY_BUTTON_X]:
		fail("jump did not get X: %s" % str(_codes(&"jump", &"pad")))
	if _codes(&"reload", &"pad") != ["joy:%d" % JOY_BUTTON_A]:
		fail("reload should take jump's old A: %s" % str(_codes(&"reload", &"pad")))
	_close_menu(menu)


func test_cancelling_a_conflict_changes_nothing() -> void:
	var menu: OptionsMenu = await _open_menu()
	menu.start_rebind(&"jump", SettingsScript.PAD)
	menu._capture(_button(JOY_BUTTON_X))
	menu.cancel_rebind()
	if _codes(&"jump", &"pad") != ["joy:%d" % JOY_BUTTON_A] or _codes(&"reload", &"pad") != ["joy:%d" % JOY_BUTTON_X]:
		fail("cancel must leave both bindings alone")
	_close_menu(menu)


func test_pad_binding_survives_save_and_reload() -> void:
	var menu: OptionsMenu = await _open_menu()
	menu.start_rebind(&"dash", SettingsScript.PAD)
	menu._capture(_button(JOY_BUTTON_PADDLE2))
	menu.start_rebind(&"fire", SettingsScript.PAD)
	menu._capture(_axis(JOY_AXIS_TRIGGER_LEFT, 1.0))  # clashes with satchel
	menu.confirm_swap()
	InputMap.load_from_project_settings()
	if _codes(&"dash", &"pad") != ["joy:%d" % JOY_BUTTON_B]:
		fail("test setup: InputMap was not reset")
	var reloaded := SettingsScript.new(TEST_PATH)
	reloaded.load_and_apply()
	if _codes(&"dash", &"pad") != ["joy:%d" % JOY_BUTTON_PADDLE2]:
		fail("button binding lost on reload: %s" % str(_codes(&"dash", &"pad")))
	if _codes(&"fire", &"pad") != ["axis:%d:1" % JOY_AXIS_TRIGGER_LEFT]:
		fail("axis binding lost on reload: %s" % str(_codes(&"fire", &"pad")))
	if _codes(&"satchel", &"pad") != ["axis:%d:1" % JOY_AXIS_TRIGGER_RIGHT]:
		fail("swapped satchel lost on reload: %s" % str(_codes(&"satchel", &"pad")))
	_close_menu(menu)


func test_reset_puts_the_default_pad_bindings_back() -> void:
	var menu: OptionsMenu = await _open_menu()
	menu.start_rebind(&"dash", SettingsScript.PAD)
	menu._capture(_button(JOY_BUTTON_PADDLE2))
	menu.show_tab(BINDINGS)
	var button: Button = menu._reset_buttons[BINDINGS]
	button.pressed.emit()
	button.pressed.emit()
	for action: StringName in SettingsScript.ACTIONS:
		var want: Array = []
		for ev: InputEvent in SettingsScript.default_events(action, SettingsScript.PAD):
			want.append(SettingsScript.encode_event(ev))
		if _codes(action, &"pad") != want:
			fail("%s pad not back to default: %s" % [action, str(_codes(action, &"pad"))])
	var reloaded := SettingsScript.new(TEST_PATH)
	reloaded.load_and_apply()
	if _codes(&"dash", &"pad") != ["joy:%d" % JOY_BUTTON_B]:
		fail("the reset was not saved")
	_close_menu(menu)


## #1701: L3 + R3 is one Rage binding. Taking either stick gives Rage the old binding, not a lone stick.
func test_taking_a_stick_click_moves_rage_off_both_sticks() -> void:
	for stick: JoyButton in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]:
		var menu: OptionsMenu = await _open_menu()
		var rage_default: Array = _codes(&"rage", &"pad")
		var parry_old: Array = _codes(&"parry", &"pad")
		if parry_old != ["joy:%d" % JOY_BUTTON_RIGHT_SHOULDER]:
			fail("default parry pad should be RB: %s" % str(parry_old))
		menu.settings.rebind(&"parry", _button(stick))
		if _codes(&"parry", &"pad") != ["joy:%d" % stick]:
			fail("parry not on stick %d: %s" % [stick, str(_codes(&"parry", &"pad"))])
		var rage_now: Array = _codes(&"rage", &"pad")
		if rage_now != parry_old:
			fail("stick %d: rage must take parry's old binding %s, got %s" % [stick, str(parry_old), str(rage_now)])
		for code: String in rage_now:
			if code == "joy:%d" % JOY_BUTTON_LEFT_STICK or code == "joy:%d" % JOY_BUTTON_RIGHT_STICK:
				fail("stick %d: rage kept a lone stick click %s" % [stick, code])
		menu.settings.reset_bindings()
		if _codes(&"rage", &"pad") != rage_default:
			fail("RESET must put L3 + R3 back on rage: %s" % str(_codes(&"rage", &"pad")))
		_close_menu(menu)


func test_a_trigger_axis_can_be_captured_and_a_small_push_is_ignored() -> void:
	var menu: OptionsMenu = await _open_menu()
	menu.start_rebind(&"parry", SettingsScript.PAD)
	menu._capture(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.3))
	if not menu.is_listening() or _codes(&"parry", &"pad") != ["joy:%d" % JOY_BUTTON_RIGHT_SHOULDER]:
		fail("a push under 0.6 must not bind")
	menu._capture(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.9))  # clashes with fire
	menu.confirm_swap()
	if _codes(&"parry", &"pad") != ["axis:%d:1" % JOY_AXIS_TRIGGER_RIGHT]:
		fail("trigger not captured: %s" % str(_codes(&"parry", &"pad")))
	if _codes(&"fire", &"pad") != ["joy:%d" % JOY_BUTTON_RIGHT_SHOULDER]:
		fail("fire should take parry's old button: %s" % str(_codes(&"fire", &"pad")))
	_close_menu(menu)


func test_a_keyboard_press_is_not_taken_while_listening_for_the_pad() -> void:
	var menu: OptionsMenu = await _open_menu()
	var before: Array = _codes(&"jump", &"pad")
	menu.start_rebind(&"jump", SettingsScript.PAD)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	key.keycode = KEY_J
	key.pressed = true
	menu._capture(key)
	if _codes(&"jump", &"pad") != before or _codes(&"jump", &"kbm") != ["key:%d" % KEY_SPACE]:
		fail("a key must not bind in the gamepad column")
	_close_menu(menu)


## #1824: a pad player must be able to leave a keyboard / mouse prompt without binding anything.
func test_b_closes_a_keyboard_capture_and_keeps_the_binding() -> void:
	var menu: OptionsMenu = await _open_menu()
	var before: Array = _codes(&"jump", &"kbm")
	InputGlyphs.joy_name_override = "Xbox Controller"
	menu.start_rebind(&"jump", SettingsScript.KBM)
	if not menu._prompt_body.text.ends_with("ESC OR B TO CANCEL"):
		fail("the prompt must name B: %s" % menu._prompt_body.text)
	menu._capture(_button(JOY_BUTTON_B))
	if menu.is_listening() or menu._prompt.visible:
		fail("B must close the keyboard prompt")
	if _codes(&"jump", &"kbm") != before:
		fail("B must leave the binding alone: %s" % str(_codes(&"jump", &"kbm")))
	InputGlyphs.joy_name_override = "PS5 Controller"
	menu.start_rebind(&"jump", SettingsScript.KBM)
	if not menu._prompt_body.text.ends_with("ESC OR ○ TO CANCEL"):
		fail("a PlayStation pad reads its own name: %s" % menu._prompt_body.text)
	InputGlyphs.joy_name_override = ""
	_close_menu(menu)


func test_one_stick_push_steps_a_slider_once() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var menu: OptionsMenu = await _open_menu()
	menu.show_tab(GAMEPLAY)
	var slider := menu._controls.get(&"impact_feel") as HSlider
	if slider == null:
		fail("no Camera shake and hit-stop slider on the Gameplay tab")
		_close_menu(menu)
		return
	slider.grab_focus()
	await tree.process_frame
	var start: float = slider.value
	# One push to the left, one frame per motion event.
	for value: float in [-0.3, -0.6, -0.8, -1.0, -1.0]:
		Input.parse_input_event(_axis(JOY_AXIS_LEFT_X, value))
		await tree.process_frame
	if not is_equal_approx(slider.value, start - slider.step):
		fail("one stick push should step once (%s to %s), got %s" % [start, start - slider.step, slider.value])
	if tree.root.gui_get_focus_owner() != slider:
		fail("the stick push moved focus off the slider")
	Input.parse_input_event(_axis(JOY_AXIS_LEFT_X, 0.0))
	await tree.process_frame
	# The next push sends its motion events all in one frame.
	for value: float in [-0.4, -0.7, -1.0]:
		Input.parse_input_event(_axis(JOY_AXIS_LEFT_X, value))
	await tree.process_frame
	if not is_equal_approx(slider.value, start - 2.0 * slider.step):
		fail("a second push should step once more (to %s), got %s" % [start - 2.0 * slider.step, slider.value])
	Input.parse_input_event(_axis(JOY_AXIS_LEFT_X, 0.0))
	await tree.process_frame
	_close_menu(menu)


func test_a_dpad_press_still_steps_a_slider_once() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var menu: OptionsMenu = await _open_menu()
	menu.show_tab(GAMEPLAY)
	var slider := menu._controls.get(&"impact_feel") as HSlider
	if slider == null:
		fail("no Camera shake and hit-stop slider on the Gameplay tab")
		_close_menu(menu)
		return
	slider.grab_focus()
	await tree.process_frame
	var start: float = slider.value
	for pressed: bool in [true, false]:
		var ev := _button(JOY_BUTTON_DPAD_LEFT)
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await tree.process_frame
	if not is_equal_approx(slider.value, start - slider.step):
		fail("a d-pad press should step once (to %s), got %s" % [start - slider.step, slider.value])
	_close_menu(menu)


func _button(index: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = index
	ev.pressed = true
	return ev


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev


func _codes(action: StringName, device: StringName) -> Array:
	var out: Array = []
	for ev: InputEvent in SettingsScript.get_events(action, device):
		out.append(SettingsScript.encode_event(ev))
	return out


func _open_menu() -> OptionsMenu:
	var tree := Engine.get_main_loop() as SceneTree
	DirAccess.remove_absolute(TEST_PATH)
	InputMap.load_from_project_settings()
	var menu: OptionsMenu = OPTIONS.instantiate()
	menu.settings = SettingsScript.new(TEST_PATH)
	tree.root.add_child(menu)
	await tree.process_frame
	menu.open(BINDINGS)
	return menu


func _close_menu(menu: OptionsMenu) -> void:
	menu.get_parent().remove_child(menu)
	menu.free()
	InputMap.load_from_project_settings()
	DirAccess.remove_absolute(TEST_PATH)
