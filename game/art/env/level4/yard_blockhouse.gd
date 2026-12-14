extends "res://art/env/level4/arena_shapes.gd"
## Turns the Killing Yard's smooth blocks into built bunkers (#2312): corner buttresses, a plinth, a ledge
## line, pilasters, a blast door or louvred vents, patched plate, pipes, a low roof rim, stains and rubble.
## Picture only: no collider, and nothing further than `MAX_OUT` out of a face (the player's radius is 0.4 m),
## so where the player can stand, the cover heights and the navmesh are what they were.

const MAX_OUT := 0.3
const DECAL := "res://art/env/level4/decals/l4_decal_%02d.png"
## The dark paint of the arena's recesses, for door leaves, vent slots and stains.
const DARK_MESH := "BakedMeshes/BakedMesh_2_m_alcove"
## Yard-local footprints. `faces` are the sides in the open, each [normal, from, to] along that side in metres
## (from its -x or -z end); the other sides stand against a wall or under a ramp.
const BLOCKS: Array = [
	{"rect": Rect2(-26, -21, 12, 12), "height": 6.5, "sign": "B1",
		"faces": [[Vector2(0, 1), 0.0, 12.0], [Vector2(1, 0), 0.0, 12.0], [Vector2(-1, 0), 0.0, 12.0],
			[Vector2(0, -1), 0.0, 12.0]]},
	{"rect": Rect2(8, -22, 12, 9), "height": 6.0, "sign": "B2",
		"faces": [[Vector2(0, 1), 0.0, 12.0], [Vector2(1, 0), 0.0, 9.0], [Vector2(-1, 0), 0.0, 9.0],
			[Vector2(0, -1), 0.0, 12.0]]},
	{"rect": Rect2(-29, 14, 10, 10), "height": 3.25, "sign": "",
		"faces": [[Vector2(1, 0), 0.0, 10.0], [Vector2(0, -1), 0.0, 2.0], [Vector2(0, -1), 8.0, 10.0]]},
	{"rect": Rect2(19, 14, 10, 10), "height": 3.25, "sign": "",
		"faces": [[Vector2(-1, 0), 0.0, 10.0], [Vector2(0, -1), 0.0, 2.0], [Vector2(0, -1), 8.0, 10.0]]},
]


func _ready() -> void:
	var piece: Node3D = get_node_or_null(piece_path) as Node3D
	if piece == null:
		return
	_rng.seed = 2312
	for key: String in ["wall", "trim", "metal", "dark"]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = tool
	for block: Dictionary in BLOCKS:
		_block(block)
	var dark := piece.get_node_or_null(DARK_MESH) as MeshInstance3D
	var dark_tool: SurfaceTool = _tools["dark"]
	_tools.erase("dark")
	_commit(piece)
	dark_tool.generate_tangents()
	var mesh := MeshInstance3D.new()
	mesh.name = "Shapes_dark"
	mesh.mesh = dark_tool.commit()
	if dark != null:
		mesh.material_override = dark.get_active_material(0)
	add_child(mesh)


func _block(block: Dictionary) -> void:
	var rect: Rect2 = block["rect"]
	var height: float = block["height"]
	for face: Array in block["faces"]:
		var normal: Vector2 = face[0]
		var from: Vector2
		var to: Vector2
		if normal.x != 0.0:
			var x: float = rect.end.x if normal.x > 0.0 else rect.position.x
			from = Vector2(x, rect.position.y + face[1])
			to = Vector2(x, rect.position.y + face[2])
		else:
			var z: float = rect.end.y if normal.y > 0.0 else rect.position.y
			from = Vector2(rect.position.x + face[1], z)
			to = Vector2(rect.position.x + face[2], z)
		var front: bool = String(block["sign"]) != "" and normal == Vector2(0, 1)
		_face(from, to, normal, height, front, String(block["sign"]))
	_roof(rect, height)


