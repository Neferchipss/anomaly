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

const FALLBACK_COLOR := Color("a07f58")

static var _cache: Dictionary = {}
static var _merged: Dictionary = {}
static var _palette_tex: Texture2D = null
static var _kit_mat: ShaderMaterial = null

## A glb surface whose material is named this is already one palette-kit surface (#794): UV picks the swatch,
## UV2 holds the metric UVs the painted trim bands read.
const KIT_MATERIAL_NAME := "kit_palette"
const KIT_SHADER := preload("res://art/env/kit_palette.gdshader")
const KIT_PALETTE_PATH := "res://art/env/level3/kit_palette.png"
## Swatch order in kit_palette.png (16 px wide each, swatch index -> material key).
const KIT_SWATCHES: Array[String] = [
	"bz_rust", "bz_rust_dark", "bz_glass_nl", "bz_iron", "bz_corr", "bz_corr_teal", "bz_corr_rust",
	"bz_plank", "bz_plank_dark", "bz_tarp", "bz_cloth_a", "bz_cloth_b", "bz_cloth_c", "bz_rope",
]
## The trim sheets, in the order the kit shader binds them.
const KIT_SHEETS: Array[String] = ["l3_trim_plaster_mudbrick", "l3_trim_tin_wood", "l3_trim_fabric"]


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
	LevelStreaming.apply_visibility_range(self)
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
			if _is_kit_mesh(mi.mesh):
				mi.set_surface_override_material(0, kit_material())
			else:
				mi.mesh = _merged_mesh(mi.mesh)
				# Also as overrides: l3_stack_batch.gd copies the overrides onto its MultiMesh mesh.
				for s: int in mi.mesh.get_surface_count():
					mi.set_surface_override_material(s, mi.mesh.surface_get_material(s))
	for c: Node in root.get_children():
		_restyle(c)


static func _is_kit_mesh(mesh: Mesh) -> bool:
	if mesh.get_surface_count() != 1:
		return false
	var mat: Material = mesh.surface_get_material(0)
	return mat != null and mat.resource_name == KIT_MATERIAL_NAME


## The one comic material every palette-kit surface shares (#794): the palette as albedo, and per swatch the
## trim band L3Detail gives that material, so a whole kit is one material and keeps its painted detail.
static func kit_material() -> ShaderMaterial:
	if _kit_mat != null:
		return _kit_mat
	var m := ShaderMaterial.new()
	m.shader = KIT_SHADER
	m.set_shader_parameter("albedo_color", Color(1, 1, 1, 1))
	m.set_shader_parameter("albedo_texture", load(KIT_PALETTE_PATH))
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", 0.1)
	for i: int in KIT_SHEETS.size():
		m.set_shader_parameter("sheet_%d" % i, load(L3Detail.TEX_DIR + KIT_SHEETS[i] + ".png"))
	var sheets := PackedInt32Array()
	var bands := PackedVector4Array()  # top px, bottom px, px per metre, strength
	var means := PackedVector4Array()  # linear mean rgb, mirror v
	sheets.resize(16)
	sheets.fill(-1)
	bands.resize(16)
	means.resize(16)
	for i: int in KIT_SWATCHES.size():
		var band: String = L3Detail.PROP_BANDS.get(KIT_SWATCHES[i], "")
		if band.is_empty():
			continue
		var b: Array = L3Detail.BANDS[band]
		var mean: Vector3 = b[5]
		sheets[i] = KIT_SHEETS.find(str(b[0]))
		bands[i] = Vector4(b[1], b[2], b[3], b[6])
		means[i] = Vector4(mean.x, mean.y, mean.z, 1.0 if b[4] else 0.0)
	m.set_shader_parameter("kit_sheet", sheets)
	m.set_shader_parameter("kit_band", bands)
	m.set_shader_parameter("kit_mean", means)
	m.set_shader_parameter("kit_hue", L3Detail.HUE)
	_kit_mat = m
	return m


