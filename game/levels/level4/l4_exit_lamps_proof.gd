extends Node3D
## Proof scene (#831): both Level 4 arenas side by side (A2 offset +200 m on X), cleared on the
## first frame so the exit lamps and shutters are caught just after the clear. Not shipped.

const A1 := preload("res://levels/level4/l4_a1_checkpoint_rampart.tscn")
const A2 := preload("res://levels/level4/l4_a2_killing_yard.tscn")


func _ready() -> void:
	for scene: PackedScene in [A1, A2]:
		var arena: Node3D = scene.instantiate() as Node3D
		add_child(arena)
		if scene == A2:
			arena.position.x = 200.0
		for n: String in ["Player", "HUD", "DirectionalLight3D"]:
			var node: Node = arena.get_node_or_null(n)
			if node != null:
				arena.remove_child(node)
				node.free()
	await get_tree().process_frame
	Events.arena_cleared.emit(&"l4_a1_checkpoint_rampart")
	Events.arena_cleared.emit(&"l4_a2_killing_yard")
