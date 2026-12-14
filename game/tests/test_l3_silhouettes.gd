extends RefCounted
## #2293: the Slanted Bazaar and Overpass Plaza must not read as plain boxes: shapes stand off the big walls, the
## wall tops are uneven, and there is ground and town beyond the walls on every side. None of it may eat into the
## navmesh or bring the town inside the arena.

const BAZAAR := "res://levels/level3/l3_a1_slanted_bazaar.tscn"
const PLAZA := "res://levels/level3/l3_a2_overpass_plaza.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _verts(scene: Node3D, mesh_name: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var mi := scene.get_node_or_null("Silhouettes/" + mesh_name) as MeshInstance3D
	if mi == null:
		fail("%s: no Silhouettes/%s mesh" % [scene.name, mesh_name])
		return out
	for s: int in mi.mesh.get_surface_count():
		out.append_array(mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


func _open(path: String) -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await tree.physics_frame
	return scene


func _close(scene: Node3D) -> void:
	scene.get_parent().remove_child(scene)
	scene.free()


func test_exit_wall_has_shapes_and_a_torn_top() -> void:
	var scene: Node3D = await _open(BAZAAR)
	var near: PackedVector3Array = _verts(scene, "Near")
	# the flat brick wall at the bottom of the street (face z -22.16, |x| 1.6..5): things must stand off it
	var deepest := 0.0
	var tops: Dictionary = {}  # metre of x -> highest point on that wall
	for v: Vector3 in near:
		if absf(v.x) > 1.6 and absf(v.x) < 5.0 and v.z > -22.16 and v.z < -21.0 and v.y < 4.0:
			deepest = maxf(deepest, v.z + 22.16)
		if absf(v.x) > 2.0 and absf(v.x) < 13.0 and v.z < -22.0 and v.z > -23.2:
			var bin: int = floori(v.x)
			tops[bin] = maxf(float(tops.get(bin, -99.0)), v.y)
	if deepest < 0.45:
		fail("exit end wall: deepest shape stands only %.2f m off the face" % deepest)
	var lo := 99.0
	var hi := -99.0
	for y: float in tops.values():
		lo = minf(lo, y)
		hi = maxf(hi, y)
	if tops.size() < 12 or hi - lo < 1.0:
		fail("exit end wall top is level: %d metres covered, %.2f m of difference" % [tops.size(), hi - lo])
	_close(scene)


func test_town_beyond_the_walls_on_every_side() -> void:
	# [scene, sectors that must hold buildings (3 m or more above the arena floor), inner half extents]
	for row: Array in [[BAZAAR, [0, 3, 4, 7], Vector2(14.0, 30.0)], [PLAZA, [0, 3, 4, 5, 6, 7],Vector2(23.0, 20.0)]]:
		var scene: Node3D = await _open(row[0])
		var far: PackedVector3Array = _verts(scene, "Far")
		var seen: Dictionary = {}
		var half: Vector2 = row[2]
		var inside := 0
		for v: Vector3 in far:
			if absf(v.x) < half.x and absf(v.z) < half.y:
				inside += 1
			elif v.y > 5.0:
				seen[posmod(floori(atan2(v.z, v.x) / (TAU / 8.0)), 8)] = true
		for sector: int in row[1]:
			if not seen.has(sector):
				fail("%s: no building beyond the walls in sector %d" % [scene.name, sector])
		if inside > 0:
			fail("%s: %d points of the outside town are inside the arena" % [scene.name, inside])
		_close(scene)


func test_buttresses_are_solid_and_off_the_navmesh() -> void:
	for path: String in [BAZAAR, PLAZA]:
		var scene: Node3D = await _open(path)
		var body: Node = scene.get_node_or_null("Silhouettes/WallButtresses")
		if body == null or body.get_child_count() < 6:
			fail("%s: expected solid buttresses and jambs" % scene.name)
			_close(scene)
			continue
		var regions: Array[Node] = scene.find_children("*", "NavigationRegion3D", true, false)
		if regions.is_empty():
			fail("%s: no navmesh region" % scene.name)
		for r: Node in regions:
			var region := r as NavigationRegion3D
			for p: Vector3 in region.navigation_mesh.get_vertices():
				var world: Vector3 = region.global_transform * p
				for c: Node in body.get_children():
					var cs := c as CollisionShape3D
					var local: Vector3 = cs.global_transform.affine_inverse() * world
					var h: Vector3 = (cs.shape as BoxShape3D).size / 2.0
					if absf(local.x) < h.x and absf(local.y) < h.y and absf(local.z) < h.z:
						fail("%s: navmesh point %s is inside %s" % [scene.name, world, cs.name])
		_close(scene)


## #2311: the sand takes no fog, so a building on it that takes the level's orange fog is a flat orange cut-out.
func test_far_town_hazes_to_the_sand_not_the_orange_fog() -> void:
	var near_shader: Shader = load("res://art/env/level3/bazaar_surface.gdshader")
	for path: String in [BAZAAR, PLAZA]:
		var scene: Node3D = await _open(path)
		var far := scene.get_node_or_null("Silhouettes/Far") as MeshInstance3D
		var near := scene.get_node_or_null("Silhouettes/Near") as MeshInstance3D
		if far == null or near == null:
			fail("%s: missing Silhouettes/Near or Far" % scene.name)
			_close(scene)
			continue
		var sands: Array[Color] = []
		var buildings: Array[ShaderMaterial] = []
		for s: int in far.mesh.get_surface_count():
			var m: Material = far.mesh.surface_get_material(s)
			var flat := m as StandardMaterial3D
			if flat != null and flat.disable_fog:
				sands.append(flat.albedo_color)
			elif m is ShaderMaterial:
				buildings.append(m as ShaderMaterial)
		if sands.is_empty() or buildings.is_empty():
			fail("%s: expected unfogged sand and buildings in the far town" % scene.name)
		for m: ShaderMaterial in buildings:
			# writing FOG in fragment() replaces the level's fog for this material
			if not m.shader.code.contains("FOG = vec4(haze_color"):
				fail("%s: a far building still takes the level's orange fog" % scene.name)
				break
			var haze: Variant = m.get_shader_parameter("haze_color")
			if haze == null or not sands.has(haze as Color):
				fail("%s: far haze colour %s is not the sand's %s" % [scene.name, haze, sands])
				break
		for s: int in near.mesh.get_surface_count():
			var nm := near.mesh.surface_get_material(s) as ShaderMaterial
			if nm != null and nm.shader != near_shader:
				fail("%s: the near buildings' material changed" % scene.name)
				break
		_close(scene)
