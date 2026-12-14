class_name ToolUnlocks
extends Node
## Contract `tool-unlocks`: which of the grapple, volley gun and satchel the player owns.
## Default is everything unlocked; a level calls `start_with()` to set the kit it begins with.

const GRAPPLE := &"grapple"
const VOLLEY := &"volley"
const SATCHEL := &"satchel"
const ToolShow := preload("res://pickups/tool_show.gd")
const ALL: Array[StringName] = [GRAPPLE, VOLLEY, SATCHEL]

## True while a restored tool's `tool_unlocked` is being emitted: pickup fanfare stays quiet (#2342).
static var restoring: bool = false

var _unlocked: Dictionary = {GRAPPLE: true, VOLLEY: true, SATCHEL: true}


func is_unlocked(tool: StringName) -> bool:
	return bool(_unlocked.get(tool, false))


## Idempotent: `Events.tool_unlocked` fires only the first time. `quiet` is for a loaded save: no hand and no
## pickup sound; the signal still fires.
func unlock(tool: StringName, quiet: bool = false) -> void:
	if not ALL.has(tool) or is_unlocked(tool):
		return
	_unlocked[tool] = true
	# the hand takes it and shows it (#2299)
	var owner_node: Node = get_parent()
	if owner_node != null and not quiet:
		ToolShow.present(owner_node.get_node_or_null(^"Camera") as Node3D, tool)
	restoring = quiet
	Events.tool_unlocked.emit(tool)
	restoring = false


## Sets exactly this set as unlocked. Emits nothing.
func start_with(tools: Array[StringName]) -> void:
	for id: StringName in ALL:
		_unlocked[id] = tools.has(id)


## The tools the story has given the player so far: the grapple once Level 1 is finished, the volley
## gun and satchel once Level 2 is. A replay adds these to the level's own start kit (#1074).
static func earned_tools(progress: Progress) -> Array[StringName]:
	var earned: Array[StringName] = []
	if progress == null:
		return earned
	if progress.is_completed(&"level_1"):
		earned.append(GRAPPLE)
	if progress.is_completed(&"level_2"):
		earned.append(VOLLEY)
		earned.append(SATCHEL)
	return earned


## True when `tool` may be used by whoever `from` belongs to. A player without a
## `ToolUnlocks` node (mock carriers, bare test rigs) has everything.
static func allows(from: Node, tool: StringName) -> bool:
	var node: Node = from
	while node != null:
		var found: Node = node.get_node_or_null(^"ToolUnlocks")
		if found is ToolUnlocks:
			return (found as ToolUnlocks).is_unlocked(tool)
		node = node.get_parent()
	return true
