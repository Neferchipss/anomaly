class_name L3C3AShantyOverpass
extends Node3D
## Level 3 connector C3A (#393): the Shanty Overpass. A cracked highway stub over the canyon street; the
## breached supply crate in a wreck pinch holds the volley gun (`VolleyPickup`, contract `tool-unlocks`).
## The Level 3 root calls `apply_entry_tools()` (or `start_with` itself) so volley stays locked until the crate.

## Tools the player owns when this connector starts (contract `tool-unlocks`: Level 3 = grapple only).
const TOOLS_ON_ENTRY: Array[StringName] = [&"grapple"]


## Locks the player's kit to what the story has given by now. `player` needs a `ToolUnlocks` child.
func apply_entry_tools(player: Node) -> void:
	var unlocks: Node = player.get_node_or_null(^"ToolUnlocks")
	if unlocks != null:
		# A replay also brings every tool the save has earned (#1074).
		var kit: Array[StringName] = TOOLS_ON_ENTRY.duplicate()
		for tool: StringName in ToolUnlocks.earned_tools(Progress.shared()):
			if not kit.has(tool):
				kit.append(tool)
		unlocks.call(&"start_with", kit)
