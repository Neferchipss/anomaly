extends Node3D
## Proof / inspection scene for `piston_arm.glb`: the arm under the shared comic shader, shoulder 10 m up a hall wall.
## `anim` + `anim_time` freeze one animation at a time (seconds); `torn` darkens the knuckle (weakpoint broken).
## Not used by gameplay.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const AMBER := Color("#ffb21f")

@export var anim := "idle"
@export var anim_time := 0.0
@export var torn := false

@onready var _model: Node3D = $Model


func _ready() -> void:
	for mesh: MeshInstance3D in _meshes(_model):
		for i: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if source != null:
				mesh.set_surface_override_material(i, _comic_material(source))
	var player := _find_player(_model)
	if player != null and player.has_animation(anim):
		player.play(anim)
		player.seek(anim_time, true)
		player.pause()


func _find_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child: Node in root.get_children():
		var found := _find_player(child)
		if found != null:
			return found
	return null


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
	if source.resource_name == "piston_knuckle":
		mat.set_shader_parameter(&"emissive_enabled", not torn)
		mat.set_shader_parameter(&"emissive_color", AMBER)
		mat.set_shader_parameter(&"emissive_energy", 0.0)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
		if not torn:
			mat.set_shader_parameter(&"albedo_color", Color(0.78, 0.74, 0.7))  # the comic bands brighten amber to yellow otherwise
		if torn:
			mat.set_shader_parameter(&"albedo_color", Color(0.25, 0.2, 0.2))
	return mat
