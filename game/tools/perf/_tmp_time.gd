extends SceneTree


func _init() -> void:
	_run.call_deferred()


func _ms(from: int) -> float:
	return (Time.get_ticks_usec() - from) / 1000.0


func _run() -> void:
	await process_frame
	var holder := Node3D.new()
	root.add_child(holder)
	for path: String in ["res://enemies/jackal_claw/hero_shot.tscn", "res://enemies/jackal_pouncer/hero_shot.tscn", "res://enemies/brute/hero_shot.tscn", "res://enemies/herald/hero_shot.tscn", "res://enemies/scrap_kite/hero_shot.tscn", "res://vfx/skills/comet_shockwave.tscn"]:
		var keep: PackedScene = null
		for i: int in 3:
			var a: int = Time.get_ticks_usec()
			var packed := load(path) as PackedScene
			var load_ms: float = _ms(a)
			a = Time.get_ticks_usec()
			var n: Node = packed.instantiate()
			holder.add_child(n)
			var add_ms: float = _ms(a)
			print("[t] %d %s load=%.0f add=%.0f" % [i, path.trim_prefix("res://"), load_ms, add_ms])
			await process_frame
			n.free()
			keep = packed
			packed = null
			await process_frame
		keep = null
	quit()
