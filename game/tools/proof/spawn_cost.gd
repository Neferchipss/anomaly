extends Node
## Times the Jackal Claw mask paint: first call builds it, later calls reuse the cache (#926).
const Visual := preload("res://enemies/jackal_claw/jackal_claw_visual.gd")


func _ready() -> void:
	for i: int in 3:
		var t0: int = Time.get_ticks_usec()
		Visual.mask_textures()
		print("call %d mask_textures ms: %.3f" % [i + 1, (Time.get_ticks_usec() - t0) / 1000.0])
	get_tree().quit()
