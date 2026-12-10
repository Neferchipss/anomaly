extends Node3D
## Proof scene for #700: the Siphon Culvert, dim until frame LIGHT_FRAME, then the first arena clear lights it.

const LIGHT_FRAME := 200

var _frames: int = 0


func _ready() -> void:
	var packed: PackedScene = load("res://levels/level1/l1_c1b_siphon_culvert.tscn")
	add_child(packed.instantiate())


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == LIGHT_FRAME:
		Events.arena_cleared.emit(&"l1_a1_dry_cistern")
