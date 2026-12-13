extends Node3D
## One Dry Cistern kit piece (#335): loads a `.glb` (imported or not, same fallback as
## res://art/weapons/glb_loader.gd) and swaps its flat glTF materials for the shared comic
## surface shader plus a distance-culled ink hull child (InkHull, 35 m). Visual only: no collision is created.

## The cistern surface shader is the comic shader with only the albedo changed; props use it in uv mode
## (no procedural pattern) so the trim-sheet detail (#964) can ride on the glb UVs.
const COMIC_SHADER := preload("res://art/env/level1/cistern_surface.gdshader")
const L1Detail := preload("res://art/env/level1/l1_detail.gd")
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
@export var casts_shadow: bool = false
@export var outline: bool = true
## Hand-painted trim-sheet detail (#964); off renders the flat zone colours as before.
@export var detail: bool = true

static var _cache: Dictionary = {}
static var _kit_mats: Dictionary = {}  # detail (bool) -> shared ShaderMaterial
static var _hull_cache: Dictionary = {}  # source mesh id -> hull mesh without sand

## A glb surface whose material is named this samples the shared kit palette (#795).
const KIT_MATERIAL_NAME := "kit_palette"
const KIT_SHADER := preload("res://art/env/kit_palette.gdshader")
const KIT_PALETTE_PATH := "res://art/env/level1/kit_palette.png"
## Swatch order in kit_palette.png (16 px wide each); the colours are the LOOK entries above.
const KIT_SWATCHES: Array[String] = [
	"concrete_bleached", "concrete_stained", "waterline_crust", "rust_dull",
	"iron_dark", "rubble_tan", "wood_dead", "sand_drift",
]


func _ready() -> void:
	L1Detail.dress_arena_of(self)
	if glb_path.is_empty() or get_child_count() > 0:
		return
	var inst := _instantiate_glb(glb_path)
	if inst == null:
		push_error("dry_cistern_prop: failed to load %s" % glb_path)
		return
	add_child(inst)
	_restyle(inst)
	_apply_shadows()
	LevelStreaming.apply_visibility_range(self)
	if outline:
		InkHull.add_hulls(inst, OUTLINE_GROW_M, func(_s: int, key: String) -> bool: return key != "sand_drift")
		_drop_sand_from_kit_hulls()


## A palette piece is one surface, so InkHull cannot skip its sand by material name: swap the hull's mesh
## for a copy without the sand-swatch triangles (cached per source mesh).
func _drop_sand_from_kit_hulls() -> void:
	for n: Node in find_children(InkHull.HULL_NAME, "MultiMeshInstance3D", true, false):
		var src: Mesh = (n.get_parent() as MeshInstance3D).mesh
		var mat: Material = src.surface_get_material(0)
		if mat != null and mat.resource_name == KIT_MATERIAL_NAME:
			(n as MultiMeshInstance3D).multimesh.mesh = _without_sand(src)


static func _without_sand(src: Mesh) -> Mesh:
	var id: int = src.get_instance_id()
	if _hull_cache.has(id):
		return _hull_cache[id]
	var arrays: Array = src.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_TEX_UV2] == null:
		return src
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var sand: int = KIT_SWATCHES.find("sand_drift")
	var kept := PackedInt32Array()
	for f: int in range(0, idx.size(), 3):
		if int(uv2[idx[f]].x * 16.0) != sand:
			kept.append_array(idx.slice(f, f + 3))
	var out: Mesh = src
	if kept.size() < idx.size():
		arrays[Mesh.ARRAY_INDEX] = kept
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out = mesh
	_hull_cache[id] = out
	return out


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
					mi.set_surface_override_material(s, kit_material(detail))
				else:
					mi.set_surface_override_material(s, _material_for(key))
	for c: Node in root.get_children():
		_restyle(c)


## The comic material every palette-kit surface shares (#795): the kit palette as albedo, and per swatch
## the same trim band (#964) and specular `_material_for` gives that material on a block-wall piece. Built
## once per detail setting, so the whole Level 1 kit is one material.
static func kit_material(with_detail: bool = true) -> ShaderMaterial:
	if _kit_mats.has(with_detail):
		return _kit_mats[with_detail]
	var m := ShaderMaterial.new()
	m.shader = KIT_SHADER
	m.set_shader_parameter("albedo_color", Color(1, 1, 1, 1))
	m.set_shader_parameter("albedo_texture", _load_palette())
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("swatch_detail", true)
	m.set_shader_parameter("detail_tex", L1Detail._tex("trim_masonry"))
	m.set_shader_parameter("swatch_metal_tex", L1Detail._tex("trim_metal"))
	m.set_shader_parameter("swatch_wood_tex", L1Detail._tex("trim_wood"))
	m.set_shader_parameter("detail_floor_tex", L1Detail._tex("ground_sand"))
	var sheets: Array[String] = ["trim_masonry", "trim_metal", "trim_wood", "ground_sand"]
	var bands := PackedVector4Array()
	var means := PackedVector4Array()
	var opts := PackedVector4Array()
	for key: String in KIT_SWATCHES:
		# Every kit piece maps materials to bands the way a wall panel does.
		var b: Array = L1Detail.BANDS[L1Detail.cistern_band("wall_panel_a", key)]
		var mean: Vector3 = b[5]
		bands.append(Vector4(b[1], b[2], b[3], sheets.find(b[0])))
		means.append(Vector4(mean.x, mean.y, mean.z, b[6] if with_detail else 0.0))
		opts.append(Vector4(float(b[4]), float(b[7]), LOOK[key][1], 0.0))
	m.set_shader_parameter("swatch_band", bands)
	m.set_shader_parameter("swatch_mean", means)
	m.set_shader_parameter("swatch_opts", opts)
	_kit_mats[with_detail] = m
	return m


static func _load_palette() -> Texture2D:
	if ResourceLoader.exists(KIT_PALETTE_PATH, "Texture2D"):
		var t := ResourceLoader.load(KIT_PALETTE_PATH, "Texture2D") as Texture2D
		if t != null:
			return t
	var img := Image.load_from_file(KIT_PALETTE_PATH)
	return ImageTexture.create_from_image(img) if img != null else null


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
	Sam3dLook.apply(m, key)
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
