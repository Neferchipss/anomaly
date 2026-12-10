extends Node3D
## Proof scene for #828: C1A Sunlit Ridge on first load. Its lamps are lit with no arena cleared.


func _ready() -> void:
	var packed: PackedScene = load("res://levels/level1/l1_c1a_sunlit_ridge.tscn")
	add_child(packed.instantiate())
