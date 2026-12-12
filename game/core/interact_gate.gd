class_name InteractGate
extends RefCounted
## Shared gate for the `interact` action (#1483). `interact` shares E / pad X with Grapple and
## Reload on purpose: it only has an effect while a prompt (a skill terminal) is showing. While
## any prompt is registered, a press of `interact` is consumed so the same press does not also
## grapple or reload.

static var _prompts: Array[Node] = []


static func register_prompt(node: Node) -> void:
	if node != null and not _prompts.has(node):
		_prompts.append(node)


static func unregister_prompt(node: Node) -> void:
	_prompts.erase(node)


static func is_prompt_active() -> bool:
	for i: int in range(_prompts.size() - 1, -1, -1):
		if not is_instance_valid(_prompts[i]):
			_prompts.remove_at(i)
	return not _prompts.is_empty()


static func clear() -> void:
	_prompts.clear()


## True when `interact` was pressed this frame while a prompt is showing (the press is spoken for).
static func consumes_press() -> bool:
	return is_prompt_active() and Input.is_action_just_pressed(&"interact")


## Use instead of `Input.is_action_just_pressed(action)` for actions that share a button with
## `interact` (grapple, reload): false when that press belongs to the open prompt.
static func just_pressed(action: StringName) -> bool:
	return Input.is_action_just_pressed(action) and not consumes_press()
