extends Node3D
## Proof scene (#748): the Brute holds the end of its charge wind-up, head down, with the ink-dust
## streak laid along the locked charge line on the floor. AI is off so the still is stable.

const BruteScene := preload("res://enemies/brute/brute.tscn")


func _ready() -> void:
	var b: Node3D = BruteScene.instantiate()
	b.set("ai_enabled", false)
	b.set("apply_gravity", false)
	add_child(b)
	await get_tree().process_frame
	await get_tree().process_frame
	var visual: Node = b.call(&"get_visual")
	visual.call(&"set_charge_windup", 0.9)
	visual.call(&"set_charge_streak", true, Tune.data.brute_charge_max_m, 0.85)
