extends Node3D
## Proof scene for Level 5 Arena 1 (Task #452). Not shipped. Run through the screenshot rig
## (`game/tools/shots/task-452.json`): the Foundry with both furnace vents held in their active
## phase so the steam columns show in the capture, and the HUD hidden.

const FOUNDRY := preload("res://levels/level5/l5_a1_furnace_foundry.tscn")


func _ready() -> void:
	var foundry: Node3D = FOUNDRY.instantiate() as Node3D
	add_child(foundry)
	var hud: Node = foundry.get_node_or_null(^"HUD")
	if hud is CanvasItem:
		(hud as CanvasItem).visible = false
	elif hud is CanvasLayer:
		(hud as CanvasLayer).visible = false
	# The slab is only hidden so the top-down overview can see in; its collision stays.
	var ceiling := foundry.get_node_or_null(^"Geometry/Walls/Ceiling") as Node3D
	if ceiling != null:
		ceiling.visible = false
	for v: FurnaceVent in foundry.call("get_vents"):
		v.hold_phase = true
		v.set_phase(FurnaceVent.Phase.ACTIVE, 0.8)
