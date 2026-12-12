extends Node3D
## Proof scene for #928: one grapple anchor, highlighted, on a 4 m wall, seen from 25 m away.

const ANCHOR := preload("res://levels/props/grapple_point.tscn")


func _ready() -> void:
	var anchor: Node3D = ANCHOR.instantiate()
	add_child(anchor)
	anchor.position = Vector3(0.0, 2.5, 0.05)
	if anchor.has_method("set_highlighted"):
		anchor.call("set_highlighted", true)
