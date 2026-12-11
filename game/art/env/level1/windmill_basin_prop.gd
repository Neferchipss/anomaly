extends Node3D
## One Windmill Basin kit piece (#342): loads a `.glb` (imported or not, same fallback as
## res://art/weapons/glb_loader.gd) and swaps its flat glTF materials for the shared comic
## surface shader plus an ink outline pass. Visual only: no collision is created.

## The windmill surface shader is the comic shader with only the albedo changed; props use it in uv mode
## (no procedural pattern) so the trim-sheet detail (#964) can ride on the glb UVs.
const COMIC_SHADER := preload("res://art/env/level1/windmill_surface.gdshader")
const L1Detail := preload("res://art/env/level1/l1_detail.gd")
const INK := Color(0.0784, 0.0627, 0.0706, 1.0)
const OUTLINE_GROW_M := 0.018

## Zone 1 palette (art bible): material name in the glb -> albedo.
const LOOK := {
	"wb_concrete": Color("b9a68a"),
	"wb_stone": Color("9d8a72"),
	"wb_stone_dark": Color("74685a"),
	"wb_rust": Color("8a5d42"),
	"wb_rust_dark": Color("5f4436"),
	"wb_steel": Color("77767a"),
	"wb_iron": Color("3a3638"),
	"wb_wood": Color("8f7a5e"),
	"wb_sand": Color("c4ad87"),
}

@export_file("*.glb") var glb_path: String = ""
@export var casts_shadow: bool = false
## Hand-painted trim-sheet detail (#964); off renders the flat zone colours as before.
@export var detail: bool = true

static var _cache: Dictionary = {}


func _ready() -> void:
	if glb_path.is_empty() or get_child_count() > 0:
		return
	var inst := _instantiate_glb(glb_path)
	if inst == null:
		push_error("windmill_basin_prop: failed to load %s" % glb_path)
		return
	add_child(inst)
	_restyle(inst)
	_apply_shadows()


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
	var band: String = L1Detail.windmill_band(glb_path.get_file().get_basename(), key) if detail else ""
	var cache_key := "%s|%s" % [key, band]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var m := ShaderMaterial.new()
	m.shader = COMIC_SHADER
	m.set_shader_parameter("albedo_color", LOOK.get(key, Color("b2956d")))
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", 0.1)
	m.set_shader_parameter("detail_uv_mode", true)
	L1Detail.apply_prop(m, band)
	if key != "wb_sand":
		var ink := StandardMaterial3D.new()
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = INK
		ink.grow = true
		ink.grow_amount = OUTLINE_GROW_M
		m.next_pass = ink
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
