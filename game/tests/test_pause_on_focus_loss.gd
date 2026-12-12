extends RefCounted
## Losing window focus (alt-tab) opens the pause card; regaining focus never resumes (task #1350).

const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")
const DEATH_SCREEN := preload("res://ui/death/death_screen.tscn")
const ENDING_SCREEN := preload("res://ui/ending/ending_screen.tscn")
const SkillsScript := preload("res://autoload/skills.gd")
const SKILLS_PATH := "user://pause_focus_skills_test.cfg"
const PROGRESS_PATH := "user://pause_focus_progress_test.cfg"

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


## #1549: a skill terminal's Upgrades screen pauses the tree itself and sits above the pause layer.
func test_focus_and_pad_loss_with_terminal_upgrades_open_do_nothing() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", SKILLS_PATH)
	tree.root.add_child(skills)
	for pair: Array in [[Events.arena_started, &"_on_arena_started"], [Events.arena_cleared, &"_on_arena_cleared"],
			[Events.level_completed, &"_on_level_completed"], [Events.restart_requested, &"_on_restart_requested"]]:
		if (pair[0] as Signal).is_connected(Callable(skills, pair[1])):
			(pair[0] as Signal).disconnect(Callable(skills, pair[1]))
	skills.call(&"_set_open", true)
	var player := Node3D.new()
	player.add_to_group(&"player")
	tree.root.add_child(player)
	var term := SkillTerminal.new()
	term.skills = skills
	tree.root.add_child(term)
	await tree.process_frame
	var screen: Node = term.use()
	if screen == null or not term.is_open() or not tree.paused:
		fail("Setup: the terminal must open its Upgrades screen and pause")
	else:
		menu._on_window_focus_lost()
		if menu.is_menu_open():
			fail("Focus loss must not open the pause card under a terminal's Upgrades screen")
		menu._on_joy_connection_changed(0, false)
		if menu.is_menu_open():
			fail("A lost pad must not open the pause card under a terminal's Upgrades screen")
		(screen as UpgradesScreen).close()
		await tree.process_frame
		if tree.paused or menu.is_menu_open():
			fail("Closing the terminal's Upgrades must resume play with no pause card")
	tree.paused = false
	for node: Node in [term, player, skills]:
		tree.root.remove_child(node)
		node.free()
	DirAccess.remove_absolute(SKILLS_PATH)
	_despawn(menu)


## #1549: the ending card after Level 5 pauses the tree itself and sits above the pause layer.
func test_focus_and_pad_loss_with_ending_card_up_do_nothing() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = await _spawn()
	DirAccess.remove_absolute(PROGRESS_PATH)
	var save := Progress.new(PROGRESS_PATH)
	if Events.level_completed.is_connected(save._on_level_completed):
		Events.level_completed.disconnect(save._on_level_completed)
	var ending := ENDING_SCREEN.instantiate() as EndingScreen
	ending.allow_scene_change = false
	ending.progress = save
	tree.root.add_child(ending)
	await tree.process_frame
	ending.open(312.4)
	await tree.process_frame
	if not ending.is_open() or not tree.paused:
		fail("Setup: the ending card must open and pause")
	menu._on_window_focus_lost()
	if menu.is_menu_open():
		fail("Focus loss must not open the pause card under the ending card")
	menu._on_joy_connection_changed(0, false)
	if menu.is_menu_open():
		fail("A lost pad must not open the pause card under the ending card")
	tree.root.remove_child(ending)
	ending.free()
	DirAccess.remove_absolute(PROGRESS_PATH)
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
