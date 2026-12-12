extends SceneTree


func _init() -> void:
	var m: Node3D = load("res://art/weapons/glb_loader.gd").new()
	m.set("glb_path", "res://art/enemies/jackal_claw/jackal_claw.glb")
	root.add_child(m)
	await process_frame
	var mask := m.find_child("mask", true, false) as MeshInstance3D
	print("AABB ", mask.get_aabb(), " surf ", mask.mesh.get_surface_count())
	var arr: Array = mask.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	print("verts ", v.size())
	var bins := {}
	for p in v:
		var k := "z%.2f y%.2f" % [snappedf(p.z, 0.05), snappedf(p.y, 0.05)]
		if p.x < 0.0:
			continue
		bins[k] = bins.get(k, 0) + 1
	var ks := bins.keys()
	ks.sort()
	for k in ks:
		print(k, " ", bins[k])
	quit()
