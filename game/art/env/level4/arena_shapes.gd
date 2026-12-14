extends Node3D
## Breaks up the flat box walls of a Level 3 arena (#2294): stepped buttresses, broken wall tops, a cornice on
## brackets, framed doorways with tin canopies, leaning patched sheets, pipes and rubble. Built in code in the
## arena's own space and painted with the arena's own wall materials. One mesh per material.
## Only what reaches the floor is solid (buttress feet and door posts, at most `FOOT_DEPTH` out of the wall).

const Reveal := preload("res://art/env/level1/l1_reveal_dressing.gd")

enum Style { RAMPART, YARD, FOUNDRY }

const FOOT_DEPTH := 0.55
const FOOT_HEIGHT := 4.0
## Floor-level pieces keep this far from spawn chutes, doors in the wall and pickups.
const KEEP_CLEAR_M := 2.4
const BUTTRESS_EVERY_M := 6.5

const PAINT: Dictionary = {
	Style.RAMPART: {
		"wall": "Geometry/Walls/BakedMeshes/BakedMesh_0_m_wallLo",
		"trim": "Geometry/Walls/BakedMeshes/BakedMesh_1_m_wallHi",
		"metal": "Geometry/WatchBridge/BakedMeshes/BakedMesh_0_m_bridge",
	},
	Style.YARD: {
		"wall": "BakedMeshes/BakedMesh_4_m_wall_lower",
		"trim": "BakedMeshes/BakedMesh_5_m_wall_upper",
		"metal": "BakedMeshes/BakedMesh_11_m_steel",
	},
	Style.FOUNDRY: {
		"wall": "BakedMeshes/BakedMesh_0_m_wall",
		"trim": "BakedMeshes/BakedMesh_4_m_ledge",
		"metal": "BakedMeshes/BakedMesh_6_m_post",
	},
}

@export var style: Style = Style.RAMPART
@export var piece_path: NodePath

var _tools: Dictionary = {}
var _solids: StaticBody3D = null
var _rng := RandomNumberGenerator.new()
## Floor spots (piece-local) that buttresses and leaning sheets stay away from.
var _keep: Array[Vector3] = []
## #2325: the secret rooms no wall piece may reach into (see `Reveal.keep_outs`).
var _rooms: Array[Transform3D] = []


func _ready() -> void:
	var piece: Node3D = get_node_or_null(piece_path) as Node3D
	if piece == null:
		return
	_rng.seed = 2294 + style
	for key: String in ["wall", "trim", "metal"]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = tool
	_solids = StaticBody3D.new()
	_solids.name = "ShapeSolids"
	add_child(_solids)
	_collect_keep_clear(piece)
	_rooms = Reveal.keep_outs(self)
	match style:
		Style.RAMPART:
			_rampart()
		Style.YARD:
			_yard()
		Style.FOUNDRY:
			_foundry()
	_commit(piece)


func _collect_keep_clear(piece: Node3D) -> void:
	var into: Transform3D = piece.global_transform.affine_inverse()
	for path: String in ["Arena/SpawnPoints", "PickupSpots", "GrapplePoints"]:
		var group: Node = piece.get_node_or_null(path)
		if group == null:
			continue
		for child: Node in group.get_children():
			if child is Node3D:
				_keep.append(into * (child as Node3D).global_position)


# --- the three arenas ---------------------------------------------------------

func _rampart() -> void:
	# [from, to, inward normal]; walls stand at x = +-16 and z = +-13, 17.6 m high
	_wall(Vector2(-16, -13), Vector2(-16, 13), Vector2(1, 0), 17.6, true)
	_wall(Vector2(16, -13), Vector2(16, 13), Vector2(-1, 0), 17.6, true)
	_wall(Vector2(-9.2, -13), Vector2(-2.2, -13), Vector2(0, 1), 17.6, true)
	_wall(Vector2(2.2, -13), Vector2(9.2, -13), Vector2(0, 1), 17.6, true)
	_wall(Vector2(-16, 13), Vector2(-2.6, 13), Vector2(0, -1), 17.6, true)
	_wall(Vector2(2.6, 13), Vector2(16, 13), Vector2(0, -1), 17.6, true)
	# the north wall above the two corner ledges
	_tops(Vector2(-16, -13), Vector2(-9.2, -13), Vector2(0, 1), 17.6)
	_tops(Vector2(9.2, -13), Vector2(16, -13), Vector2(0, 1), 17.6)
	_doorway(Vector3(0, 0, -13), Vector2(0, 1), 2.6, 3.0, "GATE 4")
	_doorway(Vector3(0, 3.5, 13), Vector2(0, -1), 3.6, 3.6, "CHECKPOINT")
	for side: float in [-1.0, 1.0]:
		_bunker_dress(side)


