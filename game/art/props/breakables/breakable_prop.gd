extends Node3D
## One breakable prop (#629): loads a `bk_*.glb` (imported or not) and swaps its flat glTF materials for the
## shared comic surface shader plus the ink outline pass, by material name. Visual only: no collision, no
## break logic (that is the Breakable task). `broken` picks the `_broken` model of the same prop.
## The rivet mark (`bk_bone`) stays bone white and keeps its outline; amber, cyan, red and acid green are
## reserved, so no material here uses them.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const INK := Color(0.0784, 0.0627, 0.0706, 1.0)
const OUTLINE_GROW_M := 0.015
const DIR := "res://art/props/breakables/"

## material name in the glb -> [albedo, specular_strength]
const LOOK := {
	"bk_wood": [Color("9a8062"), 0.05],
	"bk_wood_dark": [Color("6e5a44"), 0.05],
	"bk_wood_raw": [Color("c4ab82"), 0.05],
	"bk_rust": [Color("8a5d42"), 0.16],
	"bk_rust_dark": [Color("5f4436"), 0.14],
	"bk_iron": [Color("3a3638"), 0.22],
	"bk_glass": [Color("cfd8c8"), 0.3],
	"bk_cream": [Color("efe3c2"), 0.05],
	"bk_cloth": [Color("b9a68a"), 0.02],
	"bk_bone": [Color("efe8d6"), 0.04],
}

@export_enum("crate", "drum", "lamp", "jar", "junk", "rivet_mark") var kind: String = "crate"
@export var broken: bool = false
@export var outline: bool = true

static var _cache: Dictionary = {}


func _ready() -> void:
	if get_child_count() > 0:
		return
	var file := "bk_%s%s.glb" % [kind, "_broken" if broken and kind != "rivet_mark" else ""]
	var inst := _instantiate_glb(DIR + file)
	if inst == null:
		push_error("breakable_prop: failed to load %s" % file)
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
	var cache_key := "%s|%s" % [key, outline]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var look: Array = LOOK.get(key, [Color("9a8062"), 0.1])
	var m := ShaderMaterial.new()
	m.shader = COMIC_SHADER
	m.set_shader_parameter("albedo_color", look[0])
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", look[1])
	if outline:
		var ink := StandardMaterial3D.new()
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = INK
		ink.grow = true
		ink.grow_amount = OUTLINE_GROW_M
		m.next_pass = ink
	_cache[cache_key] = m
	return m
