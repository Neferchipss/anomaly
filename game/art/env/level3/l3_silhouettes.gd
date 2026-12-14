class_name L3Silhouettes
extends Node3D
## #2293 "these look like primitive shapes": code-built shapes over the flat boxes of the Slanted Bazaar and the
## Overpass Plaza, and the town and dunes beyond their walls. Everything is merged into one mesh per material, in the
## arena piece's local space, so it streams with its piece. Cover, decks, ramps and hooks are untouched; only the
## wall buttresses and door jambs get colliders (`WallButtresses`), too shallow to move the navmesh.

const SURFACE := preload("res://art/env/level3/bazaar_surface.gdshader")
const L3Detail := preload("res://art/env/level3/l3_detail.gd")
const InkHullMerge := preload("res://levels/level1/ink_hull_merge.gd")
## material key -> [albedo, detail band ("" = flat)]
const PAINT := {
	"brick": [Color("8a6c52"), "brick"],
	"plaster": [Color("b8936c"), "plaster"],
	"conc": [Color("776b5e"), "foot"],
	"conc_dark": [Color("51483f"), "foot"],
	"tin": [Color("8a5a40"), "corrug"],
	"tin_teal": [Color("5d8480"), "corrug"],
	"plank": [Color("8a6a47"), "planks"],
	"cloth": [Color("b4854a"), "patched"],
	"iron": [Color("3a3638"), ""],
	"dark": [Color("2a2123"), ""],
	# the dunes: unfogged and unshaded, so their far edge melts into the painted horizon
	"sand": [Color("b28769"), ""],
	"sand_shade": [Color("a57c61"), ""],
}
## The bazaar street falls 2.6 degrees toward -z.
const STREET_SLOPE := 0.04545
const OUTLINE_M := 0.025
## #2311: the far town hazes into the sand over these distances (metres from the camera), up to FAR_HAZE_MAX.
## It starts where the level's fog starts, so the buildings just over the walls keep their paint.
const FAR_HAZE_BEGIN_M := 40.0
const FAR_HAZE_END_M := 170.0
const FAR_HAZE_MAX := 0.9

@export_enum("bazaar", "plaza") var piece: String = "bazaar"

## "near|key" / "far|key" -> [verts, normals, uvs]
var _surf: Dictionary = {}
var _rng := RandomNumberGenerator.new()
## "near" gets the ink outline; "far" is the town beyond the walls.
var _layer: String = "near"
var _solids: StaticBody3D = null
static var _mats: Dictionary = {}
static var _haze_shader: Shader = null


func _ready() -> void:
	_rng.seed = 2293 if piece == "bazaar" else 3922
	_solids = StaticBody3D.new()
	_solids.name = "WallButtresses"
	add_child(_solids)
	if piece == "bazaar":
		_bazaar()
	else:
		_plaza()
	_commit("near", "Near")
	_commit("far", "Far")
	_surf.clear()


# ---------------------------------------------------------------- mesh building

