extends Node3D
## Proof capture helper (#726): keeps the real HUD's grapple chip showing one failed-press reason.

@export var reason: StringName = &"too_far"


func _process(_delta: float) -> void:
	var prompt: Node = get_tree().root.find_child("GrapplePrompt", true, false)
	if prompt != null:
		prompt.call(&"show_failure", reason)
