extends RefCounted
## #1637: a mouse player can press both death screen buttons inside a real level
## (HUD, pause menu and the level's other overlays all present, tree paused).

const LEVEL_SCENE := preload("res://levels/level1/level_1.tscn")
const WINDOW_SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1024, 768)]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_mouse_click_on_restart_arena_requests_restart() -> void:
	for size: Vector2i in WINDOW_SIZES:
		await _click_case(size, "%RestartButton", true)


func test_mouse_click_on_main_menu_requests_main_menu() -> void:
	for size: Vector2i in WINDOW_SIZES:
		await _click_case(size, "%MainMenuButton", false)


func _click_case(size: Vector2i, button_name: String, is_restart: bool) -> void:
	var tree: SceneTree = _tree()
	var old_size: Vector2i = tree.root.size
	var old_mouse: Input.MouseMode = Input.mouse_mode
	# on the run's very first frame the headless window still overrides a new size
	await tree.process_frame
	tree.root.size = size
	var level: Node = LEVEL_SCENE.instantiate()
	tree.root.add_child(level)
	for i: int in 3:
		await tree.process_frame

	if Vector2i(tree.root.get_visible_rect().size) != size:
		fail("window did not resize to %s, got %s" % [size, tree.root.get_visible_rect().size])

	var screen: DeathScreen = level.get_node("DeathScreen") as DeathScreen
	screen.allow_scene_change = false
	var hits: Array[int] = [0]
	var on_hit := func() -> void: hits[0] += 1
	if is_restart:
		Events.restart_requested.connect(on_hit)
	else:
		screen.main_menu_requested.connect(on_hit)

	Events.player_died.emit()
	# past the card's open tween, as a player who reads the screen first would be
	await tree.create_timer(DeathScreen.OPEN_ANIM_S * 2.0).timeout
	await tree.process_frame

	var button: Button = screen.get_node(button_name) as Button
	# through the canvas transform, so the scaled Root is hit where the button is drawn
	var pos: Vector2 = button.get_global_transform_with_canvas() * (button.size * 0.5)
	await _click(tree.root.get_final_transform() * pos)

	var hovered: Control = tree.root.gui_get_hovered_control()
	if hits[0] != 1:
		fail("%s click at %s in a %s window: expected 1 request, got %d (hovered: %s)" % [
			button_name, pos, size, hits[0], hovered.get_path() if hovered != null else NodePath("none")])

	if Events.restart_requested.is_connected(on_hit):
		Events.restart_requested.disconnect(on_hit)
	screen.close()
	tree.root.remove_child(level)
	level.free()
	tree.paused = false
	tree.root.size = old_size
	Input.mouse_mode = old_mouse
	await tree.process_frame


## Real input path (Input -> window -> GUI), the same one the OS mouse takes.
func _click(window_pos: Vector2) -> void:
	var tree: SceneTree = _tree()
	var motion := InputEventMouseMotion.new()
	motion.position = window_pos
	motion.global_position = window_pos
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await tree.process_frame
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.position = window_pos
		event.global_position = window_pos
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await tree.process_frame
