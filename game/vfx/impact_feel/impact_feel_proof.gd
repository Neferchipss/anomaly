class_name ImpactFeelProof
extends Node3D
## Interactive & screenshot-rig proof scene for `CameraFeel` (#126).
## Displays an Outpost-palette firing range with an eye-height horizon beam and amber weakpoint
## bullseye so pitch recoil, roll jolt, and explosion shake are unmistakable in still frames.
##
## Works both interactively (keys 1/2/3/G/Q/R) and automatically under `screenshot_rig.gd` via
## `input_hold` actions (`mode_pistol`, `mode_rifle`, `mode_volley`, `satchel`, `rage`, `reload`).

const CameraFeelScript := preload("res://vfx/impact_feel/camera_feel.gd")
const ImpactFeelHudScript := preload("res://vfx/impact_feel/impact_feel_hud.gd")

const NEUTRAL_CAM_POS := Vector3(0.0, 1.7, 6.0)
const NEUTRAL_CAM_LOOK_AT := Vector3(0.0, 1.7, -10.0)
const BLAST_ORIGIN := Vector3(-1.35, 0.85, 3.5)
const BLAST_RADIUS_M := 5.0
const BLAST_FORCE := 24.0

const COLOR_SAND := Color("#d2bb8d")
const COLOR_RUST := Color("#956544")
const COLOR_CHARCOAL := Color("#312b2d")
const COLOR_INK := Color("#141012")
const COLOR_AMBER := Color("#ffb21f")
const COLOR_RAGE := Color("#ff2d3a")
const COLOR_SKY_HORIZON := Color("#d96743")
const COLOR_SKY_TOP := Color("#397d8a")

@onready var _camera: Camera3D = %ProofCamera
@onready var _camera_feel: CameraFeelScript = %CameraFeel
@onready var _hud: ImpactFeelHudScript = %ImpactFeelHud

var _blast_visual: Node3D = null
var _muzzle_visual: Node3D = null
var _blast_timer_s: float = 0.0
var _muzzle_timer_s: float = 0.0
var _was_pressed: Dictionary = {}


func _ready() -> void:
	_setup_environment()
	_build_range_geometry()
	_build_event_visuals()
	_hud.camera_feel = _camera_feel
	_camera.global_position = NEUTRAL_CAM_POS
	_camera.look_at(NEUTRAL_CAM_LOOK_AT, Vector3.UP)
	_camera.fov = Tune.data.player_fov_deg


func _physics_process(delta: float) -> void:
	if _action_rising_edge(&"mode_pistol"):
		_trigger_weapon_shot(&"pistol")
	if _action_rising_edge(&"mode_rifle"):
		_trigger_weapon_shot(&"rifle")
	if _action_rising_edge(&"mode_volley"):
		_trigger_weapon_shot(&"volley")
	if _action_rising_edge(&"satchel") or _action_rising_edge(&"jump"):
		_trigger_explosion()
	if _action_rising_edge(&"rage"):
		_trigger_weakpoint_kill()
	if _action_rising_edge(&"reload"):
		_reset_to_neutral()

	if _blast_timer_s > 0.0:
		_blast_timer_s = maxf(_blast_timer_s - delta, 0.0)
		if is_instance_valid(_blast_visual):
			_set_fx_active(_blast_visual, BLAST_ORIGIN, _blast_timer_s > 0.0)

	if _muzzle_timer_s > 0.0:
		_muzzle_timer_s = maxf(_muzzle_timer_s - delta, 0.0)
		if is_instance_valid(_muzzle_visual):
			_set_fx_active(_muzzle_visual, NEUTRAL_CAM_POS + Vector3(0.46, -0.34, -1.05), _muzzle_timer_s > 0.0)


func _action_rising_edge(action: StringName) -> bool:
	if not InputMap.has_action(action):
		return false
	var pressed: bool = Input.is_action_pressed(action)
	var prev: bool = bool(_was_pressed.get(action, false))
	_was_pressed[action] = pressed
	return pressed and not prev


func _reset_to_neutral() -> void:
	_camera_feel.reset_state(false)
	var cam: Camera3D = _camera_feel.get_bound_camera()
	if is_instance_valid(cam):
		cam.global_position = NEUTRAL_CAM_POS
		cam.look_at(NEUTRAL_CAM_LOOK_AT, Vector3.UP)
		cam.fov = Tune.data.player_fov_deg
	_blast_timer_s = 0.0
	_muzzle_timer_s = 0.0
	if is_instance_valid(_blast_visual):
		_set_fx_active(_blast_visual, BLAST_ORIGIN, false)
	if is_instance_valid(_muzzle_visual):
		_set_fx_active(_muzzle_visual, NEUTRAL_CAM_POS + Vector3(0.46, -0.34, -1.05), false)


