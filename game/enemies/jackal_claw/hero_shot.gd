extends Node3D
## The Jackal Claw's entrance (#2020), 2.2 s: it drops off a wall onto all fours, snaps its claws
## open and howls, and two more heads rise behind the wall and answer. Root of `hero_shot.tscn`; the
## enemy ends at the origin facing -Z. The `hero` animation is baked by `proof/hero_shot_build.gd`; this
## script only builds the props and dust and blows the manes back. Visuals only: no AI, no collision.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const CONCRETE := Color("#8c6a5c")
const CONCRETE_DARK := Color("#665048")
const RUST := Color("#7c3b2e")
const DUST := Color(0.66, 0.53, 0.42, 0.55)

## Backward-and-up push on the manes, keyed by the animation.
@export var mane_wind: float = 0.0

var _sims: Array[SpringBoneSimulator3D] = []


func _ready() -> void:
	if get_tree().current_scene == self:
		# Run on its own there is no level to light it.
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-45.0, 150.0, 0.0)
		add_child(sun)
	for claw_name: String in ["Claw", "HowlerL", "HowlerR"]:
		var skeleton: Skeleton3D = get_node(claw_name).call(&"get_skeleton")
		if skeleton != null:
			_sims.append(skeleton.get_node("Mane") as SpringBoneSimulator3D)
	_build_set()
	_setup_dust($DustLand as CPUParticles3D, 44, 3.4, 0.75)
	_setup_dust($DustLeap as CPUParticles3D, 16, 1.4, 0.6)


func _process(_delta: float) -> void:
	for sim: SpringBoneSimulator3D in _sims:
		sim.external_force = global_basis * Vector3(0.0, 1.0, 0.55) * mane_wind


## A broken wall: the tall piece it drops from, lower runs the other two hide behind, rubble at its foot.
func _build_set() -> void:
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
	var wall: ShaderMaterial = _material(CONCRETE)
	var dark: ShaderMaterial = _material(CONCRETE_DARK)
	var rust: ShaderMaterial = _material(RUST)
	# size, position, roll in degrees, material
	var blocks: Array = [
		[Vector3(1.5, 1.45, 0.55), Vector3(0.0, 0.725, 1.92), 0.0, wall],
		[Vector3(1.66, 0.12, 0.65), Vector3(0.0, 1.49, 1.9), 0.0, dark],
		[Vector3(1.3, 0.95, 0.45), Vector3(-1.4, 0.475, 2.0), 0.0, dark],
		[Vector3(0.75, 0.65, 0.45), Vector3(-2.4, 0.325, 1.98), 3.0, wall],
		[Vector3(1.25, 0.82, 0.45), Vector3(1.37, 0.41, 2.05), 0.0, dark],
		[Vector3(0.8, 1.15, 0.45), Vector3(2.38, 0.575, 2.0), -2.0, wall],
		[Vector3(0.52, 0.09, 0.5), Vector3(-1.05, 0.98, 1.98), 11.0, wall],
		[Vector3(0.44, 0.09, 0.5), Vector3(1.75, 0.85, 2.02), -14.0, wall],
		[Vector3(0.1, 1.9, 0.1), Vector3(-0.84, 0.95, 1.68), 4.0, rust],
		[Vector3(0.1, 1.55, 0.1), Vector3(0.86, 0.78, 1.7), -6.0, rust],
		[Vector3(1.5, 0.09, 0.07), Vector3(0.0, 0.98, 1.62), -3.0, rust],
		[Vector3(0.36, 0.2, 0.3), Vector3(-1.15, 0.1, 1.5), 14.0, wall],
		[Vector3(0.22, 0.14, 0.24), Vector3(-0.78, 0.07, 1.36), -20.0, dark],
		[Vector3(0.3, 0.18, 0.26), Vector3(1.22, 0.09, 1.48), -11.0, wall],
		[Vector3(0.16, 0.1, 0.18), Vector3(1.55, 0.05, 1.05), 24.0, dark],
	]
	for block: Array in blocks:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = block[0]
		mesh.mesh = box
		mesh.position = block[1]
		mesh.rotation_degrees.z = block[2]
		mesh.material_override = block[3]
		props.add_child(mesh)


func _material(colour: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = COMIC_SHADER
	material.set_shader_parameter(&"albedo_color", colour)
	return material


## A flat ring of soft puffs that runs out along the floor and thins away.
func _setup_dust(dust: CPUParticles3D, amount: int, speed: float, size: float) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var puff := GradientTexture2D.new()
	puff.gradient = gradient
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = puff
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = material
	dust.mesh = quad
	dust.amount = amount
	dust.lifetime = 0.8
	dust.one_shot = true
	dust.explosiveness = 0.95
	dust.use_fixed_seed = true
	dust.seed = 2020
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = 0.6
	dust.emission_ring_inner_radius = 0.35
	dust.emission_ring_height = 0.05
	dust.direction = Vector3.FORWARD
	dust.spread = 180.0
	dust.flatness = 0.92
	dust.initial_velocity_min = speed * 0.4
	dust.initial_velocity_max = speed
	dust.damping_min = speed * 1.6
	dust.damping_max = speed * 2.2
	dust.gravity = Vector3(0.0, 0.35, 0.0)
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.1
	var fade := Gradient.new()
	fade.set_color(0, DUST)
	fade.set_color(1, Color(DUST, 0.0))
	dust.color_ramp = fade
