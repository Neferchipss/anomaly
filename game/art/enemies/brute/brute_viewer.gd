extends Node3D
## Proof / inspection scene for `brute.glb`: the model under the shared comic shader.
## `show_broken` swaps the amber `feed_drum` / `rear_tank` for the dark `feed_drum_stump` / `rear_tank_burst`.
## The broken parts are hidden by default (also marked `hidden_by_default` in the glb node extras).
## Not used by gameplay (wiring the model into the enemy is a later `lane:enemies` task).

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const AMBER := Color("#ffb21f")
const BROKEN_PAIRS := {&"feed_drum": &"feed_drum_stump", &"rear_tank": &"rear_tank_burst"}

@export var show_broken: bool = false

@onready var _model: Node3D = $Model


func _ready() -> void:
	for mesh: MeshInstance3D in _meshes(_model):
		for i: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if source != null:
				mesh.set_surface_override_material(i, _comic_material(source))
	for whole: StringName in BROKEN_PAIRS:
		var intact := _model.find_child(String(whole), true, false) as Node3D
		var broken := _model.find_child(String(BROKEN_PAIRS[whole]), true, false) as Node3D
		if intact != null:
			intact.visible = not show_broken
		if broken != null:
			broken.visible = show_broken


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
	if source.resource_name == "brute_amber":
		mat.set_shader_parameter(&"emissive_enabled", true)
		mat.set_shader_parameter(&"emissive_color", AMBER)
		mat.set_shader_parameter(&"emissive_energy", 0.06)
		mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
	return mat
