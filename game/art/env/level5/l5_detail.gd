extends RefCounted
## Level 5 hand-painted albedo detail (#1033): the bands of the l5 trim sheets and the ground, fed to the
## uniforms of art/env/level1/l1_detail.gdshaderinc (world mode: the Level 5 walls and floors are boxes).
## Rows are in 1024ths of the sheet height; means come from art-src/env/level5/measure_bands.py.

const TEX_DIR := "res://art/env/level5/textures/"
## band id -> [sheet, band top, band bottom, px per metre, mirror v, linear mean, strength]
const BANDS := {
	"brick": ["l5_trim_furnace_brick", 3.0, 253.0, 150.0, false, Vector3(0.2427, 0.1398, 0.0799), 0.7],
	"plates": ["l5_trim_industrial_steel", 3.0, 253.0, 100.0, false, Vector3(0.0916, 0.1069, 0.1036), 0.7],
	"bolts": ["l5_trim_industrial_steel", 464.0, 561.0, 100.0, false, Vector3(0.0737, 0.0911, 0.0936), 0.65],
	"frame": ["l5_trim_industrial_steel", 871.0, 1020.0, 135.0, false, Vector3(0.0666, 0.0747, 0.0716), 0.75],
	# inside the framed panel: grime only, no seams or rivets, for pieces that model their own plates
	"plain": ["l5_trim_industrial_steel", 900.0, 984.0, 70.0, true, Vector3(0.0663, 0.0774, 0.0751), 0.6],
}
const GROUND_MEAN := Vector3(0.1327, 0.116, 0.0887)
const GROUND_STRENGTH := 0.45
const GROUND_TILE_M := 5.0


## Sets the detail uniforms. `wall` is a band id for the vertical faces ("" = none), `floor_on` puts the
## ground on the up-facing faces.
static func apply(m: ShaderMaterial, wall: String, floor_on: bool = false) -> void:
	if floor_on:
		m.set_shader_parameter("detail_floor_tex", load(TEX_DIR + "l5_ground.png"))
		m.set_shader_parameter("detail_floor_mean", GROUND_MEAN)
		m.set_shader_parameter("detail_floor_tile_m", GROUND_TILE_M)
		m.set_shader_parameter("detail_floor_strength", GROUND_STRENGTH)
	if wall.is_empty():
		return
	var b: Array = BANDS[wall]
	m.set_shader_parameter("detail_tex", load(TEX_DIR + String(b[0]) + ".png"))
	m.set_shader_parameter("detail_band_px", Vector2(b[1], b[2]))
	m.set_shader_parameter("detail_ppm", b[3])
	m.set_shader_parameter("detail_mirror", b[4])
	m.set_shader_parameter("detail_mean", b[5])
	m.set_shader_parameter("detail_strength", b[6])
