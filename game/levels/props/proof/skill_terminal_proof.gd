extends Node3D
## Proof capture only (#1186): the real L2 Cable Catwalk with a stand-in player at its skill terminal.
## Follows the screenshot rig's shot index: 0 the prompt, 1 the Upgrades screen opened from the terminal.

const SkillsScript := preload("res://autoload/skills.gd")
const PATH := "user://skill_terminal_proof.cfg"

var _rig: Node
var _term: SkillTerminal
var _applied: int = -1


func _ready() -> void:
	_rig = get_parent()
	while _rig != null and _rig.name != "ScreenshotRig":
		_rig = _rig.get_parent()
	if _rig != null:
		_rig.process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.remove_absolute(PATH)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", PATH)
	add_child(skills)
	skills.call(&"award", &"proof", 4)
	skills.call(&"_on_arena_started", &"l2_a1_crusher_pit")
	skills.call(&"_on_arena_cleared", &"l2_a1_crusher_pit")
	var level: Node3D = (load("res://levels/level2/l2_c2b_cable_catwalk.tscn") as PackedScene).instantiate() as Node3D
	add_child(level)
	_term = level.get_node("SkillTerminal") as SkillTerminal
	_term.skills = skills
	var player := Node3D.new()
	player.add_to_group(&"player")
	add_child(player)
	player.global_position = _term.global_position + Vector3(0.0, 0.0, 1.8)


func _physics_process(_delta: float) -> void:
	if _rig == null or _term == null:
		return
	var index: int = int(_rig.get(&"_shot_index"))
	if index == _applied or index < 0:
		return
	_applied = index
	if index == 1 and not _term.is_open():
		_term.use()