func _tri(key: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var k: String = _layer + "|" + key
	if not _surf.has(k):
		_surf[k] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
	var s: Array = _surf[k]
	var v: PackedVector3Array = s[0]
	var nn: PackedVector3Array = s[1]
	var uv: PackedVector2Array = s[2]
	# Godot draws clockwise faces; `n` is the outward normal.
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t: Vector3 = b
		b = c
		c = t
	var side: Vector3 = Vector3.UP.cross(n)
	side = side.normalized() if side.length_squared() > 0.01 else Vector3.RIGHT
	var up: Vector3 = n.cross(side)
	for p: Vector3 in [a, b, c]:
		v.append(p)
		nn.append(n)
		uv.append(Vector2(p.dot(side), p.dot(up)))
	s[0] = v
	s[1] = nn
	s[2] = uv


func _quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	var n: Vector3 = (b - a).cross(d - a).normalized()
	if n.length_squared() < 0.5:
		n = (c - b).cross(d - b).normalized()
	if n.dot(outward) < 0.0:
		n = -n
	_tri(key, a, b, c, n)
	_tri(key, a, c, d, n)


## A six-faced solid from its bottom ring and top ring (same order).
func _hexa(key: String, lo: Array[Vector3], hi: Array[Vector3]) -> void:
	var mid := Vector3.ZERO
	for i: int in 4:
		mid += (lo[i] + hi[i]) / 8.0
	for i: int in 4:
		var j: int = (i + 1) % 4
		_quad(key, lo[i], lo[j], hi[j], hi[i], (lo[i] + lo[j] + hi[i] + hi[j]) / 4.0 - mid)
	_quad(key, hi[0], hi[1], hi[2], hi[3], (hi[0] + hi[2]) / 2.0 - mid)
	_quad(key, lo[0], lo[1], lo[2], lo[3], (lo[0] + lo[2]) / 2.0 - mid)


func _box(key: String, center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var h: Vector3 = size / 2.0
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		lo.append(center + basis * Vector3(c.x * h.x, -h.y, c.y * h.z))
		hi.append(center + basis * Vector3(c.x * h.x, h.y, c.y * h.z))
	_hexa(key, lo, hi)


## Box whose top is torn: each top corner at its own height, so no wall ends in a ruled line.
func _ragged(key: String, base: Vector3, width: float, depth: float, h_min: float, h_max: float, yaw: float = 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector3 = base + b * Vector3(c.x * width / 2.0, 0.0, c.y * depth / 2.0)
		lo.append(p)
		hi.append(p + Vector3(0.0, _rng.randf_range(h_min, h_max), 0.0))
	_hexa(key, lo, hi)


func _pipe(key: String, a: Vector3, b: Vector3, radius: float) -> void:
	var dir: Vector3 = (b - a).normalized()
	var x: Vector3 = dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var y: Vector3 = dir.cross(x)
	for i: int in 6:
		var p: Vector3 = (x * cos(TAU * i / 6.0) + y * sin(TAU * i / 6.0)) * radius
		var q: Vector3 = (x * cos(TAU * (i + 1) / 6.0) + y * sin(TAU * (i + 1) / 6.0)) * radius
		_quad(key, a + p, a + q, b + q, b + p, p + q)


# ---------------------------------------------------------------- pieces

## `face` is the point on the wall face at floor level, `n` points out of the wall into the open.
func _frame(face: Vector3, n: Vector3) -> Basis:
	return Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n)


## A battered buttress: thick foot, stepped-in shaft, sloped cap. Solid to 4 m.
func _buttress(key: String, face: Vector3, n: Vector3, width: float, height: float, depth: float) -> void:
	var b: Basis = _frame(face, n)
	var w: float = width / 2.0
	var steps: Array = [[0.0, depth, w * 1.25], [0.55, depth, w * 1.25], [0.9, depth * 0.8, w],
		[height * 0.62, depth * 0.62, w * 0.85], [height * 0.66, depth * 0.85, w], [height * 0.74, depth * 0.55, w * 0.8],
		[height, 0.06, w * 0.6]]
	for i: int in steps.size() - 1:
		var lo: Array[Vector3] = []
		var hi: Array[Vector3] = []
		for pair: Array in [[steps[i], lo], [steps[i + 1], hi]]:
			var s: Array = pair[0]
			var out: Array[Vector3] = pair[1]
			for c: Vector2 in [Vector2(-1, -0.05), Vector2(1, -0.05), Vector2(1, 1), Vector2(-1, 1)]:
				out.append(face + b * Vector3(c.x * float(s[2]), float(s[0]), c.y * float(s[1])))
		_hexa(key, lo, hi)
	_solid(face + b * Vector3(0.0, minf(height, 4.0) / 2.0, depth * 0.4), Vector3(width, minf(height, 4.0), depth * 0.8), b)


func _solid(center: Vector3, size: Vector3, basis: Basis) -> void:
	var cs := CollisionShape3D.new()
	cs.name = "WallButtress%d" % _solids.get_child_count()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.transform = Transform3D(basis, center)
	_solids.add_child(cs)


## A heavy doorway: two jambs, a lintel on corbels and a crooked tin hood over it.
func _doorway(face: Vector3, n: Vector3, half_w: float, height: float, hood: String = "tin") -> void:
	var b: Basis = _frame(face, n)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (half_w + 0.28)
		_box("conc", face + b * Vector3(x, height / 2.0, 0.17), Vector3(0.5, height, 0.34), b)
		_box("conc_dark", face + b * Vector3(x, 0.28, 0.21), Vector3(0.68, 0.56, 0.42), b)
		_box("conc_dark", face + b * Vector3(x, height * 0.55, 0.2), Vector3(0.62, 0.24, 0.4), b)
		_box("conc_dark", face + b * Vector3(side * (half_w - 0.05), height - 0.22, 0.2), Vector3(0.5, 0.44, 0.36),
			b * Basis(Vector3.BACK, side * 0.75))
		_solid(face + b * Vector3(x, 2.0, 0.17), Vector3(0.5, 4.0, 0.34), b)
	_box("conc_dark", face + b * Vector3(0.0, height + 0.3, 0.24), Vector3(half_w * 2.0 + 1.5, 0.6, 0.48), b)
	_box("conc", face + b * Vector3(0.1, height + 0.74, 0.16), Vector3(half_w * 2.0 + 0.7, 0.3, 0.32), b * Basis(Vector3.BACK, 0.025))
	var tilt: Basis = b * Basis(Vector3.BACK, -0.04) * Basis(Vector3.RIGHT, 0.42)
	_box(hood, face + b * Vector3(-0.15, height + 1.35, 0.55), Vector3(half_w * 2.0 + 1.9, 0.07, 1.15), tilt)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (half_w + 0.6)
		_pipe("iron", face + b * Vector3(x, height + 0.85, 0.05), face + b * Vector3(x, height + 1.18, 0.95), 0.05)


## A hand-painted sign board on two iron arms, hung crooked.
func _sign(face: Vector3, n: Vector3, width: float, lean: float) -> void:
	var b: Basis = _frame(face, n)
	var r: Basis = b * Basis(Vector3.BACK, lean)
	_box("plank", face + b * Vector3(0, 0, 0.34), Vector3(width, 0.9, 0.09), r)
	_box("cloth", face + b * Vector3(0.05, 0.02, 0.4), Vector3(width - 0.35, 0.55, 0.04), r)
	for i: int in 3:
		_box("dark", face + r * Vector3((i - 1) * width * 0.24, 0.02, 0.43), Vector3(width * 0.16, 0.16, 0.03), r)
	for side: float in [-0.4, 0.4]:
		_pipe("iron", face + b * Vector3(side * width, 0.75, 0.0), face + b * Vector3(side * width, 0.3, 0.36), 0.035)


## Sheets nailed over the wall, each at its own angle.
func _patches(face: Vector3, n: Vector3, spread: float, height: float, count: int) -> void:
	var b: Basis = _frame(face, n)
	for i: int in count:
		var p: Vector3 = face + b * Vector3(_rng.randf_range(-spread, spread), height + _rng.randf_range(-1.0, 1.0), 0.07 + 0.015 * i)
		var key: String = ["tin", "tin_teal", "plank"][i % 3]
		_box(key, p, Vector3(_rng.randf_range(0.9, 1.7), _rng.randf_range(0.7, 1.5), 0.05), b * Basis(Vector3.BACK, _rng.randf_range(-0.22, 0.22)))


## Fallen blocks at a wall's foot. Low enough to walk over, so it has no collider.
func _rubble(face: Vector3, n: Vector3, spread: float, count: int) -> void:
	var b: Basis = _frame(face, n)
	for i: int in count:
		var s: float = _rng.randf_range(0.14, 0.36)
		var p: Vector3 = face + b * Vector3(_rng.randf_range(-spread, spread), s * 0.22, _rng.randf_range(0.08, 0.6))
		var turn := Basis(Vector3(_rng.randf(), 1.0, _rng.randf()).normalized(), _rng.randf_range(0.0, TAU))
		_box("conc" if i % 3 else "brick", p, Vector3(s * 1.4, s * 0.8, s), turn)


## A torn parapet with posts, a tank or a lean-to, along the top of a wall from `a` to `b`.
func _crown(a: Vector3, b: Vector3, depth: float, h_max: float, key: String) -> void:
	var dir: Vector3 = b - a
	var yaw: float = atan2(-dir.z, dir.x)
	var count: int = maxi(int(dir.length() / 1.7), 1)
	for i: int in count:
		var p: Vector3 = a.lerp(b, (i + 0.5) / float(count))
		var w: float = dir.length() / count
		var roll: float = _rng.randf()
		if roll < 0.62:
			_ragged(key, p, w * _rng.randf_range(0.7, 1.0), depth, 0.25, h_max * _rng.randf_range(0.35, 1.0), yaw)
		elif roll < 0.72:
			_tank(p, _rng.randf_range(0.7, 1.0))
		elif roll < 0.86:
			var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, _rng.randf_range(-0.2, 0.2))
			_box("tin" if i % 2 else "tin_teal", p + Vector3(0, h_max * 0.45, 0), Vector3(w * 1.15, h_max * 0.7, 0.08), bs)
		if i % 3 == 0:
			var lean := Vector3(_rng.randf_range(-0.4, 0.4), h_max + _rng.randf_range(0.3, 1.4), _rng.randf_range(-0.4, 0.4))
			_pipe("iron", p, p + lean, 0.07)


func _tank(base: Vector3, r: float) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_pipe("iron", base + Vector3(sx * r * 0.7, 0, sz * r * 0.7), base + Vector3(sx * r * 0.45, 1.1, sz * r * 0.45), 0.06)
	_pipe("tin", base + Vector3(0, 1.0, 0), base + Vector3(0, 1.0 + r * 1.7, 0), r)
	_ragged("tin", base + Vector3(0, 1.0 + r * 1.7, 0), r * 1.5, r * 1.5, 0.15, 0.5, 0.6)


# ---------------------------------------------------------------- beyond the walls

## One building of the town outside: two or three set-back floors, a torn or sloped roof, junk on top.
func _shack(base: Vector3, height: float) -> void:
	var yaw: float = _rng.randf_range(-0.5, 0.5)
	var bs := Basis(Vector3.UP, yaw)
	var w: float = _rng.randf_range(5.0, 10.0)
	var d: float = _rng.randf_range(5.0, 9.0)
	var key: String = ["brick", "plaster", "conc", "tin", "brick", "tin_teal"][_rng.randi() % 6]
	var y: float = 0.0
	var floors: int = 2 + _rng.randi() % 2
	for i: int in floors:
		var h: float = height / floors
		_box(key, base + Vector3(0, y + h / 2.0, 0), Vector3(w, h, d), bs)
		_box("conc_dark", base + Vector3(0, y + h, 0), Vector3(w + 0.4, 0.3, d + 0.4), bs)
		for k: int in 3:
			for face: float in [-1.0, 1.0]:
				_box("dark", base + bs * Vector3((k - 1) * w * 0.28, y + h * 0.55, face * (d / 2.0 + 0.03)), Vector3(w * 0.12, h * 0.36, 0.06), bs)
		y += h
		base += bs * Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8))
		w *= _rng.randf_range(0.7, 0.9)
		d *= _rng.randf_range(0.7, 0.9)
	var top: Vector3 = base + Vector3(0, y, 0)
	match _rng.randi() % 3:
		0:
			_box("tin", top + Vector3(0, 0.8, 0), Vector3(w + 0.8, 0.12, d + 0.8), bs * Basis(Vector3.BACK, _rng.randf_range(-0.3, 0.3)))
		1:
			_tank(top, _rng.randf_range(1.0, 1.6))
		2:
			_ragged(key, top, w, d * 0.3, 0.4, 2.6, yaw)
	_pipe("iron", top, top + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(1.5, 4.0), 0), 0.09)


