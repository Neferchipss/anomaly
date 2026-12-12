extends Node3D
## Level 5 hand-painted decals (#1034): oil streaks under pipes, cracks on walls, bullet holes on cover, grime
## and soot at bases. Builds Decal nodes from the tables below when the arena loads; visual only. The images
## are cells of l5_decals.png (art-src/env/level5/slice_decals.gd). The amber/red cells (burst, flame, hazard
## ring, chevrons, scorch streak) are left out: only dark oil, grey-blue cracks, bullet holes and rust are used,
## and every decal is tinted down so none can be read as the weakpoint amber or a parry cyan.
##
## Row: [decal name, position (arena local), surface normal, width in metres]. A decal projects along its
## local -Y, so +Y is the surface normal; the picture's top points up on walls and north (-Z) on floors.

const DIR := "res://art/env/level5/textures/decals/decal_%s.png"
const DEPTH_M := 0.9
const TINT := Color(0.8, 0.76, 0.74, 1.0)
const FADE_BEGIN_M := 45.0
const FADE_LEN_M := 12.0

const A1 := [
	["oil_drip", Vector3(-20.98, 3.4, -4.0), Vector3.RIGHT, 1.6],
	["oil_drip", Vector3(20.98, 3.0, 6.0), Vector3.LEFT, 1.4],
	["crack_web", Vector3(-5.0, 3.5, -17.98), Vector3.BACK, 2.2],
	["crack_web", Vector3(-12.0, 2.6, 17.98), Vector3.FORWARD, 1.9],
	["bullets_ring", Vector3(-4.0, 0.75, -11.6), Vector3.BACK, 0.9],
	["bullets_wide", Vector3(4.0, 0.7, 12.1), Vector3.FORWARD, 0.85],
	["bullets_ring", Vector3(-14.1, 1.3, -8.0), Vector3.RIGHT, 0.9],
	["rust_patch", Vector3(-20.98, 0.55, 8.0), Vector3.RIGHT, 2.0],
	["oil_pool", Vector3(15.0, 0.03, -3.0), Vector3.UP, 1.8],
]

const BOSS := [
	["bullets_ring", Vector3(17.5, 1.1, 0.26), Vector3.BACK, 1.0],
	["bullets_wide", Vector3(-17.5, 1.1, -0.26), Vector3.FORWARD, 0.9],
	["bullets_ring", Vector3(0.26, 0.55, 17.5), Vector3.RIGHT, 0.8],
	["bullets_wide", Vector3(-0.26, 0.55, -17.5), Vector3.LEFT, 0.8],
	["oil_pool", Vector3(10.0, 0.03, -4.0), Vector3.UP, 2.2],
	["rust_patch", Vector3(-10.0, 0.03, 5.0), Vector3.UP, 2.4],
	["crack_web", Vector3(-6.0, 0.03, -9.0), Vector3.UP, 2.6],
	["oil_splat", Vector3(6.0, 0.03, 10.0), Vector3.UP, 1.8],
]

@export_enum("a1", "boss") var arena: String = "a1"

static var _tex_cache: Dictionary = {}


func _ready() -> void:
	if get_child_count() > 0:
		return
	for row: Array in rows(arena):
		add_child(_make(row[0], row[1], row[2], row[3]))


static func rows(which: String) -> Array:
	return A1 if which == "a1" else BOSS


static func _tex(decal_name: String) -> Texture2D:
	if not _tex_cache.has(decal_name):
		_tex_cache[decal_name] = load(DIR % decal_name) as Texture2D
	return _tex_cache[decal_name]


static func _basis_for(normal: Vector3) -> Basis:
	var y := normal.normalized()
	var z := Vector3.DOWN if absf(y.y) < 0.9 else Vector3.BACK
	z = (z - y * z.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


func _make(decal_name: String, pos: Vector3, normal: Vector3, width: float) -> Decal:
	var d := Decal.new()
	d.name = "Decal_%s_%d" % [decal_name, get_child_count()]
	var tex := _tex(decal_name)
	d.texture_albedo = tex
	d.modulate = TINT
	var aspect: float = float(tex.get_height()) / float(tex.get_width()) if tex != null else 1.0
	d.size = Vector3(width, DEPTH_M, width * aspect)
	d.basis = _basis_for(normal)
	d.position = pos
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.distance_fade_enabled = true
	d.distance_fade_begin = FADE_BEGIN_M
	d.distance_fade_length = FADE_LEN_M
	return d
