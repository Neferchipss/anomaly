class_name L3C3BBlastBreach
extends Node3D
## Level 3 connector C3B (#393): the Blast Breach. The satchel bandolier lies beside a collapsed roadblock
## (`SatchelPickup`, contract `tool-unlocks`); ahead, a cracked barricade (`CrackedBarricade`) opens only to a
## satchel blast, and a 6.5 m balcony teaches the ~8 m blast-jump (side stair = the fallback). Ends on a
## billboard overlook above the plaza (`A2Frame`). `SecretBillboardCatwalk` marks the later secret.

## Tools the player owns when this connector starts: grapple and the volley from C3A; satchel is still locked.
const TOOLS_ON_ENTRY: Array[StringName] = [&"grapple", &"volley"]


func apply_entry_tools(player: Node) -> void:
	var unlocks: Node = player.get_node_or_null(^"ToolUnlocks")
	if unlocks != null:
		# A replay also brings every tool the save has earned (#1074).
		var kit: Array[StringName] = TOOLS_ON_ENTRY.duplicate()
		for tool: StringName in ToolUnlocks.earned_tools(Progress.shared()):
			if not kit.has(tool):
				kit.append(tool)
		unlocks.call(&"start_with", kit)
