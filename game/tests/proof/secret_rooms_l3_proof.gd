extends Node3D
## #2325 proof scene: the real Level 3 with its secret rooms opened, for the screenshot rig.


func _ready() -> void:
	var lvl: Node = (load("res://levels/level3/level_3.tscn") as PackedScene).instantiate()
	add_child(lvl)
	await get_tree().create_timer(0.5).timeout
	for node: Node in lvl.find_children("*", "Node3D", true, false):
		if node is SecretPocket:
			(node as SecretPocket).open()