func _yard() -> void:
	_wall(Vector2(-29, -24), Vector2(-29, 24), Vector2(1, 0), 18.0, true)
	_wall(Vector2(29, -24), Vector2(29, -12), Vector2(-1, 0), 18.0, true)
	_wall(Vector2(29, 12), Vector2(29, 24), Vector2(-1, 0), 18.0, true)
	_wall(Vector2(29, -4.4), Vector2(29, 4.4), Vector2(-1, 0), 18.0, true)
	_tops(Vector2(29, -12), Vector2(29, -4.4), Vector2(-1, 0), 18.0)
	_tops(Vector2(29, 4.4), Vector2(29, 12), Vector2(-1, 0), 18.0)
	_wall(Vector2(-29, -24), Vector2(-8.4, -24), Vector2(0, 1), 18.0, true)
	_wall(Vector2(-3.6, -24), Vector2(29, -24), Vector2(0, 1), 18.0, true)
	_wall(Vector2(-29, 24), Vector2(-3.4, 24), Vector2(0, -1), 18.0, true)
	_wall(Vector2(3.4, 24), Vector2(29, 24), Vector2(0, -1), 18.0, true)
	_doorway(Vector3(-6, 0, -24), Vector2(0, 1), 2.4, 2.9, "ARMOURY")
	_doorway(Vector3(0, 3.5, 24), Vector2(0, -1), 3.6, 3.6, "KILLING YARD")
	_doorway(Vector3(29, 0, -8.4), Vector2(-1, 0), 6.6, 4.2, "MUNITIONS")
	_doorway(Vector3(29, 0, 8.4), Vector2(-1, 0), 6.6, 4.2, "")
	# cross braces between the gantry legs, over head height
	for x: float in [-10.0, 0.0, 10.0]:
		var span: float = 8.4 if x == 0.0 else 8.6
		var length: float = Vector2(span, 2.6).length()
		for lean: float in [-1.0, 1.0]:
			_box("metal", Vector3(x, 4.6, 0.0), Vector3(length, 0.16, 0.16),
					Basis(Vector3.BACK, lean * atan2(2.6, span)))


func _foundry() -> void:
	# an enclosed hall: no broken tops, the pieces stop under the 15 m ceiling
	_wall(Vector2(-21, -18), Vector2(-21, 18), Vector2(1, 0), 15.0, false)
	_wall(Vector2(21, -18), Vector2(21, 18), Vector2(-1, 0), 15.0, false)
	_wall(Vector2(-21, -18), Vector2(-17.0, -18), Vector2(0, 1), 15.0, false)
	_wall(Vector2(-13.0, -18), Vector2(21, -18), Vector2(0, 1), 15.0, false)
	_wall(Vector2(-21, 18), Vector2(-3.2, 18), Vector2(0, -1), 15.0, false)
	_wall(Vector2(3.2, 18), Vector2(21, 18), Vector2(0, -1), 15.0, false)
	_doorway(Vector3(-15, 0, -18), Vector2(0, 1), 2.4, 3.2, "OUTFLOW")
	# two fat flues across the north and south walls
	for z: float in [-17.3, 17.3]:
		_pipe("metal", Vector3(-20.6, 12.6, z), Vector3(20.6, 12.6, z), 0.55)
		for x: float in [-15.0, -5.0, 5.0, 15.0]:
			_box("trim", Vector3(x, 12.6, z), Vector3(0.45, 1.4, 1.4), Basis.IDENTITY)


# --- wall pieces --------------------------------------------------------------

## Local frame of a wall run: `along` the wall, `out` into the room.
func _basis_of(normal: Vector2) -> Basis:
	var out := Vector3(normal.x, 0.0, normal.y)
	return Basis(Vector3.UP.cross(out), Vector3.UP, out)


## A point on the wall run: `s` metres along it, `y` up, `d` out of the wall face.
func _at(from: Vector2, to: Vector2, normal: Vector2, s: float, y: float, d: float) -> Vector3:
	var dir: Vector2 = (to - from).normalized()
	var p: Vector2 = from + dir * s + normal * d
	return Vector3(p.x, y, p.y)