func _face(from: Vector2, to: Vector2, normal: Vector2, height: float, door: bool, sign_text: String) -> void:
	var run: float = from.distance_to(to)
	var frame: Basis = _basis_of(normal)
	var tall: bool = height > 4.0
	var ledge: float = 3.5 if tall else 1.9
	# plinth and its sloped cap
	_slab("trim", from, to, normal, 0.0, run, 0.0, 0.55, 0.18)
	_box("wall", _at(from, to, normal, run * 0.5, 0.58, 0.11), Vector3(run, 0.1, 0.24),
			frame * Basis(Vector3.RIGHT, 0.35))
	# rim: a coping that hangs out and barely stands above the roof
	var s: float = 0.0
	while s < run - 0.05:
		var length: float = minf(_rng.randf_range(2.2, 3.6), run - s)
		_box("trim", _at(from, to, normal, s + length * 0.5, height - 0.1, 0.06),
				Vector3(length - 0.06, 0.34 + _rng.randf_range(0.0, 0.08), 0.36), frame)
		_box("metal", _at(from, to, normal, s, height - 0.12, 0.13), Vector3(0.16, 0.42, 0.26), frame)
		s += length
	# corner buttresses, stepped, wrapping past the corner so the two faces meet
	for end: float in [0.0, run]:
		var inward: float = 1.0 if end == 0.0 else -1.0
		var w: float = 1.2 if run > 3.0 else 0.6
		var low: float = minf(2.6, height * 0.55)
		_box("trim", _at(from, to, normal, end + inward * (w * 0.5 - 0.12), low * 0.5, 0.12),
				Vector3(w + 0.24, low, 0.25), frame)
		_box("wall", _at(from, to, normal, end + inward * (w * 0.5 - 0.12), low + 0.06, 0.12),
				Vector3(w + 0.26, 0.14, 0.27), frame)
		_box("trim", _at(from, to, normal, end + inward * (w * 0.36 - 0.09), (low + height - 0.3) * 0.5, 0.09),
				Vector3(w * 0.72 + 0.18, height - 0.3 - low, 0.19), frame)
		for y: float in [0.9, low - 0.35]:
			_box("metal", _at(from, to, normal, end + inward * w * 0.45, y, 0.26), Vector3(0.14, 0.14, 0.04), frame)
	if run < 3.0:
		return
	# ledge line on small brackets
	s = 1.1
	while s < run - 1.2:
		var length: float = minf(_rng.randf_range(2.6, 4.4), run - 1.1 - s)
		if not (door and tall and absf(s + length * 0.5 - run * 0.5) < 0.1):
			_box("wall", _at(from, to, normal, s + length * 0.5, ledge, 0.11), Vector3(length - 0.08, 0.26, 0.23), frame)
			_box("trim", _at(from, to, normal, s + length * 0.5, ledge + 0.17, 0.08), Vector3(length - 0.3, 0.09, 0.16), frame)
		var b: float = 0.25
		while b < length:
			_box("metal", _at(from, to, normal, s + b, ledge - 0.28, 0.07), Vector3(0.1, 0.32, 0.14), frame)
			b += 1.3
		s += length
	# bays between pilasters, each re-skinned so no big bare face is left
	var bays: int = maxi(1, int(round((run - 2.0) / 3.2)))
	var bay: float = (run - 2.0) / bays
	for i: int in range(bays + 1):
		var at_s: float = 1.0 + bay * i
		if door and absf(at_s - run * 0.5) < 2.0:
			continue
		if i > 0 and i < bays:
			_box("trim", _at(from, to, normal, at_s, height * 0.5, 0.06), Vector3(0.34, height - 0.3, 0.13), frame)
	for i: int in range(bays):
		var mid: float = 1.0 + bay * (i + 0.5)
		var door_bay: bool = door and absf(mid - run * 0.5) < bay * 0.5 + 0.9
		if not door_bay:
			_slab("wall", from, to, normal, mid - bay * 0.5 + 0.22, mid + bay * 0.5 - 0.22, 0.75, ledge - 0.5, 0.035)
		if tall:
			_slab("wall" if i % 2 == 0 else "metal", from, to, normal, mid - bay * 0.5 + 0.3, mid + bay * 0.5 - 0.3,
					ledge + 0.45, height - 0.55, 0.03)
		if not door_bay and (i % 2 == 1 or bays == 1):
			_vent(from, to, normal, mid, ledge + 1.4 if tall else 1.15, minf(1.7, bay - 0.9))
		# a patch bolted over the plate, a little crooked
		var size := Vector2(_rng.randf_range(0.9, minf(1.8, bay - 0.6)), _rng.randf_range(0.6, 1.1))
		var at_y: float = ledge + _rng.randf_range(0.9, 1.9) if tall else _rng.randf_range(0.9, 1.3)
		var patch_s: float = mid + _rng.randf_range(-0.5, 0.5)
		if not door_bay:
			var tilt: Basis = frame * Basis(Vector3.BACK, _rng.randf_range(-0.13, 0.13))
			var centre: Vector3 = _at(from, to, normal, patch_s, at_y, 0.075)
			_box("metal" if i % 2 == 0 else "trim", centre, Vector3(size.x, size.y, 0.05), tilt)
			for x: float in [-0.42, 0.42]:
				for y: float in [-0.38, 0.38]:
					_quad("dark", centre + tilt.x * (x * size.x) + tilt.y * (y * size.y) + tilt.z * 0.03,
							Vector2(0.07, 0.07), tilt)
	_stains(from, to, normal, height - 0.28, 5 + int(run / 2.0))
	_stains(from, to, normal, ledge - 0.14, int(run / 2.0))
	if door:
		_blast_door(from, to, normal, run * 0.5, sign_text)
	_drain(from, to, normal, height, door)
	_foot(from, to, normal, door)


