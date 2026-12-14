extends RefCounted
## Shared set pieces for the film shots of #2200: the night sky and lights, the sand, comic materials, the
## Jackal with its tank (the Brute's rear tank strapped to its spine), tubes and glow balls.

const JackalVisual := preload("res://enemies/jackal_claw/jackal_claw_visual.gd")
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const BRUTE_GLB := preload("res://art/enemies/brute/brute.glb")
const SCRAP: Array[PackedScene] = [
	preload("res://art/props/sam3d/wreck_truck.tscn"), preload("res://art/props/sam3d/rubble_pile.tscn"),
	preload("res://art/props/sam3d/dead_tree.tscn"),
]

const AMBER := Color("ffb21f")
const AMBER_HOT := Color("ff7b00")
const INK := Color("141012")


static func environment(parent: Node3D, sky_top: Color, horizon: Color, ambient: Color, ambient_energy: float,
		fog: Color, fog_density: float) -> Environment:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon
	sky_mat.ground_bottom_color = fog
	sky_mat.sky_curve = 0.12
	# No sun disc: the lights are for shape, not for the sky.
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = fog_density > 0.0
	env.fog_light_color = fog
	env.fog_density = fog_density
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	return env


static func sun(parent: Node3D, rotation_deg: Vector3, color: Color, energy: float, shadows: bool = true) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = rotation_deg
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = shadows
	light.directional_shadow_max_distance = 80.0
	parent.add_child(light)
	return light