func _trigger_weapon_shot(mode: StringName) -> void:
	_reset_to_neutral()
	Events.weapon_fired.emit(mode, NEUTRAL_CAM_POS, Vector3.FORWARD)
	_muzzle_timer_s = 0.14
	if is_instance_valid(_muzzle_visual):
		_set_fx_active(_muzzle_visual, NEUTRAL_CAM_POS + Vector3(0.46, -0.34, -1.05), true)


func _trigger_explosion() -> void:
	_reset_to_neutral()
	Events.explosion.emit(BLAST_ORIGIN, BLAST_RADIUS_M, BLAST_FORCE, self)
	_blast_timer_s = 0.35
	if is_instance_valid(_blast_visual):
		_set_fx_active(_blast_visual, BLAST_ORIGIN, true)


func _trigger_weakpoint_kill() -> void:
	_reset_to_neutral()
	Events.hit_landed.emit(self, Vector3(0.0, 1.7, -8.0), Vector3.BACK, 75.0, true, true)
	Events.enemy_killed.emit(self, true)


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = COLOR_SKY_TOP
	sky_mat.sky_horizon_color = COLOR_SKY_HORIZON
	sky_mat.ground_horizon_color = COLOR_RUST
	sky_mat.ground_bottom_color = COLOR_CHARCOAL
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = COLOR_SAND
	env.ambient_light_energy = 0.45

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-32.0, -28.0, 0.0)
	sun.light_color = Color("#ffdfb5")
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	add_child(sun)


func _build_range_geometry() -> void:
	var arena := Node3D.new()
	arena.name = "RangeArena"
	add_child(arena)

	# Ground slab + dark lane guide stripes
	_add_box(arena, "Floor", Vector3(26.0, 0.4, 28.0), Vector3(0.0, -0.2, -2.0), COLOR_SAND)
	_add_box(arena, "CenterStripe", Vector3(0.35, 0.02, 18.0), Vector3(0.0, 0.01, -1.0), COLOR_CHARCOAL)
	_add_box(arena, "LeftStripe", Vector3(0.2, 0.02, 18.0), Vector3(-3.0, 0.01, -1.0), COLOR_RUST)
	_add_box(arena, "RightStripe", Vector3(0.2, 0.02, 18.0), Vector3(3.0, 0.01, -1.0), COLOR_RUST)

	# Back wall with strong eye-height (y = 1.7 m) reference horizon beam
	_add_box(arena, "BackWall", Vector3(18.0, 6.0, 0.6), Vector3(0.0, 3.0, -8.5), COLOR_RUST)
	_add_box(arena, "HorizonBeamInk", Vector3(17.6, 0.34, 0.16), Vector3(0.0, 1.7, -8.16), COLOR_INK)
	_add_box(arena, "HorizonBeamFill", Vector3(17.4, 0.16, 0.22), Vector3(0.0, 1.7, -8.14), COLOR_SAND)

	# Vertical reference ribs across back wall (makes roll tilt immediately obvious)
	for x_pos: float in [-6.0, -3.0, 3.0, 6.0]:
		_add_box(arena, "Rib_%d" % int(x_pos), Vector3(0.28, 5.4, 0.28), Vector3(x_pos, 2.7, -8.12), COLOR_CHARCOAL)

	# Central target silhouette + eye-level amber weakpoint bullseye at (0, 1.7, -8.0)
	_add_box(arena, "TargetBody", Vector3(1.4, 2.6, 0.35), Vector3(0.0, 1.3, -7.8), COLOR_CHARCOAL)
	_add_box(arena, "TargetFrame", Vector3(1.56, 2.76, 0.22), Vector3(0.0, 1.3, -7.88), COLOR_INK)
	_add_cylinder(arena, "WeakpointOuter", 0.52, 0.14, Vector3(0.0, 1.7, -7.60), Vector3(90.0, 0.0, 0.0), COLOR_INK, false)
	_add_cylinder(arena, "WeakpointRing", 0.42, 0.18, Vector3(0.0, 1.7, -7.58), Vector3(90.0, 0.0, 0.0), COLOR_AMBER, true)
	_add_cylinder(arena, "WeakpointCenter", 0.16, 0.22, Vector3(0.0, 1.7, -7.56), Vector3(90.0, 0.0, 0.0), COLOR_INK, false)

	# Flanking scrap pillars & overhead gantry frame (frames the viewport strongly)
	for z_pos: float in [-4.0, 0.5]:
		_add_box(arena, "PillarL_%d" % int(z_pos), Vector3(0.8, 5.0, 0.8), Vector3(-4.8, 2.5, z_pos), COLOR_CHARCOAL)
		_add_box(arena, "PillarR_%d" % int(z_pos), Vector3(0.8, 5.0, 0.8), Vector3(4.8, 2.5, z_pos), COLOR_CHARCOAL)
		_add_box(arena, "Gantry_%d" % int(z_pos), Vector3(10.6, 0.45, 0.55), Vector3(0.0, 4.7, z_pos), COLOR_RUST)

	# Waist-high cover crates (1.1 m art-bible cover height)
	_add_box(arena, "CrateLeft", Vector3(1.6, 1.1, 1.1), Vector3(-2.6, 0.55, -3.5), COLOR_RUST)
	_add_box(arena, "CrateRight", Vector3(1.6, 1.1, 1.1), Vector3(2.8, 0.55, -2.5), COLOR_RUST)