## A burnt-out hauler half sunk in the sand.
func _husk(base: Vector3) -> void:
	var bs := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * Basis(Vector3.BACK, _rng.randf_range(-0.35, 0.35))
	_box("tin", base + bs * Vector3(0, 1.1, 0), Vector3(7.0, 2.2, 2.6), bs)
	_box("tin_teal", base + bs * Vector3(2.4, 2.7, 0), Vector3(2.2, 1.2, 2.4), bs)
	for i: int in 4:
		_box("dark", base + bs * Vector3(-2.6 + i * 1.3, 1.6, 1.32), Vector3(0.8, 0.7, 0.06), bs)
	for x: float in [-2.4, 2.4]:
		for z: float in [-1.4, 1.4]:
			_pipe("dark", base + bs * Vector3(x, 0.4, z - 0.25), base + bs * Vector3(x, 0.4, z + 0.25), 0.8)


func _dune_y(x: float, z: float, base: float) -> float:
	return base + maxf(0.0, sin(x * 0.11 + z * 0.047) * 1.8 + sin(z * 0.13 - x * 0.031) * 1.4)


## Sand over every 5 m cell of `area` that `inside` does not claim, then the town and wrecks standing on it.
func _outskirts(area: Rect2, inside: Callable, base: float, shacks: int) -> void:
	_layer = "far"
	var step := 6.0
	# widened sideways only: longer would run the sand into the next arena
	var ground := Rect2(area.position.x - 72.0, area.position.y, area.size.x + 144.0, area.size.y)
	for i: int in int(ground.size.x / step):
		for j: int in int(ground.size.y / step):
			var x: float = ground.position.x + i * step
			var z: float = ground.position.y + j * step
			if inside.call(Rect2(x, z, step, step)):
				continue
			var p: Array[Vector3] = []
			for c: Vector2 in [Vector2(x, z), Vector2(x + step, z), Vector2(x + step, z + step), Vector2(x, z + step)]:
				p.append(Vector3(c.x, _dune_y(c.x, c.y, base), c.y))
			_quad("sand_shade" if p[1].y + p[2].y < p[0].y + p[3].y - 0.3 else "sand", p[0], p[1], p[2], p[3], Vector3.UP)
	var placed: int = 0
	var tries: int = 0
	while placed < shacks and tries < 2000:
		tries += 1
		var x: float = _rng.randf_range(area.position.x + 6, area.end.x - 6)
		var z: float = _rng.randf_range(area.position.y + 6, area.end.y - 6)
		if inside.call(Rect2(x - 8, z - 8, 16, 16)):
			continue
		var at := Vector3(x, _dune_y(x, z, base) - 0.6, z)
		if placed % 6 == 5:
			_husk(at)
		else:
			_shack(at, _rng.randf_range(6.0, 17.0))
		placed += 1
	_layer = "near"


