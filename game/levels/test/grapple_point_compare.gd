extends Node3D
## Side-by-side comparison rig for proof captures: left = unhighlighted, right = highlighted (#9dff4a).

const GrapplePointScript := preload("res://levels/props/grapple_point.gd")

@onready var _unhighlighted: Node3D = %UnhighlightedPoint
@onready var _highlighted: Node3D = %HighlightedPoint


func _ready() -> void:
	if _unhighlighted is GrapplePointScript:
		_unhighlighted.set_highlighted(false)
	if _highlighted is GrapplePointScript:
		_highlighted.set_highlighted(true)