## A plate lying on the face between `s0..s1` and `y0..y1`, `depth` proud.
func _slab(paint: String, from: Vector2, to: Vector2, normal: Vector2, s0: float, s1: float, y0: float,
		y1: float, depth: float) -> void:
	if s1 - s0 < 0.1 or y1 - y0 < 0.1:
		return
	_box(paint, _at(from, to, normal, (s0 + s1) * 0.5, (y0 + y1) * 0.5, depth * 0.5),
			Vector3(s1 - s0, y1 - y0, depth), _basis_of(normal))


## Shut blast door set back inside a heavy frame, with ribs, hinges, a wheel and its number.
func _blast_door(from: Vector2, to: Vector2, normal: Vector2, s: float, sign_text: String) -> void:
	var frame: Basis = _basis_of(normal)
	_box("dark", _at(from, to, normal, s, 1.35, 0.03), Vector3(2.3, 2.7, 0.06), frame)
	for side: float in [-1.0, 1.0]:
		_box("trim", _at(from, to, normal, s + side * 1.38, 1.5, 0.13), Vector3(0.42, 3.0, 0.26), frame)
		_box("metal", _at(from, to, normal, s + side * 1.38, 0.3, 0.14), Vector3(0.56, 0.6, 0.28), frame)
		_box("metal", _at(from, to, normal, s + side * 0.55, 1.3, 0.08), Vector3(0.9, 2.45, 0.06), frame)
		for y: float in [0.6, 1.3, 2.05]:
			_box("trim", _at(from, to, normal, s + side * 0.55, y, 0.125), Vector3(0.8, 0.12, 0.05), frame)
			_box("metal", _at(from, to, normal, s + side * 1.08, y + 0.2, 0.135), Vector3(0.22, 0.2, 0.1), frame)
	_box("trim", _at(from, to, normal, s, 3.0, 0.13), Vector3(3.3, 0.45, 0.28), frame)
	_box("wall", _at(from, to, normal, s, 3.29, 0.12), Vector3(3.6, 0.14, 0.26), frame * Basis(Vector3.RIGHT, 0.2))
	for i: int in range(6):
		var turn: Basis = frame * Basis(Vector3.BACK, PI / 6.0 * i)
		_box("trim", _at(from, to, normal, s, 1.65, 0.17), Vector3(0.6, 0.06, 0.05), turn)
	_box("metal", _at(from, to, normal, s, 0.08, 0.14), Vector3(2.4, 0.16, 0.28), frame)
	var board: Vector3 = _at(from, to, normal, s + 2.3, 2.35, 0.09)
	_box("metal", board, Vector3(1.0, 0.7, 0.1), frame * Basis(Vector3.BACK, 0.04))
	var label := Label3D.new()
	label.text = sign_text
	label.font_size = 96
	label.pixel_size = 0.0052
	label.modulate = Color(0.86, 0.82, 0.72)
	label.outline_modulate = Color(0.08, 0.063, 0.07)
	label.outline_size = 22
	label.transform = Transform3D(frame * Basis(Vector3.BACK, 0.04), board + frame.z * 0.07)
	add_child(label)