# ---------------------------------------------------------------- the two arenas

func _street_y(z: float) -> float:
	return z * STREET_SLOPE


func _bazaar() -> void:
	# 1. the exit end wall the player walks straight at (face z -22.16), and its corridor door
	var low: float = _street_y(-22.2) - 0.05
	var south := Vector3(0, 0, 1)
	var exit := Vector3(0, low, -22.16)
	_doorway(exit, south, 1.62, 3.5)
	_sign(exit + Vector3(0.2, 6.1, 0), south, 3.4, 0.07)
	for side: float in [-1.0, 1.0]:
		_buttress("brick", Vector3(side * 4.3, low, -22.16), south, 1.3, 8.2, 0.55)
		_patches(Vector3(side * 3.1, low, -22.16), south, 0.5, 5.6, 3)
		_rubble(Vector3(side * 3.4, low, -22.16), south, 1.4, 7)
		_pipe("iron", Vector3(side * 2.75, low, -22.04), Vector3(side * 2.75, low + 7.4, -22.04), 0.11)
		_pipe("iron", Vector3(side * 2.75, low + 7.4, -22.04), Vector3(side * 4.9, low + 8.3, -22.04), 0.11)
		# the top of that wall, and of the one behind the player (z 22.3)
		_crown(Vector3(side * 1.8, _street_y(-22.55) + 2.98 + 5.0, -22.55), Vector3(side * 13.0, _street_y(-22.55) + 2.98 + 5.0, -22.55), 0.8, 2.4, "brick")
		_crown(Vector3(side * 2.4, 10.0, 22.3), Vector3(side * 13.0, 10.0, 22.3), 0.9, 2.4, "brick")
	# 2. the entry drop: the flat block under the alcove gets posts, a sagging deck lip and leaning boards
	var north := Vector3(0, 0, -1)
	var foot: float = _street_y(21.9) - 0.05
	var lip: float = 4.63
	_box("plank", Vector3(0, lip - 0.16, 21.66), Vector3(5.3, 0.22, 0.6), Basis(Vector3.BACK, 0.03))
	for side: float in [-1.0, 1.0]:
		_box("plank", Vector3(side * 2.1, (foot + lip) / 2.0, 21.78), Vector3(0.3, lip - foot, 0.28))
		_box("plank", Vector3(side * 1.55, lip - 0.75, 21.72), Vector3(0.18, 1.5, 0.18), Basis(Vector3.BACK, side * 0.75))
		_buttress("brick", Vector3(side * 3.9, foot, 21.8), north, 1.2, 8.0, 0.5)
		_rubble(Vector3(side * 3.0, foot, 21.8), north, 0.9, 5)
	_patches(Vector3(0, foot, 21.9), north, 1.2, 1.9, 5)
	_doorway(Vector3(0, lip, 21.8), north, 2.3, 3.4, "cloth")
	_sign(Vector3(-0.2, lip + 5.2, 21.8), north, 2.6, -0.08)
	# 3. the long walls above the lips: a broken skyline down both sides
	for side: float in [-1.0, 1.0]:
		_crown(Vector3(side * 12.2, 18.5, -28.0), Vector3(side * 12.2, 18.5, 28.0), 1.6, 3.2, "brick" if side < 0 else "plaster")
		for i: int in 8:
			var z: float = -24.0 + i * 6.6 + _rng.randf_range(-1.5, 1.5)
			_pipe("iron", Vector3(side * 12.6, 17.6, z), Vector3(side * _rng.randf_range(9.2, 10.6), 16.6 + _rng.randf(), z + _rng.randf_range(-1.0, 1.0)), 0.12)
	# 4. the shanty roof edges over the street (x +-5): a torn parapet and hanging tin, above head height
	for side: float in [-1.0, 1.0]:
		for run: Array in [[-21.5, -2.0, 5.5, 1.16], [5.0, 10.6, 5.5, 2.02], [11.6, 21.4, 7.7, 3.6]]:
			var z: float = run[0]
			while z < float(run[1]):
				var y: float = float(run[3]) + float(run[2]) / 2.0 + _street_y(z)
				_ragged("plaster", Vector3(side * 5.2, y - 0.05, z), 0.35, _rng.randf_range(0.8, 1.7), 0.15, 0.95)
				if _rng.randf() < 0.55:
					var tilt := Basis(Vector3.BACK, side * _rng.randf_range(0.3, 0.55)) * Basis(Vector3.UP, _rng.randf_range(-0.12, 0.12))
					_box("tin" if _rng.randf() < 0.6 else "tin_teal", Vector3(side * 4.68, y - 0.2, z), Vector3(0.95, 0.07, 1.6), tilt)
				z += 2.0
	_outskirts(Rect2(-90, -30, 180, 55), func(r: Rect2) -> bool: return r.intersects(Rect2(-14.2, -40, 28.4, 80)), -2.6, 34)


