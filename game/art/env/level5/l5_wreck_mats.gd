extends RefCounted
## Shared Level 5 wreck materials (#605): dark steel, rust and soot on the comic surface shader, braided
## black rubber for the siphon cables, and the ember crust for the furnace and core. Built once and cached.
## Preload this script (no class_name, so a fresh checkout resolves it without an editor import).

const SURFACE := preload("res://art/env/level5/wreck_surface.gdshader")
const EMBER := preload("res://art/env/level5/wreck_ember.gdshader")
const Detail := preload("res://art/env/level5/l5_detail.gd")

const K_WALL := 0
const K_FLOOR := 1
const K_GRATE := 2
const K_RIB := 3
const K_RAIL := 4
const K_PISTON := 5
const K_CABLE := 6

const RUST := Color(0.30, 0.15, 0.09)
const SOOT := Color(0.045, 0.04, 0.045)

static var _cache: Dictionary = {}


static func surface(kind: int, base: Color, accent: Color = RUST, rust: float = 0.55, cable_len: float = 10.0, band: String = "", ground: bool = false) -> ShaderMaterial:
	var key: String = "s%d|%s|%s|%.2f|%.1f|%s|%s" % [kind, base.to_html(), accent.to_html(), rust, cable_len, band, ground]
	if _cache.has(key):
		return _cache[key] as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = SURFACE
	m.set_shader_parameter("surface_kind", kind)
	m.set_shader_parameter("albedo_color", base)
	m.set_shader_parameter("accent_color", accent)
	m.set_shader_parameter("ink_color", SOOT)
	m.set_shader_parameter("rust_amount", rust)
	m.set_shader_parameter("cable_len", cable_len)
	m.set_shader_parameter("halftone_enabled", false)
	m.set_shader_parameter("local_light_intensity", 1.5)
	m.set_shader_parameter("band_mid_brightness", 0.62)
	m.set_shader_parameter("band_shadow_brightness", 0.3)
	# the wreck's shadows are near-black soot, not the outskirts' slate
	m.set_shader_parameter("shadow_tint", Color(0.05, 0.04, 0.045))
	m.set_shader_parameter("shadow_tint_strength", 0.3)
	m.set_shader_parameter("specular_strength", 0.12)
	Detail.apply(m, band, ground)
	m.set_meta("band", band)
	_cache[key] = m
	return m


## The same material for a mesh with real UVs (l5_prop_uv.gd): uv mode, and the prop's own band
## (pipes, machinery, bundles) when `prop_band` is given. Cached. Materials with no band come back unchanged.
static func as_prop(m: ShaderMaterial, prop_band: String = "") -> ShaderMaterial:
	var band: String = prop_band if prop_band != "" else String(m.get_meta("prop_band", m.get_meta("band", "")))
	if band == "" or m.get_shader_parameter("detail_uv_mode") == true:
		return m
	var key: String = "p%d|%s" % [m.get_instance_id(), band]
	if _cache.has(key):
		return _cache[key] as ShaderMaterial
	var p: ShaderMaterial = m.duplicate() as ShaderMaterial
	p.set_shader_parameter("detail_uv_mode", true)
	Detail.apply(p, band, false)
	p.set_shader_parameter("detail_floor_strength", 0.0)
	_cache[key] = p
	return p


static func ember(energy: float = 2.4, scale: float = 0.16) -> ShaderMaterial:
	var key: String = "e%.2f|%.2f" % [energy, scale]
	if _cache.has(key):
		return _cache[key] as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = EMBER
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("scale", scale)
	_cache[key] = m
	return m


static func wall() -> ShaderMaterial:
	return surface(K_WALL, Color(0.30, 0.31, 0.34), RUST, 0.55, 10.0, "plates")


static func wall_dark() -> ShaderMaterial:
	return surface(K_WALL, Color(0.20, 0.205, 0.23), RUST, 0.55, 10.0, "plates")


static func floor_plate() -> ShaderMaterial:
	return surface(K_FLOOR, Color(0.32, 0.32, 0.35), RUST, 0.55, 10.0, "plain", true)


## Records which band the prop version of `m` uses (the world-mode version keeps its wall band).
static func as_prop_default(m: ShaderMaterial, prop_band: String) -> ShaderMaterial:
	m.set_meta("prop_band", prop_band)
	return m


## Open grating; `glow` > 0 makes the gaps glow ember (something burns below).
static func grate(glow: float = 0.0) -> ShaderMaterial:
	var base: ShaderMaterial = surface(K_GRATE, Color(0.42, 0.42, 0.45))
	if glow <= 0.0:
		return base
	var key: String = "g%.2f" % glow
	if not _cache.has(key):
		var m: ShaderMaterial = base.duplicate() as ShaderMaterial
		m.set_shader_parameter("gap_glow", glow)
		_cache[key] = m
	return _cache[key] as ShaderMaterial


static func rib() -> ShaderMaterial:
	return surface(K_RIB, Color(0.17, 0.175, 0.20), RUST, 0.55, 10.0, "bolts")


static func rib_dark() -> ShaderMaterial:
	return as_prop_default(surface(K_RIB, Color(0.11, 0.11, 0.13), RUST, 0.35), "machine")


static func rail() -> ShaderMaterial:
	return as_prop_default(surface(K_RAIL, Color(0.40, 0.38, 0.36)), "bundle")


## The solid guard plates beside the walkways: seamed steel, not the bare rail colour (#2158).
static func rail_plate() -> ShaderMaterial:
	return surface(K_WALL, Color(0.33, 0.32, 0.33), RUST, 0.35, 10.0, "plates")


static func piston() -> ShaderMaterial:
	return as_prop_default(surface(K_PISTON, Color(0.40, 0.42, 0.46)), "bundle")


## Rusty plates: the plain band (grime only), they are not pipes.
static func rusty() -> ShaderMaterial:
	return surface(K_WALL, Color(0.34, 0.22, 0.16), Color(0.42, 0.20, 0.10), 0.9, 10.0, "plain")


## Rusty pipes: the same colour with the conduit band. Only for round meshes with real UVs.
static func rusty_pipe() -> ShaderMaterial:
	return as_prop(rusty(), "conduit")


## The dressers' own wall plate boxes: they model the plates, so only the plain band.
static func plate() -> ShaderMaterial:
	return surface(K_WALL, Color(0.20, 0.205, 0.23), RUST, 0.55, 10.0, "plain")


## Braided black rubber. `length_m` scales the weave along the cable.
static func cable(length_m: float) -> ShaderMaterial:
	return surface(K_CABLE, Color(0.10, 0.10, 0.12), RUST, 0.0, snappedf(length_m, 1.0))
