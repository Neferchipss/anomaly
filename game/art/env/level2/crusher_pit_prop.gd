extends Node3D
## One Crusher Pit kit piece (#400): loads a `.glb` (imported or not, same fallback as
## res://art/weapons/glb_loader.gd) and swaps its flat glTF materials for the shared comic
## surface shader plus a distance-culled ink hull child (InkHull, 35 m). Visual only, except the closed shipping
## containers (#2258), which also get a box collider the size of the model so nobody walks into one.

## crusher_surface is the comic shader plus world-space patterns; props use it in uv mode (no pattern) so the
## trim-sheet detail (#1029) rides on the glb UVs.
const COMIC_SHADER := preload("res://art/env/level2/crusher_surface.gdshader")
const L2Detail := preload("res://art/env/level2/l2_detail.gd")
const OUTLINE_GROW_M := 0.018
## The dead press heads (the crusher blocks) wear their own hand-painted sheet (#2117) instead of flat iron: one
## picture projected over body, ribs and pickets. Same surfaces as the glb, so the draw item count is unchanged.
const PRESS_HEAD_GLB := "cp_press_head.glb"
const PRESS_SHADER := preload("res://art/env/level2/press_head.gdshader")
const PRESS_PAINT := preload("res://art/env/level2/textures/l2_press_paint.png")
## Material name -> brightness of the sheet on it (the steel ribs and cap read as raised metal).
const PRESS_TINT := {"cp_iron": 1.0, "cp_hazard": 1.0, "cp_streak": 1.0, "cp_steel": 1.14}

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

const CONTAINER_PREFIX := "cp_container"
## The three container models are one shape: this size, standing on their origin.
const CONTAINER_SIZE_M := Vector3(5.68, 2.677, 6.24)
const SOLID_NAME := "Solid"

@export_file("*.glb") var glb_path: String = ""
## Off where the level already carries the container collision (the Crusher Pit's baked boxes).
@export var solid: bool = true
## Hand-painted trim-sheet detail (#1029); off renders the flat zone colours as before.
@export var detail: bool = true
@export var casts_shadow: bool = false
## Ink outline budget (#1145). `ink_hull = false` gives the piece no outline (thin or stacked pieces whose
## silhouette another outlined prop already draws). `ink_only` lists material-name prefixes: when set, only
## surfaces whose material starts with one of them are outlined (the body shell carries the silhouette).
@export var ink_hull: bool = true
@export var ink_only: PackedStringArray = PackedStringArray()

static var _cache: Dictionary = {}


func _ready() -> void:
	_build_visual()
	_add_solid()


func _build_visual() -> void:
	if glb_path.is_empty() or get_child_count() > 0:
		return
	var inst := _instantiate_glb(glb_path)
	if inst == null:
		push_error("crusher_pit_prop: failed to load %s" % glb_path)
		return
	add_child(inst)
	_restyle(inst)
	_apply_shadows()
	# Distance cull by size class (#780); before the hulls, which carry their own.
	LevelStreaming.apply_visibility_range(self)
	if ink_hull:
		InkHull.add_hulls(inst, OUTLINE_GROW_M, _is_outlined)


## A batched piece has an empty `glb_path` and keeps the glb in its meta (CrusherPitBatch).
func _add_solid() -> void:
	var used: String = glb_path if not glb_path.is_empty() else String(get_meta(&"batched_glb", ""))
	if not solid or not used.get_file().begins_with(CONTAINER_PREFIX) or has_node(NodePath(SOLID_NAME)):
		return
	# a piece may be squashed (the connector stacks are half as wide): the body stays unscaled, the box is sized
	var s: Vector3 = global_transform.basis.get_scale().abs()
	var box := BoxShape3D.new()
	box.size = CONTAINER_SIZE_M * s
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = Vector3(0.0, box.size.y * 0.5, 0.0)
	var body := StaticBody3D.new()
	body.name = SOLID_NAME
	body.scale = Vector3.ONE / s
	body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	body.add_child(shape)
	add_child(body)


func _is_outlined(_s: int, key: String) -> bool:
	if NO_INK.has(key):
		return false
	if ink_only.is_empty():
		return true
	for prefix: String in ink_only:
		if key.begins_with(prefix):
			return true
	return false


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
	if PRESS_TINT.has(key) and glb_path.ends_with(PRESS_HEAD_GLB):
		return _press_material(key)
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


func _press_material(key: String) -> Material:
	var cache_key := "press|%s" % key
	if not _cache.has(cache_key):
		var m := ShaderMaterial.new()
		m.shader = PRESS_SHADER
		m.set_shader_parameter("press_paint", PRESS_PAINT)
		m.set_shader_parameter("press_tint", PRESS_TINT[key])
		m.set_shader_parameter("roughness_value", 0.92)
		m.set_shader_parameter("specular_strength", 0.1)
		_cache[cache_key] = m
	return _cache[cache_key]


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
