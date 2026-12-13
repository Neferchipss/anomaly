extends RefCounted
## #1584: inside a level the Upgrades screen reads Rage the same as between levels, and an abandoned
## fight never takes back upgrades bought after it.

const SkillsScript := preload("res://autoload/skills.gd")
const PLAYER_SCENE := preload("res://player/player.tscn")
const TEST_PATH := "user://upgrades_in_level_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## The real `Skills` autoload listens to the same `Events`; mute it while a test node runs.
func _set_real_listening(listening: bool) -> void:
	var real: Node = _tree().root.get_node_or_null(^"Skills")
	if real == null:
		return
	for pair: Array in [[Events.arena_started, &"_on_arena_started"], [Events.arena_cleared, &"_on_arena_cleared"],
			[Events.level_completed, &"_on_level_completed"], [Events.restart_requested, &"_on_restart_requested"]]:
		var sig: Signal = pair[0]
		var handler := Callable(real, pair[1])
		if listening and not sig.is_connected(handler):
			sig.connect(handler)
		elif not listening and sig.is_connected(handler):
			sig.disconnect(handler)


func _spawn_skills() -> Node:
	_set_real_listening(false)
	DirAccess.remove_absolute(TEST_PATH)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", TEST_PATH)
	_tree().root.add_child(skills)
	await _tree().process_frame
	return skills


func _drop_skills(skills: Node) -> void:
	_tree().root.remove_child(skills)
	skills.free()
	DirAccess.remove_absolute(TEST_PATH)
	_set_real_listening(true)


func test_rage_reads_available_while_paused_and_locked_rage_does_not() -> void:
	var tree := _tree()
	var skills: Node = await _spawn_skills()
	var world := Node3D.new()
	var player: Node = PLAYER_SCENE.instantiate()
	# In a level `Skills` finds the player under the current scene; here the runner is the scene.
	player.add_to_group(&"player")
	world.add_child(player)
	tree.root.add_child(world)
	for i: int in 3:
		await tree.process_frame
	var rage := player.get_node_or_null(^"Rage") as Rage
	if rage == null:
		fail("Setup: the player has no Rage node")
	else:
		rage.set_unlocked(true)
		tree.paused = true
		if not skills.call(&"is_tool_available", &"rage"):
			fail("Unlocked Rage must read as available while the tree is paused (Upgrades in a level)")
		# Level 1 before A2: Rage is locked.
		rage.set_unlocked(false)
		if skills.call(&"is_tool_available", &"rage"):
			fail("Locked Rage must read as not available while paused")
		tree.paused = false
		if skills.call(&"is_tool_available", &"rage"):
			fail("Locked Rage must read as not available in play")
		rage.set_unlocked(true)
		if not skills.call(&"is_tool_available", &"rage"):
			fail("Unlocked Rage must read as available in play")
	tree.paused = false
	tree.root.remove_child(world)
	world.free()
	_drop_skills(skills)


func test_reopen_ends_the_fight_so_restart_level_keeps_new_buys() -> void:
	var skills: Node = await _spawn_skills()
	skills.call(&"award", &"test:points", 3)
	skills.call(&"_lock_for_fight")
	# Quit to the main menu mid-fight, then buy from the title screen.
	skills.call(&"reopen")
	if not skills.call(&"buy", &"quick_hands"):
		fail("Setup: quick_hands must be buyable after reopen")
	skills.call(&"restart_level")
	if not skills.call(&"owns", &"quick_hands"):
		fail("Restart Level after reopen must not take back a node bought after the abandoned fight")
	_drop_skills(skills)


func test_a_death_inside_a_fight_still_restores_the_entry_picks() -> void:
	var skills: Node = await _spawn_skills()
	skills.call(&"award", &"test:points", 3)
	skills.call(&"buy", &"quick_hands")
	skills.call(&"_lock_for_fight")
	# Something changes the picks during the fight.
	skills.call(&"_set_open", true)
	skills.call(&"refund_all")
	skills.call(&"_set_open", false)
	Events.restart_requested.emit()
	if not skills.call(&"owns", &"quick_hands"):
		fail("A death inside a fight must restore the picks held at its start")
	_drop_skills(skills)
