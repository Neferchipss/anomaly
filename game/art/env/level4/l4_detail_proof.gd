extends Node3D
## Proof scene (#1031): both Level 4 arenas side by side (A2 moved 200 m along x), player and HUD removed,
## for the before/after stills of the hand-painted walls, cover and floors.

const A1 := preload("res://levels/level4/l4_a1_checkpoint_rampart.tscn")
const A2 := preload("res://levels/level4/l4_a2_killing_yard.tscn")


func _ready() -> void:
	var a1: Node3D = A1.instantiate()
	var a2: Node3D = A2.instantiate()
	a2.position = Vector3(200.0, 0.0, 0.0)
	for arena: Node3D in [a1, a2]:
		add_child(arena)
		for n: String in ["Player", "HUD"]:
			var node: Node = arena.get_node_or_null(n)
			if node != null:
				arena.remove_child(node)
				node.free()
