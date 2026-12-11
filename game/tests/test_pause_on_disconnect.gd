extends RefCounted
## A lost controller pauses the game (pause card opens); reconnecting never unpauses;
## a death screen that is open keeps its own screen and the pause card stays shut (task #1090).

const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")
const DEATH_SCREEN := preload("res://ui/death/death_screen.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_disconnect_pauses_and_reconnect_keeps_it_paused() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()

	Input.joy_connection_changed.emit(0, false)
	await tree.process_frame
	if not menu.is_menu_open() or not tree.paused:
		fail("Pad disconnect must open the pause card and pause the tree (open=%s paused=%s)" % [menu.is_menu_open(), tree.paused])
	tree.paused = false  # restore: the menu's own pause path is covered elsewhere

	menu.resume()
	await tree.process_frame
	Input.joy_connection_changed.emit(0, true)
	await tree.process_frame
	if menu.is_menu_open() or tree.paused:
		fail("Pad reconnect must not open the pause card or pause the tree (open=%s paused=%s)" % [menu.is_menu_open(), tree.paused])

	_despawn(menu)
	tree.paused = false


func test_disconnect_while_death_screen_open_does_not_open_pause_card() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	var death: Node = DEATH_SCREEN.instantiate()
	tree.root.add_child(death)
	await tree.process_frame
	death.call("open")
	await tree.process_frame

	Input.joy_connection_changed.emit(0, false)
	await tree.process_frame
	if menu.is_menu_open():
		fail("Pad disconnect must not open the pause card over an open death screen")

	tree.root.remove_child(death)
	death.free()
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
