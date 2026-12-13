extends RefCounted
## Every screen met inside a level works with a controller alone (#1088). Only joypad buttons and
## stick motion are sent, through `Input`, and the focused control is checked after every step.

const LEVEL_1 := "res://levels/level1/level_1.tscn"
const BOSS_STAGE := "res://levels/boss/boss_stage.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_pause_options_upgrades_death_and_level_clear() -> void:
	Progress.shared().reset()
	Skills.reopen()
	Skills.award(&"test_1088", 3)
	var level: Node = await _load(LEVEL_1)
	var menu: PauseMenu = level.find_children("*", "PauseMenu", true, false)[0] as PauseMenu
	menu.allow_scene_change = false
	var death: DeathScreen = level.find_children("*", "DeathScreen", true, false)[0] as DeathScreen
	death.allow_scene_change = false
	var clear: LevelClearScreen = level.find_children("*", "LevelClearScreen", true, false)[0] as LevelClearScreen
	clear.allow_scene_change = false

	await _walk_pause(menu)
	await _walk_death(level, menu, death)
	await _walk_level_clear(menu, clear)

	await _unload(level)
	Progress.shared().reset()


func test_ending_screen() -> void:
	Progress.shared().reset()
	var level: Node = await _load(BOSS_STAGE)
	var ending: EndingScreen = level.find_children("*", "EndingScreen", true, false)[0] as EndingScreen
	ending.allow_scene_change = false
	var menu_requests: Array[int] = [0]
	ending.main_menu_requested.connect(func() -> void: menu_requests[0] += 1)
	var credits_button := ending.get_node("%CreditsButton") as Button
	var menu_button := ending.get_node("%MainMenuButton") as Button

	Events.level_completed.emit(&"boss", 312.0)
	await _frame()
	_expect_focus(credits_button, "ending opens on Credits")

	await _press(JOY_BUTTON_A)
	var credits: CreditsScreen = ending.get_credits_screen()
	if not credits.visible:
		fail("A on Credits did not open the credits")
	_expect_focus(credits.get_back_button(), "credits open on Back")
	await _press(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(credits.get_back_button(), "d-pad scrolls the credits, focus stays on Back")
	await _press(JOY_BUTTON_B)
	if credits.visible or not ending.is_open():
		fail("B did not go back from the credits to the ending")
	_expect_focus(credits_button, "back from credits")

	await _press(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(menu_button, "d-pad down on the ending")
	await _press(JOY_BUTTON_DPAD_UP)
	_expect_focus(credits_button, "d-pad up on the ending")
	await _push_stick(JOY_AXIS_LEFT_Y, 1.0)
	_expect_focus(menu_button, "one stick push is one step on the ending")
	await _press(JOY_BUTTON_A)
	if menu_requests[0] != 1:
		fail("A on Main menu: expected one request, got %d" % menu_requests[0])

	await _unload(level)
	Progress.shared().reset()



## #1559: Godot's HSlider ignores pad input; both pause card sliders step with d-pad left and right.
func test_pause_sliders_step_with_the_d_pad() -> void:
	var level: Node = await _load(LEVEL_1)
	var menu: PauseMenu = level.find_children("*", "PauseMenu", true, false)[0] as PauseMenu
	menu.allow_scene_change = false
	await _press(JOY_BUTTON_START)
	if not menu.is_menu_open():
		fail("Start did not open the pause card")
	for slider_name: String in ["%SensitivitySlider", "%FovSlider"]:
		var slider := menu.get_node(slider_name) as HSlider
		# Start from the middle so a step either way stays in range.
		slider.set_value_no_signal(snappedf((slider.min_value + slider.max_value) * 0.5, slider.step))
		slider.grab_focus()
		await _frame()
		var before: float = slider.value
		await _press(JOY_BUTTON_DPAD_RIGHT)
		if not is_equal_approx(slider.value, before + slider.step):
			fail("d-pad right on %s: %s -> %s, want +%s" % [slider.name, before, slider.value, slider.step])
		_expect_focus(slider, "d-pad right keeps focus on %s" % slider.name)
		var mid: float = slider.value
		await _press(JOY_BUTTON_DPAD_LEFT)
		if not is_equal_approx(slider.value, mid - slider.step):
			fail("d-pad left on %s: %s -> %s, want -%s" % [slider.name, mid, slider.value, slider.step])
		_expect_focus(slider, "d-pad left keeps focus on %s" % slider.name)
	menu.resume()
	await _unload(level)


func _walk_pause(menu: PauseMenu) -> void:
	var resume := menu.get_node("%ResumeButton") as Button
	var upgrades := menu.get_node("%UpgradesButton") as Button
	var options := menu.get_node("%OptionsButton") as Button
	var restart_arena := menu.get_node("%RestartButton") as Button
	var restart_level := menu.get_node("%RestartLevelButton") as Button
	var options_menu := menu.get_node("%OptionsMenu") as OptionsMenu
	var screen := menu.get_node("%UpgradesScreen") as UpgradesScreen

	await _press(JOY_BUTTON_START)
	if not menu.is_menu_open() or not _tree().paused:
		fail("Start did not pause")
	_expect_focus(resume, "pause card opens on RESUME")
	await _press(JOY_BUTTON_START)
	if menu.is_menu_open() or _tree().paused:
		fail("Start did not resume")
	await _press(JOY_BUTTON_START)
	_expect_focus(resume, "pause card reopens on RESUME")

	await _press(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(upgrades, "d-pad down to UPGRADES")
	await _push_stick(JOY_AXIS_LEFT_Y, 1.0)
	_expect_focus(menu.get_node("%SaveGameButton") as Button, "stick down to SAVE GAME")
	await _push_stick(JOY_AXIS_LEFT_Y, 1.0)
	_expect_focus(options, "stick down to OPTIONS")
	await _press(JOY_BUTTON_A)
	if not options_menu.is_open():
		fail("A on OPTIONS did not open the options")
	var in_options: Control = _focus()
	if in_options == null or not options_menu.is_ancestor_of(in_options):
		fail("options opened without focus inside it: %s" % _name_of(in_options))
	await _press(JOY_BUTTON_DPAD_DOWN)
	var row: Control = _focus()
	if row == null or row == in_options or not options_menu.is_ancestor_of(row):
		fail("d-pad down in options did not reach a row: %s" % _name_of(row))
	await _press(JOY_BUTTON_B)
	if options_menu.is_open() or not menu.is_menu_open():
		fail("B in options did not go back to the pause card")
	_expect_focus(options, "back from options")

	# Restart arena is greyed outside a fight: A on it must do nothing.
	await _press(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(restart_arena, "d-pad down to RESTART ARENA")
	await _press(JOY_BUTTON_A)
	if not menu.is_menu_open():
		fail("A on the greyed RESTART ARENA did something")
	await _press(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(restart_level, "d-pad down to RESTART LEVEL")
	await _press(JOY_BUTTON_A)
	if not menu.is_confirm_open():
		fail("A on RESTART LEVEL did not ask first")
	var no_button: Control = menu.find_child("ConfirmNo", true, false) as Control
	var yes_button: Control = menu.find_child("ConfirmYes", true, false) as Control
	_expect_focus(no_button, "confirm opens on NO")
	await _press(JOY_BUTTON_DPAD_LEFT)
	_expect_focus(yes_button, "d-pad left to YES")
	await _press(JOY_BUTTON_B)
	if menu.is_confirm_open() or not menu.is_menu_open() or not _tree().paused:
		fail("B on the confirm box must only close the box")
	_expect_focus(restart_level, "back from the confirm box")
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)  # NO
	if menu.is_confirm_open() or not menu.is_menu_open():
		fail("A on NO did not close the confirm box")
	_expect_focus(restart_level, "back from NO")

	for i: int in range(4):  # RESTART ARENA, OPTIONS, SAVE GAME, UPGRADES
		await _press(JOY_BUTTON_DPAD_UP)
	_expect_focus(upgrades, "d-pad up to UPGRADES")
	await _press(JOY_BUTTON_A)
	if not screen.is_open():
		fail("A on UPGRADES did not open the upgrades")
	await _walk_upgrades(screen)
	if not menu.is_menu_open() or not _tree().paused:
		fail("leaving upgrades must stay on the pause card")
	_expect_focus(upgrades, "back from upgrades")

	await _press(JOY_BUTTON_B)
	if menu.is_menu_open() or _tree().paused:
		fail("B on the pause card did not resume")


## Across the three columns, buy, refund, back out. Starts on an open screen with points free.
func _walk_upgrades(screen: UpgradesScreen) -> void:
	var first: Button = screen.card(&"quick_hands")
	_expect_focus(first, "upgrades open on the first card")
	var columns: Array[StringName] = [SkillTree.COLUMNS[0]]
	for i: int in range(4):  # enough for two columns plus a fork pair
		await _press(JOY_BUTTON_DPAD_RIGHT)
		var column: StringName = _column_of(screen, _focus())
		if column == &"":
			fail("d-pad right left the cards: %s" % _name_of(_focus()))
			break
		if not columns.has(column):
			columns.append(column)
	if columns.size() != SkillTree.COLUMNS.size():
		fail("d-pad right reached only %s" % [columns])
	for i: int in range(4):
		await _press(JOY_BUTTON_DPAD_LEFT)
	_expect_focus(first, "d-pad left back to the first card")
	await _push_stick(JOY_AXIS_LEFT_X, 1.0)
	_expect_focus(screen.card(&"scavenger"), "stick right snaps to the card beside")
	await _push_stick(JOY_AXIS_LEFT_X, -1.0)
	_expect_focus(first, "stick left back")

	await _press(JOY_BUTTON_A)
	if not Skills.owns(&"quick_hands"):
		fail("A did not buy the focused card")
	_expect_focus(first, "focus stays on the bought card")
	await _press(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(screen.card(&"chain_feed"), "d-pad down the tree")
	await _press(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(screen.card(&"deadeye"), "d-pad down to the pick-one row")
	await _press(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(screen.get_node("%RefundButton") as Control, "d-pad down to REFUND ALL")
	await _press(JOY_BUTTON_A)
	if Skills.owns(&"quick_hands"):
		fail("A on REFUND ALL did not refund")
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_expect_focus(screen.get_node("%BackButton") as Control, "d-pad right to BACK")
	await _press(JOY_BUTTON_B)
	# The level-clear card frees its copy of the screen on close.
	if is_instance_valid(screen) and screen.is_open():
		fail("B did not close the upgrades")


func _walk_death(level: Node, menu: PauseMenu, death: DeathScreen) -> void:
	var restart := death.get_node("%RestartButton") as Button
	var main_menu := death.get_node("%MainMenuButton") as Button
	var player: Node = level.get_node("Player")
	player.call(&"apply_damage", 10000.0, null)
	await _frame()
	if not death.is_open():
		fail("killing the player did not open the death screen")
		return
	_expect_focus(restart, "death screen opens on RESTART ARENA")
	await _press(JOY_BUTTON_B)
	await _press(JOY_BUTTON_START)
	if not death.is_open() or menu.is_menu_open():
		fail("B / Start must not leave the death screen")
	await _press(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(main_menu, "d-pad down on the death screen")
	await _push_stick(JOY_AXIS_LEFT_Y, -1.0)
	_expect_focus(restart, "stick up on the death screen")
	await _press(JOY_BUTTON_A)
	await _frame()
	if death.is_open() or _tree().paused:
		fail("A on RESTART ARENA did not respawn")


func _walk_level_clear(menu: PauseMenu, clear: LevelClearScreen) -> void:
	var next := clear.get_node("%NextLevelButton") as Button
	var upgrades := clear.get_node("%UpgradesButton") as Button
	var main_menu := clear.get_node("%MainMenuButton") as Button
	var next_requests: Array[int] = [0]
	clear.next_level_requested.connect(func(_path: String) -> void: next_requests[0] += 1)

	Events.level_completed.emit(&"level_1", 161.0)
	await _frame()
	if not clear.is_open():
		fail("level_completed did not open the card")
		return
	_expect_focus(next, "level clear opens on NEXT LEVEL")
	await _press(JOY_BUTTON_B)
	await _press(JOY_BUTTON_START)
	if not clear.is_open() or menu.is_menu_open():
		fail("B / Start must not leave the level-clear card")
	await _push_stick(JOY_AXIS_LEFT_Y, 1.0)
	_expect_focus(upgrades, "one stick push is one step on the level-clear card")
	await _press(JOY_BUTTON_A)
	var screens: Array[Node] = clear.find_children("*", "UpgradesScreen", true, false)
	if screens.size() != 1:
		fail("A on UPGRADES did not open the upgrades")
		return
	var screen := screens[0] as UpgradesScreen
	if screen.layer <= clear.layer:
		fail("upgrades are drawn behind the level-clear card (layer %d <= %d)" % [screen.layer, clear.layer])
	await _walk_upgrades(screen)
	await _frame()
	_expect_focus(upgrades, "back from upgrades to the level-clear card")
	await _press(JOY_BUTTON_DPAD_DOWN)
	_expect_focus(main_menu, "d-pad down to MAIN MENU")
	await _press(JOY_BUTTON_DPAD_UP)
	await _press(JOY_BUTTON_DPAD_UP)
	_expect_focus(next, "d-pad up to NEXT LEVEL")
	await _press(JOY_BUTTON_A)
	if next_requests[0] != 1:
		fail("A on NEXT LEVEL: expected one request, got %d" % next_requests[0])


# --- Helpers ----------------------------------------------------------------

func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frame() -> void:
	await _tree().process_frame
	await _tree().process_frame


func _load(path: String) -> Node:
	_tree().paused = false
	var level: Node = (load(path) as PackedScene).instantiate()
	_tree().root.add_child(level)
	await _frame()
	return level


func _unload(level: Node) -> void:
	_tree().paused = false
	_tree().root.remove_child(level)
	level.free()
	await _tree().process_frame


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frame()


func _press(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		await _send(event)


## A real push crosses the deadzone and keeps reporting as it travels, then springs back.
func _push_stick(axis: JoyAxis, direction: float) -> void:
	for amount: float in [0.7, 1.0, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = amount * direction
		await _send(event)


func _focus() -> Control:
	return _tree().root.gui_get_focus_owner()


func _name_of(control: Control) -> String:
	if control == null:
		return "nothing"
	var button := control as Button
	return "%s \"%s\"" % [control.name, button.text if button != null else ""]


func _expect_focus(control: Control, step: String) -> void:
	if _focus() != control:
		fail("%s: focus is on %s, expected %s" % [step, _name_of(_focus()), _name_of(control)])


func _column_of(screen: UpgradesScreen, control: Control) -> StringName:
	for column: StringName in SkillTree.COLUMNS:
		for id: StringName in SkillTree.ids_in_column(column):
			if screen.card(id) == control:
				return column
	return &""
