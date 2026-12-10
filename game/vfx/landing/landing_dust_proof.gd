extends Node3D
## Proof stage for #723: a small jump (left), a long fall (middle) and a blast-jump landing (right),
## re-fired every 18 frames so any screenshot catches puffs mid-life. Prints the per-frame script cost.

var _frame: int = 0


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame % 18 == 1:
		Events.player_landed.emit(&"blast", Vector3(4, 0, 0), 1.0)
		Events.player_landed.emit(&"other", Vector3(0, 0, 0), 1.2)
		Events.player_landed.emit(&"jump", Vector3(-4, 0, 0), 0.35)
	if _frame == 40:
		var dust: Node3D = $LandingDust
		Events.player_landed.emit(&"blast", Vector3(4, 0, 0), 1.2)
		var t0: int = Time.get_ticks_usec()
		for i in 1000:
			dust._process(0.0)
		var msg: String = "LANDING_DUST_COST_US_PER_FRAME %.1f (16 live puffs, script only)" % (float(Time.get_ticks_usec() - t0) / 1000.0)
		print(msg)
		var f := FileAccess.open("res://proof_out/cost723.txt", FileAccess.WRITE)
		if f:
			f.store_string(msg)
