extends RefCounted
## #1034: Level 5 prop bands on real UVs, and the sliced decals placed in the foundry and boss arenas.

const Detail := preload("res://art/env/level5/l5_detail.gd")
const Decals := preload("res://art/env/level5/l5_decals.gd")
const PropUv := preload("res://art/env/level5/l5_prop_uv.gd")
const Mats := preload("res://art/env/level5/l5_wreck_mats.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_pipes_machinery_bands_exist() -> void:
	for id: String in ["machine", "conduit", "bundle"]:
		if not Detail.BANDS.has(id):
			fail("missing band " + id)
			continue
		var b: Array = Detail.BANDS[id]
		if b[0] != "l5_trim_pipes_machinery" or float(b[2]) <= float(b[1]) or float(b[2]) > 1024.0:
			fail("band %s is wrong" % id)
		if float(b[6]) < 0.6 or float(b[6]) > 0.8:
			fail("band %s strength %s outside 0.6-0.8" % [id, b[6]])


func test_prop_meshes_get_metric_uvs_without_new_triangles() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(2.0, 1.0, 0.5)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.3
	cyl.bottom_radius = 0.3
	cyl.height = 4.0
	for m: PrimitiveMesh in [box, cyl]:
		var out: Mesh = PropUv.metric(m)
		var a: Array = out.surface_get_arrays(0)
		var b: Array = m.get_mesh_arrays()
		if (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() != (b[Mesh.ARRAY_INDEX] as PackedInt32Array).size():
			fail("triangle count changed")
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var u_max := 0.0
		for v: Vector2 in uv:
			u_max = maxf(u_max, absf(v.x))
		if m is BoxMesh and (u_max < 0.99 or u_max > 1.01):
			fail("box UV not in metres (max u %f)" % u_max)
		if m is CylinderMesh and u_max < 1.9:
			fail("cylinder u should run along the 4 m axis, max u %f" % u_max)


func test_prop_materials_use_uv_mode() -> void:
	for mat: ShaderMaterial in [Mats.rusty(), Mats.piston(), Mats.rail(), Mats.rib(), Mats.rib_dark()]:
		var p := Mats.as_prop(mat)
		if not bool(p.get_shader_parameter("detail_uv_mode")):
			fail("prop material not in uv mode")
		if float(p.get_shader_parameter("detail_strength")) <= 0.0:
			fail("prop material has no detail strength")
	if Mats.rib().get_shader_parameter("detail_uv_mode") == true:
		fail("the wall version must stay in world mode")


func test_decal_tables_and_images() -> void:
	for which: String in ["a1", "boss"]:
		var rows: Array = Decals.rows(which)
		if rows.size() < 7 or rows.size() > 10:
			fail("%s has %d decals, wanted about 8" % [which, rows.size()])
		for r: Array in rows:
			var tex := load(Decals.DIR % r[0]) as Texture2D
			if tex == null:
				fail("%s: missing decal %s" % [which, r[0]])
				continue
			var img := tex.get_image()
			if img.is_compressed():
				img.decompress()
			for y in range(0, img.get_height(), 3):
				for x in range(0, img.get_width(), 3):
					var c := img.get_pixel(x, y)
					if c.a < 0.5:
						continue
					# reserved colours: amber, cyan, red, acid green: all bright and saturated
					var mx := maxf(c.r, maxf(c.g, c.b))
					var mn := minf(c.r, minf(c.g, c.b))
					if mx > 0.8 and mx - mn > 0.5:
						fail("%s has a bright saturated pixel %s" % [r[0], str(c)])
						return


## A floor spawn chute stands about 2 m in front of the wall and is about 2.2 m wide: a wall decal
## placed behind one cannot be seen.
func test_foundry_wall_decals_are_not_behind_spawn_chutes() -> void:
	var root: Node = (load("res://levels/level5/l5_a1_furnace_foundry.tscn") as PackedScene).instantiate()
	for r: Array in Decals.rows("a1"):
		var pos: Vector3 = r[1]
		var normal: Vector3 = r[2]
		if absf(pos.x) < 20.0 and absf(pos.z) < 17.0:
			continue  # on cover or the floor, not on an outer wall
		for chute: Node in root.get_node("Arena/SpawnPoints").get_children():
			var at: Vector3 = (chute as Node3D).position
			var off: Vector3 = at - pos
			var in_front: float = off.dot(normal)
			if at.y > 1.0 or in_front < 0.0 or in_front > 3.0:
				continue
			var sideways: float = absf(off.dot(normal.cross(Vector3.UP)))
			if sideways < float(r[3]) * 0.5 + 1.1 * (chute as Node3D).transform.basis.get_scale().x:
				fail("%s at %s is behind %s" % [r[0], str(pos), chute.name])
	root.free()


func test_decals_load_in_the_real_arenas() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for n: String in ["res://levels/level5/l5_a1_furnace_foundry.tscn", "res://levels/level5/l5_boss_heart.tscn"]:
		var root: Node = (load(n) as PackedScene).instantiate()
		tree.root.add_child(root)
		await tree.process_frame
		var holder: Node = root.find_child("Decals", true, false)
		var count := 0
		if holder != null:
			for c: Node in holder.get_children():
				if c is Decal and (c as Decal).texture_albedo != null:
					count += 1
		if count < 7:
			fail("%s: only %d Decal nodes" % [n, count])
		root.queue_free()


## The dressed walls of the real walks: the wall panels are one unit box scaled per instance, so UVs in
## metres would stretch the texture; they stay in world mode. The pipe band only goes on round meshes.
func test_wall_panels_and_plates_are_not_stretched_or_piped() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for n: String in ["res://levels/level5/l5_c5a_breach_intake.tscn", "res://levels/level5/l5_c5b_spine_catwalk.tscn"]:
		var root: Node = (load(n) as PackedScene).instantiate()
		tree.root.add_child(root)
		await tree.process_frame
		var wall: Node = root.find_child("WallPlates", true, false)
		if wall == null:
			fail("%s: no WallPlates" % n)
		else:
			for c: Node in wall.get_children():
				var mmi := c as MultiMeshInstance3D
				if mmi == null or not (mmi.multimesh.mesh is BoxMesh) or (mmi.multimesh.mesh as BoxMesh).size != Vector3.ONE:
					continue  # the pipe stacks
				if (mmi.material_override as ShaderMaterial).get_shader_parameter("detail_uv_mode") == true:
					fail("%s: scaled wall panels are in uv mode (stretched)" % n)
		var conduit_top: float = Detail.BANDS["conduit"][1]
		var piped := 0
		for c2: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mi := c2 as MeshInstance3D
			var sm := mi.material_override as ShaderMaterial
			if sm == null or sm.get_shader_parameter("detail_uv_mode") != true:
				continue
			if (sm.get_shader_parameter("detail_band_px") as Vector2).x != conduit_top:
				continue
			piped += 1
			var s: Vector3 = mi.mesh.get_aabb().size
			if absf(s.x - s.z) > 0.1 * maxf(s.x, s.z):
				fail("%s: the pipe band is on a plate of size %s" % [n, str(s)])
				break
		if piped == 0:
			fail("%s: no pipe wears the pipe band" % n)
		root.queue_free()
