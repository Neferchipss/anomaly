extends RefCounted
## Every level with the HUD also has one working pause menu (task #708).

const LEVELS := [
	"res://levels/level1/level_1.tscn",
	"res://levels/level2/level_2.tscn",
	"res://levels/level3/level_3.tscn",
]
const DEATH_SCREEN := preload("res://ui/death/death_screen.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_each_level_has_exactly_one_pause_menu_that_toggles() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for path: String in LEVELS:
		tree.paused = false
		var level: Node = (load(path) as PackedScene).instantiate()
		tree.root.add_child(level)
		await tree.process_frame
		var menus: Array[Node] = level.find_children("*", "PauseMenu", true, false)
		if menus.size() != 1:
			fail("%s: expected exactly one PauseMenu, found %d" % [path, menus.size()])
		else:
			_send_pause()
			await tree.process_frame
			if not tree.paused or not menus[0].call("is_menu_open"):
				fail("%s: pause action did not pause" % path)
			_send_pause()
			await tree.process_frame
			if tree.paused or menus[0].call("is_menu_open"):
				fail("%s: second pause action did not resume" % path)
		tree.paused = false
		tree.root.remove_child(level)
		level.free()
		await tree.process_frame


func test_pause_ignored_while_death_screen_open() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.paused = false
	var level: Node = (load(LEVELS[0]) as PackedScene).instantiate()
	tree.root.add_child(level)
	await tree.process_frame
	var menus: Array[Node] = level.find_children("*", "PauseMenu", true, false)
	var deaths: Array[Node] = level.find_children("*", "DeathScreen", true, false)
	var death: Node
	if deaths.is_empty():
		death = DEATH_SCREEN.instantiate()
		level.add_child(death)
		await tree.process_frame
	else:
		death = deaths[0]
	death.call("open")
	await tree.process_frame
	_send_pause()
	await tree.process_frame
	if menus.is_empty() or menus[0].call("is_menu_open"):
		fail("Pause menu opened over the death screen")
	tree.paused = false
	tree.root.remove_child(level)
	level.free()
	await tree.process_frame


func _send_pause() -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = &"pause"
		ev.pressed = pressed
		Input.parse_input_event(ev)
