extends Node3D
## Proof scene for #901: the assembled Level 2 with its own sun and sky, HUD hidden, so the shots show the
## junkyard dressing under the game's lighting.


func _ready() -> void:
	var lvl: Node3D = load("res://levels/level2/level_2.tscn").instantiate()
	add_child(lvl)
	await get_tree().process_frame
	var hud: Node = lvl.get_node_or_null(^"HUD")
	if hud != null:
		hud.set("visible", false)
