extends RefCounted
## #609: the ending screen after the boss.

const SCREEN_SCENE := preload("res://ui/ending/ending_screen.tscn")
const DEATH_SCENE := preload("res://ui/death/death_screen.tscn")
const SAVE_PATH := "user://progress_test_ending.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_opens_once_on_the_boss_and_pauses() -> void:
	var tree := _tree()
	var screen: EndingScreen = await _spawn(_save({}))
	var opens: Array[int] = [0]
	screen.opened.connect(func() -> void: opens[0] += 1)
	Events.level_completed.emit(&"level_3", 90.0)
	await tree.process_frame
	if screen.is_open():
		fail("only the boss opens the ending")
	Events.level_completed.emit(&"boss", 312.4)
	await tree.process_frame
	if not screen.is_open() or not tree.paused:
		fail("the boss must open the ending and pause the tree")
	Events.level_completed.emit(&"boss", 312.4)
	await tree.process_frame
	if opens[0] != 1:
		fail("expected one opening, got %d" % opens[0])
	if not (screen.get_node("%CreditsButton") as Button).has_focus():
		fail("Credits must have focus")
	var story: String = (screen.get_node("%StoryLabel") as Label).text
	if story.is_empty() or story.begins_with("["):
		fail("the ending line is missing or still a placeholder: '%s'" % story)
	_despawn(screen)
	if tree.paused:
		fail("freeing an open screen must unpause")


func test_never_opens_over_the_death_screen() -> void:
	var tree := _tree()
	var death := DEATH_SCENE.instantiate() as DeathScreen
	tree.root.add_child(death)
	var screen: EndingScreen = await _spawn(_save({}))
	death.open()
	Events.level_completed.emit(&"boss", 312.4)
	await tree.process_frame
	if screen.is_open():
		fail("must not open over the death screen")
	death.close()
	_despawn(screen)
	_despawn(death)


func test_table_shows_best_times_total_and_this_run() -> void:
	var screen: EndingScreen = await _open(_save(
		{&"level_1": 100.0, &"level_2": 200.0, &"level_3": 150.0, &"boss": 300.0}))
	_expect_cell(screen, "Row_level_1", "Best", "1:40")
	_expect_cell(screen, "Row_level_3", "Best", "2:30")
	_expect_cell(screen, "Row_boss", "Best", "5:00")
	_expect_cell(screen, "Row_boss", "Run", "5:12")
	_expect_cell(screen, "Row_level_1", "Run", "")
	_expect_cell(screen, "Total", "Best", "12:30")
	_despawn(screen)


func test_unfinished_levels_show_dashes() -> void:
	var screen: EndingScreen = await _open(_save({&"level_1": 100.0, &"level_3": 150.0, &"boss": 312.4}))
	_expect_cell(screen, "Row_level_2", "Best", "--:--")
	_expect_cell(screen, "Row_boss", "Best", "5:12")
	_expect_cell(screen, "Row_level_3", "Best", "2:30")
	_expect_cell(screen, "Total", "Best", "--:--")
	_despawn(screen)


func test_reads_shared_progress_including_this_run() -> void:
	Progress.shared().reset()
	var screen: EndingScreen = await _open(null)
	_expect_cell(screen, "Row_boss", "Best", "5:12")
	_despawn(screen)
	Progress.shared().reset()


func test_keyboard_reaches_both_buttons() -> void:
	var screen: EndingScreen = await _open(_save({}))
	var menu_requests: Array[int] = _count_menu(screen)
	_key(KEY_ENTER)
	await _tree().process_frame
	if not screen.get_credits_screen().visible:
		fail("Enter on Credits must open the credits")
	_key(KEY_ESCAPE)
	await _tree().process_frame
	if screen.get_credits_screen().visible or not screen.is_open():
		fail("Escape must go back from the credits to the ending")
	_key(KEY_DOWN)
	if not (screen.get_node("%MainMenuButton") as Button).has_focus():
		fail("Down must focus Main menu")
	_key(KEY_UP)
	if not (screen.get_node("%CreditsButton") as Button).has_focus():
		fail("Up must focus Credits")
	_key(KEY_S)
	_key(KEY_ENTER)
	await _tree().process_frame
	if menu_requests[0] != 1 or _tree().paused:
		fail("S then Enter must request the main menu once and unpause, got %d" % menu_requests[0])
	_despawn(screen)


