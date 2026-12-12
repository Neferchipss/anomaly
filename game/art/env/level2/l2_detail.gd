extends RefCounted
## Level 2 hand-painted albedo detail (#1029): which trim-sheet band each material wears and the uniform values
## that go with it (the maths is in l2_detail.gdshaderinc; same method as Level 1, #964 / #996).
##
## Rule: albedo = albedo_color * mix(1, tex / mean(tex), strength). The zone colour stays the average colour,
## the texture only adds detail. The game copies of the sheets are 1024 px (the 2048 px sources downsampled).

const TEX_DIR := "res://art/env/level2/textures/"

## band id -> [sheet, band top px, band bottom px, px per metre, mirror v, linear mean, strength, flat only]
## measured by art-src/env/level2/measure_bands.py. None of these bands is seamless vertically, so all mirror.
## ground: tileable, 1024 px = 5 m, up-facing faces only (vertical faces never get the sand pattern).
const BANDS := {
	"blocks": ["l2_trim_concrete_brick", 6.0, 252.0, 160.0, true, Vector3(0.4772, 0.3809, 0.2398), 0.75, false],
	"plain": ["l2_trim_concrete_brick", 262.0, 446.0, 110.0, true, Vector3(0.5145, 0.4055, 0.2467), 0.7, false],
	"cracked": ["l2_trim_concrete_brick", 856.0, 1020.0, 110.0, true, Vector3(0.4511, 0.3530, 0.2108), 0.7, false],
	"plate": ["l2_trim_scrap_metal", 6.0, 252.0, 130.0, true, Vector3(0.5027, 0.3706, 0.2057), 0.7, false],
	"corrug": ["l2_trim_scrap_metal", 264.0, 452.0, 146.0, true, Vector3(0.2868, 0.1803, 0.0980), 0.75, false],
	"rustplate": ["l2_trim_scrap_metal", 570.0, 764.0, 120.0, true, Vector3(0.2161, 0.1140, 0.0644), 0.65, false],
	"ground": ["l2_ground", 0.0, 1024.0, 204.8, false, Vector3(0.5971, 0.4522, 0.2454), 0.45, true],
}

## Kit pieces already model their own plates, ribs and bolts, so their metal gets the plain rust plate band (no
## second rib pattern). Only the glb materials listed here are textured; everything else keeps its flat colour.
const METAL_MATS := ["cp_rust", "cp_rust_dark", "cp_plate", "cp_steel", "cp_cont_rust", "cp_cont_teal",
	"cp_cont_ochre", "dd_car_a", "dd_car_b", "dd_car_c", "dd_lattice"]

static var _tex_cache: Dictionary = {}


static func _tex(sheet: String) -> Texture2D:
	if not _tex_cache.has(sheet):
		_tex_cache[sheet] = load(TEX_DIR + sheet + ".png") as Texture2D
	return _tex_cache[sheet]


## Band for a Level 2 glb material (LOOK key). "" = no texture.
static func prop_band(mat: String) -> String:
	return "rustplate" if mat in METAL_MATS else ""


## Sets the detail uniforms of a prop material (uv mode: the glb UVs are metres). "" leaves it off.
static func apply_prop(m: ShaderMaterial, band: String) -> void:
	m.set_shader_parameter("detail_uv_mode", true)
	if band.is_empty():
		return
	var b: Array = BANDS[band]
	m.set_shader_parameter("detail_tex", _tex(b[0]))
	m.set_shader_parameter("detail_band_px", Vector2(b[1], b[2]))
	m.set_shader_parameter("detail_ppm", b[3])
	m.set_shader_parameter("detail_mirror", b[4])
	m.set_shader_parameter("detail_mean", b[5])
	m.set_shader_parameter("detail_strength", b[6])
	m.set_shader_parameter("detail_flat_only", b[7])
