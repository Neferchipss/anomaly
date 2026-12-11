class_name L2C2ARiggersGap
extends Node3D
## Level 2 connector C2A (#376): the Rigger's Gap. The player takes the grapple from a fallen rigger's perch
## (`GrapplePickup`, a real `ToolPickup`, contract `tool-unlocks`), then swings a 34 m trench with two hooks
## (16 m + 18 m). The gap starts the player without the grapple until it is earned (Level 2 finished).


func _ready() -> void:
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player == null:
		return
	var unlocks: ToolUnlocks = player.get_node_or_null(^"ToolUnlocks") as ToolUnlocks
	if unlocks != null:
		unlocks.start_with(ToolUnlocks.earned_tools(Progress.shared()))
