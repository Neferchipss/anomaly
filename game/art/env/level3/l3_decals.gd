extends Node3D
## Level 3 hand-painted decals (#1058): torn posters, painted hand prints, plaster cracks, bullet holes, stains and
## spilled grain on the bazaar's shanty walls and street. Builds ~9 Decal nodes per arena from the tables below when
## the arena loads; visual only (a Decal has no collision and adds no triangles).
## The images are the 16 cells of the L3 decal sheet (art-src/env/level3/slice_decals.py), painted in the approved
## palette (ochre, terracotta, faded teal, cream, warm shadow). None is amber, cyan, red or acid green; the test
## checks the pixels.
##
## Each row: [decal name, position (arena local), surface normal, width in metres].
## A decal projects along its local -Y, so its +Y axis is the surface normal; the picture's top points up on
## walls and north on floors. Ground height in A1 follows the street's 2.6 degree slope: y = 0.0455 * z.

const DIR := "res://art/env/level3/textures/decals/decal_%s.png"
const DEPTH_M := 0.9
## Slight darkening so the paint sits in the zone's sunlit-but-dusty palette instead of glowing.
const TINT := Color(0.9, 0.86, 0.82, 1.0)
const FADE_BEGIN_M := 40.0
const FADE_LEN_M := 12.0

## A1 Slanted Bazaar: shanty fronts face the street at x = -5 (normal RIGHT) and x = +5 (normal LEFT); the bottom
## end wall faces the player at z = -22.16 (normal BACK).
const A1 := [
	["poster_a", Vector3(-5.0, 2.65, -8.0), Vector3.RIGHT, 1.3],
	["poster_c", Vector3(5.0, 2.7, -6.0), Vector3.LEFT, 1.3],
	["hand_terracotta", Vector3(-5.0, 2.3, -15.0), Vector3.RIGHT, 1.0],
	["hand_teal", Vector3(5.0, 2.3, -16.0), Vector3.LEFT, 1.0],
	["crack_a", Vector3(-5.0, 2.9, -3.0), Vector3.RIGHT, 1.5],
	["bullets_ring", Vector3(5.0, 2.5, -10.5), Vector3.LEFT, 1.0],
	["stain_ochre", Vector3(5.0, 2.4, -19.5), Vector3.LEFT, 1.2],
	["poster_b", Vector3(-3.6, 1.6, -22.15), Vector3.BACK, 1.4],
	["grain_spill", Vector3(-3.4, -0.18, -5.4), Vector3.UP, 1.4],
]

## A2 Overpass Plaza: wall faces at x = -22 (RIGHT), x = +22 (LEFT), z = -19 (BACK) and z = +19 (FORWARD);
## terraces top out at 3.25 m, so every decal sits above that.
const A2 := [
	["poster_a", Vector3(-9.0, 4.6, -19.0), Vector3.BACK, 1.6],
	["poster_c", Vector3(10.8, 4.4, -19.0), Vector3.BACK, 1.5],
	["hand_terracotta", Vector3(-22.0, 4.8, -4.0), Vector3.RIGHT, 1.1],
	["hand_teal", Vector3(22.0, 4.6, 5.0), Vector3.LEFT, 1.1],
	["crack_b", Vector3(-22.0, 5.5, 7.0), Vector3.RIGHT, 2.0],
	["bullets_ring", Vector3(-4.5, 4.2, -19.0), Vector3.BACK, 1.0],
	["stain_teal", Vector3(-8.0, 5.0, 19.0), Vector3.FORWARD, 1.8],
	["bullets_rust", Vector3(9.0, 4.5, 19.0), Vector3.FORWARD, 0.9],
	["crack_a", Vector3(22.0, 5.8, -6.0), Vector3.LEFT, 1.8],
]

@export_enum("a1", "a2") var arena: String = "a1"

static var _tex_cache: Dictionary = {}


func _ready() -> void:
	if get_child_count() > 0:
		return
	for row: Array in rows(arena):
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
