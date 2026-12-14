extends RefCounted
## Shared set pieces for the film shots of #2200: the skies and lights, the sand, comic materials, the two
## kinds of Jackal (the Pouncer carries the game's own pressure bottles), tubes and glow balls.

const Desert := preload("res://levels/cinematics/film/film_desert.gd")
const JackalVisual := preload("res://enemies/jackal_claw/jackal_claw_visual.gd")
const PouncerVisual := preload("res://enemies/jackal_pouncer/jackal_pouncer_visual.gd")
const FilmShot := preload("res://levels/cinematics/film/s02_film_shot.gd")
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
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


## The storm sky of s11 over `env`: dark top, a bruised horizon, hard-edged clouds. `flash` is lightning.
static func storm(env: Environment) -> ShaderMaterial:
	var mat: ShaderMaterial = FilmShot.shader_material(FilmShot.SKY_CODE, {
			&"top": Color("0b0a12"), &"mid": Color("2c2438"), &"horizon": Color("8a4a45"),
			&"cloud": Color("17121f"), &"cloud_amount": 0.62})
	var sky := Sky.new()
	sky.sky_material = mat
	env.sky = sky
	return mat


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
	mesh(parent, plane, Desert.draw_sand(comic(color.lightened(0.08)), 1.1))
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


## A Jackal Claw (no tank) standing at `parent`, facing -Z, its clock stopped.
static func claw(parent: Node3D) -> Node3D:
	return _stand(parent, JackalVisual.new())


## A Jackal Pouncer, the one with the two pressure bottles on its back. Metas: "bottles" (the two bottle
## meshes) and "tank_glow" (their shared ShaderMaterial).
static func pouncer(parent: Node3D) -> Node3D:
	var j: Node3D = _stand(parent, PouncerVisual.new())
	var bottles: Array[MeshInstance3D] = []
	for part: String in ["bottle_l", "bottle_r"]:
		bottles.append(j.find_child(part, true, false) as MeshInstance3D)
	j.set_meta(&"bottles", bottles)
	j.set_meta(&"tank_glow", bottles[0].get_surface_override_material(0))
	return j


static func _stand(parent: Node3D, j: Node3D) -> Node3D:
	parent.add_child(j)
	j.process_mode = Node.PROCESS_MODE_DISABLED
	j.call(&"update_pose", 0.0, 0.0)
	return j


## Where a Pouncer's bottle ("L" or "R") is now, in world space: its weak point rides the bone with it.
static func bottle_at(j: Node3D, side: String) -> Vector3:
	return (j.find_child("Bottle" + side, true, false) as Node3D).global_position


static func glow_tank(j: Node3D, energy: float) -> void:
	(j.get_meta(&"tank_glow") as ShaderMaterial).set_shader_parameter(&"emissive_energy", energy)
