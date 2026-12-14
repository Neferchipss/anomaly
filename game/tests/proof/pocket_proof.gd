extends Node3D
## #2295 proof scene: the real Level 1 with its secret pockets opened, for the screenshot rig.


func _ready() -> void:
	var lvl: Node = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	add_child(lvl)
	await get_tree().create_timer(0.5).timeout
	for node: Node in lvl.find_children("*", "Node3D", true, false):
		if node is SecretPocket:
			(node as SecretPocket).open()
