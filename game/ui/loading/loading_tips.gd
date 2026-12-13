class_name LoadingTips
extends Resource
## The loading-screen tips (`loading_tips.tres`). Each entry is `{"text": ..., "needs": ...}`:
## `needs` is "" or the tool the player must have (`grapple`, `volley`, `satchel`, `rage`), and
## `{action}` in the text becomes the key or pad button bound to that input-map action.

const DATA_PATH := "res://ui/loading/loading_tips.tres"

@export var tips: Array[Dictionary] = []


## Tools the save says the player has: picked up (card shown) or given by a finished level.
static func owned_tools(progress: Progress) -> Array[StringName]:
	var owned: Array[StringName] = ToolUnlocks.earned_tools(progress)
	if progress == null:
		return owned
	# Rage is unlocked in a Level 1 arena, so a finished Level 1 has it.
	if progress.is_completed(&"level_1") and not owned.has(&"rage"):
		owned.append(&"rage")
	for tool: StringName in progress.tools_shown:
		if not owned.has(tool):
			owned.append(tool)
	return owned


func available(owned: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tip: Dictionary in tips:
		var needs := StringName(tip.get("needs", ""))
		if needs == &"" or owned.has(needs):
			out.append(tip)
	return out


static func format(text: String, gamepad: bool) -> String:
	var out: String = text
	var placeholder := RegEx.create_from_string("\\{(\\w+)\\}")
	for found: RegExMatch in placeholder.search_all(text):
		var label: String = InputGlyphs.get_action_label(StringName(found.get_string(1)), gamepad)
		out = out.replace(found.get_string(0), label)
	return out
