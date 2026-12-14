extends Node3D
## Spawned by the screenshot rig (one per shot): asks the proof scene above it for a moment.

@export var closing: bool = false
@export var at_s: float = 0.0


func _ready() -> void:
	get_parent().call_deferred(&"show_moment", closing, at_s)
