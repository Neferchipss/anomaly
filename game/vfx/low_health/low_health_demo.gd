extends Node3D
## Proof scene for #692: the test arena plus the low-health warning. Health is 100 until frame 60,
## then drops to 20 (the vignette and heartbeat start).

const WarningScript := preload("res://vfx/low_health/low_health_warning.gd")

var _frames: int = 0


func _ready() -> void:
	var arena: Node = load("res://levels/test/test_arena.tscn").instantiate()
	add_child(arena)
	add_child(WarningScript.new())
	Events.player_health_changed.emit(100.0, 100.0)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 60:
		Events.player_health_changed.emit(20.0, 100.0)
