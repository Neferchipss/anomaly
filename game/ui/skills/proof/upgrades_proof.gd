extends Node3D
## Proof capture only: the real pause menu / Upgrades screen over a private `Skills` save.
## `state`: &"mixed", &"fork", &"fight" (greyed entry), &"fresh", &"half" or &"full".

const PauseMenuScene := preload("res://ui/pause/pause_menu.tscn")
const SkillsScript := preload("res://autoload/skills.gd")
const PATH := "user://skills_proof.cfg"

@export var state: StringName = &"mixed"


func _ready() -> void:
	var node: Node = get_parent()
	while node != null:
		if node.name == "ScreenshotRig":
			node.process_mode = Node.PROCESS_MODE_ALWAYS
		node = node.get_parent()
	# Let the previous shot's menu leave first: it unpauses the tree on its way out.
	await get_tree().process_frame
	await get_tree().process_frame

	DirAccess.remove_absolute(PATH)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", PATH)
	add_child(skills)
	var points: Dictionary = {&"mixed": 12, &"fresh": 3, &"half": 16, &"full": 25}
	skills.call(&"award", &"proof", points.get(state, 9))
	skills.call(&"_on_level_completed", &"level_2", 60.0)
	skills.call(&"_on_arena_started", &"l3_a1_slanted_bazaar")
	if state != &"fight":
		skills.call(&"_on_arena_cleared", &"l3_a1_slanted_bazaar")
	var picks: Array[StringName] = [&"quick_hands", &"scavenger", &"hang_time"]
	if state == &"fork":
		picks = [&"quick_hands", &"scavenger", &"chain_feed", &"deadeye"]
	elif state == &"fresh":
		picks = []
	elif state == &"half":
		picks = [&"quick_hands", &"scavenger", &"chain_feed", &"deadeye", &"hang_time", &"slow_burn"]
	elif state == &"full":
		picks = []
		for def: Dictionary in SkillTree.NODES:
			picks.append(def["id"])
	for id: StringName in picks:
		skills.call(&"buy", id)
	if state == &"mixed":
		_add_player_without_satchel()

	var menu: Node = PauseMenuScene.instantiate()
	menu.set(&"skills", skills)
	add_child(menu)
	menu.call(&"pause")
	if state == &"fight":
		(menu.get_node(^"%UpgradesButton") as Button).grab_focus()
		return
	menu.call(&"open_upgrades")
	if state == &"fork":
		(menu.get_node(^"%UpgradesScreen").call(&"card", &"domino") as Button).grab_focus()


## A story point where the satchel hasn't been handed over yet.
func _add_player_without_satchel() -> void:
	var script := GDScript.new()
	script.source_code = "extends Node\nfunc is_unlocked(tool: StringName) -> bool:\n\treturn tool != &\"satchel\"\n"
	script.reload()
	var player := Node.new()
	var unlocks := Node.new()
	unlocks.set_script(script)
	unlocks.name = "ToolUnlocks"
	player.add_child(unlocks)
	var rage := Node.new()
	rage.name = "Rage"
	rage.set_script(_ticking_script())
	player.add_child(rage)
	player.add_to_group(&"player")
	add_child(player)


## `Skills` counts Rage as given while the node physics-processes.
func _ticking_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends Node\nfunc _physics_process(_delta: float) -> void:\n\tpass\n"
	script.reload()
	return script
