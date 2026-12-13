extends Node3D
## Proof capture only (#1791): each real level with a stand-in player at its skill terminal, so the prompt
## shows. Follows the screenshot rig's shot index: 0 Level 1, 1 Level 2, 2 Level 3.

const SkillsScript := preload("res://autoload/skills.gd")
const PATH := "user://level_terminals_proof.cfg"

var _rig: Node
var _skills: Node
var _level: Node3D
var _applied: int = -1


func _ready() -> void:
	_rig = get_parent()
	while _rig != null and _rig.name != "ScreenshotRig":
		_rig = _rig.get_parent()
	DirAccess.remove_absolute(PATH)
	_skills = SkillsScript.new()
	_skills.set(&"save_path", PATH)
	add_child(_skills)
	_skills.call(&"_set_open", true)


func _physics_process(_delta: float) -> void:
	var index: int = 0 if _rig == null else maxi(int(_rig.get(&"_shot_index")), 0)
	if index == _applied:
		return
	_applied = index
	# The level's own player camera takes over on load: keep the rig's.
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _level != null:
		_level.free()
	_level = (load("res://levels/level%d/level_%d.tscn" % [index + 1, index + 1]) as PackedScene).instantiate() as Node3D
	add_child(_level)
	var term := get_tree().get_first_node_in_group(SkillTerminal.GROUP) as SkillTerminal
	term.skills = _skills
	var spot: Vector3 = term.global_position + term.global_basis.z * 1.8
	var stand_in := Node3D.new()
	stand_in.add_to_group(&"player")
	_level.add_child(stand_in)
	stand_in.global_position = spot
	# The real player is what section streaming follows: bring it here, out of the picture.
	var player := _level.get_node("Player") as Node3D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.visible = false
	player.global_position = spot
	for layer: Node in _level.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	if camera != null:
		camera.make_current()
