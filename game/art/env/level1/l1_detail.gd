extends RefCounted
## Level 1 hand-painted albedo detail (#964): which trim-sheet band each kit material wears, and the
## uniform values that go with it (see l1_detail.gdshaderinc for the maths).
##
## Rule: albedo = albedo_color * mix(1, tex / mean(tex), strength). The zone colour stays the average
## colour; the texture only adds detail. Metal and wood are not textured yet (they gained nothing in the
## NEFER's before/after test), so their materials keep detail_strength = 0 and render exactly as before.

const TEX_DIR := "res://art/env/level1/textures/"
const SHEET_PX := 1024.0

## band id -> [sheet, band top px, band bottom px, px per metre, mirror v, linear mean, strength, flat only]
## blocks: a sandstone block row is 84 px = 0.5 m. plain/slab are not seamless vertically, so they mirror.
## ground: tileable, 1024 px = 5 m, sits on up-facing faces only (vertical dune/ramp sides stay plain).
const BANDS := {
	"blocks": ["trim_masonry", 6.0, 338.0, 168.0, false, Vector3(0.4571, 0.3440, 0.2181), 0.75, false],
	"plain": ["trim_masonry", 352.0, 506.0, 90.0, true, Vector3(0.5351, 0.4604, 0.3503), 0.7, false],
	"slab": ["trim_masonry", 864.0, 1022.0, 110.0, true, Vector3(0.4903, 0.4178, 0.3100), 0.7, false],
	"ground": ["ground_sand", 0.0, 1024.0, 204.8, false, Vector3(0.5301, 0.3698, 0.2181), 0.5, true],
}
const GROUND_MEAN := Vector3(0.5301, 0.3698, 0.2181)
const GROUND_STRENGTH := 0.5

## Dry Cistern pieces whose faces are flat walls/panels: stone-coloured materials get the block band.
const BLOCK_PIECES := ["wall_panel", "shaft_panel", "culvert_segment", "cliff_face"]
## Pieces that are not masonry at all (vehicle bodies): no texture.
const PLAIN_PIECES_OFF := ["wreck_"]

static var _tex_cache: Dictionary = {}


static func _tex(sheet: String) -> Texture2D:
	if not _tex_cache.has(sheet):
		_tex_cache[sheet] = load(TEX_DIR + sheet + ".png") as Texture2D
	return _tex_cache[sheet]


## Band for a Dry Cistern glb material (LOOK key) in a piece named `piece` ("" = unknown).
static func cistern_band(piece: String, mat: String) -> String:
	for p: String in PLAIN_PIECES_OFF:
		if piece.begins_with(p):
			return ""
	match mat:
		"sand_drift":
			return "ground"
		"waterline_crust":
			return "plain"
		"rubble_tan":
			return "plain" if piece.begins_with("cover_") else "slab"
		"concrete_bleached", "concrete_stained":
			for p: String in BLOCK_PIECES:
				if piece.begins_with(p):
					return "blocks"
			return "plain"
	return ""


## Band for a Windmill Basin glb material in a piece named `piece`.
static func windmill_band(piece: String, mat: String) -> String:
	match mat:
		"wb_sand":
			return "ground"
		"wb_concrete":
			return "plain"
		"wb_stone", "wb_stone_dark":
			if piece in ["wb_wellhead", "wb_trough_low"]:
				return "plain"  # these already model their blocks
			if piece.begins_with("wb_debris"):
				return "slab"
			return "blocks"
	return ""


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


## World-space detail for a greybox CSG box wearing cistern_surface / windmill_surface.
## `wall` is a band id ("" = none); floors always get the ground sand at 5 m per tile.
static func apply_greybox(m: ShaderMaterial, wall: String, floor_on: bool = true) -> void:
	m.set_shader_parameter("detail_uv_mode", false)
	m.set_shader_parameter("detail_floor_tex", _tex("ground_sand"))
	m.set_shader_parameter("detail_floor_mean", GROUND_MEAN)
	m.set_shader_parameter("detail_floor_tile_m", 5.0)
	m.set_shader_parameter("detail_floor_strength", GROUND_STRENGTH if floor_on else 0.0)
	if wall.is_empty():
		m.set_shader_parameter("detail_strength", 0.0)
		return
	var b: Array = BANDS[wall]
	m.set_shader_parameter("detail_tex", _tex(b[0]))
	m.set_shader_parameter("detail_band_px", Vector2(b[1], b[2]))
	m.set_shader_parameter("detail_ppm", b[3])
	m.set_shader_parameter("detail_mirror", b[4])
	m.set_shader_parameter("detail_mean", b[5])
	m.set_shader_parameter("detail_strength", b[6])
	m.set_shader_parameter("detail_flat_only", false)


static func apply_cistern_greybox(m: ShaderMaterial) -> void:
	# the block rows are painted, so the procedural mortar goes; tide lines and cracks stay
	apply_greybox(m, "blocks")
	m.set_shader_parameter("mortar_strength", 0.0)


static func apply_windmill_greybox(m: ShaderMaterial) -> void:
	## surface_kind: 0 cracked silt, 1 basin lining slabs, 2 corrugated sheet, 3 sand, 4 riveted plate, 5 planks
	match int(m.get_shader_parameter("surface_kind")):
		0, 3:
			apply_greybox(m, "")  # ground: sand on the flats, nothing on the vertical sides
		1:
			apply_greybox(m, "plain")
		_:
			apply_greybox(m, "", false)
