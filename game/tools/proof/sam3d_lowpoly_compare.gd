extends Node3D
## Proof scene for #928: each SAM 3D lift (left) beside its low-poly copy (right) made by
## tools/proof/sam3d_lowpoly.gd. Rows: grapple anchor (x = -3), hatch (x = 0), sealed vent (x = 3).

const PAIRS := [
	["res://art/props/sam3d/grapple_anchor.tscn", "res://levels/props/grapple_point_anchor.tscn"],
	["res://art/props/sam3d/hatch.tscn", "res://systems/secret/secret_hatch_model.tscn"],
	["res://art/props/sam3d/sealed_vent.tscn", "res://systems/secret/secret_vent_model.tscn"],
]


func _ready() -> void:
	for i: int in PAIRS.size():
		for side: int in 2:
			var node: Node3D = (load(str(PAIRS[i][side])) as PackedScene).instantiate()
			add_child(node)
			node.position = Vector3(-3.0 + 3.0 * i + (-0.6 if side == 0 else 0.6), 0.0, 0.0)
