extends RefCounted
## #2368: A on the Upgrades screen at a skill terminal acts on release, so the A that presses BACK
## is over before the tree unpauses and Nine does not jump. Pad events go through `Input`, as a real
## pad's do, and a pausable probe polls `jump` the way `player.gd` does.

const SkillsScript := preload("res://autoload/skills.gd")
const TEST_PATH := "user://terminal_pad_back_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_back_on_release_does_not_jump() -> void:
	var rig: Dictionary = await _open_at_terminal()
	var screen: UpgradesScreen = rig["screen"]
	var probe: Node = rig["probe"]
	(screen.get_node("%BackButton") as Button).grab_focus()

	await _pad_a(true)
	if not is_instance_valid(screen) or not screen.is_open() or not _tree().paused:
		fail("the screen closed on the A press")
	await _pad_a(false)
	if is_instance_valid(screen) and screen.is_open():
		fail("the screen is still open after A was released on BACK")
	if _tree().paused:
		fail("the tree is still paused after BACK")
	if probe.get(&"ticks") == 0:
		fail("the probe never ran unpaused, so the jump was not checked")
	if probe.get(&"jumped"):
		fail("jump was just pressed on the unpaused tree: Nine hops")
	_drop(rig)


func test_a_on_a_card_buys_and_refunds_once() -> void:
	var rig: Dictionary = await _open_at_terminal()
	var screen: UpgradesScreen = rig["screen"]
	var skills: Node = rig["skills"]
	screen.card(&"quick_hands").grab_focus()
	var free: int = skills.call(&"points_free")

	await _pad_a(true)
	if skills.call(&"owns", &"quick_hands"):
		fail("the card bought on the A press")
	await _pad_a(false)
	if not skills.call(&"owns", &"quick_hands") or int(skills.call(&"points_free")) >= free:
		fail("A on a card did not buy it")
	await _pad_a(true)
	await _pad_a(false)
	if skills.call(&"owns", &"quick_hands") or int(skills.call(&"points_free")) != free:
		fail("a second A did not take the skill off once")

	# A release with no press on this screen (A held from before) does nothing.
	await _pad_a(false)
	if skills.call(&"owns", &"quick_hands") or not screen.is_open():
		fail("a stray A release acted")
	# Focus moved while A was held: neither plate is pressed.
	await _pad_a(true)
	(screen.get_node("%BackButton") as Button).grab_focus()
	await _pad_a(false)
	if skills.call(&"owns", &"quick_hands") or not screen.is_open():
		fail("A acted although focus moved before the release")
	screen.close()
	_drop(rig)


func _pad_a(pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	# Two ticks, so a screen that closed has been unpaused for the probe to see.
	await _tree().physics_frame
	await _tree().physics_frame


## A real `SkillTerminal` with a private `Skills`, used by a player standing at it.
func _open_at_terminal() -> Dictionary:
	var tree := _tree()
	DirAccess.remove_absolute(TEST_PATH)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", TEST_PATH)
	tree.root.add_child(skills)
	for pair: Array in [[Events.arena_started, &"_on_arena_started"], [Events.arena_cleared, &"_on_arena_cleared"],
			[Events.level_completed, &"_on_level_completed"], [Events.restart_requested, &"_on_restart_requested"]]:
		(pair[0] as Signal).disconnect(Callable(skills, pair[1]))
	skills.call(&"award", &"test", 2)
	skills.call(&"_set_open", true)

	var player := Node3D.new()
	player.add_to_group(&"player")
	tree.root.add_child(player)
	var term := SkillTerminal.new()
	term.skills = skills
	tree.root.add_child(term)

	var probe_script := GDScript.new()
	probe_script.source_code = "extends Node\nvar ticks: int = 0\nvar jumped: bool = false\n" \
			+ "func _physics_process(_delta: float) -> void:\n\tticks += 1\n" \
			+ "\tjumped = jumped or Input.is_action_just_pressed(&\"jump\")\n"
	probe_script.reload()
	var probe := Node.new()
	probe.set_script(probe_script)
	probe.process_mode = Node.PROCESS_MODE_PAUSABLE
	tree.root.add_child(probe)

	var screen := term.use() as UpgradesScreen
	if screen == null:
		fail("the terminal did not open the Upgrades screen")
	await tree.process_frame
	return {"skills": skills, "player": player, "term": term, "probe": probe, "screen": screen}


func _drop(rig: Dictionary) -> void:
	_tree().paused = false
	Input.action_release(&"jump")
	for key: String in ["probe", "term", "player", "skills"]:
		var node: Node = rig[key]
		node.get_parent().remove_child(node)
		node.free()
	DirAccess.remove_absolute(TEST_PATH)
