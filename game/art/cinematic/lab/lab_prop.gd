extends Node3D
## One piece of the opening cinematic's laboratory set (#2026): loads `glb/lab_<piece>.glb` and swaps its flat
## materials for the shared comic surface shader plus an ink hull, by material name. Built by
## `art-src/cinematic/lab/build_lab.py`. Cinematic only: no collision.
##
## Amber is only the tank liquid (`lab_amber`); red glow is only the veins (`lab_vein`).
## Animated parts: `reels_turning` (recorder), `liquid_level` (tank), `vein_glow` (arms).

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const DIR := "res://art/cinematic/lab/glb/"
const AMBER := Color("ffb21f")
const VEIN_RED := Color("ff2d3a")
## Zone 5 (inside the machine) teal-grey shadow.
const SHADOW_TINT := Color("2f393b")
## The liquid's height at `liquid_level` 0, as a share of the full column.
const LIQUID_EMPTY := 0.04

## material name -> [albedo, specular_strength]
const LOOK := {
	"lab_steel": [Color("9aa0a0"), 0.35],
	"lab_steel_dark": [Color("5b6064"), 0.3],
	"lab_sheet": [Color("d8d5ca"), 0.02],
	"lab_mattress": [Color("8d9a97"), 0.02],
	"lab_strap": [Color("75603f"), 0.05],
	"lab_rust": [Color("8a5238"), 0.12],
	"lab_rust_dark": [Color("543428"), 0.08],
	"lab_rust_hi": [Color("a9714c"), 0.16],
	"lab_hull": [Color("5c3d34"), 0.08],
	"lab_hull_b": [Color("4d3936"), 0.08],
	"lab_cable": [Color("262022"), 0.2],
	"lab_tile_a": [Color("b4b4a6"), 0.1],
	"lab_tile_b": [Color("949a92"), 0.1],
	"lab_tile_c": [Color("a39a86"), 0.06],
	"lab_grout": [Color("46423f"), 0.0],
	"lab_black": [Color("2a2628"), 0.25],
	"lab_rubber": [Color("332d2e"), 0.18],
	"lab_paper": [Color("e9e1c8"), 0.0],
	"lab_ink": [Color("1a1517"), 0.0],
	"lab_ink_soft": [Color("4a4448"), 0.0],
	"lab_wood": [Color("7d654a"), 0.05],
	"lab_rec_body": [Color("46575a"), 0.3],
	"lab_rec_face": [Color("b9b4a2"), 0.2],
	"lab_button": [Color("8c241d"), 0.5],
	"lab_tape": [Color("3c2b22"), 0.3],
	"lab_pen": [Color("211d20"), 0.45],
	"lab_skin": [Color("b88a6c"), 0.05],
	"lab_tag": [Color("d2c9ac"), 0.05],
	"lab_drum": [Color("566459"), 0.2],
	"lab_lamp_paint": [Color("55706c"), 0.35],
}
## Surfaces too thin, clear or glowing for an ink hull.
const NO_INK: PackedStringArray = ["lab_glass", "lab_pane", "lab_vial", "lab_amber", "lab_vein", "lab_bulb",
	"lab_coat", "lab_ink", "lab_ink_soft"]
## Ink hull width in metres: pieces seen very close get a finer line.
const INK_M := {
	"room": 0.009, "bed": 0.004, "bed_covered": 0.004, "glass": 0.005, "drum_table": 0.004, "lamp": 0.004,
	"tank": 0.003, "recorder": 0.0016, "tray": 0.0012, "clipboard": 0.0009, "arm_limp": 0.0011,
	"arm_grip": 0.0011, "pen": 0.0005, "dropper": 0.0005, "syringe": 0.0005, "wrist_tag": 0.0007,
}

@export var piece: String = "recorder"
@export var reels_turning: bool = true
@export var reel_speed: float = 2.2
@export_range(0.0, 1.0) var liquid_level: float = 0.55:
	set(value):
		liquid_level = clampf(value, 0.0, 1.0)
		_apply_liquid()
@export_range(0.0, 1.0) var vein_glow: float = 0.0:
	set(value):
		vein_glow = clampf(value, 0.0, 1.0)
		_apply_veins()