func _plaza() -> void:
	var walls: Array = []  # [center on the inner face, inward normal, half length]
	walls.append([Vector3(-22, 0, 0), Vector3(1, 0, 0), 11.9])
	walls.append([Vector3(22, 0, 0), Vector3(-1, 0, 0), 11.9])
	walls.append([Vector3(-16.5, 0, -15), Vector3(0.588, 0, 0.809), 8.0])
	walls.append([Vector3(16.5, 0, -15), Vector3(-0.588, 0, 0.809), 8.0])
	walls.append([Vector3(-16.5, 0, 15), Vector3(0.588, 0, -0.809), 8.0])
	walls.append([Vector3(16.5, 0, 15), Vector3(-0.588, 0, -0.809), 8.0])
	# 1. the ring wall: a jutting broken cornice at 7 m, pipe runs, and a torn skyline on the lips
	for wall: Array in walls:
		var c: Vector3 = wall[0]
		var n: Vector3 = wall[1]
		var along: Vector3 = Vector3.UP.cross(n)
		var half: float = wall[2]
		var t: float = -half + 1.0
		while t < half - 0.8:
			var p: Vector3 = c + along * t + n * 0.3
			_ragged("conc_dark", p + Vector3(0, 6.85, 0), 1.5, 0.6, 0.25, 0.75, atan2(-along.z, along.x))
			if _rng.randf() < 0.45:
				_box("tin", p + n * 0.2 + Vector3(0, 6.6, 0), Vector3(1.6, 0.06, 0.9), _frame(c, n) * Basis(Vector3.RIGHT, _rng.randf_range(0.3, 0.6)))
			t += 1.8
		_pipe("iron", c + along * (-half + 0.4) + n * 0.12 + Vector3(0, 5.9, 0), c + along * (half - 0.4) + n * 0.12 + Vector3(0, 6.15, 0), 0.13)
		_crown(c + along * -half + n * 1.6 + Vector3(0, 17.5, 0), c + along * half + n * 1.6 + Vector3(0, 17.5, 0), 1.8, 3.0, "conc")
	# 2. thick buttresses between the spawn doors, clear of ramps, ledges and hooks
	for side: float in [-1.0, 1.0]:
		# z -2.5..2.5 is left bare: the Secret pockets under the abutments stand there
		for z: float in [-11.0, -3.1]:
			_buttress("conc", Vector3(side * 22.0, 0, z), Vector3(-side, 0, 0), 1.3, 6.4, 0.6)
			_rubble(Vector3(side * 22.0, 0, z + 1.3), Vector3(-side, 0, 0), 0.8, 4)
		_patches(Vector3(side * 22.0, 0, -7.1), Vector3(-side, 0, 0), 0.6, 4.9, 3)
		_sign(Vector3(side * 22.0, 4.7, -0.3), Vector3(-side, 0, 0), 2.2, side * 0.09)
		# the chamfers: one buttress each, behind the ramps' walking line
		for zs: float in [-1.0, 1.0]:
			var centre := Vector3(side * 16.5, 0, zs * 15.0)
			var n := Vector3(-side * 0.588, 0, -zs * 0.809)
			_patches(centre, n, 2.5, 4.6, 5)
			_rubble(centre, n, 4.0, 9)
			if zs < 0.0:
				_buttress("conc", centre + Vector3.UP.cross(n) * side * 3.4, n, 1.3, 6.4, 0.5)
	# 3. the entry and both north doors: deep frames and torn heads
	var south := Vector3(0, 0, 1)
	var north := Vector3(0, 0, -1)
	_doorway(Vector3(0, 3.5, 19.0), north, 2.4, 3.55, "cloth")
	_doorway(Vector3(0, 0, -19.0), south, 2.45, 4.6)
	_sign(Vector3(0.3, 8.4, -19.0), south, 4.2, -0.06)
	for side: float in [-1.0, 1.0]:
		_buttress("conc", Vector3(side * 4.55, 0, -19.0), south, 0.9, 9.0, 0.6)
		_buttress("brick", Vector3(side * 5.2, 0, 19.0), north, 1.2, 7.0, 0.6)
		_patches(Vector3(side * 8.0, 0, 19.0), north, 1.2, 4.6, 4)
		_rubble(Vector3(side * 3.8, 3.5, 19.0), north, 0.6, 3)
		_rubble(Vector3(side * 7.0, 0, 19.0), north, 2.5, 8)
	# 4. the overpass: column capitals, gussets, a low plinth, torn fascia and bent rebar under the deck
	for x: float in [-15.0, -6.0, 6.0, 15.0]:
		_box("conc_dark", Vector3(x, 0.14, 0), Vector3(2.1, 0.28, 2.7))
		_box("conc_dark", Vector3(x, 4.95, 0), Vector3(2.0, 0.35, 2.6))
		_box("conc", Vector3(x, 5.4, 0), Vector3(2.4, 0.55, 3.6))
		for side: float in [-1.0, 1.0]:
			_box("conc_dark", Vector3(x, 4.45, side * 1.35), Vector3(0.5, 1.2, 0.3), Basis(Vector3.RIGHT, side * 0.55))
			_box("tin", Vector3(x, 2.9, side * 1.13), Vector3(1.75, 0.22, 0.07), Basis(Vector3.BACK, 0.05 * side))
			_pipe("iron", Vector3(x + side * 0.85, 0.2, -1.2), Vector3(x + side * 0.85, 5.0, -1.2), 0.08)
	var t: float = -15.5
	while t <= 15.5:
		if absf(t) > 4.2:
			for z: float in [-2.55, 2.55]:
				_box("conc_dark", Vector3(t, _rng.randf_range(5.45, 5.7), z), Vector3(_rng.randf_range(1.0, 1.9), _rng.randf_range(0.25, 0.75), 0.22),
					Basis(Vector3.BACK, _rng.randf_range(-0.12, 0.12)))
				if _rng.randf() < 0.5:
					_pipe("iron", Vector3(t, 5.6, z), Vector3(t + _rng.randf_range(-0.6, 0.6), _rng.randf_range(4.3, 4.9), z * 1.05), 0.035)
		t += 1.6
	# 5. the piers and barriers (cover): a chipped footing and rubble; their height is the fight's and stays
	for pier: Array in [[0.0, -6.4, 0.0, 3.4], [-7.2, -9.2, 0.262, 3.2], [7.2, -9.2, -0.262, 3.2], [0.0, 8.2, 0.0, 3.4], [-7.8, 6.8, -0.262, 3.2], [7.8, 6.8, 0.262, 3.2]]:
		var at := Vector3(pier[0], 0, pier[1])
		var bs := Basis(Vector3.UP, pier[2])
		var w: float = pier[3]
		for side: float in [-1.0, 1.0]:
			_box("conc_dark", at + bs * Vector3(side * (w / 2.0 + 0.02), 0.2, 0), Vector3(0.32, 0.4, 1.6), bs * Basis(Vector3.BACK, side * 0.18))
			_box("tin" if side < 0 else "conc", at + bs * Vector3(side * w * 0.18, 1.2, side * 0.74), Vector3(w * 0.3, 1.1, 0.07), bs * Basis(Vector3.BACK, side * 0.14))
			_pipe("iron", at + bs * Vector3(side * w * 0.45, 2.15, 0.3), at + bs * Vector3(side * w * 0.62, 2.55, 0.45), 0.03)
			_rubble(at + bs * Vector3(0, 0, side * 0.7), bs.z * side, w * 0.6, 4)
	var keep := Rect2(-23.4, -20.4, 46.8, 40.8)
	var exit_way := Rect2(-6.0, -46.0, 19.0, 28.0)
	var from_bazaar := Rect2(-15.0, 19.0, 30.0, 70.0)
	_outskirts(Rect2(-95, -150, 190, 180), func(r: Rect2) -> bool: return r.intersects(keep) or r.intersects(exit_way) or r.intersects(from_bazaar), -0.8, 46)


