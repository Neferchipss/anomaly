class_name ArenaHookUnlock
extends Node
## Turns a GrapplePoint on when its arena is cleared (Task #384: the Hanging Derrick exit hook).
## The hook starts `enabled = false` in the scene; this node flips it on `Events.arena_cleared`.

@export var arena_id: StringName = &""
@export var target: NodePath


func _ready() -> void:
	Events.arena_cleared.connect(_on_arena_cleared)


func _exit_tree() -> void:
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)


func _on_arena_cleared(cleared_id: StringName) -> void:
	if cleared_id != arena_id:
		return
	var hook: Node = get_node_or_null(target)
	if hook != null:
		hook.set("enabled", true)
