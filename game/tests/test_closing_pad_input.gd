extends RefCounted
## #2332: on a controller the closing film eats pad presses (the ending screen is open under it), and its skip hint
## names A.

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _button(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		_tree().root.push_input(event)


func _stick(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = value
	_tree().root.push_input(event)


func test_pad_input_during_the_film_works_no_hidden_button() -> void:
	var tree := _tree()
	tree.paused = false
	var screen := (load("res://ui/ending/ending_screen.tscn") as PackedScene).instantiate() as EndingScreen
	screen.allow_scene_change = false
	screen.progress = Progress.new("user://progress_test_closing_pad.cfg")
	screen.after_cinematic = true
	tree.root.add_child(screen)
	await tree.process_frame
	screen.open(100.0)
	# The card is hidden under the film but its buttons are live: show it so a leaked press has something to work.
	(screen.get_node("%CreditsButton") as Button).get_parent().get_parent().visible = true
	(screen.get_node("%CreditsButton") as Button).grab_focus()
	var closing := ClosingCinematic.new()
	tree.root.add_child(closing)
	closing.set_process(false)
	closing._build_words("")
	var menu: Array[int] = [0]
	screen.main_menu_requested.connect(func() -> void: menu[0] += 1)
	var focus_before: Control = tree.root.gui_get_focus_owner()
	_button(JOY_BUTTON_DPAD_DOWN)
	_stick(1.0)
	_stick(0.0)
	_button(JOY_BUTTON_A)
	await tree.process_frame
	if screen.get_credits_screen().visible:
		fail("pad presses during the film opened the credits")
	if menu[0] != 0:
		fail("pad presses during the film requested the main menu")
	if tree.root.gui_get_focus_owner() != focus_before:
		fail("pad presses during the film moved the focus")
	closing.free()
	screen.get_parent().remove_child(screen)
	screen.free()
	tree.paused = false


func test_the_hint_names_the_device_in_hand() -> void:
	var tree := _tree()
	var closing := ClosingCinematic.new()
	tree.root.add_child(closing)
	closing.set_process(false)
	closing._build_words("")
	var hint := closing.find_child("SkipHint", true, false) as Label
	if hint.text != "Hold ENTER to skip":
		fail("keyboard hint was '%s'" % hint.text)
	_button(JOY_BUTTON_A)
	if hint.text != "Hold A to skip":
		fail("pad hint was '%s'" % hint.text)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	tree.root.push_input(key)
	if hint.text != "Hold ENTER to skip":
		fail("hint did not switch back to keyboard: '%s'" % hint.text)
	closing.free()


func test_holding_a_for_a_second_still_skips() -> void:
	var closing := ClosingCinematic.new()
	_tree().root.add_child(closing)
	closing.hold_step(0.1, false)
	closing.hold_step(0.5, true)
	if closing.is_done():
		fail("0.5 s skipped")
	closing.hold_step(0.6, true)
	if not closing.is_done():
		fail("1.1 s of holding did not skip")
	closing.free()
