extends Node3D
## Proof / inspection scene for `herald.glb`: the model under the shared comic shader on a concrete-grey yard.
## `broken` shows `horn_crown_broken` instead of `horn_crown` (the glb exports both visible; gameplay swaps them).
## `backdrop` adds a concrete wall behind it for the 30 m read test. Not used by gameplay.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const AMBER := Color("#ffb21f")

@export var broken := false
@export var backdrop := false

@onready var _model: Node3D = $Model


func _ready() -> void:
	for mesh: MeshInstance3D in _meshes(_model):
		for i: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if source != null:
				mesh.set_surface_override_material(i, _comic_material(source))
	var crown := _model.find_child("horn_crown", true, false) as Node3D
	var crown_broken := _model.find_child("horn_crown_broken", true, false) as Node3D
	if crown != null:
		crown.visible = not broken
	if crown_broken != null:
		crown_broken.visible = broken
	$Wall.visible = backdrop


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
	if source.resource_name == "herald_horn":
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", AMBER)
		mat.set_shader_parameter(&"emissive_energy", 0.06)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	return mat
