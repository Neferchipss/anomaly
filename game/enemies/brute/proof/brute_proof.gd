extends Node3D
## Proof scene (#375): left Brute holds a frozen white-hot spin-up; right Brute has had its feed drum
## shot off. AI is off so the stills are stable; the real state machine is covered by test_brute.gd.

const BruteScene := preload("res://enemies/brute/brute.tscn")


func _ready() -> void:
	var left: Node3D = BruteScene.instantiate()
	left.set("ai_enabled", false)
	left.set("apply_gravity", false)
	left.position = Vector3(-5.0, 0.0, 0.0)
	add_child(left)
	var right: Node3D = BruteScene.instantiate()
	right.set("ai_enabled", false)
	right.set("apply_gravity", false)
	right.position = Vector3(5.0, 0.0, 0.0)
	add_child(right)
	await get_tree().process_frame
	await get_tree().process_frame
	left.call(&"get_visual").call(&"set_spinup", 1.0)
	var drum: Node = right.call(&"get_drum_hitbox")
	for _i: int in 3:
		drum.call(&"hit", 60.0, null)
		await get_tree().create_timer(0.06, true, false, true).timeout
