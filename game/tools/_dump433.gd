extends SceneTree
# Scratch tool (task #433): prints solid CSG boxes of a scene whose z range overlaps [zmin, zmax].


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var packed: PackedScene = load(args[0])
	var inst: Node3D = packed.instantiate()
	root.add_child(inst)
	await process_frame
	_walk(inst, float(args[1]), float(args[2]))
	quit()


func _walk(n: Node, zmin: float, zmax: float) -> void:
	if n is CSGBox3D and n.use_collision:
		var b: CSGBox3D = n
		var c: Vector3 = b.global_position
		var s: Vector3 = b.size
		if c.z + s.z * 0.5 >= zmin and c.z - s.z * 0.5 <= zmax:
			print("%s c=(%.1f,%.1f,%.1f) s=(%.1f,%.1f,%.1f)" % [b.get_path(), c.x, c.y, c.z, s.x, s.y, s.z])
	for ch in n.get_children():
		_walk(ch, zmin, zmax)