func _clear_at(p: Vector3, height: float) -> bool:
	for k: Vector3 in _keep:
		if Vector2(k.x - p.x, k.z - p.z).length() < KEEP_CLEAR_M and k.y < height:
			return false
	return true


## Whether a box (piece space, as `_box` takes it) reaches into a secret room or its door swing.
func _in_room(at: Vector3, size: Vector3, basis: Basis) -> bool:
	return Reveal.reaches(_rooms, global_transform * Transform3D(basis, at) * AABB(-size * 0.5, size))


func _wall(from: Vector2, to: Vector2, normal: Vector2, top: float, open_top: bool) -> void:
	var run: float = from.distance_to(to)
	var frame: Basis = _basis_of(normal)
	var count: int = maxi(1, int(run / BUTTRESS_EVERY_M))
	var step: float = run / count
	for i: int in range(count):
		var s: float = step * (i + 0.5) + _rng.randf_range(-0.7, 0.7)
		if _clear_at(_at(from, to, normal, s, 0.0, 0.6), 9.0):
			# drawn even when left out, so the other pieces stay where they were
			var height: float = minf(top - 1.2, _rng.randf_range(10.0, 14.5))
			if not _in_room(_at(from, to, normal, s, FOOT_HEIGHT * 0.5, FOOT_DEPTH * 0.5),
					Vector3(2.0, FOOT_HEIGHT, FOOT_DEPTH), frame):
				_buttress(from, to, normal, s, height)
	_cornice(from, to, normal, 7.4 if top > 15.5 else 8.6)
	_pipes(from, to, normal)
	# patched tin: one sheet high up, one leaning on the foot
	for i: int in range(maxi(1, int(run / 9.0))):
		var s: float = _rng.randf_range(1.5, maxf(1.6, run - 1.5))
		var size := Vector3(_rng.randf_range(1.8, 3.2), _rng.randf_range(1.4, 2.6), 0.08)
		var tilt: float = _rng.randf_range(-0.14, 0.14)
		var y: float = _rng.randf_range(8.8, 11.8) if top > 15.5 else _rng.randf_range(9.4, 11.0)
		_box("metal", _at(from, to, normal, s, y, 0.14), size, frame * Basis(Vector3.BACK, tilt))
		_box("trim", _at(from, to, normal, s, y + size.y * 0.3, 0.2), Vector3(size.x * 1.1, 0.14, 0.1),
				frame * Basis(Vector3.BACK, -tilt * 1.6))
		var foot: float = _rng.randf_range(1.0, maxf(1.1, run - 1.0))
		if _clear_at(_at(from, to, normal, foot, 0.0, 0.4), 3.0):
			var lean: Basis = frame * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, -0.22)
			var at: Vector3 = _at(from, to, normal, foot, 0.8, 0.28)
			if not _in_room(at, Vector3(1.5, 1.7, 0.07), lean):
				_box("metal", at, Vector3(1.5, 1.7, 0.07), lean)
	_rubble(from, to, normal)
	if open_top:
		_tops(from, to, normal, top)


## Three setbacks, each with a weathered sloping cap.
func _buttress(from: Vector2, to: Vector2, normal: Vector2, s: float, height: float) -> void:
	var frame: Basis = _basis_of(normal)
	var stages: Array = [
		[0.0, FOOT_HEIGHT, 1.7, FOOT_DEPTH],
		[FOOT_HEIGHT, height * 0.72, 1.25, 0.45],
		[height * 0.72, height, 0.85, 0.34],
	]
	for stage: Array in stages:
		var h: float = stage[1] - stage[0]
		var w: float = stage[2]
		var d: float = stage[3]
		_box("trim", _at(from, to, normal, s, stage[0] + h * 0.5, d * 0.5 - 0.03), Vector3(w, h, d + 0.06), frame)
		_box("wall", _at(from, to, normal, s, stage[1] + 0.12, d * 0.5 + 0.02), Vector3(w + 0.3, 0.26, d + 0.16),
				frame * Basis(Vector3.RIGHT, 0.22))
	_box("wall", _at(from, to, normal, s, 0.25, FOOT_DEPTH * 0.5), Vector3(2.0, 0.5, FOOT_DEPTH + 0.04), frame)
	_solid(_at(from, to, normal, s, FOOT_HEIGHT * 0.5, FOOT_DEPTH * 0.5),
			Vector3(1.8, FOOT_HEIGHT, FOOT_DEPTH), frame)


