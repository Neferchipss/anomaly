extends RefCounted
## Alt-tab or a lost pad on the Level Clear card must not open the pause card under it (task #1837).

const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")
const CARD_SCENE := preload("res://ui/level_clear/level_clear_screen.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_focus_and_pad_loss_with_level_card_up_do_nothing() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var mouse_before: Input.MouseMode = Input.mouse_mode
	var menu: Node = await _spawn()
	var card := CARD_SCENE.instantiate() as LevelClearScreen
	card.allow_scene_change = false
	tree.root.add_child(card)
	await tree.process_frame
	card.open(&"level_1", 60.0)
	await tree.process_frame
	if not card.is_open() or not tree.paused:
		fail("Setup: the Level Clear card must open and pause")
	var focused: Control = tree.root.gui_get_focus_owner()
	if focused == null or not card.is_ancestor_of(focused):
		fail("Setup: the Level Clear card must hold the focus")
	menu._on_window_focus_lost()
	if menu.is_menu_open():
		fail("Focus loss must not open the pause card under the Level Clear card")
	menu.resume()
	menu._on_joy_connection_changed(0, false)
	if menu.is_menu_open():
		fail("A lost pad must not open the pause card under the Level Clear card")
	if tree.root.gui_get_focus_owner() != focused:
		fail("The Level Clear card must keep the focus")
	tree.root.remove_child(card)
	card.free()
	_despawn(menu)
	tree.paused = false
	Input.mouse_mode = mouse_before


func test_focus_loss_with_no_card_up_opens_the_pause_card() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var mouse_before: Input.MouseMode = Input.mouse_mode
	var menu: Node = await _spawn()
	menu._on_window_focus_lost()
	if not menu.is_menu_open() or not tree.paused:
		fail("Focus loss with no card up must open the pause card")
	menu.resume()
	_despawn(menu)
	tree.paused = false
	Input.mouse_mode = mouse_before


func _spawn() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.paused = false
	var menu: Node = PAUSE_MENU.instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	return menu


func _despawn(menu: Node) -> void:
	if menu.get_parent() != null:
		menu.get_parent().remove_child(menu)
	menu.free()
