extends "res://art/env/level5/l5_dress_base.gd"
## Dresses the boss hall (#2158), picture only, in hall space:
## - a drop chain and a worn painted collar on each crane hook, which were tiny dark rings on a dark wall;
## - the brick paint turned down, so its soot blots stop reading as rows of black holes.

const CHAIN_TOP_Y := 16.5
const PAINTED := preload("res://levels/props/spatial_prop_painted_metal.gdshader")
const INK_HULL := preload("res://art/env/ink_hull.gd")
const STEEL := preload("res://art/env/level5/textures/l5_trim_industrial_steel.png")
const PAINT_STRENGTH := 0.25
## The walls sit this much darker, so the Heart stands out in front of them. The hall's static lights are
## already at the budget of six (#798), so the Heart gets no lamp of its own.
const WALL_DIM := 0.78


func _ready() -> void:
	scene_root = get_parent() as Node3D
	_dress()


func _dress() -> void:
	_calm_shell()
	_dress_hooks()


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


func _dress_hooks() -> void:
	var collar: ShaderMaterial = _collar_paint()
	var hooks: Node = scene_root.get_node_or_null(^"GrapplePoints")
	if hooks == null:
		return
	for n: Node in hooks.get_children():
		var p: Vector3 = (n as Node3D).position
		var len_m: float = CHAIN_TOP_Y - p.y - 0.7
		_cyl(self, Vector3(p.x, p.y + 0.7 + len_m * 0.5, p.z), 0.12, len_m, Mats.rib_dark())
		_cyl(self, Vector3(p.x, p.y + 1.0, p.z), 0.42, 0.35, collar)


## Pale worn steel with an ink edge (#2271): still the lightest thing round a hook, but lit like the hall
## rather than a flat bone-white block. A little of its own light keeps the hook findable on the dark wall.
func _collar_paint() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINTED
	m.set_shader_parameter("albedo_color", Color(0.5, 0.48, 0.42))
	m.set_shader_parameter("albedo_texture", STEEL)
	m.set_shader_parameter("band_uv", Vector2(3.0, 253.0) / 1024.0)
	m.set_shader_parameter("sheet_width_m", 1024.0 / 170.0)
	m.set_shader_parameter("band_height_m", 250.0 / 170.0)
	m.set_shader_parameter("paint_gain", 1.7)
	m.set_shader_parameter("shadow_tint", Color(0.76, 0.74, 0.76))
	m.set_shader_parameter("shadow_albedo_retention", 1.0)
	m.set_shader_parameter("emissive_enabled", true)
	m.set_shader_parameter("emissive_color", Color(0.62, 0.55, 0.45))
	m.set_shader_parameter("emissive_energy", 0.3)
	m.set_shader_parameter("emissive_lighting_weight", 1.0)
	m.next_pass = INK_HULL.ink_material(0.04)
	return m