func _build_event_visuals() -> void:
	# Comic-style blast core + shockwave ring shown during explosion shake state.
	# Kept visible at micro scale behind camera when inactive so Vulkan pipelines pre-warm during startup.
	_blast_visual = Node3D.new()
	_blast_visual.name = "BlastVisual"
	add_child(_blast_visual)

	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.48
	core_mesh.height = 0.96
	var core := MeshInstance3D.new()
	core.mesh = core_mesh
	core.material_override = _make_flat_material(COLOR_AMBER, true, 1.5)
	_blast_visual.add_child(core)

	var outer_mesh := SphereMesh.new()
	outer_mesh.radius = 0.85
	outer_mesh.height = 1.70
	var outer := MeshInstance3D.new()
	outer.mesh = outer_mesh
	var outer_mat := _make_flat_material(COLOR_RAGE, true, 1.2)
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.albedo_color = Color(COLOR_RAGE.r, COLOR_RAGE.g, COLOR_RAGE.b, 0.45)
	outer.material_override = outer_mat
	_blast_visual.add_child(outer)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.05
	ring_mesh.outer_radius = 1.24
	var ring := MeshInstance3D.new()
	ring.mesh = ring_mesh
	ring.material_override = _make_flat_material(COLOR_AMBER, true, 1.4)
	_blast_visual.add_child(ring)
	_set_fx_active(_blast_visual, BLAST_ORIGIN, false)

	# Compact comic 4-fin muzzle starburst tucked in the lower-right foreground for weapon shots.
	_muzzle_visual = Node3D.new()
	_muzzle_visual.name = "MuzzleFlashVisual"
	add_child(_muzzle_visual)

	for angle_deg: float in [0.0, 45.0, 90.0, 135.0]:
		var fin := MeshInstance3D.new()
		var fin_mesh := BoxMesh.new()
		fin_mesh.size = Vector3(0.32, 0.045, 0.03)
		fin.mesh = fin_mesh
		fin.rotation_degrees = Vector3(0.0, 0.0, angle_deg)
		fin.material_override = _make_flat_material(COLOR_AMBER, true, 1.5)
		_muzzle_visual.add_child(fin)

	var flash_core := MeshInstance3D.new()
	var fc_mesh := SphereMesh.new()
	fc_mesh.radius = 0.08
	fc_mesh.height = 0.16
	flash_core.mesh = fc_mesh
	flash_core.material_override = _make_flat_material(Color("#fff4cc"), true, 1.6)
	_muzzle_visual.add_child(flash_core)
	_set_fx_active(_muzzle_visual, NEUTRAL_CAM_POS + Vector3(0.46, -0.34, -1.05), false)


func _set_fx_active(node: Node3D, active_pos: Vector3, active: bool) -> void:
	if active:
		node.position = active_pos
		node.scale = Vector3.ONE
	else:
		node.position = NEUTRAL_CAM_POS + Vector3(0.0, 0.0, 4.0)
		node.scale = Vector3(0.001, 0.001, 0.001)


func _add_box(parent: Node3D, node_name: String, size_v: Vector3, pos_v: Vector3, color_v: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size_v
	mi.mesh = mesh
	mi.position = pos_v
	mi.material_override = _make_flat_material(color_v, false, 0.0)
	parent.add_child(mi)


func _add_cylinder(
	parent: Node3D,
	node_name: String,
	radius_m: float,
	height_m: float,
	pos_v: Vector3,
	rot_deg: Vector3,
	color_v: Color,
	emissive: bool,
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius_m
	mesh.bottom_radius = radius_m
	mesh.height = height_m
	mi.mesh = mesh
	mi.position = pos_v
	mi.rotation_degrees = rot_deg
	mi.material_override = _make_flat_material(color_v, emissive, 1.4 if emissive else 0.0)
	parent.add_child(mi)


func _make_flat_material(color_v: Color, emissive: bool, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color_v
	mat.roughness = 0.92
	mat.metallic = 0.0
	if emissive:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color_v * maxf(energy, 1.0)
	return mat
