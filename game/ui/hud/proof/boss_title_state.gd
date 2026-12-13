extends Node3D
## Proof capture helper: starts the (hand-driven) final boss fight on the bus so the HUD shows
## the pips and the title card at its hold.


func _ready() -> void:
	var counts: Array[int] = [4, 3, 4]
	Events.boss_started.emit(counts)
