extends SceneTree


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var s: Node = load("res://levels/level5/l5_boss_heart.tscn").instantiate()
	root.add_child(s)
	for i: int in 6:
		await physics_frame
	var h: Node = s.get_heart()
	var c: Node = h.core
	print("core ", c.global_position, " rot ", c._body.rotation.y)
	for i: int in 3:
		print("valve ", i, " ", c.get_valve_hitbox(i).global_position)
	print("player spawn ", s.get_node("PlayerSpawn").global_position, " trigger ", s.get_node("FightTrigger").global_position)
	print("shutter ", s.get_entry_shutter().global_position)
	for chute: Node in s.get_spawn_chutes():
		print("chute ", chute.global_position)
	quit()
