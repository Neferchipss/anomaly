extends RefCounted
## Losing window focus (alt-tab) opens the pause card; regaining focus never resumes (task #1350).

const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")
const DEATH_SCREEN := preload("res://ui/death/death_screen.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_focus_loss_opens_card_and_pauses() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var before: Input.MouseMode = Input.mouse_mode
	menu._on_window_focus_lost()
	if not menu.is_menu_open() or not tree.paused:
		fail("Focus loss must open the pause card and pause the tree")
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		fail("Focus loss must free the mouse")
	menu.resume()
	if Input.mouse_mode != before:
		fail("Resume must recapture the mouse")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_despawn(menu)
	tree.paused = false


func test_second_focus_loss_does_nothing() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var before: Input.MouseMode = Input.mouse_mode
	menu._on_window_focus_lost()
	menu._on_window_focus_lost()
	menu.resume()
	if menu.is_menu_open() or tree.paused:
		fail("One Resume must close the card after two focus losses")
	if Input.mouse_mode != before:
		fail("A second focus loss must not overwrite the saved mouse mode")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_despawn(menu)
	tree.paused = false


func test_focus_loss_with_death_screen_does_nothing() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	var death: Node = DEATH_SCREEN.instantiate()
	tree.root.add_child(death)
	await tree.process_frame
	death.call("open")
	await tree.process_frame
	menu._on_window_focus_lost()
	if menu.is_menu_open():
		fail("Focus loss must not open the pause card over an open death screen")
	tree.root.remove_child(death)
	death.free()
	_despawn(menu)
	tree.paused = false


func test_focus_in_leaves_it_paused_and_resume_unpauses() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	menu._on_window_focus_lost()
	menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	menu.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	if not menu.is_menu_open() or not tree.paused:
		fail("Regaining focus must leave the game paused")
	menu.resume()
	if menu.is_menu_open() or tree.paused:
		fail("Resume must unpause")
	_despawn(menu)
	tree.paused = false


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
