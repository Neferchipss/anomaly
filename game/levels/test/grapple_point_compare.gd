extends Node3D
## Side-by-side comparison rig for proof captures: left = unhighlighted, right = highlighted (#9dff4a).

@onready var _unhighlighted: GrapplePoint = %UnhighlightedPoint
@onready var _highlighted: GrapplePoint = %HighlightedPoint


func _ready() -> void:
	_unhighlighted.set_highlighted(false)
	_highlighted.set_highlighted(true)
