extends Node3D
## #2198: the pack's stretch of sand, shared by s01, s13 and s14 of the opening film (D-014). A shot extends this,
## builds its own actors in `_stage()` and poses them in `_pose()`. The AnimationPlayer's `shot` animation only
## drives `t`, so any time can be sought and nothing moves before the animation starts. The camera looks -Z.

const JackalVisual := preload("res://enemies/jackal_claw/jackal_claw_visual.gd")
const COMIC := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const COMPOSITOR := preload("res://shaders/comic/comic_compositor.tres")
const SKY := preload("res://levels/sky/sky_dawn.webp")

const Desert := preload("res://levels/cinematics/film/film_desert.gd")

const INK := Color("141012")
const AMBER := Color("ffb21f")
## Turns the sky so the last of the sun sits behind the pack.
const SKY_YAW_DEG := -28.0
const SHADOW := Color("3a2430")

## [prop, x, z, yaw, size, tilt], clear of where the shots put their actors.
const LEFTOVERS: Array = [
	["wreck_truck", -13.5, -31.0, 0.5, 1.2, 0.08], ["wreck_bus", 15.5, -44.0, 1.25, 1.3, -0.07],
	["dead_tree", 10.4, -30.0, 2.9, 1.25], ["dead_tree", -21.0, -47.0, 2.2, 2.0], ["wreck_truck", 27.0, -58.0, 4.0, 1.4],
	["water_tank", -27.0, -60.0, 0.3, 2.4], ["fuel_pump", 7.4, -24.0, 0.5, 1.2, 0.2],
	["wreck_truck", 3.5, -56.0, 2.4, 1.3], ["scrap_pile", -8.6, -27.0, 1.0, 1.2], ["rubble_pile", 13.0, -30.0, 2.0, 1.3],
	["tyre_stack", 5.2, -14.5, 0.2, 0.7, 0.1], ["barrel", -5.6, -13.0, 0.4, 0.8, 1.45], ["rubble_pile", -7.6, -14.5, 0.8, 0.5],
	["jerry_can", 2.5, -7.5, 0.9, 0.8, 1.2],
]

## Seconds into the shot.
@export var t: float = 0.0:
	set(value):
		var step: float = clampf(value - t, 0.0, 0.1)
		t = value
		if _ready_done:
			_pose(step)

var camera: Camera3D
var sun: DirectionalLight3D
var environment: Environment
var _ready_done: bool = false


func _ready() -> void:
	camera = get_node(^"Camera3D") as Camera3D
	camera.far = 9000.0
	_build_air()
	_build_ground()
	_stage()
	_ready_done = true
	_pose(0.0)


## Virtual: the shot's own actors.
func _stage() -> void:
	pass


## Virtual: everything at time `t`; `_delta` is the time since the last pose (0 after a backwards seek).
func _pose(_delta: float) -> void:
	pass


func _build_air() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = SKY
	var sky := Sky.new()
	sky.sky_material = panorama
	environment.sky = sky
	environment.sky_rotation = Vector3(0.0, deg_to_rad(SKY_YAW_DEG), 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.5, 0.38, 0.45)
	environment.ambient_light_energy = 0.4
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color(0.55, 0.32, 0.32)
	environment.fog_depth_begin = 30.0
	environment.fog_depth_end = 420.0
	environment.fog_sky_affect = 0.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	var world := WorldEnvironment.new()
	world.environment = environment
	world.compositor = COMPOSITOR
	add_child(world)
	# Low and behind the pack: they are cut out of the sky, with one hard edge of light.
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-11.0), deg_to_rad(148.0), 0.0)
	sun.light_color = Color(1.0, 0.62, 0.38)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)


