extends Node3D
## Proof rig for #1509: Level 1 with the (frozen, so no arena triggers) player kept under the shot camera,
## because section streaming (#779) only draws the pieces around the player.

var _player: Node3D = null


func _ready() -> void:
	var level: Node = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	add_child(level)
	_player = level.get_node("Player") as Node3D
	_player.process_mode = Node.PROCESS_MODE_DISABLED


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and not _player.is_ancestor_of(cam):
		_player.global_position = cam.global_position
