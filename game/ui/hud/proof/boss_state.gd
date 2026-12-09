extends Node3D
## Proof capture helper: drives the HUD's BossPips by hand (no boss exists yet).

@export var phase: int = 1
@export var destroyed: int = 0


func _ready() -> void:
	var pips := get_tree().root.find_child("BossPips", true, false) as BossPips
	if pips == null:
		return
	var counts: Array[int] = [4, 3, 4]
	pips.on_boss_started(counts)
	if phase > 1:
		pips.on_boss_phase_changed(phase)
	for i: int in range(destroyed):
		pips.on_boss_weakpoint_destroyed(&"part", counts[phase - 1] - 1 - i)