## A ledge on wedge brackets, broken into lengths that do not quite line up.
func _cornice(from: Vector2, to: Vector2, normal: Vector2, y: float) -> void:
	var run: float = from.distance_to(to)
	var frame: Basis = _basis_of(normal)
	var s: float = _rng.randf_range(0.0, 1.0)
	while s < run - 1.2:
		var length: float = minf(_rng.randf_range(3.0, 6.0), run - s)
		var at_y: float = y + _rng.randf_range(-0.18, 0.18)
		_box("wall", _at(from, to, normal, s + length * 0.5, at_y, 0.3), Vector3(length, 0.34, 0.66), frame)
		_box("trim", _at(from, to, normal, s + length * 0.5, at_y + 0.27, 0.2), Vector3(length - 0.4, 0.2, 0.42), frame)
		var b: float = 0.35
		while b < length:
			_box("metal", _at(from, to, normal, s + b, at_y - 0.45, 0.2), Vector3(0.18, 0.18, 0.72),
					frame * Basis(Vector3.RIGHT, -0.9))
			_box("metal", _at(from, to, normal, s + b, at_y - 0.45, 0.04), Vector3(0.2, 0.75, 0.1), frame)
			b += 2.4
		s += length + _rng.randf_range(0.7, 2.2)


## Uneven blocks, gaps and bent bars along the top of a wall.
func _tops(from: Vector2, to: Vector2, normal: Vector2, top: float) -> void:
	var run: float = from.distance_to(to)
	var frame: Basis = _basis_of(normal)
	var s: float = 0.0
	while s < run - 0.8:
		var width: float = minf(_rng.randf_range(1.1, 3.4), run - s)
		var roll: float = _rng.randf()
		if roll > 0.22:
			var height: float = _rng.randf_range(0.35, 1.1) if roll < 0.72 else _rng.randf_range(1.6, 3.2)
			_box("wall", _at(from, to, normal, s + width * 0.5, top + height * 0.5 - 0.05, -0.45),
					Vector3(width, height, 1.1), frame)
			_box("trim", _at(from, to, normal, s + width * _rng.randf_range(0.2, 0.8), top + height + 0.15, -0.4),
					Vector3(width * _rng.randf_range(0.3, 0.6), 0.45, 0.9), frame * Basis(Vector3.BACK, _rng.randf_range(-0.2, 0.2)))
		else:
			for k: int in range(2):
				_box("metal", _at(from, to, normal, s + width * (0.3 + 0.4 * k), top + 0.6, -0.35),
						Vector3(0.09, 1.5, 0.09), frame * Basis(Vector3.BACK, _rng.randf_range(-0.5, 0.5)))
		s += width
	# a heavy coping that hangs out over the face, in pieces
	s = _rng.randf_range(0.0, 2.0)
	while s < run - 1.5:
		var length: float = minf(_rng.randf_range(2.5, 5.0), run - s)
		_box("trim", _at(from, to, normal, s + length * 0.5, top - 0.35, 0.22), Vector3(length, 0.6, 0.5), frame)
		s += length + _rng.randf_range(0.5, 2.5)


func _pipes(from: Vector2, to: Vector2, normal: Vector2) -> void:
	var run: float = from.distance_to(to)
	if run < 4.0:
		return
	var y: float = _rng.randf_range(4.7, 5.5)
	var a: float = _rng.randf_range(0.3, run * 0.25)
	var b: float = run - _rng.randf_range(0.3, run * 0.25)
	_pipe("metal", _at(from, to, normal, a, y, 0.68), _at(from, to, normal, b, y, 0.68), 0.17)
	for s: float in [a, b]:
		if _clear_at(_at(from, to, normal, s, 0.0, 0.4), 4.0) \
				and not _in_room(_at(from, to, normal, s, y * 0.5, 0.45), Vector3(0.34, y, 0.8), _basis_of(normal)):
			_pipe("metal", _at(from, to, normal, s, 0.0, 0.3), _at(from, to, normal, s, y, 0.3), 0.14)
			_pipe("metal", _at(from, to, normal, s, y, 0.3), _at(from, to, normal, s, y, 0.68), 0.17)
	var clamp_s: float = a + 1.0
	while clamp_s < b - 0.5:
		_box("trim", _at(from, to, normal, clamp_s, y, 0.4), Vector3(0.16, 0.48, 0.8), _basis_of(normal))
		clamp_s += 3.2


