extends RefCounted
## #2298: the mouse in Upgrades opened from the Level Clear card. Real mouse events in a 1280x720
## viewport: the pointer picks the node under it, not the card behind, a click buys, the card is
## hidden meanwhile, and the live demo does not grab the mouse (which warps the pointer).

const CLEAR := preload("res://ui/level_clear/level_clear_screen.tscn")
const SkillsScript := preload("res://autoload/skills.gd")
const PlayerScript := preload("res://player/player.gd")
const TEST_PATH := "user://upgrades_mouse_test.cfg"
const PROGRESS_PATH := "user://upgrades_mouse_progress.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int = 3) -> void:
	for i: int in n:
		await _tree().process_frame


func _move(view: SubViewport, at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	motion.relative = Vector2(1, 0)
	view.push_input(motion, true)
	await _frames()


func _click(view: SubViewport, at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = at
		event.global_position = at
		view.push_input(event, true)
		await _frames()


func _centre(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func test_upgrades_over_level_clear_takes_the_mouse() -> void:
	var real_progress: Progress = Progress._shared
	Progress._shared = Progress.new(PROGRESS_PATH)
	Progress.shared().reset()
	DirAccess.remove_absolute(TEST_PATH)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", TEST_PATH)
	_tree().root.add_child(skills)
	skills.call(&"award", &"test", 6)
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	_tree().root.add_child(view)
	var card: LevelClearScreen = CLEAR.instantiate()
	card.allow_scene_change = false
	view.add_child(card)
	view.notify_mouse_entered()
	card.open(&"level_1", 161.4)
	await _frames(20)
	var upgrades := card.open_upgrades() as UpgradesScreen
	upgrades.skills = skills
	upgrades.close()
	card.upgrades_scene_path = LevelClearScreen.UPGRADES_SCENE_PATH
	await _frames()
	if not (card.get_node("%Root") as Control).visible:
		fail("the card did not come back when Upgrades closed")
	upgrades = card.open_upgrades() as UpgradesScreen
	upgrades.skills = skills
	upgrades.call(&"_refresh")
	await _frames()

	if (card.get_node("%Root") as Control).visible:
		fail("LEVEL CLEAR shows behind Upgrades")
	for id: StringName in [&"hawk", &"slow_burn", &"quick_hands"]:
		var node: Button = upgrades.card(id)
		await _move(view, _centre(node))
		var hovered: Control = view.gui_get_hovered_control()
		if hovered == null or not (hovered == node or node.is_ancestor_of(hovered)):
			fail("pointer over %s picks %s" % [id, hovered.get_path() if hovered else "nothing"])
		if upgrades.demo_skill != id:
			fail("hovering %s shows the demo of %s" % [id, upgrades.demo_skill])
	await _click(view, _centre(upgrades.card(&"quick_hands")))
	if not skills.call(&"owns", &"quick_hands"):
		fail("a mouse click on Quick Hands did not buy it")

	var demo := upgrades.get_node("%Demo") as DemoPlayer
	var body := demo.stage().get(&"player") as Player
	var script := body.get_script() as GDScript
	if script == PlayerScript or script.source_code.contains("mouse_mode"):
		fail("the demo's player grabs the mouse, which warps the pointer on every hover")

	upgrades.close()
	view.queue_free()
	skills.queue_free()
	_tree().paused = false
	Progress._shared = real_progress
	DirAccess.remove_absolute(TEST_PATH)
	DirAccess.remove_absolute(PROGRESS_PATH)
	await _frames()
