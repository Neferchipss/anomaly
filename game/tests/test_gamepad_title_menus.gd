extends RefCounted
## #1087: the title screen, Level select, Ledger page, Credits and Options all work with a
## controller alone. Only joypad button / motion events are sent (no key, mouse or action events),
## and the focused control is checked after every step.

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")
const MainMenuScript := preload("res://ui/menu/main_menu.gd")
const SettingsScript := preload("res://ui/options/settings.gd")
const SAVE := "user://test_gamepad_title_menus.cfg"
const SETTINGS_SAVE := "user://test_gamepad_title_menus_settings.cfg"

var _failed: Array[String] = []
var _tree: SceneTree


func fail(msg: String) -> void:
	_failed.append(msg)


# --- pad helpers -------------------------------------------------------------

func _button(index: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = index
		ev.pressed = pressed
		_tree.root.push_input(ev)


## Flicks the stick once: out past the deadzone, then back to rest (a frame each, through `Input`).
func _stick(axis: JoyAxis, value: float) -> void:
	Input.parse_input_event(_motion(axis, value))
	await _tree.process_frame
	Input.parse_input_event(_motion(axis, 0.0))
	await _tree.process_frame


func _focus_name(menu: Control) -> String:
	var owner_ctrl: Control = menu.get_viewport().gui_get_focus_owner()
	return "<nothing>" if owner_ctrl == null else String(owner_ctrl.name)


## Fails unless `expected` has focus. Returns whether it did.
func _expect_focus(menu: Control, expected: Control, step: String) -> bool:
	var owner_ctrl: Control = menu.get_viewport().gui_get_focus_owner()
	if owner_ctrl != expected:
		fail("%s: focus should be on %s, is on %s" % [step, expected.name, _focus_name(menu)])
		return false
	return true


func _frames(count: int = 2) -> void:
	for i: int in range(count):
		await _tree.process_frame


## Presses d-pad `direction` until `target` has focus (at most `limit` presses).
func _dpad_to(menu: Control, target: Control, direction: JoyButton, limit: int, step: String) -> bool:
	for i: int in range(limit):
		if menu.get_viewport().gui_get_focus_owner() == target:
			return true
		_button(direction)
	if menu.get_viewport().gui_get_focus_owner() == target:
		return true
	fail("%s: d-pad never reached %s (stopped on %s)" % [step, target.name, _focus_name(menu)])
	return false


# --- the walk ----------------------------------------------------------------

func test_pad_only_walk_through_the_title_menus() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	var cfg := ConfigFile.new()
	cfg.set_value("level_1", "completed", true)
	cfg.set_value("level_1", "best_time", 161.4)
	cfg.save(SAVE)
	var saved_settings: Settings = SettingsScript._shared
	SettingsScript._shared = SettingsScript.new(SETTINGS_SAVE)

	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	menu.set("allow_scene_change", false)
	menu.set("progress", Progress.new(SAVE))
	_tree.root.add_child(menu)
	await _frames()

	var play: Control = menu.get_node("%PlayButton")
	var select: Control = menu.get_node("%LevelSelectButton")
	var options_button: Control = menu.get_node("%OptionsButton")
	var quit: Control = menu.get_node("%QuitButton")
	var credits_button: Control = menu.get_node("%CreditsButton")
	var levels_back: Control = menu.get_node("%LevelsBackButton")
	var rows: Array[Node] = menu.get_node("%LevelsList").get_children()

	await _walk_main_to_levels(menu, play, select, levels_back, rows)
	await _walk_ledger(menu, select, rows)
	await _walk_credits(menu, quit, credits_button)
	await _walk_options(menu, options_button)
	await _walk_upgrades(menu, menu.get_node("%UpgradesButton") as Control, options_button)

	menu.get_parent().remove_child(menu)
	menu.free()
	SettingsScript._shared = saved_settings
	DirAccess.remove_absolute(SAVE)
	DirAccess.remove_absolute(SETTINGS_SAVE)


func _walk_main_to_levels(menu: Control, play: Control, select: Control, levels_back: Control, rows: Array[Node]) -> void:
	_expect_focus(menu, play, "main menu opens")
	_button(JOY_BUTTON_DPAD_RIGHT)
	_expect_focus(menu, select, "d-pad right from Play")
	_button(JOY_BUTTON_DPAD_LEFT)
	_expect_focus(menu, play, "d-pad left from Level select")
	_button(JOY_BUTTON_DPAD_RIGHT)
	_button(JOY_BUTTON_A)
	await _frames()
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.LEVELS:
		fail("A on Level select should open the level list")
		return
	_expect_focus(menu, rows[0] as Control, "Level select opens on row 1")

	# Down through every row with the d-pad, back up with the left stick.
	for i: int in range(1, rows.size()):
		_button(JOY_BUTTON_DPAD_DOWN)
		_expect_focus(menu, rows[i] as Control, "d-pad down to row %d" % (i + 1))
	_button(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(menu, levels_back, "d-pad down from the last row")
	await _stick(JOY_AXIS_LEFT_Y, -1.0)
	_expect_focus(menu, rows[rows.size() - 1] as Control, "left stick up from Back")
	await _stick(JOY_AXIS_LEFT_Y, -1.0)
	await _stick(JOY_AXIS_LEFT_Y, -1.0)
	await _stick(JOY_AXIS_LEFT_Y, -1.0)
	await _stick(JOY_AXIS_LEFT_Y, -1.0)
	_expect_focus(menu, rows[0] as Control, "left stick up to row 1")


func _walk_ledger(menu: Control, select: Control, rows: Array[Node]) -> void:
	var row: Control = rows[1] as Control
	# Row 2 is unlocked (Level 1 is done): move onto it, then right onto its Ledger button.
	_button(JOY_BUTTON_DPAD_DOWN)
	if not _expect_focus(menu, row, "d-pad down to row 2"):
		return
	var ledger_button: Control = row.get("ledger_button")
	_button(JOY_BUTTON_DPAD_RIGHT)
	if not _expect_focus(menu, ledger_button, "d-pad right onto row 2's Ledger button"):
		return
	_button(JOY_BUTTON_A)
	await _frames()
	var page: Control = menu.get("_ledger_page")
	if page == null or not page.visible:
		fail("A on the Ledger button should open the Ledger page")
		return
	_expect_focus(menu, page.get("_close_button"), "Ledger page opens on Back")
	# #1559: the title buttons stay visible behind the page; no d-pad direction may reach them.
	for direction: JoyButton in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		_button(direction)
		await _frames()
		if not _expect_focus(menu, page.get("_close_button"), "d-pad %d on the Ledger page stays on Back" % direction):
			return
	_button(JOY_BUTTON_B)
	await _frames()
	if page.visible:
		fail("B should close the Ledger page")
	_expect_focus(menu, ledger_button, "B on the Ledger page returns to the row's Ledger button")
	_button(JOY_BUTTON_DPAD_LEFT)
	_expect_focus(menu, row, "d-pad left from the Ledger button")
	_button(JOY_BUTTON_B)
	await _frames()
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.NONE:
		fail("B on a level row should close Level select")
	_expect_focus(menu, select, "B from the level rows returns to Level select")


func _walk_credits(menu: Control, quit: Control, credits_button: Control) -> void:
	# Level select -> Credits: down the left column to Quit, right to Credits.
	_dpad_to(menu, quit, JOY_BUTTON_DPAD_DOWN, 8, "to Quit")
	_button(JOY_BUTTON_DPAD_RIGHT)
	if not _expect_focus(menu, credits_button, "d-pad right from Quit"):
		return
	_button(JOY_BUTTON_A)
	await _frames()
	var screen: CreditsScreen = menu.call("get_credits_screen") as CreditsScreen
	if not screen.visible:
		fail("A on Credits should open the credits page")
		return
	_expect_focus(menu, screen.get_back_button(), "credits page opens on Back")
	var before: int = screen.get_scroll().scroll_vertical
	Input.parse_input_event(_motion(JOY_AXIS_LEFT_Y, 1.0))
	await _frames(12)
	Input.parse_input_event(_motion(JOY_AXIS_LEFT_Y, 0.0))
	await _frames(2)
	if screen.get_scroll().scroll_vertical <= before:
		fail("holding the left stick down should scroll the credits (still at %d)" % before)
	_expect_focus(menu, screen.get_back_button(), "after scrolling the credits")
	_button(JOY_BUTTON_B)
	await _frames()
	if screen.visible:
		fail("B should close the credits page")
	_expect_focus(menu, credits_button, "B on credits returns to Credits")


func _walk_upgrades(menu: Control, upgrades_button: Control, options_button: Control) -> void:
	# Debug builds have Dev arenas between Options and the top row.
	if not _dpad_to(menu, upgrades_button, JOY_BUTTON_DPAD_UP, 2, "up from Options to Upgrades"):
		return
	_button(JOY_BUTTON_A)
	await _frames()
	var screen: UpgradesScreen = menu.get_node("%UpgradesScreen") as UpgradesScreen
	if not screen.is_open():
		fail("A on Upgrades should open the skill tree")
		return
	var inside: Control = menu.get_viewport().gui_get_focus_owner()
	if inside == null or not screen.is_ancestor_of(inside):
		fail("Upgrades should open with focus on one of its controls, is on %s" % _focus_name(menu))
	_button(JOY_BUTTON_B)
	await _frames()
	if screen.is_open():
		fail("B should close Upgrades")
	_expect_focus(menu, upgrades_button, "B from Upgrades returns to UPGRADES")
	_dpad_to(menu, options_button, JOY_BUTTON_DPAD_DOWN, 2, "down from Upgrades back to Options")


func _motion(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev


func _walk_options(menu: Control, options_button: Control) -> void:
	var options: OptionsMenu = menu.get_node("%OptionsMenu") as OptionsMenu
	_button(JOY_BUTTON_DPAD_UP)
	if not _expect_focus(menu, options_button, "d-pad up from Credits to Options"):
		return
	_button(JOY_BUTTON_A)
	await _frames()
	if not options.is_open():
		fail("A on Options should open the options screen")
		return
	var tabs: Array = options.get("_tab_buttons")
	_expect_focus(menu, tabs[0] as Control, "Options opens on the CONTROLS tab")

	# LB / RB through all five tabs and back around.
	for i: int in range(1, tabs.size()):
		_button(JOY_BUTTON_RIGHT_SHOULDER)
		_expect_focus(menu, tabs[i] as Control, "RB to tab %d" % (i + 1))
	_button(JOY_BUTTON_RIGHT_SHOULDER)
	_expect_focus(menu, tabs[0] as Control, "RB wraps to the first tab")
	_button(JOY_BUTTON_LEFT_SHOULDER)
	_expect_focus(menu, tabs[tabs.size() - 1] as Control, "LB wraps to the last tab")
	_button(JOY_BUTTON_RIGHT_SHOULDER)

	# CONTROLS: slider (d-pad left/right changes it) and toggle (A flips it).
	var controls: Dictionary = options.get("_controls")
	var settings: Settings = options.settings
	var slider: HSlider = controls[&"mouse_sensitivity"]
	if _dpad_to(menu, slider, JOY_BUTTON_DPAD_DOWN, 12, "down to the sensitivity slider"):
		var start: float = slider.value
		_button(JOY_BUTTON_DPAD_RIGHT)
		_button(JOY_BUTTON_DPAD_RIGHT)
		if slider.value <= start:
			fail("d-pad right on the slider should raise it (%s -> %s)" % [start, slider.value])
		if not is_equal_approx(float(settings.get_value(&"mouse_sensitivity")), slider.value):
			fail("the slider value should reach Settings")
		_expect_focus(menu, slider, "after changing the slider")
		_button(JOY_BUTTON_DPAD_LEFT)
		if slider.value >= start + 2.0 * slider.step - 0.0001:
			fail("d-pad left on the slider should lower it")
	var toggle: Button = controls[&"invert_y"]
	if _dpad_to(menu, toggle, JOY_BUTTON_DPAD_DOWN, 4, "down to the invert Y toggle"):
		var before: Variant = settings.get_value(&"invert_y")
		_button(JOY_BUTTON_A)
		if settings.get_value(&"invert_y") == before:
			fail("A on the toggle should flip it")
		_expect_focus(menu, toggle, "after flipping the toggle")
	# Every row of the tab is reached in order with down (none skipped), BACK after the last.
	var first: Control = controls[&"mouse_sensitivity"]
	_dpad_to(menu, first, JOY_BUTTON_DPAD_UP, 20, "up to the first CONTROLS row")
	for key: StringName in [&"invert_y", &"stick_look_speed", &"response_curve", &"deadzone_inner",
			&"deadzone_outer", &"aim_assist", &"vibration"]:
		_button(JOY_BUTTON_DPAD_DOWN)
		_expect_focus(menu, controls[key] as Control, "down to CONTROLS row %s" % key)
	_button(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(menu, (options.get("_reset_buttons") as Array)[0] as Control, "down to RESET TAB")
	_button(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(menu, options.get("_back_button") as Control, "down to BACK")
	_button(JOY_BUTTON_DPAD_UP)
	_expect_focus(menu, (options.get("_reset_buttons") as Array)[0] as Control, "up from BACK to RESET TAB")

	await _walk_bindings(menu, options, tabs)

	# B leaves Options for the main menu, focus on OPTIONS.
	_button(JOY_BUTTON_B)
	await _frames()
	if options.is_open():
		fail("B should close Options")
	_expect_focus(menu, options_button, "B from Options returns to OPTIONS")
	if int(menu.call("get_active_subpanel")) != MainMenuScript.Subpanel.NONE:
		fail("closing Options should show the main menu")


func _walk_bindings(menu: Control, options: OptionsMenu, tabs: Array) -> void:
	# Tab 2 (BINDINGS) with LB from the first tab's neighbour: RB/LB from wherever we are.
	var guard: int = 0
	while int(options.get("_tab")) != 1 and guard < 6:
		_button(JOY_BUTTON_RIGHT_SHOULDER)
		guard += 1
	_expect_focus(menu, tabs[1] as Control, "RB to the BINDINGS tab")
	var binds: Dictionary = options.get("_bind_buttons")
	var reload_pad: Button = binds["reload/pad"]
	var reload_kbm: Button = binds["reload/kbm"]
	if not _dpad_to(menu, reload_kbm, JOY_BUTTON_DPAD_DOWN, 40, "down to reload's keyboard binding"):
		return
	_button(JOY_BUTTON_DPAD_RIGHT)
	_expect_focus(menu, reload_pad, "d-pad right to reload's gamepad binding")
	_button(JOY_BUTTON_DPAD_LEFT)
	_expect_focus(menu, reload_kbm, "d-pad left to reload's keyboard binding")
	_button(JOY_BUTTON_DPAD_RIGHT)
	_expect_focus(menu, reload_pad, "d-pad right again")

	var old_label: String = reload_pad.text
	_button(JOY_BUTTON_A)
	await _frames()
	if not options.is_listening():
		fail("A on reload's gamepad binding should start listening")
		return
	# Rebind to a button nothing else uses.
	_button(JOY_BUTTON_MISC1)
	await _frames()
	if options.is_listening():
		fail("a pad button should finish the rebind")
	if reload_pad.text == old_label:
		fail("reload's gamepad binding should change from %s" % old_label)
	var bound: bool = false
	for ev: InputEvent in SettingsScript.get_events(&"reload", SettingsScript.PAD):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_MISC1:
			bound = true
	if not bound:
		fail("reload should be bound to MISC1 on the pad")
	_expect_focus(menu, reload_pad, "after the rebind")
	options.settings.reset_bindings()