func _rubble(from: Vector2, to: Vector2, normal: Vector2) -> void:
	var run: float = from.distance_to(to)
	for i: int in range(int(run / 3.5)):
		var s: float = _rng.randf_range(0.3, run - 0.3)
		if not _clear_at(_at(from, to, normal, s, 0.0, 0.4), 2.0):
			continue
		for k: int in range(3):
			var size: float = _rng.randf_range(0.16, 0.42) * (1.0 - 0.22 * k)
			var at: Vector3 = _at(from, to, normal, s + _rng.randf_range(-0.6, 0.6), size * 0.3,
					_rng.randf_range(0.15, 0.55))
			var turn := Basis(Vector3(_rng.randf(), 1.0, _rng.randf()).normalized(), _rng.randf_range(0.0, TAU))
			if not _in_room(at, Vector3(size * 1.5, size, size * 1.2), turn):
				_box("wall" if k < 2 else "trim", at, Vector3(size * 1.5, size, size * 1.2), turn)


## A frame round a doorway in the wall face at `centre`: stepped posts, a deep lintel, a tin canopy and a sign.
func _doorway(centre: Vector3, normal: Vector2, width: float, height: float, sign_text: String) -> void:
	var frame: Basis = _basis_of(normal)
	var out: Vector3 = frame.z
	var along: Vector3 = frame.x
	var base := Vector3(0.0, centre.y, 0.0)
	var flat := Vector3(centre.x, 0.0, centre.z)
	for side: float in [-1.0, 1.0]:
		var post: Vector3 = flat + base + along * side * (width * 0.5 + 0.4)
		_box("metal", post + Vector3.UP * (height * 0.5 + 0.2) + out * 0.22, Vector3(0.7, height + 0.4, 0.5), frame)
		_box("trim", post + Vector3.UP * 0.35 + out * 0.27, Vector3(1.0, 0.7, 0.6), frame)
		_box("trim", post + Vector3.UP * (height + 0.05) + out * 0.27, Vector3(0.95, 0.35, 0.62), frame)
		_solid(post + Vector3.UP * (height * 0.5 + 0.2) + out * 0.24, Vector3(0.75, height + 0.4, FOOT_DEPTH), frame)
		# knee brace under the lintel, clear of a head in the doorway
		_box("metal", flat + base + along * side * (width * 0.5 - 0.3) + Vector3.UP * (height - 0.02) + out * 0.3,
				Vector3(0.95, 0.16, 0.2), frame * Basis(Vector3.BACK, side * 0.72))
	_box("trim", flat + base + Vector3.UP * (height + 0.75) + out * 0.3, Vector3(width + 2.2, 0.75, 0.66), frame)
	_box("wall", flat + base + Vector3.UP * (height + 1.3) + out * 0.2, Vector3(width + 1.4, 0.4, 0.46), frame)
	# corrugated canopy, its ribs and two hanger rods
	var hood: Vector3 = flat + base + Vector3.UP * (height + 1.85) + out * 0.8
	var tip: Basis = frame * Basis(Vector3.RIGHT, 0.3)
	_box("metal", hood, Vector3(width + 1.8, 0.09, 1.5), tip)
	var ribs: int = int((width + 1.8) / 0.55)
	for i: int in range(ribs + 1):
		var x: float = -(width + 1.8) * 0.5 + i * (width + 1.8) / ribs
		_box("metal", hood + tip.x * x + tip.y * 0.08, Vector3(0.1, 0.08, 1.56), tip)
	for side: float in [-1.0, 1.0]:
		_pipe("metal", flat + base + along * side * (width * 0.5 + 0.6) + Vector3.UP * (height + 3.1) + out * 0.05,
				hood + along * side * (width * 0.5 + 0.6) + out * 0.55 - Vector3.UP * 0.15, 0.05)
	if sign_text != "":
		# beside the door: the hanging cloth owns the space above it
		var board: Vector3 = flat + base + along * (width * 0.5 + 2.6) + Vector3.UP * (height - 0.3) + out * 0.62
		_box("metal", board, Vector3(sign_text.length() * 0.42 + 0.8, 0.95, 0.12), frame * Basis(Vector3.BACK, 0.035))
		var label := Label3D.new()
		label.text = sign_text
		label.font_size = 96
		label.pixel_size = 0.0062
		label.modulate = Color(0.86, 0.82, 0.72)
		label.outline_modulate = Color(0.08, 0.063, 0.07)
		label.outline_size = 22
		label.transform = Transform3D(frame * Basis(Vector3.BACK, 0.035), board + out * 0.09)
		add_child(label)


