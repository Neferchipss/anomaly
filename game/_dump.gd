extends SceneTree


func _init() -> void:
	var s: PackedScene = load("res://art/enemies/scrap_kite/scrap_kite_rigged_runtime.glb")
	var n: Node = s.instantiate()
	_d(n, 0)
	var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
	if ap:
		for a in ap.get_animation_list():
			var an: Animation = ap.get_animation(a)
			print("ANIM ", a, " ", an.length, " loop=", an.loop_mode, " tracks=", an.get_track_count())
		var an0: Animation = ap.get_animation(ap.get_animation_list()[0])
		for t in an0.get_track_count():
			print(an0.track_get_path(t))
	quit()


func _d(n: Node, i: int) -> void:
	var extra := ""
	if n is MeshInstance3D:
		var m := n as MeshInstance3D
		var mat: Material = m.mesh.surface_get_material(0)
		extra = " surf=%d skin=%s skel=%s mat=%s" % [m.mesh.get_surface_count(), str(m.skin != null), str(m.skeleton), mat.resource_name if mat else ""]
	if n is Skeleton3D:
		extra = " bones=" + str((n as Skeleton3D).get_bone_count())
	print("  ".repeat(i), n.name, " [", n.get_class(), "]", extra)
	for c in n.get_children():
		_d(c, i + 1)
