extends SceneTree
## Finds surfaces that flicker (#2259). From everywhere a player can stand it draws the same view three times with the
## camera's near plane changed a little: only surfaces fighting for the same depth change. Prints the pieces involved
## (HIT lines; `| 0.000` = the camera was inside a piece, ignore) and saves the views. Needs a window (not --headless).
##   LV=res://levels/level1/level_1.tscn OUT=L1 STEP=8 godot --path game --script res://tools/flicker_sweep.gd
const NEARS := [0.05, 0.0463, 0.0541]
func _init() -> void: _run.call_deferred()
var cam: Camera3D
var parts: Array = []
func _run() -> void:
	var lv := OS.get_environment("LV"); var out := OS.get_environment("OUT"); var step := float(OS.get_environment("STEP"))
	root.size = Vector2i(960, 540)
	var level: Node3D = (load(lv) as PackedScene).instantiate()
	root.add_child(level); current_scene = level
	for i in 150: await process_frame
	var player: Node3D = get_first_node_in_group("player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	DirAccess.make_dir_recursive_absolute("res://proof_out/flicker")
	cam = Camera3D.new(); cam.fov = 80; root.add_child(cam)
	Engine.time_scale = 0.0
	var pts: Array[Vector3] = []
	var regs := level.find_children("*", "NavigationRegion3D", true, false)
	for r: NavigationRegion3D in regs:
		var nm := r.navigation_mesh
		if nm == null: continue
		var v := nm.get_vertices()
		var cand: Array[Vector3] = []
		for i in nm.get_polygon_count():
			var poly := nm.get_polygon(i); var c := Vector3.ZERO
			for j in poly: c += v[j]
			cand.append(r.global_transform * (c / poly.size()))
			for j in poly: cand.append(r.global_transform * v[j].lerp(c / poly.size(), 0.35))
		for p in cand:
			var ok := true
			for q in pts:
				if q.distance_to(p) < step: ok = false; break
			if ok: pts.append(p)
	print("REGIONS ", regs.size(), " pts ", pts.size())
	var sp := level.get_world_3d().direct_space_state
	var zones: Array[AABB] = []
	for c: Node in level.find_children("*", "CollisionShape3D", true, false) + level.find_children("*", "CSGBox3D", true, false):
		var sz := Vector3.ZERO
		if c is CSGBox3D: sz = c.size
		elif c.shape is BoxShape3D: sz = c.shape.size
		if sz.x * sz.z < 20.0 or sz.x > 130.0 or sz.z > 130.0: continue
		zones.append(c.global_transform * AABB(-sz / 2.0, sz))
	for zb in zones:
		var gx := zb.position.x + 1.5
		while gx < zb.end.x:
			var gz := zb.position.z + 1.5
			while gz < zb.end.z:
				var q := PhysicsRayQueryParameters3D.create(Vector3(gx, zb.end.y + 1.5, gz), Vector3(gx, zb.end.y - 0.5, gz), 1)
				var h := sp.intersect_ray(q)
				if h and h.normal.y > 0.7:
					var up := PhysicsRayQueryParameters3D.create(h.position + Vector3.UP * 0.1, h.position + Vector3.UP * 2.0, 1)
					if sp.intersect_ray(up).is_empty():
						var ok := true
						for q2 in pts:
							if q2.distance_to(h.position) < step: ok = false; break
						if ok: pts.append(h.position)
				gz += 4.0
			gx += 4.0
	print("POINTS ", pts.size())
	for l in level.find_children("*", "Light3D", true, false): l.shadow_enabled = false
	var total := 0
	for pi in pts.size():
		player.global_position = pts[pi]
		cam.global_position = pts[pi] + Vector3.UP * 1.7
		cam.current = true
		for c in root.find_children("*", "CanvasLayer", true, false): c.visible = false
		player.visible = false
		for i in 12: await process_frame
		for yaw in 6:
			cam.rotation_degrees = Vector3(-14, yaw * 60, 0)
			var imgs: Array[PackedByteArray] = []; var first: Image
			for nr: float in NEARS:
				cam.near = nr
				for i in 3: await process_frame
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
				if first == null: first = im
				imgs.append(im.get_data())
			if imgs[0] == imgs[1] and imgs[0] == imgs[2]: continue
			var cells := {}; var n := 0; var a := imgs[0]; var b := imgs[1]; var c2 := imgs[2]
			for i in range(0, a.size(), 3):
				if absi(a[i]-b[i]) + absi(a[i+1]-b[i+1]) + absi(a[i+2]-b[i+2]) > 40 or absi(a[i]-c2[i]) + absi(a[i+1]-c2[i+1]) + absi(a[i+2]-c2[i+2]) > 40:
					n += 1
					var px := (i/3) % 960; var py := (i/3) / 960
					var cell := Vector2i(px/48, py/45)
					if not cells.has(cell): cells[cell] = [0, Vector2.ZERO]
					cells[cell][0] += 1; cells[cell][1] = Vector2(px, py)
			if n < 60: continue
			cam.near = 0.05
			var near_hit := false
			for ck in cells:
				if cells[ck][0] >= 12:
					var w := _who(level, cells[ck][1])
					if w != "none" and w.split("|")[1].strip_edges().split(" ")[0].to_float() < 60.0: near_hit = true; break
			if not near_hit: continue
			total += n
			var tag := "%s_%03d_%d" % [out, pi, yaw]
			first.save_png("res://proof_out/flicker/%s.png" % tag)
			var best: Array = cells.keys(); best.sort_custom(func(x, y): return cells[x][0] > cells[y][0])
			for j in mini(4, best.size()):
				if cells[best[j]][0] < 12: break
				var at: Vector2 = cells[best[j]][1]
				print("HIT ", tag, " px=", n, " cell=", cells[best[j]][0], " at=", at, " ", _who(level, at))
	print("TOTAL ", out, " ", total)
	quit()
func _collect(level: Node) -> void:
	for m: Node in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null; var x: Array[Transform3D] = []
		if m is MeshInstance3D and m.mesh: mesh = m.mesh; x = [m.global_transform]
		elif m is CSGShape3D and m.is_root_shape():
			var gm: Array = m.get_meshes()
			if gm.size() > 1: mesh = gm[1]; x = [m.global_transform]
		elif m is MultiMeshInstance3D and m.multimesh and m.multimesh.mesh:
			mesh = m.multimesh.mesh
			for i in m.multimesh.instance_count: x.append(m.global_transform * m.multimesh.get_instance_transform(i))
		if mesh == null: continue
		var tm := mesh.generate_triangle_mesh()
		if tm == null: continue
		var ab := mesh.get_aabb()
		for t in x: parts.append([m, tm, t, (t * ab).grow(0.01)])
func _who(level: Node, at: Vector2) -> String:
	if parts.is_empty(): _collect(level)
	var o := cam.project_ray_origin(at); var d := cam.project_ray_normal(at)
	var hits: Array = []
	for p in parts:
		if not is_instance_valid(p[0]) or not p[0].is_visible_in_tree(): continue
		if p[3].intersects_ray(o, d) == null: continue
		var inv: Transform3D = p[2].affine_inverse()
		var h: Dictionary = p[1].intersect_ray(inv * o, (inv.basis * d).normalized())
		if h.is_empty(): continue
		hits.append([o.distance_to(p[2] * h.position), str(level.get_path_to(p[0])), p[2] * h.position])
	hits.sort_custom(func(x, y): return x[0] < y[0])
	if hits.is_empty(): return "none"
	var s := "pos=%s" % hits[0][2]
	for h in hits:
		if h[0] - hits[0][0] > 0.25: break
		s += " | %.3f %s" % [h[0], h[1]]
	return s
