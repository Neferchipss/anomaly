extends Node3D
## Proof / inspection scene for `jackal_pouncer.glb`: the model under the shared comic shader.
## Also used by `jackal_claw_proof.tscn` (the Claw placed beside the Pouncer for the size/silhouette comparison).
## Not used by gameplay (wiring the model into the enemy is a later `lane:enemies` task).

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const AMBER := Color("#ffb21f")

@onready var _model: Node3D = $Model


func _ready() -> void:
	for mesh: MeshInstance3D in _meshes(_model):
		for i: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if source != null:
				mesh.set_surface_override_material(i, _comic_material(source))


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
	if source.resource_name in ["jackal_bottle", "jackal_mask"]:
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", AMBER)
		mat.set_shader_parameter(&"emissive_energy", 0.06)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	return mat