func _vent(from: Vector2, to: Vector2, normal: Vector2, s: float, y: float, width: float) -> void:
	var frame: Basis = _basis_of(normal)
	_box("dark", _at(from, to, normal, s, y, 0.05), Vector3(width, 1.0, 0.04), frame)
	for side: float in [-1.0, 1.0]:
		_box("trim", _at(from, to, normal, s + side * width * 0.5, y, 0.1), Vector3(0.14, 1.2, 0.16), frame)
		_box("trim", _at(from, to, normal, s, y + side * 0.55, 0.1), Vector3(width + 0.14, 0.14, 0.18), frame)
	for i: int in range(4):
		_box("metal", _at(from, to, normal, s, y - 0.34 + i * 0.23, 0.1), Vector3(width - 0.12, 0.05, 0.14),
				frame * Basis(Vector3.RIGHT, 0.6))


## Grime running down from a ledge: thin tapering dark strips lying on whatever is there.
func _stains(from: Vector2, to: Vector2, normal: Vector2, top: float, count: int) -> void:
	var run: float = from.distance_to(to)
	var frame: Basis = _basis_of(normal)
	for i: int in range(count):
		var s: float = _rng.randf_range(0.3, maxf(0.4, run - 0.3))
		var length: float = _rng.randf_range(0.25, 1.2)
		var width: float = _rng.randf_range(0.05, 0.16)
		var depth: float = _rng.randf_range(0.052, 0.062)
		_quad("dark", _at(from, to, normal, s, top - length * 0.3, depth), Vector2(width, length * 0.6), frame)
		_quad("dark", _at(from, to, normal, s, top - length * 0.8, depth), Vector2(width * 0.45, length * 0.4), frame)


## A drain pipe down one corner, and on the long bare faces a run of conduit along the middle.
func _drain(from: Vector2, to: Vector2, normal: Vector2, height: float, door: bool) -> void:
	var run: float = from.distance_to(to)
	var s: float = run - 1.55
	_pipe("metal", _at(from, to, normal, s, 0.2, 0.17), _at(from, to, normal, s, height - 0.35, 0.17), 0.11)
	for y: float in [0.8, height * 0.45, height - 0.8]:
		_box("trim", _at(from, to, normal, s, y, 0.13), Vector3(0.34, 0.12, 0.2), _basis_of(normal))
	if door or height < 4.0:
		return
	var y: float = 2.75
	_pipe("metal", _at(from, to, normal, 1.3, y, 0.18), _at(from, to, normal, s, y, 0.18), 0.09)
	_pipe("metal", _at(from, to, normal, 1.3, 0.3, 0.18), _at(from, to, normal, 1.3, y, 0.18), 0.09)
	_box("trim", _at(from, to, normal, 1.3, 1.1, 0.15), Vector3(0.6, 0.75, 0.26), _basis_of(normal))