func comic(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = COMIC
	material.set_shader_parameter(&"albedo_color", color)
	material.set_shader_parameter(&"shadow_tint", SHADOW)
	material.set_shader_parameter(&"specular_strength", 0.0)
	material.set_shader_parameter(&"roughness_value", 0.95)
	return material


func flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


func _build_ground() -> void:
	var sand: ShaderMaterial = Desert.draw_sand(comic(Color(0.62, 0.42, 0.29)), 1.1)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(4000.0, 4000.0)
	plane.material = sand
	ground.mesh = plane
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	# Dune crests, far to near; each is one dark shape against the one behind it.
	add_ridge(Vector3(-60.0, 0.0, -230.0), 260.0, 11.0, 30.0, 4, Color(0.36, 0.23, 0.24))
	add_ridge(Vector3(90.0, 0.0, -170.0), 200.0, 8.0, 24.0, 7, Color(0.38, 0.24, 0.22))
	add_ridge(Vector3(-55.0, 0.0, -95.0), 90.0, 4.2, 16.0, 2, Color(0.42, 0.27, 0.22))
	add_ridge(Vector3(48.0, 0.0, -70.0), 80.0, 3.0, 12.0, 9, Color(0.44, 0.28, 0.22))
	# Wind ripples close to the lens: low shapes for the light to cut.
	add_ridge(Vector3(-5.0, 0.0, -7.0), 16.0, 0.16, 2.4, 11, Color(0.6, 0.4, 0.27))
	add_ridge(Vector3(6.0, 0.0, -11.0), 18.0, 0.22, 3.0, 5, Color(0.58, 0.39, 0.27))
	add_ridge(Vector3(-2.0, 0.0, -30.0), 40.0, 0.5, 8.0, 8, Color(0.5, 0.33, 0.24))
	_scatter()
	_leftovers()


## Broken ripples and stones, placed the same way every time: they give the sand its distance.
func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2198
	for i: int in 46:
		var z: float = -rng.randf_range(1.6, 26.0)
		var x: float = rng.randf_range(-0.6, 0.6) * (3.0 - z)
		add_ridge(Vector3(x, 0.0, z), rng.randf_range(0.7, 3.0), rng.randf_range(0.015, 0.05),
				rng.randf_range(0.25, 0.6), i + 30, Color(0.72, 0.47, 0.3))
	var stone: ShaderMaterial = comic(Color(0.3, 0.18, 0.17))
	for i: int in 90:
		var z: float = -rng.randf_range(0.9, 24.0)
		var spot := Vector3(rng.randf_range(-0.65, 0.65) * (3.0 - z), 0.0, z)
		var rock := MeshInstance3D.new()
		var lump := SphereMesh.new()
		lump.radius = rng.randf_range(0.012, 0.05)
		lump.height = lump.radius * 1.3
		lump.radial_segments = 6
		lump.rings = 3
		rock.mesh = lump
		rock.material_override = stone
		rock.position = spot
		rock.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf())
		add_child(rock)


## What people left out here, behind the pack and beside it: a dead telegraph line, wrecks, trees and fences.
func _leftovers() -> void:
	var dark: ShaderMaterial = comic(Color(0.16, 0.10, 0.12))
	var feet := PackedVector3Array()
	for i: int in 9:
		feet.append(Vector3(-30.0 + i * 8.4, 0.0, -34.0 - 4.0 * i + 1.5 * sin(i * 2.3)))
	Desert.telegraph(self, feet, 5.2, dark, 5)
	Desert.place(self, LEFTOVERS, func(_x: float, _z: float) -> float: return 0.0)


## A dune crest `length` across, `height` high and `depth` from foot to foot, its shape fixed by `seed_value`.
func add_ridge(centre: Vector3, length: float, height: float, depth: float, seed_value: int, color: Color) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 48
	var rows: Array = []
	for i: int in steps + 1:
		var share: float = float(i) / steps
		var x: float = (share - 0.5) * length
		var taper: float = sin(share * PI)
		var top: float = height * taper * (0.75 + 0.55 * noise.get_noise_1d(share * 4.0))
		var bend: float = depth * 0.35 * noise.get_noise_1d(share * 3.0 + 20.0)
		rows.append([
			Vector3(x, -0.05, depth * 0.5 + bend), Vector3(x, top * 0.55, depth * 0.2 + bend),
			Vector3(x, maxf(top, -0.05), bend), Vector3(x, -0.05, -depth * 0.3 + bend),
		])
	for i: int in steps:
		for j: int in 3:
			var a: Vector3 = rows[i][j]
			var b: Vector3 = rows[i + 1][j]
			var c: Vector3 = rows[i + 1][j + 1]
			var d: Vector3 = rows[i][j + 1]
			for v: Vector3 in [a, b, c, a, c, d]:
				tool.add_vertex(v)
	tool.index()
	tool.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = tool.commit()
	mesh.material_override = Desert.draw_sand(comic(color), 0.5 if height > 2.0 else 2.2)
	mesh.position = centre
	add_child(mesh)


