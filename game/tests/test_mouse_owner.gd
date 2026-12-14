extends RefCounted
## #2257: one owner for the mouse, our pointer, keyboard and pad in the menus, a centred prompt plate.
## Headless cannot read `Input.mouse_mode` back, so these read what `MouseOwner` asked for.

const PAUSE := preload("res://ui/pause/pause_menu.tscn")
const DEATH := preload("res://ui/death/death_screen.tscn")
const CLEAR := preload("res://ui/level_clear/level_clear_screen.tscn")
const ENDING := preload("res://ui/ending/ending_screen.tscn")
const MAIN := preload("res://ui/menu/main_menu.tscn")
const PointerArt := preload("res://ui/mouse/pointer_art.gd")
const LessonPrompt := preload("res://ui/hud/lesson_prompt.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int = 3) -> void:
	for i: int in n:
		await _tree().process_frame


func _add(node: Node) -> Node:
	_tree().root.add_child(node)
	return node


func _drop(nodes: Array) -> void:
	for node: Node in nodes:
		node.queue_free()
	_tree().paused = false
	await _frames(2)


func _player() -> Node:
	var player := Node3D.new()
	player.add_to_group(&"player")
	return _add(player)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)


func _focus() -> Control:
	return _tree().root.gui_get_focus_owner()


## Every pair of holders, closed in either order: shown while one is up, captured after both.
func test_every_pair_of_screens_stacks() -> void:
	var player: Node = _player()
	var screens: Array[Node] = []
	for scene: PackedScene in [PAUSE, DEATH, CLEAR, ENDING]:
		screens.append(_add(scene.instantiate()))
	var terminal := Node3D.new()
	screens.append(_add(terminal))
	for a: Node in screens:
		for b: Node in screens:
			if a == b:
				continue
			for first_closed: Node in [a, b]:
				MouseOwner.hold(a)
				MouseOwner.hold(b)
				MouseOwner.release(first_closed)
				if MouseOwner.mode() != Input.MOUSE_MODE_VISIBLE:
					fail("%s + %s: closing one captured the mouse under the other" % [a.name, b.name])
				MouseOwner.release(b if first_closed == a else a)
				if MouseOwner.mode() != Input.MOUSE_MODE_CAPTURED:
					fail("%s + %s: mouse not captured after both closed" % [a.name, b.name])
	screens.append(player)
	await _drop(screens)


## The real screens: the pause menu closing under the death screen must leave the pointer.
func test_pause_then_death_keeps_pointer() -> void:
	var player: Node = _player()
	var pause: Node = _add(PAUSE.instantiate())
	var death: Node = _add(DEATH.instantiate())
	await _frames()
	pause.call(&"set_paused", true)
	death.call(&"open")
	pause.call(&"set_paused", false)
	if MouseOwner.mode() != Input.MOUSE_MODE_VISIBLE:
		fail("death screen lost the pointer when the pause menu closed")
	death.call(&"close")
	if MouseOwner.mode() != Input.MOUSE_MODE_CAPTURED:
		fail("back in play the mouse must be captured")
	await _drop([pause, death, player])


func test_freed_screen_lets_go() -> void:
	var player: Node = _player()
	var screen: Node = _add(Node.new())
	MouseOwner.hold(screen)
	screen.queue_free()
	await _frames()
	if MouseOwner.mode() != Input.MOUSE_MODE_CAPTURED:
		fail("a screen freed by a scene change must let go of the mouse")
	await _drop([player])


func test_main_menu_keys_pad_and_focus() -> void:
	var menu: Node = _add(MAIN.instantiate())
	await _frames(4)
	var start: Control = _focus()
	if start == null:
		fail("main menu opened with nothing chosen")
		await _drop([menu])
		return
	await _key(KEY_S)
	var second: Control = _focus()
	await _key(KEY_W)
	if second == start or _focus() != start:
		fail("S then W must go down one and back")
	await _key(KEY_DOWN)
	if _focus() != second:
		fail("Down arrow must step like S (one step)")
	await _pad(JOY_BUTTON_DPAD_UP)
	if _focus() != start:
		fail("D-pad up must step back")
	# focus is put back when something drops it
	start.release_focus()
	await _frames(5)
	if _focus() == null:
		fail("focus stayed lost")
	# Esc goes back exactly one step, to the entry that opened the page
	for entry: Array in [["open_levels", "%LevelSelectButton"], ["open_credits", "%CreditsButton"],
			["open_codex", "%CodexButton"], ["open_tutorials", "%TutorialsButton"],
			["open_options", "%OptionsButton"]]:
		var button: Control = menu.get_node_or_null(entry[1]) as Control
		if button == null:
			continue
		button.grab_focus()
		menu.call(entry[0])
		await _frames(5)
		if _focus() == null or not _focus().is_visible_in_tree():
			fail("%s: nothing chosen on the page" % entry[0])
		await _key(KEY_ESCAPE)
		await _frames(3)
		if _focus() != button:
			fail("%s then Esc: focus on %s, not %s" % [entry[0], _focus().name if _focus() else &"nothing", button.name])
	await _drop([menu])


