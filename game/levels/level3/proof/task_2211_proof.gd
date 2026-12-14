extends Node3D
## Proof for #2211: the real Slanted Bazaar twice, 100 m apart. In the second copy all four iced teas are
## shot, so its board shows GOOD CALL.

const BAZAAR := preload("res://levels/level3/l3_a1_slanted_bazaar.tscn")


func _ready() -> void:
	add_child(BAZAAR.instantiate())
	var second: Node3D = BAZAAR.instantiate()
	second.position.x = 100.0
	add_child(second)
	await get_tree().physics_frame
	var tea := second.get_node("IcedTea") as L3IcedTea
	for g in tea.glasses():
		g.apply_damage(10.0, null)
	(tea.get_node("Board") as Node3D).rotation.y = PI
