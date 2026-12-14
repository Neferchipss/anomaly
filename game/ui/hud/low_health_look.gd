extends Node
## The Deadpump look for the HUD's `LowHealthWarning` (its parent): a black jagged edge closing in
## and the colour drained at the sides, never red or pink, so it cannot be taken for Rage. Timing,
## hysteresis, heartbeat and `reduce_flashing` stay the warning's.

const EDGE_SHADER := preload("res://ui/hud/low_health_edge.gdshader")


func _ready() -> void:
	var warning := get_parent() as LowHealthWarning
	# Under the Rage overlay (layer 0), so its red streaks stay red while the sides are drained.
	warning.layer = -1
	for child: Node in warning.get_children():
		if child is ColorRect:
			((child as ColorRect).material as ShaderMaterial).shader = EDGE_SHADER