# ---------------------------------------------------------------- output

func _commit(layer: String, node_name: String) -> void:
	var mesh := ArrayMesh.new()
	for k: String in _surf:
		if not k.begins_with(layer + "|"):
			continue
		var s: Array = _surf[k]
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = s[0]
		a[Mesh.ARRAY_NORMAL] = s[1]
		a[Mesh.ARRAY_TEX_UV] = s[2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _material(k.get_slice("|", 1), layer == "far"))
	if mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if layer == "near":
		InkHull.add_hulls(mi, OUTLINE_M, func(_i: int, _key: String) -> bool: return true)
		InkHullMerge.merge(mi)


static func _material(key: String, far: bool) -> Material:
	var id: String = ("far|" if far else "near|") + key
	if _mats.has(id):
		return _mats[id]
	if key.begins_with("sand"):
		var flat := StandardMaterial3D.new()
		flat.albedo_color = PAINT[key][0]
		flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flat.disable_fog = true
		_mats[id] = flat
		return flat
	var m := ShaderMaterial.new()
	m.shader = SURFACE
	m.set_shader_parameter("surface_kind", -1)
	L3Detail.apply_prop(m, str(PAINT[key][1]))
	m.set_shader_parameter("albedo_color", PAINT[key][0])
	m.set_shader_parameter("roughness_value", 0.95)
	m.set_shader_parameter("specular_strength", 0.0)
	if far:
		# the sand takes no fog, so fogged buildings on it read as flat orange cut-outs (#2311)
		m.shader = _far_shader()
		m.set_shader_parameter("haze_color", PAINT["sand"][0])
		m.set_shader_parameter("haze_begin", FAR_HAZE_BEGIN_M)
		m.set_shader_parameter("haze_end", FAR_HAZE_END_M)
		m.set_shader_parameter("haze_max", FAR_HAZE_MAX)
	_mats[id] = m
	return m


## The surface shader with its own FOG, which replaces the level's. Made from SURFACE's code because that file is
## generated (art-src/env/level3/) and the near walls must stay as they are.
static func _far_shader() -> Shader:
	if _haze_shader == null:
		_haze_shader = Shader.new()
		_haze_shader.code = SURFACE.code.replace("void fragment() {", """uniform vec3 haze_color : source_color;
uniform float haze_begin;
uniform float haze_end;
uniform float haze_max;

void fragment() {
	FOG = vec4(haze_color, smoothstep(haze_begin, haze_end, length(VERTEX)) * haze_max);""")
	return _haze_shader