static func omni(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	parent.add_child(light)
	return light


static func comic(color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	mat.set_shader_parameter(&"albedo_color", color)
	mat.set_shader_parameter(&"specular_strength", 0.06)
	return mat


static func glow(color: Color, energy: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


static func mesh(parent: Node3D, shape: Mesh, mat: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = mat
	node.position = at
	parent.add_child(node)
	return node


static func ball(parent: Node3D, radius: float, mat: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2.0
	shape.radial_segments = 10
	shape.rings = 6
	return mesh(parent, shape, mat, at)


## A tube along `points`, rebuilt into `into` (an ImmediateMesh).
static func tube(into: ImmediateMesh, points: PackedVector3Array, radius: float) -> void:
	into.clear_surfaces()
	into.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: int = 6
	var rings: Array = []
	for i: int in points.size():
		var along: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side: Vector3 = along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
		var up: Vector3 = side.cross(along).normalized()
		var ring := PackedVector3Array()
		for k: int in sides:
			var a: float = TAU * k / sides
			ring.append(side * cos(a) + up * sin(a))
		rings.append(ring)
	for i: int in points.size() - 1:
		for k: int in sides:
			var n: int = (k + 1) % sides
			for v: Vector2i in [Vector2i(i, k), Vector2i(i, n), Vector2i(i + 1, k), Vector2i(i + 1, k), Vector2i(i, n),
					Vector2i(i + 1, n)]:
				var normal: Vector3 = (rings[v.x] as PackedVector3Array)[v.y]
				into.surface_set_normal(normal)
				into.surface_add_vertex(points[v.x] + normal * radius)
	into.surface_end()


## A dune floor with a few scrap silhouettes far off.
static func ground(parent: Node3D, color: Color, scrap: bool = true) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(500.0, 500.0)
	mesh(parent, plane, comic(color))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2200
	var stone := comic(color.darkened(0.35))
	for i: int in 90:
		var at := Vector3(rng.randf_range(-22.0, 22.0), 0.0, rng.randf_range(-28.0, 14.0))
		var rock: MeshInstance3D = ball(parent, rng.randf_range(0.04, 0.18), stone, at)
		rock.scale = Vector3(1.4, 0.55, 1.0)
		rock.rotation.y = rng.randf() * TAU
	if not scrap:
		return
	for i: int in 16:
		var prop := SCRAP[i % SCRAP.size()].instantiate() as Node3D
		var a: float = TAU * i / 16.0 + 0.17
		var r: float = rng.randf_range(34.0, 70.0)
		prop.position = Vector3(cos(a) * r, -0.2, sin(a) * r)
		prop.rotation.y = rng.randf() * TAU
		prop.scale = Vector3.ONE * rng.randf_range(0.9, 2.2)
		parent.add_child(prop)


static func brute_mesh(part: String) -> Mesh:
	var model: Node = BRUTE_GLB.instantiate()
	var found := model.find_child(part, true, false) as MeshInstance3D
	var out: Mesh = found.mesh if found != null else null
	model.free()
	return out


## A Jackal standing at `parent`, facing -Z, with a tank strapped to its back. Meta: "tank" (MeshInstance3D),
## "tank_glow" (StandardMaterial3D), "tank_light", "tank_parts" (everything that goes when it bursts).
static func jackal(parent: Node3D, tank_energy: float = 1.6) -> Node3D:
	var j: Node3D = JackalVisual.new()
	parent.add_child(j)
	j.process_mode = Node.PROCESS_MODE_DISABLED
	j.call(&"update_pose", 0.0, 0.0)
	var skeleton: Skeleton3D = j.call(&"get_skeleton")
	var bone: int = -1
	for name: String in ["spine_02", "spine_03", "chest", "spine_01"]:
		bone = skeleton.find_bone(name)
		if bone >= 0:
			break
	var mount := BoneAttachment3D.new()
	skeleton.add_child(mount)
	mount.bone_name = skeleton.get_bone_name(bone)
	# The tank is laid out in the Jackal's own space, then handed to the bone so it rides every clip.
	var pack := Node3D.new()
	mount.add_child(pack)
	var bone_in_jackal: Transform3D = j.global_transform.affine_inverse() * skeleton.global_transform \
			* skeleton.get_bone_global_pose(bone)
	pack.transform = bone_in_jackal.affine_inverse() * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 1.14, 0.36))

	var glass := glow(AMBER, tank_energy)
	var steel := comic(Color("4a3f42"))
	var core := CylinderMesh.new()
	core.top_radius = 0.17
	core.bottom_radius = 0.17
	core.height = 0.5
	core.radial_segments = 12
	var tank: MeshInstance3D = mesh(pack, core, glass)
	for y: float in [-0.29, -0.08, 0.13, 0.29]:
		var band := CylinderMesh.new()
		var cap: bool = absf(y) > 0.2
		band.top_radius = 0.2 if cap else 0.182
		band.bottom_radius = band.top_radius
		band.height = 0.1 if cap else 0.035
		band.radial_segments = 12
		mesh(pack, band, steel, Vector3(0.0, y, 0.0))
		for k: int in 6:
			var a: float = TAU * k / 6.0
			ball(pack, 0.022, steel, Vector3(cos(a) * (band.top_radius + 0.004), y, sin(a) * (band.top_radius + 0.004)))
	for x: float in [-0.19, 0.19]:
		var strap := BoxMesh.new()
		strap.size = Vector3(0.045, 0.66, 0.07)
		mesh(pack, strap, steel, Vector3(x, 0.0, -0.06))
	for k: int in 5:
		var a: float = lerpf(-1.2, 1.2, k / 4.0)
		var rod := BoxMesh.new()
		rod.size = Vector3(0.022, 0.5, 0.022)
		mesh(pack, rod, steel, Vector3(sin(a) * 0.178, 0.0, cos(a) * 0.178))
	var gas := CylinderMesh.new()
	gas.top_radius = 0.174
	gas.bottom_radius = 0.174
	gas.height = 0.09
	mesh(pack, gas, comic(Color("5a2408")), Vector3(0.0, 0.2, 0.0))
	var rubber := comic(Color("1f171a"))
	for x: float in [-1.0, 1.0]:
		var hose := ImmediateMesh.new()
		var points := PackedVector3Array()
		for k: int in 11:
			var u: float = k / 10.0
			points.append(Vector3(x * (0.08 + 0.24 * u), 0.33 + 0.16 * sin(u * PI) - 0.16 * u, -0.22 * u * u))
		tube(hose, points, 0.028)
		mesh(pack, hose, rubber)
	var light: OmniLight3D = omni(pack, Vector3(0.0, 0.0, 0.3), AMBER_HOT, tank_energy * 0.6, 2.2)
	j.set_meta(&"tank", tank)
	j.set_meta(&"tank_glow", glass)
	j.set_meta(&"tank_light", light)
	j.set_meta(&"tank_pack", pack)
	return j
