extends Node3D
## Proof scene for #1515: the assembled Level 2 with the HUD off. Shots taken from a camera x ending in .01 open
## the side task first (what the release pad does), so each view is captured locked and then open.

var _level: Node3D


func _ready() -> void:
	_level = (load("res://levels/level2/level_2.tscn") as PackedScene).instantiate() as Node3D
	add_child(_level)
	(_level.get_node("HUD") as CanvasLayer).visible = false
	# the player stands in the Plaza, out of shot, so the streaming shows that piece
	var player: Node3D = _level.get_node("Player") as Node3D
	player.global_position = Vector3(-15.0, -9.2, -95.0)
	player.process_mode = Node.PROCESS_MODE_DISABLED


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and is_equal_approx(fposmod(cam.global_position.x, 1.0), 0.01):
		_level.call(&"open_loopback")