## One highlight: it follows a moving mouse, and a key press drops the hover left under the pointer.
func test_mouse_and_keys_share_one_highlight() -> void:
	var menu: Node = _add(MAIN.instantiate())
	await _frames(6)
	var other: Control = menu.get_node(^"%OptionsButton") as Control
	var motion := InputEventMouseMotion.new()
	motion.position = other.get_global_rect().get_center()
	motion.global_position = motion.position
	motion.relative = Vector2(4, 0)
	Input.parse_input_event(motion)
	await _frames(3)
	if _focus() != other:
		fail("the highlight did not follow the mouse, focus on %s" % (_focus().name if _focus() else &"nothing"))
	await _key(KEY_UP)
	await _frames(2)
	if _focus() == other:
		fail("Up arrow did not move on")
	if _tree().root.gui_get_hovered_control() != null:
		fail("a second highlight stayed under the resting pointer")
	await _drop([menu])


func test_options_take_wasd() -> void:
	var menu: Node = _add(MAIN.instantiate())
	await _frames(4)
	menu.call(&"open_options")
	await _frames(5)
	var start: Control = _focus()
	await _key(KEY_S)
	if _focus() == start:
		fail("S does not move in Options")
	await _drop([menu])


func test_pause_pages_go_back_one_step() -> void:
	var menu: Node = _add(PAUSE.instantiate())
	await _frames()
	menu.call(&"set_paused", true)
	await _frames(3)
	for entry: Array in [["open_options", "%OptionsButton"], ["open_tutorials", "%TutorialsButton"],
			["open_codex", "%CodexButton"]]:
		var button: Control = menu.get_node_or_null(entry[1]) as Control
		if button == null:
			continue
		button.grab_focus()
		menu.call(entry[0])
		await _frames(5)
		await _key(KEY_ESCAPE)
		await _frames(3)
		if not menu.call(&"is_menu_open") or _focus() != button:
			fail("%s then Esc must land on its button, got %s" % [entry[0], _focus().name if _focus() else &"nothing"])
	await _key(KEY_ESCAPE)
	if menu.call(&"is_menu_open"):
		fail("Esc on the pause card must resume")
	await _drop([menu])


func test_disabled_plate_with_focus_is_still_shown() -> void:
	var plate := MetalPlate.new()
	plate.size = Vector2(200, 60)
	_add(plate)
	plate.disabled = true
	plate.grab_focus()
	await _frames()
	if not plate.is_glowing():
		fail("a chosen disabled button must still be visible as chosen")
	await _drop([plate])


func test_pointer_sizes_and_hotspot() -> void:
	var wanted: Dictionary = {720: 32, 1080: 48, 1440: 64, 2160: 96}
	for height: int in wanted:
		var px: int = PointerArt.size_for(height)
		if px != wanted[height]:
			fail("%dp pointer is %d px, wanted %d" % [height, px, wanted[height]])
		for pair: Array in [[PointerArt.ARROW, PointerArt.ARROW_TIP], [PointerArt.HAND, PointerArt.HAND_TIP]]:
			var picture: Image = PointerArt.image(pair[0], px)
			var spot := Vector2i(PointerArt.hotspot(pair[1], px))
			var reach: int = ceili(px / 32.0)
			# ink at the hotspot, and nothing of the pointer above it
			if picture.get_region(Rect2i(spot, Vector2i(reach + 1, reach + 1))).is_invisible():
				fail("%d px: no pointer at the hotspot %s" % [px, spot])
			var above: int = spot.y - reach
			if above > 0 and not picture.get_region(Rect2i(0, 0, px, above)).is_invisible():
				fail("%d px: pointer reaches above its hotspot %s" % [px, spot])


func test_prompt_plate_text_is_centred() -> void:
	var prompt: Label = LessonPrompt.new()
	_add(prompt)
	prompt.text = "[3] VOLLEY · [LMB] FIRE"
	prompt.visible = true
	await _frames()
	if prompt.vertical_alignment != VERTICAL_ALIGNMENT_CENTER:
		fail("prompt text is not centred in its plate")
	await _drop([prompt])
