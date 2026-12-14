extends Node
## #2256: a level's Ledger lays a breakable cover crate over each step crate and takes over its collision
## (l3_ledger_layer.gd). The layer stores those spots itself, so here each breakable is put on its step crate
## wherever this arena has it: otherwise the crate you see can be walked through and an unseen one stands elsewhere.

const LINKS: Dictionary = {
	"CoverCrate_A1_1": "Geometry/Cover/BusHull_1_StepCrate",
	"CoverCrate_A1_2": "Geometry/Cover/BusHull_2_StepCrate",
	"CoverCrate_A1_3": "Geometry/Cover/BusHull_3_StepCrate",
}


func _ready() -> void:
	# after the level's own _ready, which moves its Ledger layer
	_align.call_deferred()


func _align() -> void:
	var piece := get_parent() as Node3D
	var level: Node = piece.get_parent() if piece != null else null
	if level == null:
		return
	for layer: Node in level.get_children():
		for crate_name: String in LINKS:
			var crate := layer.get_node_or_null(NodePath("Breakables/" + crate_name)) as Node3D
			if crate != null:
				crate.global_transform = (piece.get_node(NodePath(LINKS[crate_name])) as Node3D).global_transform
