extends Node3D
## #1926 proof: the real Level 2 with the player standing in the Plaza, so section streaming shows it.


func _ready() -> void:
	var level: Node3D = (load("res://levels/level2/level_2.tscn") as PackedScene).instantiate()
	add_child(level)
	(level.get_node(^"Player") as Node3D).global_position = Vector3(0.0, -9.2, -101.0)
