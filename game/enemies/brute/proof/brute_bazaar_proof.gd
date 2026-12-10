extends Node3D
## Proof (#848): a Brute standing in the Level 3 Slanted Bazaar, spawned by the screenshot rig (task-848.json).
## `mode` "idle": gatling spun up (white-hot), drum and tank intact. "collapse": caught mid-death-fall.
## AI is off so the stills are stable; the state machine is covered by test_brute.gd.

const BruteScene := preload("res://enemies/brute/brute.tscn")

@export var mode: String = "idle"


func _ready() -> void:
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	brute.set("apply_gravity", false)
	add_child(brute)
	await get_tree().process_frame
	await get_tree().process_frame
	var visual: BruteVisual = brute.call(&"get_visual")
	if mode == "collapse":
		visual.break_drum()
		visual.detonate_tank()
		visual.play_death(true)
	else:
		visual.set_spinup(0.8)