## The two roofed bunkers in the middle of the Rampart: skirt, corner posts and an eave, all above or below cover.
func _bunker_dress(side: float) -> void:
	var inner: float = 8.0 * side
	var outer: float = 13.0 * side
	var mid: float = (inner + outer) * 0.5
	for z: float in [-7.5, 7.5]:
		for x: float in [inner, outer]:
			_box("trim", Vector3(x, 2.9, z), Vector3(0.5, 5.8, 0.5), Basis.IDENTITY)
			_box("wall", Vector3(x, 0.3, z), Vector3(0.8, 0.6, 0.8), Basis.IDENTITY)
		_box("trim", Vector3(mid, 5.55, z), Vector3(5.8, 0.42, 0.55), Basis.IDENTITY)
	for x: float in [inner, outer]:
		_box("trim", Vector3(x, 5.55, 0.0), Vector3(0.55, 0.42, 15.6), Basis.IDENTITY)
		var z: float = -6.3
		while z <= 6.4:
			_box("metal", Vector3(x, 5.15, z), Vector3(0.42, 0.55, 0.16), Basis.IDENTITY)
			z += 2.1
	_pipe("metal", Vector3(outer + 0.22 * side, 3.9, -7.2), Vector3(outer + 0.22 * side, 3.9, 7.2), 0.13)
	for z: float in [-4.0, 1.0, 5.5]:
		_box("metal", Vector3(outer + 0.14 * side, _rng.randf_range(1.9, 2.6), z), Vector3(0.07, 1.6, 2.1),
				Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12)))


# --- mesh building ------------------------------------------------------------

func _solid(at: Vector3, size: Vector3, frame: Basis) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(frame, at)
	shape.name = "WallShape"
	_solids.add_child(shape, true)


func _box(paint: String, at: Vector3, size: Vector3, basis: Basis) -> void:
	var tool: SurfaceTool = _tools[paint]
	var h: Vector3 = size * 0.5
	# [normal axis, u axis, v axis] with u x v = normal
	for face: Array in [
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
	]:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1] * (face[1] as Vector3).abs().dot(h)
		var v: Vector3 = face[2] * (face[2] as Vector3).abs().dot(h)
		var c: Vector3 = n * n.abs().dot(h)
		var corners: Array[Vector3] = [c - u - v, c + u - v, c + u + v, c - u + v]
		for i: int in [0, 2, 1, 0, 3, 2]:
			var world: Vector3 = at + basis * corners[i]
			var rel: Vector3 = corners[i] - c
			tool.set_normal((basis * n).normalized())
			tool.set_uv(Vector2(rel.dot((face[1] as Vector3)) + u.length() + at.x + at.z,
					-(rel.dot((face[2] as Vector3)) + (at.y if absf(n.y) < 0.5 else v.length()))))
			tool.add_vertex(world)


## A six-sided tube from `a` to `b`.
func _pipe(paint: String, a: Vector3, b: Vector3, radius: float) -> void:
	var tool: SurfaceTool = _tools[paint]
	var axis: Vector3 = (b - a).normalized()
	var side: Vector3 = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var up: Vector3 = side.cross(axis)
	var length: float = a.distance_to(b)
	for i: int in range(6):
		var t0: float = TAU * i / 6.0
		var t1: float = TAU * (i + 1) / 6.0
		var n0: Vector3 = side * cos(t0) + up * sin(t0)
		var n1: Vector3 = side * cos(t1) + up * sin(t1)
		var quad: Array = [[a, n0, t0, 0.0], [a, n1, t1, 0.0], [b, n1, t1, length], [b, n0, t0, length]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			var p: Array = quad[k]
			tool.set_normal(p[1])
			tool.set_uv(Vector2(p[3], float(p[2]) * radius))
			tool.add_vertex((p[0] as Vector3) + (p[1] as Vector3) * radius)


func _commit(piece: Node3D) -> void:
	for key: String in _tools:
		var source := piece.get_node_or_null(NodePath(String(PAINT[style][key]))) as MeshInstance3D
		var tool: SurfaceTool = _tools[key]
		tool.generate_tangents()
		var mesh := MeshInstance3D.new()
		mesh.name = "Shapes_" + key
		mesh.mesh = tool.commit()
		if source != null:
			mesh.material_override = source.get_active_material(0)
		add_child(mesh)
	_tools.clear()
