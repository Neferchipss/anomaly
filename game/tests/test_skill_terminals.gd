extends RefCounted
## #1186: the skill terminals in Levels 2, 4 and 5 open the Upgrades tree when you stand at one and
## press the button, show a prompt only near it, and stay dead while the tree is closed (a fight).

const SkillsScript := preload("res://autoload/skills.gd")
const TEST_PATH := "user://skill_terminals_test.cfg"
const CONNECTORS: Dictionary = {
	"L2 C2B": ["res://levels/level2/l2_c2b_cable_catwalk.tscn", "SkillTerminal"],
	"L4 C4B": ["res://levels/level4/l4_c4b_armory_gallery.tscn", "Geometry/Story/SkillTerminalStub"],
	"L5 C5B": ["res://levels/level5/l5_c5b_spine_catwalk.tscn", "SkillTerminal"],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_each_connector_has_a_working_terminal() -> void:
	var tree := _tree()
	DirAccess.remove_absolute(TEST_PATH)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", TEST_PATH)
	tree.root.add_child(skills)
	for pair: Array in [[Events.arena_started, &"_on_arena_started"], [Events.arena_cleared, &"_on_arena_cleared"],
			[Events.level_completed, &"_on_level_completed"], [Events.restart_requested, &"_on_restart_requested"]]:
		if (pair[0] as Signal).is_connected(Callable(skills, pair[1])):
			(pair[0] as Signal).disconnect(Callable(skills, pair[1]))
	var player := Node3D.new()
	player.add_to_group(&"player")
	tree.root.add_child(player)

	for label: String in CONNECTORS:
		var scene: Node3D = (load(CONNECTORS[label][0]) as PackedScene).instantiate() as Node3D
		tree.root.add_child(scene)
		await tree.process_frame
		var term := scene.get_node_or_null(CONNECTORS[label][1]) as SkillTerminal
		if term == null:
			fail("%s: no SkillTerminal prop at %s" % [label, CONNECTORS[label][1]])
			tree.root.remove_child(scene)
			scene.free()
			continue
		term.skills = skills
		skills.call(&"_set_open", true)
		# Far: no prompt, no use.
		player.global_position = term.global_position + Vector3(0.0, 0.0, 30.0)
		await tree.process_frame
		var prompt := term.get_node("Prompt") as Label3D
		if prompt.visible or term.can_use() or term.use() != null:
			fail("%s: the prompt or the terminal works from 30 m away" % label)
		# Near: prompt shows, with the button glyph.
		player.global_position = term.global_position + Vector3(0.0, 0.0, 1.5)
		await tree.process_frame
		if not prompt.visible:
			fail("%s: no prompt near the terminal" % label)
		if not prompt.text.containsn("upgrades") or prompt.text.begins_with("?"):
			fail("%s: prompt text is '%s'" % [label, prompt.text])
		# In a fight: no prompt, nothing happens.
		skills.call(&"_set_open", false)
		await tree.process_frame
		if prompt.visible or term.use() != null or tree.paused:
			fail("%s: the terminal reacts during a fight" % label)
		# Out of a fight: opens the Upgrades screen, tree paused.
		skills.call(&"_set_open", true)
		await tree.process_frame
		var screen: Node = term.use()
		if screen == null or not (screen is UpgradesScreen) or not (screen as UpgradesScreen).is_open():
			fail("%s: using the terminal did not open the Upgrades screen" % label)
		elif not tree.paused:
			fail("%s: the world keeps running behind the Upgrades screen" % label)
		else:
			var before: Vector3 = player.global_position
			(screen as UpgradesScreen).close()
			await tree.process_frame
			if tree.paused or term.is_open() or player.global_position != before:
				fail("%s: closing the screen did not hand control back where the player stood" % label)
		tree.paused = false
		tree.root.remove_child(scene)
		scene.free()
	tree.paused = false
	tree.root.remove_child(player)
	player.free()
	tree.root.remove_child(skills)
	skills.free()
	DirAccess.remove_absolute(TEST_PATH)
