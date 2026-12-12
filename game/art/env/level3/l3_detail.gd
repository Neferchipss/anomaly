extends RefCounted
## Level 3 hand-painted albedo detail (#1057), Level 1's method (level1/l1_detail.gd and .gdshaderinc):
## albedo = albedo_color * mix(1, tex / mean(tex), strength). The band table is the single source:
## art-src/env/level3/apply_trim.py reads it to set the greybox materials, bazaar_prop.gd uses it for the kit.

const TEX_DIR := "res://art/env/level3/textures/"
const HUE := 0.45

## band id -> [sheet, band top px, band bottom px, px per metre, mirror v, linear mean, strength]
const BANDS := {
	"plaster": ["l3_trim_plaster_mudbrick", 6.0, 250.0, 100.0, true, Vector3(0.6055, 0.3655, 0.1371), 0.75],
	"brick": ["l3_trim_plaster_mudbrick", 262.0, 468.0, 170.0, true, Vector3(0.4186, 0.1970, 0.0732), 0.7],
	"teal": ["l3_trim_plaster_mudbrick", 564.0, 762.0, 90.0, true, Vector3(0.1284, 0.2231, 0.2094), 0.65],
	"foot": ["l3_trim_plaster_mudbrick", 862.0, 1018.0, 100.0, true, Vector3(0.6035, 0.4783, 0.3035), 0.6],
	"patch": ["l3_trim_tin_wood", 6.0, 248.0, 140.0, true, Vector3(0.3575, 0.2153, 0.1148), 0.7],
	"strip": ["l3_trim_tin_wood", 488.0, 532.0, 150.0, true, Vector3(0.1968, 0.1194, 0.0891), 0.7],
	"planks": ["l3_trim_tin_wood", 556.0, 704.0, 200.0, true, Vector3(0.3929, 0.2421, 0.1211), 0.65],
	"corrug": ["l3_trim_tin_wood", 834.0, 1008.0, 150.0, true, Vector3(0.2657, 0.1394, 0.0903), 0.7],
	"stripes": ["l3_trim_fabric", 6.0, 250.0, 180.0, true, Vector3(0.6072, 0.3216, 0.1903), 0.65],
	"patched": ["l3_trim_fabric", 562.0, 730.0, 180.0, true, Vector3(0.1776, 0.2167, 0.1761), 0.65],
	"burlap": ["l3_trim_fabric", 862.0, 1018.0, 200.0, true, Vector3(0.3961, 0.2538, 0.1043), 0.65],
}

## Kit glb material -> band. Anything missing (ink, glass, iron, rope, scorch, bone, paint) stays flat.
const PROP_BANDS := {
	"bz_cream": "plaster",
	"bz_rust": "patch",
	"bz_rust_dark": "strip",
	"bz_corr": "corrug",
	"bz_corr_teal": "corrug",
	"bz_corr_rust": "corrug",
	"bz_plank": "planks",
	"bz_plank_dark": "planks",
	"bz_tarp": "stripes",
	"bz_tarp_ochre": "patched",
	"bz_tarp_teal": "patched",
	"bz_cloth_a": "stripes",
	"bz_cloth_b": "patched",
	"bz_cloth_c": "patched",
	"bz_sack": "burlap",
	"bz_conc": "foot",
	"bz_conc_dark": "foot",
	"bz_conc_light": "foot",
}
## Vehicle bodies get no texture (as on Level 1); their wood and cloth fittings still do.
const VEHICLE_WORDS: Array[String] = ["bus"]
const VEHICLE_OFF_BANDS: Array[String] = ["patch", "strip", "plaster"]


## Band for a kit material in the glb called `piece` ("" = none).
static func prop_band(piece: String, mat: String) -> String:
	var band: String = PROP_BANDS.get(mat, "")
	if band in VEHICLE_OFF_BANDS:
		for w: String in VEHICLE_WORDS:
			if w in piece:
				return ""
	return band


## Sets the detail uniforms of a kit material (uv mode: the glb UVs are metres). "" leaves it off.
static func apply_prop(m: ShaderMaterial, band: String) -> void:
	m.set_shader_parameter("detail_uv_mode", true)
	if band.is_empty():
		return
	var b: Array = BANDS[band]
	m.set_shader_parameter("detail_tex", load(TEX_DIR + str(b[0]) + ".png"))
	m.set_shader_parameter("detail_band_px", Vector2(b[1], b[2]))
	m.set_shader_parameter("detail_ppm", b[3])
	m.set_shader_parameter("detail_mirror", b[4])
	m.set_shader_parameter("detail_mean", b[5])
	m.set_shader_parameter("detail_strength", b[6])
	m.set_shader_parameter("detail_hue", HUE)