## A Jackal of the pack with its Amber tank on its back.
func add_jackal(spot: Vector3, yaw: float) -> Node3D:
	var jackal: Node3D = JackalVisual.new()
	add_child(jackal)
	jackal.position = spot
	jackal.rotation.y = yaw
	var tank := Node3D.new()
	tank.name = "Tank"
	jackal.add_child(tank)
	var glass := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.15
	capsule.height = 0.62
	glass.mesh = capsule
	var glow := flat(AMBER)
	glow.emission_enabled = true
	glow.emission = AMBER
	glow.emission_energy_multiplier = 2.2
	glass.material_override = glow
	tank.add_child(glass)
	for y: float in [-0.2, 0.0, 0.2]:
		var band := MeshInstance3D.new()
		var ring := CylinderMesh.new()
		ring.top_radius = 0.17
		ring.bottom_radius = 0.17
		ring.height = 0.07 if y == 0.0 else 0.1
		band.mesh = ring
		band.position.y = y * 1.15
		band.material_override = flat(INK)
		tank.add_child(band)
	return jackal


## Turns a Jackal into a dusk silhouette: a veil of ink over its paint, so only the tank (and eyes) glow.
func veil(jackal: Node3D, amount: float) -> void:
	var ink: StandardMaterial3D = flat(Color(0.07, 0.04, 0.06, amount))
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for node: Node in jackal.find_children("*", "MeshInstance3D", true, false):
		if not (jackal.get_node(^"Tank") as Node).is_ancestor_of(node):
			(node as MeshInstance3D).material_overlay = ink


## Two hot points where the Jackal's eyes are, hidden until asked for.
func add_eyes(jackal: Node3D) -> Node3D:
	var eyes := Node3D.new()
	eyes.name = "Eyes"
	jackal.add_child(eyes)
	var glow := flat(AMBER)
	glow.emission_enabled = true
	glow.emission = AMBER
	glow.emission_energy_multiplier = 3.0
	for side: float in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.038
		ball.height = 0.068
		eye.mesh = ball
		eye.material_override = glow
		eye.position.x = side * 0.075
		eyes.add_child(eye)
	eyes.visible = false
	return eyes


## Steps a Jackal's clips by `delta` at `speed` (0 idle, 1 full run) and keeps the tank on its back.
func pose_jackal(jackal: Node3D, delta: float, speed: float) -> void:
	jackal.call(&"update_pose", delta, speed)
	var skeleton: Skeleton3D = jackal.call(&"get_skeleton")
	if skeleton == null:
		return
	var bone: int = skeleton.find_bone(&"neck")
	var spine: int = skeleton.find_bone(&"spine_01")
	var high: Vector3 = jackal.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin)
	var low: Vector3 = jackal.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(spine).origin)
	var tank := jackal.get_node(^"Tank") as Node3D
	var along: Vector3 = (high - low).normalized()
	tank.position = low.lerp(high, 0.55) + Vector3(0.0, 0.0, 0.27)
	tank.basis = Basis(Quaternion(Vector3.UP, along))


## Turns the neck and head by half of `yaw` each, tipped by `tilt`, on top of the clip's pose.
func turn_head(jackal: Node3D, yaw: float, tilt: float = 0.0) -> void:
	var skeleton: Skeleton3D = jackal.call(&"get_skeleton")
	if skeleton == null:
		return
	for bone_name: StringName in [&"neck", &"head"]:
		var bone: int = skeleton.find_bone(bone_name)
		if bone < 0:
			continue
		var parent: Basis = skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
		var turn := Basis(Vector3.UP, yaw * 0.5) * Basis(Vector3.BACK, tilt * 0.5)
		var local := Basis(skeleton.get_bone_pose_rotation(bone))
		skeleton.set_bone_pose_rotation(bone, (parent.inverse() * turn * parent * local).get_rotation_quaternion())


## The yaw a Jackal's head needs, from its body, to look at the lens.
func yaw_to_lens(jackal: Node3D) -> float:
	var to: Vector3 = jackal.global_transform.basis.inverse() * (camera.global_position - jackal.global_position)
	return clampf(atan2(-to.x, -to.z), -2.2, 2.2)
