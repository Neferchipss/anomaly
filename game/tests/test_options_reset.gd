extends RefCounted
## Options: the RESET TAB row at the bottom of each tab and its two-step confirm (#690).

const SettingsScript := preload("res://ui/options/settings.gd")
const OPTIONS := preload("res://ui/options/options_menu.tscn")
const TEST_PATH := "user://settings_reset_test.cfg"
const CONTROLS := 0
const BINDINGS := 1
const AUDIO := 4

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_reset_restores_only_the_open_tab() -> void:
	var tune: Array = _snapshot()
	var menu: OptionsMenu = await _open_menu()
	var s: SettingsScript = menu.settings
	var sensitivity: float = s.get_value(&"mouse_sensitivity")
	s.set_value(&"mouse_sensitivity", 0.9)
	s.set_value(&"deadzone_inner", 0.4)
	s.set_value(&"aim_assist", 5)
	s.set_value(&"music_volume", 30)

	menu.show_tab(CONTROLS)
	_press(menu, CONTROLS)
	_press(menu, CONTROLS)

	if not is_equal_approx(s.get_value(&"mouse_sensitivity"), sensitivity):
		fail("sensitivity not restored: %s" % s.get_value(&"mouse_sensitivity"))
	if not is_equal_approx(s.get_value(&"deadzone_inner"), 0.15):
		fail("inner deadzone not restored: %s" % s.get_value(&"deadzone_inner"))
	if s.get_value(&"aim_assist") != 50:
		fail("aim assist not restored: %s" % s.get_value(&"aim_assist"))
	if s.get_value(&"music_volume") != 30:
		fail("resetting Controls must keep Audio, music is %s" % s.get_value(&"music_volume"))
	var reloaded := SettingsScript.new(TEST_PATH)
	reloaded.load_and_apply()
	if reloaded.get_value(&"aim_assist") != 50 or reloaded.get_value(&"music_volume") != 30:
		fail("the reset was not saved as shown")
	reloaded.reset_section("audio")
	_close_menu(menu, tune)


func test_reset_needs_a_second_press_within_three_seconds() -> void:
	var tune: Array = _snapshot()
	var menu: OptionsMenu = await _open_menu()
	var s: SettingsScript = menu.settings
	var button: Button = menu._reset_buttons[CONTROLS]
	s.set_value(&"aim_assist", 5)
	menu.show_tab(CONTROLS)
	if button.text != "RESET TAB" or _is_crimson(button):
		fail("idle row should read RESET TAB in the normal colour")

	_press(menu, CONTROLS)
	if s.get_value(&"aim_assist") != 5:
		fail("a single press must not reset")
	if not _is_crimson(button):
		fail("the armed label must turn crimson")

	menu._process(4.0)
	if _is_crimson(button):
		fail("the row must disarm after the window")
	_press(menu, CONTROLS)
	if s.get_value(&"aim_assist") != 5:
		fail("a second press after 4 s must not reset")

	menu._process(2.9)
	_press(menu, CONTROLS)
	if s.get_value(&"aim_assist") != 50:
		fail("a second press within 3 s must reset")
	if _is_crimson(button):
		fail("applying the reset must disarm the row")
	_close_menu(menu, tune)


func test_leaving_the_tab_or_the_menu_disarms() -> void:
	var tune: Array = _snapshot()
	var menu: OptionsMenu = await _open_menu()
	var s: SettingsScript = menu.settings
	s.set_value(&"aim_assist", 5)

	menu.show_tab(CONTROLS)
	_press(menu, CONTROLS)
	menu.show_tab(AUDIO)
	menu.show_tab(CONTROLS)
	_press(menu, CONTROLS)
	if s.get_value(&"aim_assist") != 5:
		fail("switching tabs must disarm")

	menu.close()
	menu.open(CONTROLS)
	_press(menu, CONTROLS)
	if s.get_value(&"aim_assist") != 5:
		fail("closing the menu must disarm")
	_close_menu(menu, tune)


func test_bindings_reset_restores_the_default_input_map() -> void:
	var tune: Array = _snapshot()
	var menu: OptionsMenu = await _open_menu()
	var s: SettingsScript = menu.settings
	s.rebind(&"fire", SettingsScript.decode_event("key:%d" % KEY_F))
	s.rebind(&"rage", SettingsScript.decode_event("joy:4"))
	s.set_value(&"aim_assist", 5)

	menu.show_tab(BINDINGS)
	_press(menu, BINDINGS)
	_press(menu, BINDINGS)

	for action: StringName in SettingsScript.ACTIONS:
		var wanted: Array = []
		for ev: InputEvent in ProjectSettings.get_setting("input/%s" % action, {}).get("events", []):
			wanted.append(SettingsScript.encode_event(ev))
		var got: Array = []
		for ev: InputEvent in InputMap.action_get_events(action):
			got.append(SettingsScript.encode_event(ev))
		wanted.sort()
		got.sort()
		if got != wanted:
			fail("%s: InputMap has %s, default is %s" % [action, got, wanted])
	if s.get_value(&"aim_assist") != 5:
		fail("resetting Bindings must keep the Controls values")
	_close_menu(menu, tune)


func test_controller_reaches_and_presses_the_row_on_every_tab() -> void:
	var tune: Array = _snapshot()
	var menu: OptionsMenu = await _open_menu()
	var tree := Engine.get_main_loop() as SceneTree
	for tab: int in range(OptionsMenu.TABS.size()):
		menu.show_tab(tab)
		await tree.process_frame
		var button: Button = menu._reset_buttons[tab]
		var reached: bool = false
		for _step: int in range(60):
			_send_action(&"ui_down")
			await tree.process_frame
			if menu.get_viewport().gui_get_focus_owner() == button:
				reached = true
				break
		if not reached:
			fail("d-pad down never reaches RESET TAB on %s" % OptionsMenu.TABS[tab])
			continue
		for pressed: bool in [true, false]:
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_A
			pad.pressed = pressed
			tree.root.push_input(pad)
		if not _is_crimson(button):
			fail("pad A did not arm the row on %s" % OptionsMenu.TABS[tab])
	_close_menu(menu, tune)


func _send_action(action: StringName) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for pressed: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		tree.root.push_input(ev)


func _press(menu: OptionsMenu, tab: int) -> void:
	(menu._reset_buttons[tab] as Button).pressed.emit()


func _is_crimson(button: Button) -> bool:
	return button.get_theme_color(&"font_color").is_equal_approx(OptionsMenu.CRIMSON_HI)


func _open_menu() -> OptionsMenu:
	var tree := Engine.get_main_loop() as SceneTree
	DirAccess.remove_absolute(TEST_PATH)
	InputMap.load_from_project_settings()
	var menu: OptionsMenu = OPTIONS.instantiate()
	menu.settings = SettingsScript.new(TEST_PATH)
	tree.root.add_child(menu)
	await tree.process_frame
	menu.open()
	return menu


func _snapshot() -> Array:
	return [Tune.data.player_mouse_sensitivity_deg, Tune.data.player_stick_look_speed_deg, Tune.data.player_fov_deg]


func _close_menu(menu: OptionsMenu, tune: Array) -> void:
	menu.get_parent().remove_child(menu)
	menu.free()
	Tune.data.player_mouse_sensitivity_deg = tune[0]
	Tune.data.player_stick_look_speed_deg = tune[1]
	Tune.data.player_fov_deg = tune[2]
	InputMap.load_from_project_settings()
	DirAccess.remove_absolute(TEST_PATH)
