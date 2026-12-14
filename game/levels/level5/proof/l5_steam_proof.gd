extends Node3D
## Proof scene for task #2222. Not shipped. The Foundry with the west vent held 0.9 s into its tell
## and the east vent held in its active column, HUD hidden.

const FOUNDRY := preload("res://levels/level5/l5_a1_furnace_foundry.tscn")


func _ready() -> void:
	var foundry: Node3D = FOUNDRY.instantiate() as Node3D
	add_child(foundry)
	var hud: Node = foundry.get_node_or_null(^"HUD")
	if hud != null:
		hud.set("visible", false)
	for v: FurnaceVent in foundry.call("get_vents"):
		var west: bool = v.global_position.x < 0.0
		v.auto_cycle = false
		v.set_phase(FurnaceVent.Phase.TELL if west else FurnaceVent.Phase.ACTIVE, 0.9)
