extends RefCounted
## Shape, material and light helpers for the panels of the opening comic's pages 3 and 4.

const COMIC: Shader = preload("res://shaders/comic/spatial_comic_surface.gdshader")
const COMPOSITOR: Compositor = preload("res://shaders/comic/comic_compositor.tres")
## The shared wreck scene: its model updates here by itself (#2065).
const WRECK: PackedScene = preload("res://levels/props/wreck_backdrop.tscn")
const SKY_PATH := "res://levels/sky/sky_l2.webp"

const AMBER := Color("ffb21f")
const INK := Color("141012")


static func mat(color: Color, shadow: Color = Color(0.13, 0.1, 0.14), dots: bool = true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = COMIC
	m.set_shader_parameter("albedo_color", color)
	m.set_shader_parameter("shadow_tint", shadow)
	m.set_shader_parameter("shadow_tint_strength", 0.75)
	m.set_shader_parameter("specular_strength", 0.08)
	m.set_shader_parameter("halftone_enabled", dots)
	return m


static func glow(energy: float = 1.8) -> ShaderMaterial:
	var m := mat(AMBER, INK, false)
	m.set_shader_parameter("emissive_enabled", true)
	m.set_shader_parameter("emissive_color", AMBER)
	m.set_shader_parameter("emissive_energy", energy)
	return m


static func add(parent: Node, mesh: Mesh, material: Material, pos := Vector3.ZERO,
		rot_deg := Vector3.ZERO, scale := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	node.rotation_degrees = rot_deg
	node.scale = scale
	parent.add_child(node)
	return node


static func pivot(parent: Node, pos := Vector3.ZERO, rot_deg := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	node.rotation_degrees = rot_deg
	parent.add_child(node)
	return node


static func box(parent: Node, size: Vector3, material: Material, pos := Vector3.ZERO,
		rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return add(parent, m, material, pos, rot_deg)


static func cyl(parent: Node, radius: float, height: float, material: Material, pos := Vector3.ZERO,
		rot_deg := Vector3.ZERO, top_radius := -1.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if top_radius < 0.0 else top_radius
	m.height = height
	m.radial_segments = 24
	m.rings = 1
	return add(parent, m, material, pos, rot_deg)


static func ball(parent: Node, radius: float, material: Material, pos := Vector3.ZERO,
		scale := Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 24
	m.rings = 12
	return add(parent, m, material, pos, Vector3.ZERO, scale)


## A smooth tube through `points` with one radius per point, closed with round ends.
static func tube_mesh(points: PackedVector3Array, radii: PackedFloat32Array, sides: int = 12,
		mesh: ArrayMesh = null) -> ArrayMesh:
	var p := PackedVector3Array()
	var r := PackedFloat32Array()
	var last: int = points.size() - 1
	var first_dir: Vector3 = (points[1] - points[0]).normalized()
	var last_dir: Vector3 = (points[last] - points[last - 1]).normalized()
	p.append(points[0] - first_dir * radii[0] * 0.8)
	r.append(radii[0] * 0.02)
	p.append(points[0] - first_dir * radii[0] * 0.5)
	r.append(radii[0] * 0.75)
	p.append_array(points)
	r.append_array(radii)
	p.append(points[last] + last_dir * radii[last] * 0.5)
	r.append(radii[last] * 0.75)
	p.append(points[last] + last_dir * radii[last] * 0.8)
	r.append(radii[last] * 0.02)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var side := Vector3.ZERO
	for i: int in p.size():
		var dir: Vector3 = (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
		else:
			side = (side - dir * side.dot(dir)).normalized()
		var other: Vector3 = dir.cross(side)
		for s: int in sides:
			var a: float = TAU * float(s) / float(sides)
			var n: Vector3 = side * cos(a) + other * sin(a)
			verts.append(p[i] + n * r[i])
			var cap: float = 0.0
			if i < 2:
				cap = -1.0 + i * 0.6
			elif i > p.size() - 3:
				cap = 1.0 - (p.size() - 1 - i) * 0.6
			normals.append((n * (1.0 - absf(cap)) + dir * cap).normalized())
	for i: int in p.size() - 1:
		for s: int in sides:
			var a: int = i * sides + s
			var b: int = i * sides + (s + 1) % sides
			indices.append_array(PackedInt32Array([a, a + sides, b, b, a + sides, b + sides]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	if mesh == null:
		mesh = ArrayMesh.new()
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func tube(parent: Node, points: Array, radii: Array, material: Material, sides: int = 12) -> MeshInstance3D:
	return add(parent, tube_mesh(PackedVector3Array(points), PackedFloat32Array(radii), sides), material)


## Late afternoon: the painted sunset sky (#2062) behind the horizon, the plain gradient only if it is missing.
static func environment(parent: Node, fog_begin: float = 40.0, fog_end: float = 400.0) -> void:
	var sky := Sky.new()
	sky.sky_material = sky_material()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.4, 0.45)
	env.ambient_light_energy = 0.3
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.75, 0.45, 0.35)
	env.fog_sky_affect = 0.0
	env.fog_depth_begin = fog_begin
	env.fog_depth_end = fog_end
	var world := WorldEnvironment.new()
	world.environment = env
	world.compositor = COMPOSITOR
	parent.add_child(world)


static func sky_material() -> Material:
	if ResourceLoader.exists(SKY_PATH):
		var panorama := PanoramaSkyMaterial.new()
		panorama.panorama = load(SKY_PATH) as Texture2D
		return panorama
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.2235, 0.4902, 0.5412)
	sky_mat.sky_horizon_color = Color(0.851, 0.4039, 0.2627)
	sky_mat.ground_bottom_color = Color(0.6863, 0.5765, 0.4627)
	sky_mat.ground_horizon_color = Color(0.851, 0.4039, 0.2627)
	return sky_mat


## `toward` is the direction the light travels.
static func sun(parent: Node, toward: Vector3, color: Color, energy: float, reach: float = 40.0) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = true
	light.directional_shadow_max_distance = reach
	light.transform = Transform3D(Basis.looking_at(toward.normalized()), Vector3.ZERO)
	parent.add_child(light)
	return light


## The wreck standing on the horizon `distance` metres down -Z, its red lights off.
static func wreck(parent: Node3D, distance: float, scale_factor: float, x: float = 0.0,
		hull := Color("2b1617")) -> Node3D:
	var node: Node3D = WRECK.instantiate()
	node.position = Vector3(x, 0.0, -distance)
	node.set("scale_factor", scale_factor)
	node.set("view_distance_m", distance)
	parent.add_child(node)
	_darken(node, hull)
	return node


static func _darken(node: Node, hull: Color) -> void:
	var mesh_node := node as MeshInstance3D
	if mesh_node != null and mesh_node.mesh != null:
		for i: int in mesh_node.mesh.get_surface_count():
			var material := mesh_node.get_surface_override_material(i) as ShaderMaterial
			if material != null:
				material.set_shader_parameter("lit_color", hull)
				material.set_shader_parameter("shadow_color", hull.darkened(0.45))
	for child: Node in node.get_children():
		_darken(child, hull)


## 0 before `from`, 1 after `to`, eased between.
static func ramp(t: float, from: float, to: float) -> float:
	return smoothstep(from, to, t)
