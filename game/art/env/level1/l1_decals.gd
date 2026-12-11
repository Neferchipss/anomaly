extends Node3D
## Level 1 hand-painted decals (#965): rust streaks under pipes and pumps, cracks on walls, bullet holes on
## cover, grime at wall bases. Builds ~8 Decal nodes from the table below when the arena loads; visual only.
## The decal images are the 16 cells of the L1 decal sheet (art-src/env/level1/slice_decals.py). None of them
## is amber, cyan, red or acid green: rust and soot sit in the brown/grey range, so they never read as a signal.
##
## Each row: [decal name, position (arena local), surface normal, width in metres].
## A decal projects along its local -Y, so its +Y axis is the surface normal; the picture's top points up on
## walls (down the -Z axis) and north on floors.

const DIR := "res://art/env/level1/textures/decals/decal_%s.png"
const DEPTH_M := 0.9
## Slight darkening so the streaks sit in the zone's muted palette instead of glowing.
const TINT := Color(0.86, 0.82, 0.78, 1.0)
const FADE_BEGIN_M := 40.0
const FADE_LEN_M := 12.0

const A1 := [
	["rust_streak_a", Vector3(-13.8, 1.5, -9.8), Vector3.RIGHT, 1.3],
	["rust_streak_b", Vector3(13.8, 1.5, -9.8), Vector3.LEFT, 1.3],
	["rust_streak_c", Vector3(8.0, 2.0, -11.8), Vector3.BACK, 1.5],
	["bullets_ring", Vector3(-4.8, 1.2, -3.9), Vector3.BACK, 0.95],
	["bullets_scatter", Vector3(4.8, 1.0, 2.3), Vector3.FORWARD, 0.85],
	["crack_b", Vector3(-13.8, 1.6, 3.2), Vector3.RIGHT, 1.7],
	["crack_c", Vector3(2.0, 1.8, 11.8), Vector3.FORWARD, 1.6],
	["grime_a", Vector3(-13.8, 0.45, -1.5), Vector3.RIGHT, 1.9],
	["oil_puddle", Vector3(11.4, 0.0, 7.4), Vector3.UP, 1.6],
]

const A2 := [
	["rust_streak_a", Vector3(-15.7, 3.3, 2.0), Vector3.RIGHT, 1.5],
	["rust_streak_b", Vector3(-6.2, 1.8, -6.1), Vector3.BACK, 1.2],
	["rust_streak_c", Vector3(6.2, 1.8, -6.1), Vector3.BACK, 1.2],
	["bullets_ring", Vector3(-5.0, 1.2, -6.1), Vector3.BACK, 0.95],
	["bullets_scatter", Vector3(7.0, 1.0, -6.1), Vector3.BACK, 0.85],
	["crack_b", Vector3(0.8, 0.6, -7.97), Vector3.BACK, 0.9],
	["grime_b", Vector3(-15.7, 0.45, -3.0), Vector3.RIGHT, 1.9],
	["oil_puddle", Vector3(1.8, 0.0, 1.8), Vector3.UP, 1.8],
]

@export_enum("a1", "a2") var arena: String = "a1"

static var _tex_cache: Dictionary = {}


func _ready() -> void:
	if get_child_count() > 0:
		return
	for row: Array in (A1 if arena == "a1" else A2):
		add_child(_make(row[0], row[1], row[2], row[3]))


static func rows(which: String) -> Array:
	return A1 if which == "a1" else A2


static func _tex(decal_name: String) -> Texture2D:
	if not _tex_cache.has(decal_name):
		_tex_cache[decal_name] = load(DIR % decal_name) as Texture2D
	return _tex_cache[decal_name]


static func _basis_for(normal: Vector3) -> Basis:
	var y := normal.normalized()
	# picture top = -Z: on a wall that is world up, so Z points down; on a floor it stays north (-Z)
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
