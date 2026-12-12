extends Node3D
## Proof stage for #1291: three Multi-F viewmodels (pistol, rifle, volley) frozen mid-parry-bash,
## 5 m apart, so the capture rig can look at each from behind and see the gun thrust forward.

const ARENA := preload("res://levels/test/test_arena.tscn")
const GUN := preload("res://weapons/multi_f/multi_f.tscn")
const MODES: Array[StringName] = [&"pistol", &"rifle", &"volley"]


func _ready() -> void:
	add_child(ARENA.instantiate())
	for i: int in MODES.size():
		var gun: Node3D = GUN.instantiate()
		add_child(gun)
		gun.position = Vector3(-5.0 + 5.0 * i, 1.6, -4.0)
		gun.set_mode(MODES[i])
		gun.start_bash()
		gun._bash_tween.pause()
		gun._bash_tween.custom_step(0.07)
