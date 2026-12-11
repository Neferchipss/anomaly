class_name ToolUnlocks
extends Node
## Contract `tool-unlocks`: which of the grapple, volley gun and satchel the player owns.
## Default is everything unlocked; a level calls `start_with()` to set the kit it begins with.

const GRAPPLE := &"grapple"
const VOLLEY := &"volley"
const SATCHEL := &"satchel"
const ALL: Array[StringName] = [GRAPPLE, VOLLEY, SATCHEL]

var _unlocked: Dictionary = {GRAPPLE: true, VOLLEY: true, SATCHEL: true}


func is_unlocked(tool: StringName) -> bool:
	return bool(_unlocked.get(tool, false))


## Idempotent: `Events.tool_unlocked` fires only the first time.
func unlock(tool: StringName) -> void:
	if not ALL.has(tool) or is_unlocked(tool):
		return
	_unlocked[tool] = true
	Events.tool_unlocked.emit(tool)


## Sets exactly this set as unlocked. Emits nothing.
func start_with(tools: Array[StringName]) -> void:
	for id: StringName in ALL:
		_unlocked[id] = tools.has(id)


## The tools the story has given the player so far (DESIGN -> Progression): the grapple once Level 2
## is finished, the volley gun and satchel once Level 3 is. Pistol and rifle are always owned.
static func earned_tools(progress: Progress) -> Array[StringName]:
	var earned: Array[StringName] = []
	if progress == null:
		return earned
	if progress.is_completed(&"level_2"):
		earned.append(GRAPPLE)
	if progress.is_completed(&"level_3"):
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
