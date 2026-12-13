extends RefCounted
## #1902: losing focus while `SceneLoader` is still loading leaves the pause card open with the tree
## paused; the loader must not unpause behind it. The loaded scene is the pause menu itself, so the
## level's card is `current_scene`.

const LEVEL := "res://ui/pause/pause_menu.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_focus_loss_during_load_stays_paused_until_resume() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var loader: Node = tree.root.get_node(^"SceneLoader")
	var mouse_before: Input.MouseMode = Input.mouse_mode
	var lost_during_load: Array[bool] = [false]
	var lose_focus := func() -> void:
		lost_during_load[0] = loader.is_loading()
		tree.current_scene.call(&"_on_window_focus_lost")
	loader.set(&"force_panel", true)
	tree.scene_changed.connect(lose_focus, CONNECT_ONE_SHOT)
	loader.go(LEVEL)
	await loader.finished
	loader.set(&"force_panel", false)

	var menu: Node = tree.current_scene
	if not lost_during_load[0]:
		fail("setup: focus was not lost while the load was running")
	if menu == null or not menu.is_menu_open():
		fail("the pause card should still be open when the load finishes")
	if not tree.paused:
		fail("the tree should stay paused behind the open card")
	if menu != null:
		menu.resume()
		if menu.is_menu_open() or tree.paused:
			fail("Resume should close the card and unpause")
	Input.mouse_mode = mouse_before
	_reset(tree)


func test_load_without_focus_loss_ends_unpaused() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var loader: Node = tree.root.get_node(^"SceneLoader")
	loader.set(&"force_panel", true)
	loader.go(LEVEL)
	await loader.finished
	loader.set(&"force_panel", false)
	if tree.current_scene == null or tree.current_scene.is_menu_open():
		fail("the card should stay closed without a focus loss")
	if tree.paused:
		fail("the tree should not be paused after an ordinary load")
	_reset(tree)


func _reset(tree: SceneTree) -> void:
	tree.paused = false
	if tree.current_scene != null:
		tree.current_scene.free()
		tree.current_scene = null
