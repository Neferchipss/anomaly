extends Node3D
## Proof for #2234. Copy 1: the real Slanted Bazaar with the table served. Copy 2, 100 m east: the same
## with all four shot, so its board shows GOOD CALL. Panels of the comic are shot from `?panel` copies.

const BAZAAR := preload("res://levels/level3/l3_a1_slanted_bazaar.tscn")
const PANELS: Array[String] = ["hand", "fingers", "words", "glass1", "glass4"]


func _ready() -> void:
	L3IcedTea.reset_run()
	L3IcedTea.ordered_this_run = true
	add_child(BAZAAR.instantiate())
	var second: Node3D = BAZAAR.instantiate()
	second.position.x = 100.0
	add_child(second)
	await get_tree().physics_frame
	var tea := second.get_node("IcedTea") as L3IcedTea
	for g in tea.glasses():
		g.apply_damage(10.0, null)
	(tea.get_node("Board") as Node3D).rotation.y = PI
	L3IcedTea.reset_run()
