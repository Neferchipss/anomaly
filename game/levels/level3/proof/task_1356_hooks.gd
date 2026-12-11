extends Node3D
## #1356 proof: the L3 A2 plaza as loaded, then `arena_cleared` fired after a fixed frame count so the screenshot rig's
## second shot is taken after the clear (the exit shutter has risen and Grapple_NE_Ledge is enabled again).

const PLAZA := preload("res://levels/level3/l3_a2_overpass_plaza.tscn")
const CLEAR_AT_FRAME := 34

var _frame: int = 0


func _ready() -> void:
	add_child(PLAZA.instantiate())


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == CLEAR_AT_FRAME:
		Events.arena_cleared.emit(&"l3_a2_overpass_plaza")
