extends Node3D
## Proof scene for #929: the assembled Level 1 with its own sun and sky, HUD hidden, so the shots show the
## scavenger camp dressing under the game's lighting.


func _ready() -> void:
	var lvl: Node3D = load("res://levels/level1/level_1.tscn").instantiate()
	add_child(lvl)
	await get_tree().process_frame
	var hud: Node = lvl.get_node_or_null(^"HUD")
	if hud != null:
		hud.set("visible", false)
	var player: Node = lvl.get_node_or_null(^"Player")
	if player != null:
		player.process_mode = Node.PROCESS_MODE_DISABLED
