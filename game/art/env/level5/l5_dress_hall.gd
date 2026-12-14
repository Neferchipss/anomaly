extends "res://art/env/level5/l5_dress_base.gd"
## Dresses the boss hall (#2158), picture only, in hall space:
## - warm-white key lights on the Heart, so it is the brightest thing in the hall. They are not in
##   `boss_hall_light`, so the phases that dim or recolour the hall leave the Heart lit;
## - a drop chain and a bone-white collar on each crane hook, which were tiny dark rings on a dark wall;
## - the brick paint turned down, so its soot blots stop reading as rows of black holes.

const KEY_WHITE := Color(1.0, 0.93, 0.82)
const HEART_Y := 5.0
const KEY_HEIGHT := 17.0
const CHAIN_TOP_Y := 16.5
const PAINT_STRENGTH := 0.25
## The walls sit this much darker, so the unshaded Heart is the brightest thing in front of them.
const WALL_DIM := 0.78


func _ready() -> void:
	scene_root = get_parent() as Node3D
	_dress()


func _dress() -> void:
	_calm_shell()
	_light_heart()
	_dress_hooks()
	_shaft()


func _calm_shell() -> void:
	var shell := scene_root.get_node_or_null(^"BakedMeshes/Baked_Hall") as MeshInstance3D
	if shell == null:
		return
	var mat := shell.get_active_material(0) as ShaderMaterial
	if mat != null:
		var dimmed: ShaderMaterial = mat.duplicate() as ShaderMaterial
		dimmed.set_shader_parameter("paint_strength", PAINT_STRENGTH)
		var c: Color = dimmed.get_shader_parameter("albedo_color")
		dimmed.set_shader_parameter("albedo_color", Color(c.r * WALL_DIM, c.g * WALL_DIM, c.b * WALL_DIM))
		shell.set_surface_override_material(0, dimmed)


func _light_heart() -> void:
	var key := SpotLight3D.new()
	key.name = "HeartKey"
	key.light_color = KEY_WHITE
	key.light_energy = 9.0
	key.spot_range = 20.0
	key.spot_angle = 26.0
	key.position = Vector3(0.0, KEY_HEIGHT, 0.0)
	key.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	add_child(key)
	for i: int in range(3):
		var a: float = TAU * float(i) / 3.0
		var fill := OmniLight3D.new()
		fill.name = "HeartFill%d" % i
		fill.light_color = KEY_WHITE
		fill.light_energy = 2.4
		fill.omni_range = 8.0
		fill.position = Vector3(sin(a) * 6.0, HEART_Y + 1.0, cos(a) * 6.0)
		fill.distance_fade_enabled = true
		fill.distance_fade_begin = 47.0
		fill.distance_fade_length = 10.0
		add_child(fill)


## A soft warm-white shaft from the roof onto the Heart. The Heart's materials are unshaded, so lights alone
## cannot lift it; the shaft frames it from every side of the hall in all three phases.
func _shaft() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# only the far side draws: a backdrop behind the Heart, never a veil over it
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.albedo_color = Color(KEY_WHITE.r, KEY_WHITE.g, KEY_WHITE.b, 0.09)
	for r: float in [4.6]:
		var cone := CylinderMesh.new()
		cone.top_radius = r * 0.35
		cone.bottom_radius = r
		cone.height = KEY_HEIGHT - 1.5
		cone.radial_segments = 20
		cone.cap_top = false
		cone.cap_bottom = false
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.0, (KEY_HEIGHT + 1.5) * 0.5, 0.0)
		add_child(mi)


func _dress_hooks() -> void:
	var bone := StandardMaterial3D.new()
	bone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bone.albedo_color = Color(0.91, 0.86, 0.76)
	var hooks: Node = scene_root.get_node_or_null(^"GrapplePoints")
	if hooks == null:
		return
	for n: Node in hooks.get_children():
		var p: Vector3 = (n as Node3D).position
		var len_m: float = CHAIN_TOP_Y - p.y - 0.7
		_cyl(self, Vector3(p.x, p.y + 0.7 + len_m * 0.5, p.z), 0.12, len_m, Mats.rib_dark())
		_cyl(self, Vector3(p.x, p.y + 1.0, p.z), 0.42, 0.35, bone)
