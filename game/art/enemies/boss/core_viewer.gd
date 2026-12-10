extends Node3D
## Proof / inspection scene for `core.glb` (the final boss's Core) under the shared comic shader.
## `petals_open` hides the four armour petals; `iris_open` swings the two eyelids away (up +100, down -100 degrees
## about X); `valves_broken` swaps `valve_N` for the hidden `valve_N_broken`. Not used by gameplay.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const AMBER := Color("#ffb21f")

@export var petals_open := false
@export var iris_open := false
@export var valves_broken := false

@onready var _model: Node3D = $Model


func _ready() -> void:
	for mesh: MeshInstance3D in _meshes(_model):
		for i: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if source != null:
				mesh.set_surface_override_material(i, _comic_material(source))
	for k: int in 4:
		_show("petal_%d" % k, not petals_open)
	for k: int in 3:
		_show("valve_%d" % k, not valves_broken)
		_show("valve_%d_broken" % k, valves_broken)
	var up := _model.find_child("iris_lid_up", true, false) as Node3D
	var down := _model.find_child("iris_lid_down", true, false) as Node3D
	if up != null and down != null:
		up.rotation.x = deg_to_rad(100.0) if iris_open else 0.0
		down.rotation.x = deg_to_rad(-100.0) if iris_open else 0.0


func _show(node_name: String, shown: bool) -> void:
	var node := _model.find_child(node_name, true, false) as Node3D
	if node != null:
		node.visible = shown


func _meshes(root: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		found.append(root as MeshInstance3D)
	for child: Node in root.get_children():
		found.append_array(_meshes(child))
	return found


func _comic_material(source: BaseMaterial3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	mat.set_shader_parameter(&"albedo_color", Color.WHITE if source.albedo_texture != null else source.albedo_color)
	if source.albedo_texture != null:
		mat.set_shader_parameter(&"albedo_texture", source.albedo_texture)
	mat.set_shader_parameter(&"band_mid_brightness", 0.70)
	mat.set_shader_parameter(&"band_shadow_brightness", 0.48)
	mat.set_shader_parameter(&"shadow_tint_strength", 0.30)
	mat.set_shader_parameter(&"specular_strength", 0.06)
	mat.set_shader_parameter(&"specular_exponent", 18.0)
	if source.resource_name == "core_glow":
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", AMBER)
		mat.set_shader_parameter(&"emissive_energy", 0.06)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	return mat
