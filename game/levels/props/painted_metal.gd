extends RefCounted
## #1949: paints every part of an arena door or spawn chute with its level's metal trim sheet. The part keeps its
## old flat colour only as light or dark; parts that already wear a painted texture (the base08 kit arch) are left.

const PAINT_SHADER := preload("res://levels/props/spatial_prop_painted_metal.gdshader")
const CHEVRON_SHADER := preload("res://levels/props/spatial_prop_hazard_chevron.gdshader")

## Per zone: sheet, band top and bottom in 1024ths of the sheet, sheet pixels per metre (same 1024 base), the
## band's linear mean colour, gain, and the zone's shadow multiplier.
const ZONES: Dictionary = {
	1: ["res://art/env/level1/textures/trim_metal.png", 6.0, 250.0, 220.0, Vector3(0.181, 0.199, 0.208), 1.0,
			Color(0.75, 0.78, 0.85)],
	2: ["res://art/env/level2/textures/l2_trim_scrap_metal.png", 570.0, 764.0, 130.0, Vector3(0.216, 0.114, 0.064),
			1.1, Color(0.82, 0.68, 0.68)],
	3: ["res://art/env/level3/textures/l3_trim_tin_wood.png", 834.0, 1008.0, 150.0, Vector3(0.279, 0.159, 0.092),
			0.9, Color(0.85, 0.66, 0.6)],
	4: ["res://art/env/level4/textures/l4_trim_military_steel.png", 265.0, 455.0, 140.0, Vector3(0.337, 0.311, 0.109),
			0.5, Color(0.68, 0.74, 0.52)],
	5: ["res://art/env/level5/textures/l5_trim_industrial_steel.png", 3.0, 253.0, 170.0, Vector3(0.092, 0.107, 0.104),
			1.7, Color(0.76, 0.74, 0.76)],
}

static var _cache: Dictionary = {}  # [source material, zone] -> painted material


## Paints every mesh under `prop`. Call once its parts are in place (after any weld).
static func paint(prop: Node) -> void:
	var zone: int = zone_of(prop)
	for node: Node in prop.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or mesh.material_override != null:
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var painted: Material = _painted(mesh.get_active_material(surface), zone)
			if painted != null:
				mesh.set_surface_override_material(surface, painted)


## The zone of the piece the prop stands in: the nearest ancestor saved under `levels/level<n>/` (an assembled
## level holds other levels' arenas, which keep their own walls), 5 for the boss stage, else 1.
static func zone_of(prop: Node) -> int:
	var cur: Node = prop
	while cur != null:
		var path: String = cur.scene_file_path
		for zone: int in ZONES:
			if path.begins_with("res://levels/level%d/" % zone):
				return zone
		if path.begins_with("res://levels/boss/"):
			return 5
		cur = cur.get_parent()
	return 1


## The painted version of `source`, or null when it is already painted and should stay.
static func _painted(source: Material, zone: int) -> Material:
	var shader_source := source as ShaderMaterial
	var is_chevron: bool = shader_source != null and shader_source.shader == CHEVRON_SHADER
	if shader_source != null and not is_chevron:
		var tex := shader_source.get_shader_parameter(&"albedo_texture") as Texture2D
		if tex != null and tex.resource_path.begins_with("res://art/"):
			return null
	var key: Array = [source, zone]
	if _cache.has(key):
		return _cache[key]
	var spec: Array = ZONES[zone]
	var out: ShaderMaterial
	if is_chevron:
		out = shader_source.duplicate() as ShaderMaterial
		out.set_shader_parameter(&"paint_mean", spec[4])
	else:
		out = ShaderMaterial.new()
		out.shader = PAINT_SHADER
		var color := Color(0.5, 0.5, 0.5)
		if shader_source != null:
			for param: StringName in [&"specular_strength", &"roughness_value", &"emissive_enabled",
					&"emissive_color", &"emissive_energy", &"emissive_mask"]:
				var value: Variant = shader_source.get_shader_parameter(param)
				if value != null:
					out.set_shader_parameter(param, value)
			var flat: Variant = shader_source.get_shader_parameter(&"albedo_color")
			if flat != null:
				color = flat
			out.set_shader_parameter(&"palette_tex", shader_source.get_shader_parameter(&"albedo_texture"))
		elif source is BaseMaterial3D:
			color = (source as BaseMaterial3D).albedo_color
		out.set_shader_parameter(&"albedo_color", color)
		out.set_shader_parameter(&"paint_gain", spec[5])
		out.set_shader_parameter(&"shadow_tint", spec[6])
		out.set_shader_parameter(&"shadow_albedo_retention", 1.0)
		if source != null:
			out.next_pass = source.next_pass
	out.set_shader_parameter(&"albedo_texture", load(spec[0]))
	out.set_shader_parameter(&"band_uv", Vector2(spec[1], spec[2]) / 1024.0)
	out.set_shader_parameter(&"sheet_width_m", 1024.0 / float(spec[3]))
	out.set_shader_parameter(&"band_height_m", (float(spec[2]) - float(spec[1])) / float(spec[3]))
	_cache[key] = out
	return out
