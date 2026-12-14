extends Node3D
## Spawned by the screenshot rig: its x position says which moment of `s04_proof` to show.


func _ready() -> void:
	_ask.call_deferred()


func _ask() -> void:
	get_parent().call(&"show_moment", roundi(position.x))
