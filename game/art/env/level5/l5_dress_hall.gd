extends "res://art/env/level5/l5_dress_base.gd"
## Dresses the boss hall (#2158), picture only, in hall space:
## - a drop chain and a bone-white collar on each crane hook, which were tiny dark rings on a dark wall;
## - the brick paint turned down, so its soot blots stop reading as rows of black holes.

const CHAIN_TOP_Y := 16.5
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