## Broken concrete and a dark tide line where the wall meets the ground.
func _foot(from: Vector2, to: Vector2, normal: Vector2, door: bool) -> void:
	var run: float = from.distance_to(to)
	var frame: Basis = _basis_of(normal)
	for i: int in range(int(run / 1.4) + 1):
		var s: float = _rng.randf_range(0.2, maxf(0.3, run - 0.2))
		if door and absf(s - run * 0.5) < 1.6:
			continue
		for k: int in range(2):
			var size: float = _rng.randf_range(0.08, 0.17) * (1.0 - 0.25 * k)
			_box("wall" if k == 0 else "trim",
					_at(from, to, normal, s + _rng.randf_range(-0.3, 0.3), size * 0.3, _rng.randf_range(0.06, 0.1)),
					Vector3(size * 1.4, size, size * 1.1),
					Basis(Vector3(_rng.randf(), 1.0, _rng.randf()).normalized(), _rng.randf_range(0.0, TAU)))
		_quad("dark", _at(from, to, normal, s, 0.12, 0.186),
				Vector2(_rng.randf_range(0.5, 1.3), _rng.randf_range(0.08, 0.3)), frame)
	# battle damage and oil on the concrete
	for i: int in range(maxi(1, int(run / 5.0))):
		var s: float = _rng.randf_range(1.4, maxf(1.5, run - 1.4))
		if door and absf(s - run * 0.5) < 1.8:
			continue
		var cell: int = [3, 4, 5, 15, 11][_rng.randi() % 5]
		_decal(cell, _rng.randf_range(0.9, 1.6), _at(from, to, normal, s, _rng.randf_range(0.9, 2.2), 0.0),
				Vector3(normal.x, 0.0, normal.y))


## A flat mark facing out along the basis' z: two triangles.
func _quad(paint: String, at: Vector3, size: Vector2, basis: Basis) -> void:
	var tool: SurfaceTool = _tools[paint]
	var u: Vector3 = basis.x * size.x * 0.5
	var v: Vector3 = basis.y * size.y * 0.5
	var corners: Array[Vector3] = [-u - v, u - v, u + v, -u + v]
	for i: int in [0, 2, 1, 0, 3, 2]:
		tool.set_normal(basis.z.normalized())
		tool.set_uv(Vector2(corners[i].dot(basis.x), -(at.y + corners[i].y)))
		tool.add_vertex(at + corners[i])


## A few odd patches, cracks and a hatch: centimetres high, so the roof stays one floor to stand and fight on.
func _roof(rect: Rect2, height: float) -> void:
	var inner: Rect2 = rect.grow(-1.6)
	for i: int in range(4):
		var at := Vector3(_rng.randf_range(inner.position.x, inner.end.x), height + 0.006 + i * 0.002,
				_rng.randf_range(inner.position.y, inner.end.y))
		var turn := Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2))
		_box("metal" if i == 0 else "trim", at,
				Vector3(_rng.randf_range(0.9, 2.4), 0.012, _rng.randf_range(0.7, 1.6)), turn)
		for k: int in range(3):
			var from: Vector3 = at + Vector3(_rng.randf_range(-1.2, 1.2), 0.012, _rng.randf_range(-1.2, 1.2))
			_box("dark", from, Vector3(_rng.randf_range(0.5, 1.5), 0.006, 0.05),
					Basis(Vector3.UP, _rng.randf_range(0.0, PI)))
	var hatch := Vector3(inner.end.x - 0.4, height + 0.02, inner.position.y + 0.4)
	_box("metal", hatch, Vector3(1.3, 0.04, 1.3), Basis.IDENTITY)
	_box("dark", hatch + Vector3.UP * 0.022, Vector3(1.0, 0.008, 1.0), Basis.IDENTITY)
	_box("trim", hatch + Vector3(0.0, 0.022, 0.3), Vector3(0.5, 0.028, 0.08), Basis.IDENTITY)


## A decal projects along its local -Y, so +Y is the face's normal.
func _decal(cell: int, width: float, at: Vector3, normal: Vector3) -> void:
	var d := Decal.new()
	d.texture_albedo = load(DECAL % cell) as Texture2D
	d.size = Vector3(width, 0.3, width)
	d.basis = Basis(normal.cross(Vector3.DOWN), normal, Vector3.DOWN)
	d.position = at
	d.distance_fade_enabled = true
	d.distance_fade_begin = 50.0
	d.distance_fade_length = 15.0
	add_child(d)
