class_name ToolPickup
extends "res://pickups/pickup.gd"
## Contract `tool-unlocks`: touch it and the player owns `tool` (`&"grapple"`, `&"volley"`
## or `&"satchel"`). Calls `ToolUnlocks.unlock` and frees itself.

@export var tool: StringName = &"grapple"


func pickup_amount() -> float:
	return 1.0


func _try_collect(body: Node3D, _amount: float) -> bool:
	var unlocks: Node = body.get_node_or_null(^"ToolUnlocks")
	if unlocks == null:
		return false
	unlocks.call(&"unlock", tool)
	return true
