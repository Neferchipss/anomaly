extends Node3D
## Proof rig for #1514: the real Level 1. A shot camera left of the centre line (x < 0) sees the loop-back
## gate shut; one to the right (x > 0) sees it after the winch hook has been yanked. The frozen player
## follows the camera so section streaming draws the right pieces.

var _player: Node3D = null
var _loop: Node3D = null


func _ready() -> void:
	var level: Node = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	add_child(level)
	_player = level.get_node("Player") as Node3D
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_loop = level.get_node("LoopBack") as Node3D
	(_loop.get_node("Gate") as BlastShutter).lock(true)


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or _player.is_ancestor_of(cam):
		return
	_player.global_position = cam.global_position
	if cam.global_position.x > 0.0 and not _loop.get("is_open"):
		_loop.call("open")
		(_loop.get_node("Gate") as BlastShutter).unlock(true)