## #1053: a kit piece used to keep one surface (one draw, one more for its ink hull) per glb material, up to 16.
## Every kit material is the same comic shader with only the albedo changed, so the colours now live in a tiny
## palette texture and each mesh is rebuilt as at most two surfaces: outlined paint, and flat `_nl` paint (no ink
## hull). Each vertex's UV points at its old material's palette texel; the shader reads albedo_color * texture, so
## the output colour is the same.
func _merged_mesh(src: Mesh) -> Mesh:
	var id: int = src.get_instance_id()
	if _merged.has(id) and _merged[id][0] == src:
		return _merged[id][1]
	var groups: Dictionary = {}  # "band|nl" -> group; one surface per detail band and outline mode
	for s: int in src.get_surface_count():
		var mat: Material = src.surface_get_material(s)
		var key: String = mat.resource_name if mat != null else ""
		var arrays: Array = src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if src.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES or verts.is_empty():
			_merged[id] = [src, src]
			return src
		var band: String = L3Detail.prop_band(glb_path.get_file(), key)
		# detail bands read the glb UVs (metres) and SAM 3D models their own texture, so those keep their own surface
		var banded: bool = not band.is_empty() or key.begins_with(Sam3dLook.PREFIX)
		var gk: String = (band + "|" + key) if banded else ("|nl" if key.ends_with("_nl") else "|")
		if not groups.has(gk):
			groups[gk] = _new_group()
		var g: Dictionary = groups[gk]
		var gv: PackedVector3Array = g["v"]
		var gn: PackedVector3Array = g["n"]
		var guv: PackedVector2Array = g["uv"]
		var gi: PackedInt32Array = g["i"]
		var base: int = gv.size()
		var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
		gv.append_array(verts)
		if normals is PackedVector3Array and (normals as PackedVector3Array).size() == verts.size():
			gn.append_array(normals as PackedVector3Array)
		else:
			var flat := PackedVector3Array()
			flat.resize(verts.size())
			flat.fill(Vector3.UP)
			gn.append_array(flat)
		var uvs := PackedVector2Array()
		uvs.resize(verts.size())
		if banded:
			var raw: Variant = arrays[Mesh.ARRAY_TEX_UV]
			if raw is PackedVector2Array and (raw as PackedVector2Array).size() == verts.size():
				uvs = raw as PackedVector2Array
		else:
			uvs.fill(Vector2((_palette_index(key) + 0.5) / float(_palette_width()), 0.5))
		guv.append_array(uvs)
		var idx: Variant = arrays[Mesh.ARRAY_INDEX]
		if idx is PackedInt32Array and not (idx as PackedInt32Array).is_empty():
			for i: int in (idx as PackedInt32Array):
				gi.append(i + base)
		else:
			for i: int in verts.size():
				gi.append(i + base)
		g["v"] = gv
		g["n"] = gn
		g["uv"] = guv
		g["i"] = gi
	var out := ArrayMesh.new()
	for gk2: String in groups:
		var g2: Dictionary = groups[gk2]
		if (g2["i"] as PackedInt32Array).is_empty():
			continue
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g2["v"]
		a[Mesh.ARRAY_NORMAL] = g2["n"]
		a[Mesh.ARRAY_TEX_UV] = g2["uv"]
		a[Mesh.ARRAY_INDEX] = g2["i"]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, _banded_material(gk2) if not gk2.begins_with("|") else _palette_material(gk2.ends_with("|nl"), ""))
	_merged[id] = [src, out]
	return out


static func _new_group() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "i": PackedInt32Array()}


static func _palette_width() -> int:
	return LOOK.size() + 1


static func _palette_index(key: String) -> int:
	return LOOK.keys().find(key) if LOOK.has(key) else LOOK.size()


static func _palette_texture() -> Texture2D:
	if _palette_tex == null:
		var img := Image.create(_palette_width(), 1, false, Image.FORMAT_RGBA8)
		for i: int in LOOK.size():
			img.set_pixel(i, 0, LOOK[LOOK.keys()[i]])
		img.set_pixel(LOOK.size(), 0, FALLBACK_COLOR)
		_palette_tex = ImageTexture.create_from_image(img)
	return _palette_tex


func _banded_material(gk: String) -> Material:
	var parts: PackedStringArray = gk.split("|")
	var key: String = parts[1]
	var ck: String = "band/" + gk
	if _cache.has(ck):
		return _cache[ck]
	var m := ShaderMaterial.new()
	m.shader = SURFACE_SHADER
	m.set_shader_parameter("surface_kind", -1)
	L3Detail.apply_prop(m, parts[0])
	m.set_shader_parameter("albedo_color", LOOK.get(key, FALLBACK_COLOR))
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", 0.1)
	Sam3dLook.apply(m, key)
	_cache[ck] = m
	return m


func _palette_material(flat_paint: bool, band: String) -> Material:
	var ck: String = ("pal_nl/" if flat_paint else "pal/") + band
	if _cache.has(ck):
		return _cache[ck]
	var m := ShaderMaterial.new()
	m.resource_name = "bz_palette_nl" if flat_paint else "bz_palette"
	m.shader = SURFACE_SHADER
	m.set_shader_parameter("surface_kind", -1)
	L3Detail.apply_prop(m, band)
	m.set_shader_parameter("albedo_color", Color.WHITE)
	m.set_shader_parameter("albedo_texture", _palette_texture())
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", 0.1)
	_cache[ck] = m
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
