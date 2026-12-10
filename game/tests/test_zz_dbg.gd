extends RefCounted
var _failed: Array[String] = []
func fail(_m: String) -> void:
	pass
func test_dbg() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path in ["res://levels/level1/level_1.tscn", "res://levels/level2/level_2.tscn"]:
		var inst: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(inst)
		await tree.physics_frame
		await tree.physics_frame
		var p: Node3D = inst.get_node("Player")
		print("DBG ", path.get_file(), " ", p.global_position)
		var q := PhysicsShapeQueryParameters3D.new()
		var s := SphereShape3D.new()
		s.radius = 1.6
		q.shape = s
		q.transform = Transform3D(Basis(), Vector3(0, 1.0, 0))
		q.collision_mask = 0xFFFFF
		for r in inst.get_world_3d().direct_space_state.intersect_shape(q, 32):
			var co = r["collider"]
			if co == null:
				print("DBG   hit null rid ", r["rid"])
			else:
				print("DBG   hit ", co.get_path(), " ", co.get_class(), " layer ", co.collision_layer)
		tree.root.remove_child(inst)
		inst.free()
		for i: int in 3:
			await tree.physics_frame
