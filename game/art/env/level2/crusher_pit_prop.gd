extends Node3D
## One Crusher Pit kit piece (#400): loads a `.glb` (imported or not, same fallback as
## res://art/weapons/glb_loader.gd) and swaps its flat glTF materials for the shared comic
## surface shader plus a distance-culled ink hull child (InkHull, 35 m). Visual only: no collision is created.

## crusher_surface is the comic shader plus world-space patterns; props use it in uv mode (no pattern) so the
## trim-sheet detail (#1029) rides on the glb UVs.
const COMIC_SHADER := preload("res://art/env/level2/crusher_surface.gdshader")
const L2Detail := preload("res://art/env/level2/l2_detail.gd")
const OUTLINE_GROW_M := 0.018

## Zone 2 palette (art bible): material name in the glb -> albedo. Reserved colours are never used.
const LOOK := {
	"cp_cont_rust": Color("8e4b33"),
	"cp_cont_teal": Color("4d6a6c"),
	"cp_cont_ochre": Color("a8844a"),
	"cp_rust": Color("8a5a3e"),
	"cp_rust_dark": Color("553a2d"),
	"cp_streak": Color("3d2a22"),
	"cp_steel": Color("6d6c6c"),
	"cp_iron": Color("35302f"),
	"cp_bone": Color("ddd2b8"),
	"cp_hazard": Color("8f7539"),
	"cp_cable": Color("1d1819"),
	"cp_plate": Color("704739"),
	"cp_wood": Color("8b7656"),
	# Hanging Derrick kit (#414)
	"dd_lattice": Color("7a4f39"),
	"dd_lattice_dark": Color("3c2e2a"),
	"dd_tarp_rust": Color("9a5b3c"),
	"dd_tarp_sand": Color("b9a27a"),
	"dd_tarp_teal": Color("5f7b78"),
	"dd_stick": Color("5a4636"),
	"dd_ballast": Color("4b4642"),
	"dd_tire": Color("262021"),
	"dd_car_a": Color("7c4a37"),
	"dd_car_b": Color("5d6e6a"),
	"dd_car_c": Color("9a7a46"),
}
## Thin runs that would turn to noise under an outline hull (rust streaks, torn cloth).
const NO_INK := ["cp_streak", "dd_tarp_rust", "dd_tarp_sand", "dd_tarp_teal"]

@export_file("*.glb") var glb_path: String = ""
## Hand-painted trim-sheet detail (#1029); off renders the flat zone colours as before.
@export var detail: bool = true

static var _cache: Dictionary = {}


func _ready() -> void:
	if glb_path.is_empty() or get_child_count() > 0:
		return
	var inst := _instantiate_glb(glb_path)
	if inst == null:
		push_error("crusher_pit_prop: failed to load %s" % glb_path)
		return
	add_child(inst)
	_restyle(inst)
	InkHull.add_hulls(inst, OUTLINE_GROW_M, func(_s: int, key: String) -> bool: return not NO_INK.has(key))


func _instantiate_glb(path: String) -> Node:
	if ResourceLoader.exists(path, "PackedScene"):
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		if packed != null:
			return packed.instantiate()
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, path.get_base_dir(), state) != OK:
		return null
	return doc.generate_scene(state)


func _restyle(root: Node) -> void:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var src: Material = mi.mesh.surface_get_material(s)
				mi.set_surface_override_material(s, _material_for(src.resource_name if src != null else ""))
	for c: Node in root.get_children():
		_restyle(c)


func _material_for(key: String) -> Material:
	var band: String = L2Detail.prop_band(key) if detail else ""
	var cache_key := "%s|%s" % [key, band]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var m := ShaderMaterial.new()
	m.shader = COMIC_SHADER
	m.set_shader_parameter("albedo_color", LOOK.get(key, Color("8a5a3e")))
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", 0.1)
	L2Detail.apply_prop(m, band)
	_cache[cache_key] = m
	return m
