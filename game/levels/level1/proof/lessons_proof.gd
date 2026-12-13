extends Node3D
## Proof scene for #1955: the real Level 1 with the player kept under the capture camera, so the lessons
## run as for a new player (walking on skips the earlier steps). Past `TOOL_Z` the grapple is given.
## Saves to its own file and starts with no tools, whatever the machine's own save holds.

const ProgressScript := preload("res://player/progress.gd")
const SAVE_PATH := "user://lessons_proof.cfg"
const TOOL_Z := -200.0
const EYE_M := 1.7

var _level: Node3D


func _ready() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	_level = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate() as Node3D
	_level.name = "Level1"
	add_child(_level)
	var save := ProgressScript.new(SAVE_PATH)
	var none: Array[StringName] = []
	_level.get_node(^"Player/ToolUnlocks").call(&"start_with", none)
	get_tree().get_first_node_in_group(&"lesson_prompt").set(&"progress", save)
	_level.find_child("ToolGetCard", true, false).set(&"progress", save)
	_level.find_child("FirstUseHints", true, false).set(&"progress", save)


func _physics_process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var player := _level.get_node(^"Player") as CharacterBody3D
	if camera == null or camera.get_parent() == player or camera.global_position == Vector3.ZERO:
		return
	player.velocity = Vector3.ZERO
	player.global_position = camera.global_position - Vector3.UP * EYE_M
	player.rotation.y = camera.global_rotation.y
	if camera.global_position.z < TOOL_Z:
		player.get_node(^"ToolUnlocks").call(&"unlock", &"grapple")
