extends RefCounted
## Level 1 hand-painted albedo detail (#964): which trim-sheet band each kit material wears, and the
## uniform values that go with it (see l1_detail.gdshaderinc for the maths).
##
## Rule: albedo = albedo_color * mix(1, tex / mean(tex), strength). The zone colour stays the average
## colour; the texture only adds detail. Masonry, ground (#964), metal and wood (#965) have bands; a material
## with no band keeps detail_strength = 0 and renders exactly as before.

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
	# trim_metal.png (#965): riveted plates, corrugated sheet, bolt strip, plain scratched plate, tread plate, pipe.
	# Every metal/wood band mirrors vertically (a seam would show on a thin tall prop). ppm = real size of the
	# painted detail: a plate is about 1 m, a bolt about 0.19 m apart, a pipe band about 0.4 m across.
	"m_plates": ["trim_metal", 6.0, 250.0, 256.0, true, Vector3(0.1814, 0.1992, 0.2080), 0.7, false],
	"m_corrug": ["trim_metal", 264.0, 468.0, 300.0, true, Vector3(0.1578, 0.1600, 0.1584), 0.7, false],
	"m_bolts": ["trim_metal", 484.0, 542.0, 450.0, true, Vector3(0.1407, 0.1578, 0.1680), 0.7, false],
	"m_plain": ["trim_metal", 560.0, 730.0, 200.0, true, Vector3(0.1708, 0.1941, 0.2052), 0.7, false],
	"m_tread": ["trim_metal", 752.0, 836.0, 330.0, true, Vector3(0.1576, 0.1598, 0.1565), 0.7, false],
	"m_pipe": ["trim_metal", 876.0, 1012.0, 330.0, true, Vector3(0.1436, 0.1440, 0.1444), 0.7, false],
	# trim_wood.png (#965): upright planks, nailed horizontal planks, log, canvas, log ends
	"w_vplanks": ["trim_wood", 6.0, 244.0, 400.0, true, Vector3(0.3137, 0.2681, 0.2034), 0.7, false],
	"w_hplanks": ["trim_wood", 268.0, 456.0, 300.0, true, Vector3(0.3289, 0.2491, 0.1641), 0.7, false],
	"w_log": ["trim_wood", 480.0, 546.0, 350.0, true, Vector3(0.3334, 0.2330, 0.1350), 0.7, false],
	"w_canvas": ["trim_wood", 574.0, 762.0, 250.0, true, Vector3(0.2959, 0.2505, 0.1751), 0.7, false],
	"w_ends": ["trim_wood", 900.0, 1020.0, 300.0, true, Vector3(0.2675, 0.1959, 0.1235), 0.7, false],
}
const GROUND_MEAN := Vector3(0.5301, 0.3698, 0.2181)
const GROUND_STRENGTH := 0.5
## The arenas whose greybox walls and floors are dressed (#1716). The connectors keep their flat colour.
const ARENA_SCENES := ["l1_a1_dry_cistern.tscn", "l1_a2_windmill_basin.tscn"]

## Dry Cistern pieces whose faces are flat walls/panels: stone-coloured materials get the block band.
const BLOCK_PIECES := ["wall_panel", "shaft_panel", "culvert_segment", "cliff_face"]
## Pieces that are not masonry at all (vehicle bodies): no texture.
const PLAIN_PIECES_OFF := ["wreck_"]
## Pieces made of round or thin wood: the log band instead of planks.
const LOG_PIECES := ["dead_tree", "dead_brush"]

static var _tex_cache: Dictionary = {}


static func _tex(sheet: String) -> Texture2D:
	if not _tex_cache.has(sheet):
		_tex_cache[sheet] = load(TEX_DIR + sheet + ".png") as Texture2D
	return _tex_cache[sheet]


## Band for a Dry Cistern glb material (LOOK key) in a piece named `piece` ("" = unknown).
static func cistern_band(piece: String, mat: String) -> String:
	match mat:
		"iron_dark", "rust_dull":
			return _cistern_metal(piece, mat)
		"wood_dead":
			return "w_log" if _starts_with_any(piece, LOG_PIECES) else "w_vplanks"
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


static func _starts_with_any(piece: String, prefixes: Array) -> bool:
	for p: String in prefixes:
		if piece.begins_with(p):
			return true
	return false


## Metal of the Dry Cistern kit: pipes wear the pipe band, grates the tread plate, pump bodies, gates and
## pylon housings the riveted plates; everything else small (straps, rails, brackets) the bolt strip.
static func _cistern_metal(piece: String, mat: String) -> String:
	if piece.begins_with("pipe_run"):
		return "m_pipe"
	if piece.ends_with("grate"):
		return "m_tread"
	if piece.begins_with("pump_") or piece.begins_with("sluice_gate") or piece.begins_with("cover_pier_housing"):
		return "m_plates" if mat == "iron_dark" else "m_plain"
	if piece.begins_with("wreck_"):
		return "m_plain"
	return "m_plain" if mat == "rust_dull" else "m_bolts"


## Band for a Windmill Basin glb material in a piece named `piece`.
static func windmill_band(piece: String, mat: String) -> String:
	match mat:
		"wb_iron", "wb_steel", "wb_rust", "wb_rust_dark":
			return _windmill_metal(piece, mat)
		"wb_wood":
			if piece == "wb_fence":
				return "w_vplanks"
			if piece.begins_with("wb_debris"):
				return "w_log"
			return "w_hplanks"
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


## Metal of the Windmill Basin kit: pipes the pipe band, wall bays corrugated sheet, tank and tower plating the
## riveted plates, thin parts (wheel spokes, fence rails, crate straps) the bolt strip.
static func _windmill_metal(piece: String, mat: String) -> String:
	if piece.begins_with("wb_pipe"):
		return "m_pipe"
	if piece.begins_with("wb_wall_bay"):
		return "m_corrug" if mat in ["wb_iron", "wb_rust"] else "m_plates"
	if piece == "wb_tank_high" or piece == "wb_mill_tower":
		return "m_plain" if mat == "wb_rust" else "m_plates"
	if piece.begins_with("wb_debris"):
		return "m_plain"
	return "m_bolts"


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


## Called by every kit prop in an arena scene; dresses that arena's greybox once, after the whole scene is in.
static func dress_arena_of(prop: Node) -> void:
	var arena: Node = prop.owner
	if arena == null or arena.has_meta("l1_detail_dressed") or arena.scene_file_path.get_file() not in ARENA_SCENES:
		return
	arena.set_meta("l1_detail_dressed", true)
	_dress.call_deferred(arena)


## Puts the greybox detail on every CSG and MeshInstance3D (baked arena) material on the two surface shaders.
## Materials in uv mode belong to kit props, which pick their own band.
static func _dress(n: Node) -> void:
	var mats: Array = []
	if n is CSGShape3D and "material" in n:
		mats.append(n.get("material"))
	elif n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		for i: int in (n as MeshInstance3D).mesh.get_surface_count():
			mats.append((n as MeshInstance3D).get_active_material(i))
	for v: Variant in mats:
		var m := v as ShaderMaterial
		if m == null or m.shader == null or m.get_shader_parameter("detail_uv_mode") == true:
			continue
		if m.shader.resource_path.ends_with("cistern_surface.gdshader"):
			apply_cistern_greybox(m)
		elif m.shader.resource_path.ends_with("windmill_surface.gdshader"):
			apply_windmill_greybox(m)
	for c: Node in n.get_children():
		_dress(c)