func test_controller_reaches_both_buttons() -> void:
	var screen: EndingScreen = await _open(_save({}))
	var menu_requests: Array[int] = _count_menu(screen)
	_pad(JOY_BUTTON_A)
	await _tree().process_frame
	if not screen.get_credits_screen().visible:
		fail("A on Credits must open the credits")
	_pad(JOY_BUTTON_B)
	await _tree().process_frame
	if screen.get_credits_screen().visible:
		fail("B must go back from the credits")
	_pad(JOY_BUTTON_A)
	await _tree().process_frame
	_pad(JOY_BUTTON_A)  # Back has focus on the credits page
	await _tree().process_frame
	if screen.get_credits_screen().visible:
		fail("A on Back must close the credits")
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	await _tree().process_frame
	if menu_requests[0] != 1:
		fail("D-pad down then A must request the main menu once, got %d" % menu_requests[0])
	_despawn(screen)


func test_mouse_clicks_both_buttons() -> void:
	var screen: EndingScreen = await _open(_save({}))
	var menu_requests: Array[int] = _count_menu(screen)
	await _tree().create_timer(EndingScreen.OPEN_ANIM_S + 0.1).timeout  # let the slam settle
	await _click(screen.get_node("%CreditsButton") as Control)
	if not screen.get_credits_screen().visible:
		fail("clicking Credits must open the credits")
	await _click(screen.get_credits_screen().get_back_button())
	if screen.get_credits_screen().visible:
		fail("clicking Back must close the credits")
	await _click(screen.get_node("%MainMenuButton") as Control)
	if menu_requests[0] != 1:
		fail("clicking Main menu must request it once, got %d" % menu_requests[0])
	_despawn(screen)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _save(times: Dictionary) -> Progress:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "format", Progress.FORMAT)
	for id: StringName in times:
		cfg.set_value(id, "completed", true)
		cfg.set_value(id, "best_time", times[id])
	cfg.save(SAVE_PATH)
	var save := Progress.new(SAVE_PATH)
	# A fixed table: this save must not record the test's own completions.
	Events.level_completed.disconnect(save._on_level_completed)
	return save


func _spawn(save: Progress) -> EndingScreen:
	var tree := _tree()
	tree.paused = false
	var screen := SCREEN_SCENE.instantiate() as EndingScreen
	screen.allow_scene_change = false
	screen.progress = save
	tree.root.add_child(screen)
	await tree.process_frame
	return screen


func _open(save: Progress) -> EndingScreen:
	var screen: EndingScreen = await _spawn(save)
	Events.level_completed.emit(&"boss", 312.4)
	await _tree().process_frame
	return screen


func _count_menu(screen: EndingScreen) -> Array[int]:
	var count: Array[int] = [0]
	screen.main_menu_requested.connect(func() -> void: count[0] += 1)
	return count


func _despawn(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		_tree().root.push_input(event)


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		_tree().root.push_input(event)


func _click(control: Control) -> void:
	await _tree().process_frame
	var at: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	_tree().root.push_input(motion, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		_tree().root.push_input(event, true)
	await _tree().process_frame


func _expect_cell(screen: EndingScreen, row: String, cell: String, expected: String) -> void:
	var label := screen.get_node("%Table").get_node(row + "/Line/" + cell) as Label
	if label.text != expected:
		fail("%s %s: expected '%s', got '%s'" % [row, cell, expected, label.text])
