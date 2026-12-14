extends Node3D
## #2262 proof: the assembled Dry Cistern, its exit door opened for real; the dust burst is held
## 0.25 s after the door unlocks so the still camera catches the same moment every run.

const HOLD_AT_S := 0.25

var _t: float = -1.0


func _physics_process(delta: float) -> void:
	var door := $Level/Arena/Doors/ExitDoor
	var puff := door.get_node("OpenDustPuff") as CPUParticles3D
	if _t < 0.0:
		puff.use_fixed_seed = true
		puff.seed = 2262
		door.unlock()
		_t = 0.0
		return
	_t += delta
	if _t >= HOLD_AT_S:
		puff.speed_scale = 0.0
		set_physics_process(false)
