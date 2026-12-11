extends Node3D
## Proof scene for #930: the assembled Level 5 with its HUD hidden, so the shots show the machine-floor
## dressing under the game's lighting.


func _ready() -> void:
	var lvl: Node3D = load("res://levels/level5/level_5.tscn").instantiate()
	add_child(lvl)
	await get_tree().process_frame
	var hud: Node = lvl.get_node_or_null(^"HUD")
	if hud != null:
		hud.set("visible", false)
