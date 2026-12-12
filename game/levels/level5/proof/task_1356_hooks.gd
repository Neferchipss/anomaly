extends Node3D
## #1356 proof: L5 Furnace Foundry as loaded (exit shutter down, Grapple_North_West sealed dark), then `arena_cleared`
## fired after a fixed frame count so the rig's second shot shows the hook lit and the shutter risen.

const FOUNDRY := preload("res://levels/level5/l5_a1_furnace_foundry.tscn")
const CLEAR_AT_FRAME := 45

var _frame: int = 0


func _ready() -> void:
	add_child(FOUNDRY.instantiate())


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == CLEAR_AT_FRAME:
		Events.arena_cleared.emit(&"l5_a1_furnace_foundry")
