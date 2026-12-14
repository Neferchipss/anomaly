extends RefCounted
## Temporary diagnostic for #2165. Not committed.

const ChargeScript := preload("res://player/abilities/satchel_charge.gd")


func test_diag() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node = (load("res://levels/level1/l1_a1_dry_cistern.tscn") as PackedScene).instantiate()
	tree.root.add_child(level)
	for i: int in 20:
		await tree.physics_frame
	var claw_scene: PackedScene = load("res://enemies/jackal_claw/jackal_claw.tscn")
	var claws: Array[Node3D] = []
	for i: int in 3:
		var t0: int = Time.get_ticks_usec()
		var claw := claw_scene.instantiate() as Node3D
		var t1: int = Time.get_ticks_usec()
		level.add_child(claw)
		print("[diag] claw %d instantiate %.1f add %.1f" % [i, (t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0])
		claw.global_position = Vector3(i * 2.0, 0.5, 0.0)
		claws.append(claw)
	for i: int in 30:
		await tree.physics_frame
	for round_i: int in 2:
		var origin: Vector3 = claws[round_i].global_position
		var t: int = Time.get_ticks_usec()
		ChargeScript.spawn_blast_flash(level, origin, 5.0)
		t = _lap("flash", t)
		var shape := SphereShape3D.new()
		shape.radius = 5.0
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = Transform3D(Basis.IDENTITY, origin)
		query.collide_with_areas = true
		(level as Node3D).get_world_3d().direct_space_state.intersect_shape(query, 64)
		t = _lap("shape query", t)
		_emit(Events.hit_landed, [claws[round_i], origin, Vector3.UP, 50.0, false, false])
		var health: Node = claws[round_i].get_node(^"Damageable")
		t = Time.get_ticks_usec()
		health.call(&"apply_damage", 100000.0, null, false)
		t = _lap("kill", t)
		_emit(Events.explosion, [origin, 5.0, 10.0, null])
		for i: int in 30:
			await tree.physics_frame
	level.queue_free()


func _emit(sig: Signal, args: Array) -> void:
	for c: Dictionary in sig.get_connections():
		var callable: Callable = c["callable"]
		var t: int = Time.get_ticks_usec()
		callable.callv(args)
		_lap("%s %s.%s" % [sig.get_name(), callable.get_object(), callable.get_method()], t)


func _lap(what: String, from: int) -> int:
	var now: int = Time.get_ticks_usec()
	print("[diag] %s %.1f ms" % [what, (now - from) / 1000.0])
	return now