var _reels: Array[Node3D] = []
var _liquid: Node3D
var _vein_material: ShaderMaterial
var _materials: Dictionary = {}


func _ready() -> void:
	var inst := _load_glb("%slab_%s.glb" % [DIR, piece])
	if inst == null:
		push_error("lab_prop: failed to load piece '%s'" % piece)
		return
	inst.name = "Model"
	add_child(inst)
	_restyle(inst)
	InkHull.add_hulls(inst, INK_M.get(piece, 0.004), func(_s: int, key: String) -> bool: return not NO_INK.has(key), 0.0)
	for reel_name: String in ["reel_l", "reel_r"]:
		var reel := inst.find_child(reel_name, true, false) as Node3D
		if reel != null:
			_reels.append(reel)
	_liquid = inst.find_child("liquid", true, false) as Node3D
	_apply_liquid()
	_apply_veins()
	set_process(not _reels.is_empty())


func _process(delta: float) -> void:
	if not reels_turning:
		return
	for reel: Node3D in _reels:
		reel.rotate_y(-reel_speed * delta)


func _apply_liquid() -> void:
	if _liquid != null:
		_liquid.scale.y = lerpf(LIQUID_EMPTY, 1.0, liquid_level)


func _apply_veins() -> void:
	if _vein_material != null:
		# Unlit veins are a dull bruise colour; the red only shows as they light up.
		_vein_material.set_shader_parameter("albedo_color", Color("6f4a55").lerp(VEIN_RED, vein_glow))
		_vein_material.set_shader_parameter("emissive_energy", vein_glow * 1.6)


func _load_glb(path: String) -> Node3D:
	if ResourceLoader.exists(path, "PackedScene"):
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		if packed != null:
			return packed.instantiate() as Node3D
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, path.get_base_dir(), state) != OK:
		return null
	return doc.generate_scene(state) as Node3D


func _restyle(root: Node) -> void:
	var mi := root as MeshInstance3D
	if mi != null and mi.mesh != null:
		for s: int in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			var key: String = src.resource_name if src != null else ""
			mi.set_surface_override_material(s, _material_for(key))
		if mi.mesh.get_surface_count() > 0 and mi.get_surface_override_material(0) is StandardMaterial3D:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in root.get_children():
		_restyle(child)


func _material_for(key: String) -> Material:
	if _materials.has(key):
		return _materials[key]
	var made: Material
	match key:
		"lab_coat":
			made = _flat(Color("141012"))
		"lab_bulb":
			made = _flat(Color("fff6e4"))
		"lab_glass":
			made = _clear(Color(0.75, 0.86, 0.84, 0.13))
		"lab_vial":
			made = _clear(Color(0.72, 0.84, 0.86, 0.55))
		"lab_pane":
			made = _clear(Color(0.62, 0.76, 0.74, 0.22))
		"lab_amber":
			var amber := _comic(AMBER, 0.0)
			amber.set_shader_parameter("emissive_enabled", true)
			amber.set_shader_parameter("emissive_color", AMBER)
			amber.set_shader_parameter("emissive_energy", 0.75)
			amber.set_shader_parameter("emissive_lighting_weight", 0.35)
			made = amber
		"lab_vein":
			_vein_material = _comic(VEIN_RED, 0.0)
			_vein_material.set_shader_parameter("emissive_enabled", true)
			_vein_material.set_shader_parameter("emissive_color", VEIN_RED)
			_vein_material.set_shader_parameter("emissive_lighting_weight", 0.5)
			made = _vein_material
		_:
			var look: Array = LOOK.get(key, [Color("9a9a94"), 0.1])
			made = _comic(look[0], look[1])
	made.resource_name = key
	_materials[key] = made
	return made


func _comic(albedo: Color, specular: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = COMIC_SHADER
	m.set_shader_parameter("albedo_color", albedo)
	m.set_shader_parameter("roughness_value", 0.9)
	m.set_shader_parameter("specular_strength", specular)
	m.set_shader_parameter("shadow_tint", SHADOW_TINT)
	m.set_shader_parameter("shadow_tint_strength", 0.6)
	return m


func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m


func _clear(color: Color) -> StandardMaterial3D:
	var m := _flat(color)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m
