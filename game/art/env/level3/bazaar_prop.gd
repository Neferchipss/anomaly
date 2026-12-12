extends Node3D
## One Slanted Bazaar kit piece (#408): loads a `.glb` (imported or not, same fallback as
## res://art/weapons/glb_loader.gd) and swaps its flat glTF materials for the shared comic
## surface shader plus a distance-culled ink hull child (InkHull, 35 m). Materials ending in `_nl` are flat paint and get no
## outline. Visual only: no collision is created.

## The comic surface plus the painted detail uniforms; surface_kind -1 = no procedural pattern.
const SURFACE_SHADER := preload("res://art/env/level3/bazaar_surface.gdshader")
const L3Detail := preload("res://art/env/level3/l3_detail.gd")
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
@export var casts_shadow: bool = false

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
	_apply_shadows()
	InkHull.add_hulls(inst, OUTLINE_GROW_M, func(_s: int, key: String) -> bool: return not key.ends_with("_nl"))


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
					mi.set_surface_override_material(s, _material_for(key, L3Detail.prop_band(glb_path.get_file(), key)))
	for c: Node in root.get_children():
		_restyle(c)


## The one comic material every palette-kit surface shares (#794): the kit palette as albedo, the
## same bands/halftone as `_material_for`. Built once, so a whole kit is one material.
static func kit_material() -> ShaderMaterial:
	if _kit_mat != null:
		return _kit_mat
	var m := ShaderMaterial.new()
	m.shader = KIT_SHADER
	m.set_shader_parameter("albedo_color", Color(1, 1, 1, 1))
	m.set_shader_parameter("albedo_texture", _load_palette())
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", 0.1)
	_kit_mat = m
	return m


static func _load_palette() -> Texture2D:
	if ResourceLoader.exists(KIT_PALETTE_PATH, "Texture2D"):
		var t := ResourceLoader.load(KIT_PALETTE_PATH, "Texture2D") as Texture2D
		if t != null:
			return t
	var img := Image.load_from_file(KIT_PALETTE_PATH)
	return ImageTexture.create_from_image(img) if img != null else null


func _material_for(key: String, band: String) -> Material:
	var cache_key: String = key + "/" + band
	if _cache.has(cache_key):
		return _cache[cache_key]
	var m := ShaderMaterial.new()
	m.shader = SURFACE_SHADER
	m.set_shader_parameter("surface_kind", -1)
	L3Detail.apply_prop(m, band)
	m.set_shader_parameter("albedo_color", LOOK.get(key, Color("a07f58")))
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", 0.1)
	_cache[cache_key] = m
	return m


## Shadow pass (#782). The sun's shadow map re-renders every caster once per split, so a kit piece
## stays out of it unless it is a big shape: anything under SHADOW_MIN_M on every axis never casts,
## nor do flat slabs and floor / ceiling / scatter / litter / laundry / decal / silt / rubble pieces.
## Walls, pillars and buildings (SHADOW_BIG_M and up) keep casting so the big shapes still read.
## `casts_shadow = true` puts the whole piece back in.
const SHADOW_MIN_M := 1.0
const SHADOW_BIG_M := 3.0
const SHADOW_FLAT_M := 0.5
const NO_SHADOW_WORDS: Array[String] = [
	"floor", "ceiling", "scatter", "litter", "laundry", "decal", "silt", "rubble", "debris", "drift",
]


func _apply_shadows() -> void:
	if casts_shadow:
		return
	var inv: Transform3D = global_transform.affine_inverse()
	var scl: Vector3 = global_transform.basis.get_scale().abs()
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var box: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
		var dims: Vector3 = box.size * scl
		var longest: float = maxf(dims.x, maxf(dims.y, dims.z))
		var flat: bool = dims.y < SHADOW_FLAT_M and maxf(dims.x, dims.z) >= SHADOW_MIN_M
		if longest < SHADOW_BIG_M or flat or _named_no_shadow(mi):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _named_no_shadow(mi: Node) -> bool:
	var node: Node = mi
	while node != null:
		var lower: String = String(node.name).to_lower()
		for w: String in NO_SHADOW_WORDS:
			if w in lower:
				return true
		if node == self:
			break
		node = node.get_parent()
	return false
