extends Node3D
## Proof for #2293: the assembled Level 2 with every piece shown, so a fixed camera sees what the player sees
## in the Slanted Bazaar and the Overpass Plaza. The HUD and player are removed.

const LEVEL := preload("res://levels/level2/level_2.tscn")


func _ready() -> void:
	var level: Node3D = LEVEL.instantiate()
	add_child(level)
	level.set(&"_streaming", null)
	for piece: String in Level2.PIECE_ORDER:
		(level.get_node(piece) as Node3D).visible = true
	# a file `proof_out/task_2293_before` takes the added shapes out again, for a "before" from the same camera
	if FileAccess.file_exists("res://proof_out/task_2293_before"):
		for node: Node in level.find_children("Silhouettes", "Node3D", true, false):
			node.queue_free()
	for extra: String in ["Player", "HUD"]:
		var node: Node = level.get_node_or_null(extra)
		if node != null:
			node.queue_free()
