extends Node3D
## One Dry Cistern kit piece (#335): loads a `.glb` (imported or not, same fallback as
## res://art/weapons/glb_loader.gd) and swaps its flat glTF materials for the shared comic
## surface shader plus an ink outline pass. Visual only: no collision is created.

## The cistern surface shader is the comic shader with only the albedo changed; props use it in uv mode
## (no procedural pattern) so the trim-sheet detail (#964) can ride on the glb UVs.
const COMIC_SHADER := preload("res://art/env/level1/cistern_surface.gdshader")
const L1Detail := preload("res://art/env/level1/l1_detail.gd")
const INK := Color(0.0784, 0.0627, 0.0706, 1.0)
const OUTLINE_GROW_M := 0.02

## Zone 1 palette (art bible): material name in the glb -> [albedo, specular_strength].
const LOOK := {
	"concrete_bleached": [Color("cdbba2"), 0.12],
	"concrete_stained": [Color("76726a"), 0.08],
	"waterline_crust": [Color("e8dcc4"), 0.1],
	"rust_dull": [Color("85583c"), 0.18],
	"iron_dark": [Color("3a3638"), 0.22],
	"rubble_tan": [Color("b2956d"), 0.08],
	"wood_dead": [Color("8f7e68"), 0.05],
	"sand_drift": [Color("cdb88f"), 0.0],
}

@export_file("*.glb") var glb_path: String = ""
@export var outline: bool = true
## Hand-painted trim-sheet detail (#964); off renders the flat zone colours as before.
@export var detail: bool = true

static var _cache: Dictionary = {}


func _ready() -> void:
	if glb_path.is_empty() or get_child_count() > 0:
		return
	var inst := _instantiate_glb(glb_path)
	if inst == null:
		push_error("dry_cistern_prop: failed to load %s" % glb_path)
		return
	add_child(inst)
	_restyle(inst)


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
				var key: String = src.resource_name if src != null else ""
				mi.set_surface_override_material(s, _material_for(key))
	for c: Node in root.get_children():
		_restyle(c)


func _material_for(key: String) -> Material:
	var piece := glb_path.get_file().get_basename()
	var band: String = L1Detail.cistern_band(piece, key)
	var cache_key := "%s|%s|%s" % [key, outline, band if detail else ""]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var look: Array = LOOK.get(key, [Color("b2956d"), 0.1])
	var m := ShaderMaterial.new()
	m.shader = COMIC_SHADER
	m.set_shader_parameter("albedo_color", look[0])
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", look[1])
	m.set_shader_parameter("detail_uv_mode", true)
	if detail:
		L1Detail.apply_prop(m, band)
	if outline and key != "sand_drift":
		var ink := StandardMaterial3D.new()
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = INK
		ink.grow = true
		ink.grow_amount = OUTLINE_GROW_M
		m.next_pass = ink
	_cache[cache_key] = m
	return m
