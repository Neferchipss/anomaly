extends Node3D
## The DEADPUMP title sign (#2018). Puts the comic shader on the model by material name and drives the
## light tube round each letter. Front faces -Z, origin on the ground under the middle of the word.
## Letters are `Model/L0`…`Model/L7`, each pivoting at its top bolt, so one can be rotated to swing it.

const SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const ARC_SHADER := preload("res://art/props/title_sign/title_arc.gdshader")
const SCRAP_TEXTURE := preload("res://art/env/level2/textures/l2_trim_scrap_metal.png")
const STEEL_TEXTURE := preload("res://art/env/level1/textures/trim_metal.png")
const LETTER_COUNT := 8

## Colour of the tube. Pale rose: the maroon UI light, never a gameplay accent colour.
@export var arc_color: Color = Color(1.0, 0.62, 0.68):
	set(value):
		arc_color = value
		_apply_arc()
## Glow strength of every tube. 0 is dark.
@export_range(0.0, 5.0, 0.05) var arc_energy: float = 1.6:
	set(value):
		arc_energy = value
		_apply_arc()

var _arc_materials: Array[ShaderMaterial] = []
var _letter_levels: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	var scrap := _surface(SCRAP_TEXTURE, Color.WHITE)
	var steel := _surface(STEEL_TEXTURE, Color(0.78, 0.74, 0.72))
	_dress($Model/Scaffold, scrap, steel, null)
	for i: int in LETTER_COUNT:
		var arc := ShaderMaterial.new()
		arc.shader = ARC_SHADER
		_arc_materials.append(arc)
		_letter_levels.append(1.0)
		_dress(letter(i), scrap, steel, arc)
	_apply_arc()


## Letter node `index` (0 = the first D, 7 = the loose P).
func letter(index: int) -> MeshInstance3D:
	return get_node("Model/L%d" % index) as MeshInstance3D


## Scales one letter's tube (0 = out, 1 = full), for a flicker.
func set_letter_glow(index: int, level: float) -> void:
	_letter_levels[index] = level
	_apply_arc()


func _surface(texture: Texture2D, tint: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"albedo_color", tint)
	mat.set_shader_parameter(&"albedo_texture", texture)
	return mat


func _dress(node: MeshInstance3D, scrap: Material, steel: Material, arc: Material) -> void:
	for surface: int in node.mesh.get_surface_count():
		var source: Material = node.mesh.surface_get_material(surface)
		match source.resource_name:
			"scrap":
				node.set_surface_override_material(surface, scrap)
			"steel":
				node.set_surface_override_material(surface, steel)
			"arc":
				node.set_surface_override_material(surface, arc)


func _apply_arc() -> void:
	for i: int in _arc_materials.size():
		var energy: float = arc_energy * _letter_levels[i]
		_arc_materials[i].set_shader_parameter(&"emissive_color", arc_color)
		_arc_materials[i].set_shader_parameter(&"emissive_energy", energy)
