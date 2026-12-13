extends Node3D
## Proof scene for #964 / #1716: instances a Level 1 arena without its Player and HUD, so fixed cameras can
## look at it. The arena dresses its own greybox (L1Detail.dress_arena, called by the prop scripts).

@export var arena_scene: PackedScene


func _ready() -> void:
	var arena: Node = arena_scene.instantiate()
	add_child(arena)
	for n: String in ["Player", "HUD"]:
		var node: Node = arena.get_node_or_null(n)
		if node != null:
			node.queue_free()
