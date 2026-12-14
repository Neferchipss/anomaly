extends RefCounted
## Temporary diagnostic for #2165. Not committed.

var _failed: Array[String] = []


func test_diag() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node = (load("res://levels/level1/l1_a1_dry_cistern.tscn") as PackedScene).instantiate()
	tree.root.add_child(level)
	for i: int in 20:
		await tree.physics_frame
	var player: Node3D = level.find_child("Player", true, false) as Node3D
	var satchel: Node = null
	for n: Node in player.find_children("*", "", true, false):
		if n.has_method(&"has_live_charge"):
			satchel = n
	print("[diag] satchel ", satchel)
	var claw_scene: PackedScene = load("res://enemies/jackal_claw/jackal_claw.tscn")
	for round_i: int in 3:
		var claw := claw_scene.instantiate() as Node3D
		level.add_child(claw)
		claw.global_position = player.global_position + Vector3(2.5, 0.2, -2.5)
		for i: int in 60:
			await tree.physics_frame
		var t: int = Time.get_ticks_usec()
		var thrown: Variant = satchel.call(&"press")
		print("[diag] throw %s %.1f" % [thrown, (Time.get_ticks_usec() - t) / 1000.0])
		for i: int in 60:
			await tree.physics_frame
		if is_instance_valid(claw):
			var charge: Node3D = satchel.get(&"_live_charge")
			if charge != null:
				charge.global_position = claw.global_position + Vector3(0.5, 0.3, 0.0)
		t = Time.get_ticks_usec()
		var ok: Variant = satchel.call(&"detonate")
		print("[diag] detonate %s %.1f" % [ok, (Time.get_ticks_usec() - t) / 1000.0])
		for i: int in 8:
			t = Time.get_ticks_usec()
			await tree.physics_frame
			print("[diag]  tick after %.1f" % ((Time.get_ticks_usec() - t) / 1000.0))
		for i: int in 90:
			await tree.physics_frame
	level.queue_free()
