extends Node3D
## One Slanted Bazaar kit piece (#408): loads a `.glb` (imported or not, same fallback as
## res://art/weapons/glb_loader.gd) and swaps its flat glTF materials for the shared comic
## surface shader plus an ink outline pass. Materials ending in `_nl` are flat paint and get no
## outline. Visual only: no collision is created.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const INK := Color(0.0784, 0.0627, 0.0706, 1.0)
const OUTLINE_GROW_M := 0.02

## Zone 3 palette (art bible, warm sunlit shanties): material name in the glb -> albedo.
const LOOK := {
	"bz_rust": Color("8f4f33"),
	"bz_rust_dark": Color("5c3427"),
	"bz_cream": Color("d2bf98"),
	"bz_glass_nl": Color("2b2629"),
	"bz_iron": Color("3a3638"),
	"bz_corr": Color("a98260"),
	"bz_corr_teal": Color("5d8480"),
	"bz_corr_rust": Color("8a5a40"),
	"bz_plank": Color("a07f58"),
	"bz_plank_dark": Color("6e5338"),
	"bz_tarp": Color("dccaa0"),
	"bz_tarp_ochre": Color("b4854a"),
	"bz_tarp_teal": Color("4f7c78"),
	"bz_cloth_a": Color("e4dac3"),
	"bz_cloth_b": Color("9a735c"),
	"bz_cloth_c": Color("6f8f88"),
	"bz_rope": Color("2a2321"),
	"bz_scorch_nl": Color("2a2123"),
	"bz_scorch": Color("2a2123"),
	"bz_bone": Color("e8e0cc"),
	"bz_bone_nl": Color("e8e0cc"),
	"bz_sack": Color("b39d72"),
	"bz_ink_nl": Color("1c1618"),
	"bz_maroon_nl": Color("5a2c2a"),
	"bz_ray_nl": Color("c99a5b"),
	"bz_paint_nl": Color("d9c9a2"),
	"bz_teal_nl": Color("4f7c78"),
	# Overpass Plaza kit (#415): warm concrete and rusted rebar.
	"bz_conc": Color("8c7f70"),
	"bz_conc_dark": Color("5e5348"),
	"bz_conc_light": Color("b3a592"),
	"bz_rebar": Color("4a3228"),
}

@export_file("*.glb") var glb_path: String = ""

static var _cache: Dictionary = {}
static var _kit_mat: ShaderMaterial = null

## A glb surface whose material is named this samples the shared kit palette (#794).
const KIT_MATERIAL_NAME := "kit_palette"
const KIT_SHADER := preload("res://art/env/kit_palette.gdshader")
const KIT_PALETTE_PATH := "res://art/env/level3/kit_palette.png"
## Swatch order in kit_palette.png (16 px wide each, material key -> swatch index).
const KIT_SWATCHES: Array[String] = [
	"bz_rust", "bz_rust_dark", "bz_glass_nl", "bz_iron", "bz_corr", "bz_corr_teal", "bz_corr_rust",
	"bz_plank", "bz_plank_dark", "bz_tarp", "bz_cloth_a", "bz_cloth_b", "bz_cloth_c", "bz_rope",
]


func _ready() -> void:
	if glb_path.is_empty() or get_child_count() > 0:
		return
	var inst := _instantiate_glb(glb_path)
	if inst == null:
		push_error("bazaar_prop: failed to load %s" % glb_path)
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
				if key == KIT_MATERIAL_NAME:
					mi.set_surface_override_material(s, kit_material())
				else:
					mi.set_surface_override_material(s, _material_for(key))
	for c: Node in root.get_children():
		_restyle(c)


## The one comic material every palette-kit surface shares (#794): the kit palette as albedo, the
## same bands/halftone/ink as `_material_for`. Built once, so a whole kit is one material.
static func kit_material() -> ShaderMaterial:
	if _kit_mat != null:
		return _kit_mat
	var m := ShaderMaterial.new()
	m.shader = KIT_SHADER
	m.set_shader_parameter("albedo_color", Color(1, 1, 1, 1))
	m.set_shader_parameter("albedo_texture", _load_palette())
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", 0.1)
	m.next_pass = _ink_pass()
	_kit_mat = m
	return m


static func _load_palette() -> Texture2D:
	if ResourceLoader.exists(KIT_PALETTE_PATH, "Texture2D"):
		var t := ResourceLoader.load(KIT_PALETTE_PATH, "Texture2D") as Texture2D
		if t != null:
			return t
	var img := Image.load_from_file(KIT_PALETTE_PATH)
	return ImageTexture.create_from_image(img) if img != null else null


static func _ink_pass() -> StandardMaterial3D:
	var ink := StandardMaterial3D.new()
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = INK
	ink.grow = true
	ink.grow_amount = OUTLINE_GROW_M
	return ink


func _material_for(key: String) -> Material:
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = COMIC_SHADER
	m.set_shader_parameter("albedo_color", LOOK.get(key, Color("a07f58")))
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", 0.1)
	if not key.ends_with("_nl"):
		m.next_pass = _ink_pass()
	_cache[key] = m
	return m
