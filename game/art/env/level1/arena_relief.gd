extends Node3D
## Arena silhouettes (#2291): the plain boxes of the Level 1 arenas get buttresses, broken wall tops, door
## frames, pipes and patched panels, and the ground beyond the walls gets dunes and wrecks.
## One child of each arena root (`layout` picks the arena). Built in code into one mesh per material, so it
## wears the arena's own painted brick and tin. Everything hangs on the walls above head height except door
## jambs (0.35 m, with colliders) and low rubble, so the fight layout and navmesh are unchanged.

const InkHullUtil := preload("res://art/env/ink_hull.gd")
const L1Detail := preload("res://art/env/level1/l1_detail.gd")
const SAND_SHADER := preload("res://art/env/level1/windmill_surface.gdshader")
const CrusherProp := preload("res://art/env/level2/crusher_pit_prop.gd")
const CisternProp := preload("res://art/env/level1/dry_cistern_prop.gd")
const BasinProp := preload("res://art/env/level1/windmill_basin_prop.gd")

const WRECK_HAULER := "res://art/env/level1/wreck_hauler.glb"
const WRECK_PICKUP := "res://art/env/level1/wreck_pickup.glb"
const MILL_TOWER := "res://art/env/level1/wb_mill_tower.glb"
const MAST := "res://art/env/level2/dd_mast.glb"
const CONTAINER_RUST := "res://art/env/level2/cp_container_rust.glb"
const CONTAINER_TEAL := "res://art/env/level2/cp_container_teal.glb"
const SCRAP_A := "res://art/env/level2/cp_scrap_pile_a.glb"

const COLLIDER_BODY := "WallRelief"
## Nothing solid may start below this, apart from door jambs: a jump from a 1.5 m terrace stays under it.
const HEAD_CLEAR_Y := 3.3
const GROUND_CELL_M := 4.0
const GROUND_RADIUS_M := 68.0

## What each piece of the assembled level covers, in its own space: [x0, z0, x1, z1, floor y]. The ground
## beyond the walls is never drawn inside one of these.
const FOOTPRINTS := {
	"Onboarding": [-6.8, -155.0, 6.8, 6.0, -6.5],
	"A1DryCistern": [-18.0, -25.5, 18.0, 20.2, 0.0],
	"A2WindmillBasin": [-17.5, -21.2, 22.2, 22.6, 0.0],
	"RiggersGap": [-16.0, -158.5, 16.0, -55.0, 0.0],
	"CrusherPit": [-18.0, -23.0, 18.0, 23.0, 0.0],
}
const LAYOUT_PIECE := {
	&"cistern": "A1DryCistern", &"basin": "A2WindmillBasin", &"gap": "RiggersGap", &"pit": "CrusherPit",
}
## Stand-alone footprints differ only where the level cuts a piece down.
const GAP_STANDALONE := [-16.0, -237.0, 16.0, 8.0, 0.0]

@export var layout: StringName = &"cistern"
## Off: the arena as it was (before/after proof).
@export var enabled: bool = true

var _rng := RandomNumberGenerator.new()
var _tools: Dictionary = {}  # material key -> SurfaceTool
var _mats: Dictionary = {}  # material key -> Material
var _body: StaticBody3D


func _ready() -> void:
	if enabled:
		# deferred: the level strips and resizes pieces first, and L1Detail has dressed the walls
		_build.call_deferred()


func _build() -> void:
	_rng.seed = hash(String(layout))
	_body = StaticBody3D.new()
	_body.name = COLLIDER_BODY
	add_child(_body)
	match layout:
		&"cistern":
			_cistern()
		&"basin":
			_basin()
		&"pit":
			_pit()
		&"gap":
			_gap()
	_commit("Walls", true)
	_ground()
	_commit("Beyond", false)


# --- arena layouts -----------------------------------------------------------------------------------------

func _cistern() -> void:
	_mats = {
		&"stone": _wall_mat("BakedMeshes/BakedMesh_6_wall_lower_mat"),
		&"stone2": _wall_mat("BakedMeshes/BakedMesh_7_wall_upper_mat"),
		&"metal": _wall_mat("BakedMeshes/BakedMesh_4_conduit_mat"),
	}
	var west := _face(Vector3(-14, 0, 0), Vector3.RIGHT)
	var east := _face(Vector3(14, 0, 0), Vector3.LEFT)
	var north := _face(Vector3(0, 0, -12), Vector3.BACK)
	var south := _face(Vector3(0, 0, 12), Vector3.FORWARD)
	for side: Transform3D in [west, east]:
		for x: float in [-11.4, -7.4, -2.6, 2.6, 7.4, 11.4]:
			_pier(side, x, HEAD_CLEAR_Y, _rng.randf_range(13.4, 15.4), 0.9, 0.7)
		_cornice(side, -12.0, 12.0, 11.0, 0.45)
	for x: float in [5.6, -5.6]:
		_pier(north, x, HEAD_CLEAR_Y, 14.6, 1.4, 1.05)
		_pier(south, x, 3.6, 14.2, 1.2, 0.8)
	for x: float in [-12.6, 12.6]:
		_pier(north, x, HEAD_CLEAR_Y, _rng.randf_range(12.0, 13.6), 1.1, 0.75)
		_pier(south, x, HEAD_CLEAR_Y, _rng.randf_range(13.0, 14.6), 1.1, 0.75)
	_pier(south, -9.0, HEAD_CLEAR_Y, 12.8, 0.8, 0.5)
	_pier(south, 9.0, HEAD_CLEAR_Y, 13.4, 0.8, 0.5)
	_cornice(north, -14.0, -6.4, 10.0, 0.5)
	_cornice(north, 6.4, 14.0, 10.0, 0.5)
	# the north archway: a heavy stone frame the eye goes to first
	_door_frame(north, 0.0, 4.85, 6.3, &"stone", &"metal")
	_door_frame(_face(Vector3(0, 0, -15.4), Vector3.BACK), 0.0, 1.8, 3.1, &"stone2", &"metal")
	_hood(south, 0.0, 8.4, 4.0, 1.5)
	_crest_on_walls("Wall", &"stone", &"stone2", false)
	for side: Transform3D in [west, east]:
		_panel(side, -5.2, 6.6, 2.2, 1.6, &"metal")
		_panel(side, 9.4, 9.3, 1.7, 2.2, &"metal")
		_rubble(side, -11.0, -3.0)
		_rubble(side, 3.0, 11.0)
	_rubble(north, -12.5, -6.0)
	_rubble(north, 6.0, 12.5)
	_rubble(south, -12.5, -5.5)
	_rubble(south, 5.5, 12.5)
	_pipe(north, [Vector3(-13.6, 7.4, 0.4), Vector3(-6.6, 7.4, 0.4), Vector3(-6.6, 12.6, 0.4)], 0.22)


func _basin() -> void:
	_mats = {
		&"stone": _wall_mat("BakedMeshes/BakedMesh_2_wall_lower_mat"),
		&"tin": _wall_mat("BakedMeshes/BakedMesh_3_wall_upper_mat"),
		&"metal": _wall_mat("BakedMeshes/BakedMesh_8_pylon_mat"),
	}
	# the eight corners of the octagon: girder posts that stick up past the tin
	var corners := [
		[Vector3(-16, 0, -6.9), 1.0], [Vector3(-16, 0, 6.9), 1.0], [Vector3(16, 0, -6.9), -1.0],
		[Vector3(16, 0, 6.9), -1.0], [Vector3(-9.1, 0, -14), 1.0], [Vector3(9.1, 0, -14), -1.0],
		[Vector3(-9.1, 0, 14), 1.0], [Vector3(9.1, 0, 14), -1.0],
	]
	for c: Array in corners:
		var at: Vector3 = c[0]
		var inward: Vector3 = (-at).slide(Vector3.UP).normalized()
		var f := _face(at, inward)
		var top: float = _rng.randf_range(14.2, 16.6)
		_pier(f, 0.0, HEAD_CLEAR_Y, top, 0.85, 0.8, &"metal")
		_beam(f, Vector3(0.0, top - 0.6, 0.6), Vector3(float(c[1]) * 1.7, 13.0, 0.3), 0.22, &"metal")
	var faces := [
		_face(Vector3(-16, 0, 0), Vector3.RIGHT), _face(Vector3(16, 0, 0), Vector3.LEFT),
		_face(Vector3(0, 0, -14), Vector3.BACK), _face(Vector3(0, 0, 14), Vector3.FORWARD),
		_face(Vector3(-12.55, 0, -10.45), Vector3(1, 0, 1)), _face(Vector3(-12.55, 0, 10.45), Vector3(1, 0, -1)),
		_face(Vector3(12.55, 0, 10.45), Vector3(-1, 0, -1)),
	]
	for f: Transform3D in faces:
		# patched sheets, hung crooked, and a tin awning here and there
		for i: int in 2:
			_panel(f, _rng.randf_range(-4.0, 4.0), _rng.randf_range(6.0, 10.5), _rng.randf_range(1.4, 2.6),
					_rng.randf_range(1.6, 3.0), &"tin" if i == 0 else &"metal")
	_hood(faces[0], -0.4, 7.4, 4.6, 1.3)
	_hood(faces[1], 1.0, 8.6, 3.8, 1.2)
	_door_frame(faces[2], 0.0, 2.65, 3.4, &"stone", &"metal")
	_door_frame(_face(Vector3(12.55, 0, -10.45), Vector3(-1, 0, 1)), 0.0, 2.3, 3.4, &"stone", &"metal")
	_hood(faces[3], 0.0, 8.6, 4.4, 1.4)
	_crest_on_walls("Upper", &"tin", &"metal", true)
	_rubble(faces[2], -8.0, -3.5)
	_rubble(faces[2], 3.5, 8.0)
	_rubble(faces[3], -8.0, -3.0)
	_rubble(faces[3], 3.0, 8.0)


func _pit() -> void:
	_mats = {
		&"wall": _wall_mat("BakedMeshes/BakedMesh_3_m_wall"),
		&"hi": _wall_mat("BakedMeshes/BakedMesh_4_m_wall_hi"),
		&"metal": _wall_mat("BakedMeshes/BakedMesh_10_m_crush_cap"),
	}
	var west := _face(Vector3(-17, 0, 0), Vector3.RIGHT)
	var east := _face(Vector3(17, 0, 0), Vector3.LEFT)
	var north := _face(Vector3(0, 0, -15), Vector3.BACK)
	var south := _face(Vector3(0, 0, 15), Vector3.FORWARD)
	for side: Transform3D in [west, east]:
		for x: float in [-14.2, -3.6, 3.6, 14.2]:
			_pier(side, x, 6.0, _rng.randf_range(16.6, 18.8), 1.0, 0.75, &"hi")
		_cornice(side, -15.0, 15.0, 14.4, 0.55, &"metal")
	for end: Transform3D in [north, south]:
		for x: float in [-15.6, -5.4, 5.4, 15.6]:
			_pier(end, x, 6.0, _rng.randf_range(16.4, 18.6), 1.1, 0.85, &"hi")
		_cornice(end, -17.0, 17.0, 13.0, 0.6, &"metal")
	# the south wall was one flat sheet with two lamp spots: hang a gantry and sheets across it
	_hood(south, -8.0, 10.6, 5.6, 1.3)
	_hood(south, 8.0, 10.6, 5.6, 1.3)
	for x: float in [-11.0, -2.4, 2.6, 10.6]:
		_panel(south, x, _rng.randf_range(7.0, 9.4), _rng.randf_range(1.8, 2.8), _rng.randf_range(1.6, 3.2), &"metal")
	_pipe(south, [Vector3(-16.5, 12.2, 0.45), Vector3(16.5, 12.2, 0.45)], 0.3)
	_door_frame(north, 0.0, 2.55, 3.9, &"hi", &"metal")
	_hood(south, 0.0, 9.4, 5.0, 1.5)
	_crest_on_walls("Wall", &"wall", &"metal", true)
	_rubble(north, -13.0, -6.0)
	_rubble(north, 6.0, 13.0)


func _gap() -> void:
	var wall: CSGBox3D = get_node_or_null(^"../Geometry/Walls/WallWest") as CSGBox3D
	if wall == null:
		return
	_mats = {
		&"wall": wall.material,
		&"rust": _wall_mat("../Geometry/Walls/WallBack") if get_node_or_null(^"../Geometry/Walls/WallBack") != null else wall.material,
		&"metal": _girder_mat(wall.material),
	}
	# only the stretch Level 1 keeps (GAP_ENTRY_Z..GAP_EXIT_Z): the player never sees the rest of the 231 m
	var z0: float = maxf(wall.position.z - wall.size.z * 0.5, Level1.GAP_EXIT_Z)
	var z1: float = minf(wall.position.z + wall.size.z * 0.5, Level1.GAP_ENTRY_Z + 6.0)
	var top: float = wall.position.y + wall.size.y * 0.5
	var mid: float = (z0 + z1) * 0.5
	var half: float = (z1 - z0) * 0.5
	for side: float in [-1.0, 1.0]:
		var f := _face(Vector3(side * 15.0, 0, mid), Vector3(-side, 0, 0))
		# f's x axis runs along the wall; ribs every ~11 m, each a different depth and height
		var x: float = -half + 4.0
		var i: int = 0
		while x < half - 2.0:
			var deep: bool = i % 3 == 0
			_pier(f, x, 9.0, top + _rng.randf_range(0.6, 3.4), 2.0 if deep else 1.1, 1.3 if deep else 0.75, &"wall")
			if i % 2 == 0:
				_hood(f, x + 5.5, _rng.randf_range(10.0, 13.5), 4.2, 1.6)
			else:
				_panel(f, x + 5.2, _rng.randf_range(10.5, 15.0), 3.4, _rng.randf_range(2.6, 4.4), &"rust")
				_panel(f, x + 6.4, _rng.randf_range(13.0, 16.0), 2.0, 2.4, &"metal")
			x += _rng.randf_range(14.0, 18.0)
			i += 1
		_cornice(f, -half, half, 8.8, 0.7, &"metal")
		_cornice(f, -half, half, 16.6, 0.9, &"wall")
		_crest(f, -half, half, top, 1.0, &"wall", &"metal", true, 2.4)
	# the trench pylons were bare square posts: collars and stubs of bracing
	for path: String in ["Pylon1", "Pylon2", "Pylon3"]:
		var p: CSGBox3D = get_node_or_null("../Geometry/Story/" + path) as CSGBox3D
		if p == null:
			continue
		var y: float = p.position.y - p.size.y * 0.5 + 1.5
		while y < p.position.y + p.size.y * 0.5:
			_block(&"metal", Transform3D(Basis.IDENTITY, Vector3(p.position.x, y, p.position.z)), Vector3(1.75, 0.3, 1.75))
			y += 3.6
		var cap := Vector3(p.position.x, p.position.y + p.size.y * 0.5 + 0.25, p.position.z)
		_block(&"metal", Transform3D(Basis.IDENTITY, cap), Vector3(2.2, 0.5, 2.2))


# --- pieces ------------------------------------------------------------------------------------------------

## A wall face: origin on the floor, x along the wall, z out of the wall into the arena.
func _face(at: Vector3, inward: Vector3) -> Transform3D:
	var n := inward.normalized()
	return Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), at)


func _local(f: Transform3D, x: float, y: float, z: float) -> Transform3D:
	return f * Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## Buttress: a corbel, a two-step shaft with a band at the setback, a cap and a broken stub.
func _pier(f: Transform3D, x: float, y0: float, y1: float, w: float, d: float, key: StringName = &"stone") -> void:
	var trim: StringName = key if key != &"stone" or not _mats.has(&"stone2") else &"stone2"
	_block(trim, _local(f, x, y0 + 0.35, d * 0.5), Vector3(w + 0.15, 0.7, d), Vector2(1.0, 1.0), 0.0, 0.25)
	var base: float = y0 + 0.7
	var step: float = lerpf(base, y1, _rng.randf_range(0.5, 0.65))
	_block(key, _local(f, x, (base + step) * 0.5, d * 0.5), Vector3(w, step - base, d))
	_block(trim, _local(f, x, step + 0.14, (d + 0.14) * 0.5), Vector3(w + 0.3, 0.28, d + 0.14))
	_block(key, _local(f, x, (step + y1) * 0.5, d * 0.32), Vector3(w * 0.82, y1 - step, d * 0.64))
	_block(trim, _local(f, x, y1 + 0.18, d * 0.36), Vector3(w + 0.35, 0.36, d * 0.72 + 0.15))
	_block(key, _local(f, x + _rng.randf_range(-0.2, 0.2), y1 + 0.66, d * 0.3),
			Vector3(w * 0.6, 0.6, d * 0.45), Vector2(_rng.randf_range(0.35, 0.8), 0.9))
	_collide(_local(f, x, (y0 + y1) * 0.5, d * 0.5), Vector3(w, y1 - y0, d))


## A coping course that juts out of the wall, broken into lengths with a few pieces fallen out.
func _cornice(f: Transform3D, x0: float, x1: float, y: float, d: float, key: StringName = &"") -> void:
	if key == &"":
		key = &"stone2" if _mats.has(&"stone2") else &"stone"
	var x: float = x0
	while x < x1 - 0.5:
		var w: float = minf(_rng.randf_range(2.0, 4.5), x1 - x)
		if _rng.randf() > 0.14:
			var drop: float = _rng.randf_range(-0.07, 0.07)
			_block(key, _local(f, x + w * 0.5, y + drop, d * 0.5), Vector3(w - 0.12, 0.34, d))
			_block(key, _local(f, x + w * 0.25, y - 0.34 + drop, d * 0.22), Vector3(0.3, 0.4, d * 0.44))
		x += w


## Broken wall top: blocks of uneven height with gaps (brick), or ragged crooked sheets and poles (tin).
func _crest(f: Transform3D, x0: float, x1: float, top: float, thick: float, key: StringName, key2: StringName,
		tin: bool, coarse: float = 1.0) -> void:
	var x: float = x0
	while x < x1 - 0.3:
		var w: float = minf(_rng.randf_range(0.8, 2.4) * coarse, x1 - x)
		var roll: float = _rng.randf()
		if roll > 0.22:
			var h: float = _rng.randf_range(0.35, 1.2) if roll < 0.82 else _rng.randf_range(1.5, 2.6)
			if tin:
				var lean := Basis(Vector3.BACK, _rng.randf_range(-0.13, 0.13)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12))
				_block(key, _local(f, x + w * 0.5, top + h * 0.5 - 0.08, -0.12) * Transform3D(lean, Vector3.ZERO),
						Vector3(w * 0.94, h, 0.14), Vector2(_rng.randf_range(0.75, 1.0), 1.0))
			else:
				_block(key if roll < 0.6 else key2, _local(f, x + w * 0.5, top + h * 0.5, -thick * 0.5),
						Vector3(w * 0.95, h, thick), Vector2(_rng.randf_range(0.45, 1.0), 1.0))
		elif tin and roll < 0.09:
			var h2: float = _rng.randf_range(1.6, 3.4)
			_block(key2, _local(f, x + w * 0.5, top + h2 * 0.5 - 0.1, -0.1), Vector3(0.16, h2, 0.16))
			_block(key2, _local(f, x + w * 0.5, top + h2 - 0.3, -0.1), Vector3(0.9, 0.12, 0.12))
		x += w


## Crests on every collision wall of the arena whose name contains `tag` (only its highest storey).
func _crest_on_walls(tag: String, key: StringName, key2: StringName, tin: bool) -> void:
	var col: Node = get_node_or_null(^"../BakedCollision")
	if col == null:
		return
	for c: Node in col.get_children():
		var shape := c as CollisionShape3D
		if shape == null or not (shape.shape is BoxShape3D) or tag not in String(shape.name):
			continue
		var size: Vector3 = (shape.shape as BoxShape3D).size
		var top: float = shape.position.y + size.y * 0.5
		if top < 9.0 or String(shape.name).begins_with("Entry") or "Header" in String(shape.name):
			continue
		var along_x: bool = size.x >= size.z
		var length: float = size.x if along_x else size.z
		var thick: float = size.z if along_x else size.x
		var basis := shape.transform.basis if along_x else shape.transform.basis * Basis(Vector3.UP, PI * 0.5)
		var centre := Vector3(shape.position.x, 0.0, shape.position.z)
		# the face that looks at the arena centre
		var n: Vector3 = basis.z if basis.z.dot(-centre) >= 0.0 else -basis.z
		var f := _face(centre + n * thick * 0.5, n)
		_crest(f, -length * 0.5, length * 0.5, top, thick, key, key2, tin)


## Thick jambs, a jutting lintel, a keystone and two brackets round an opening `half` wide and `h` tall.
func _door_frame(f: Transform3D, x: float, half: float, h: float, key: StringName, trim: StringName) -> void:
	for side: float in [-1.0, 1.0]:
		var jx: float = x + side * (half + 0.36)
		_block(key, _local(f, jx, h * 0.5, 0.175), Vector3(0.62, h, 0.35))
		_block(trim, _local(f, jx, 0.22, 0.2), Vector3(0.78, 0.44, 0.4))
		_block(trim, _local(f, jx, h - 0.18, 0.24), Vector3(0.82, 0.36, 0.48))
		_collide(_local(f, jx, h * 0.5, 0.175), Vector3(0.62, h, 0.35))
		_beam(f, Vector3(jx, h - 0.9, 0.3), Vector3(jx, h + 0.05, 0.95), 0.2, trim)
	_block(key, _local(f, x, h + 0.36, 0.42), Vector3(half * 2.0 + 1.7, 0.72, 0.84))
	_block(trim, _local(f, x, h + 0.82, 0.55), Vector3(half * 2.0 + 2.2, 0.2, 1.1))
	_block(trim, _local(f, x, h + 0.36, 0.9), Vector3(0.6, 0.9, 0.16), Vector2(1.35, 1.0))
	_collide(_local(f, x, h + 0.65, 0.45), Vector3(half * 2.0 + 1.7, 0.8, 0.9))


## A sloped tin awning on two struts.
func _hood(f: Transform3D, x: float, y: float, w: float, d: float) -> void:
	var key: StringName = &"tin" if _mats.has(&"tin") else (&"rust" if _mats.has(&"rust") else &"metal")
	var tilt := Basis(Vector3.RIGHT, 0.32)
	_block(key, _local(f, x, y, d * 0.5) * Transform3D(tilt, Vector3.ZERO), Vector3(w, 0.1, d * 1.05))
	_block(&"metal", _local(f, x, y - d * 0.17, d), Vector3(w + 0.1, 0.16, 0.12))
	for side: float in [-1.0, 1.0]:
		var sx: float = x + side * (w * 0.5 - 0.3)
		_beam(f, Vector3(sx, y - 1.3, 0.05), Vector3(sx, y - d * 0.16, d * 0.9), 0.14, &"metal")


## A patch plate bolted on crooked, with a strip across it.
func _panel(f: Transform3D, x: float, y: float, w: float, h: float, key: StringName) -> void:
	var tilt := Basis(Vector3.BACK, _rng.randf_range(-0.12, 0.12)) * Basis(Vector3.UP, _rng.randf_range(-0.05, 0.05))
	var at := _local(f, x, y, 0.13) * Transform3D(tilt, Vector3.ZERO)
	_block(key, at, Vector3(w, h, 0.12))
	_block(&"metal", at * Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.28, 0.09)), Vector3(w + 0.22, 0.16, 0.08))


func _rubble(f: Transform3D, x0: float, x1: float) -> void:
	var x: float = x0
	var key: StringName = &"stone" if _mats.has(&"stone") else &"wall"
	while x < x1:
		var s: float = _rng.randf_range(0.14, 0.42)
		var turn := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.35, 0.35))
		_block(key, _local(f, x, s * 0.2, _rng.randf_range(0.12, 0.55)) * Transform3D(turn, Vector3.ZERO),
				Vector3(s * 1.5, s * 0.6, s), Vector2(0.6, 0.7))
		x += _rng.randf_range(0.35, 1.3)


func _pipe(f: Transform3D, points: Array, radius: float) -> void:
	for i: int in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		_beam(f, a, b, radius * 1.7, &"metal", 8)
		var n: int = maxi(1, int(a.distance_to(b) / 4.5))
		for k: int in n + 1:
			var p: Vector3 = a.lerp(b, float(k) / float(n))
			_block(&"metal", _local(f, p.x, p.y, p.z), Vector3(radius * 2.3, radius * 2.3, radius * 2.3))
			_block(&"metal", _local(f, p.x, p.y, p.z * 0.5), Vector3(0.12, 0.12, p.z))


## A square (or round) strut from `a` to `b`, both in face space.
func _beam(f: Transform3D, a: Vector3, b: Vector3, thick: float, key: StringName, sides: int = 4) -> void:
	var dir: Vector3 = b - a
	var up: Vector3 = dir.normalized()
	var side: Vector3 = up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var at := f * Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
	var half: float = dir.length() * 0.5
	var r: float = thick * 0.5 / cos(PI / sides)
	var ring: Array[Vector3] = []
	for i: int in sides:
		var ang: float = TAU * (i + 0.5) / sides
		ring.append(Vector3(cos(ang) * r, 0.0, sin(ang) * r))
	var drop := Vector3(0.0, half, 0.0)
	for i: int in sides:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % sides]
		_quad(key, at * (p - drop), at * (q - drop), at * (q + drop), at * (p + drop), at.basis * (p + q))
	for i: int in range(1, sides - 1):
		_tri(key, at * (ring[0] + drop), at * (ring[i] + drop), at * (ring[i + 1] + drop), at.basis.y)
		_tri(key, at * (ring[0] - drop), at * (ring[i] - drop), at * (ring[i + 1] - drop), -at.basis.y)


## A box at `at`; `top` scales its top face (x, z), `shift` moves the top sideways, `foot` pulls the bottom
## front edge back (a corbel).
func _block(key: StringName, at: Transform3D, size: Vector3, top: Vector2 = Vector2.ONE, shift: float = 0.0,
		foot: float = 1.0) -> void:
	var h: Vector3 = size * 0.5
	var v: Array[Vector3] = []
	for i: int in 8:
		var sx: float = 1.0 if i & 1 else -1.0
		var sy: float = 1.0 if i & 2 else -1.0
		var sz: float = 1.0 if i & 4 else -1.0
		var p := Vector3(sx * h.x, sy * h.y, sz * h.z)
		if sy > 0.0:
			p.x = p.x * top.x + shift
			p.z *= top.y
		elif sz > 0.0 and foot < 1.0:
			p.z = -h.z + size.z * foot
		v.append(at * p)
	var c: Vector3 = at.origin
	for face: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 2, 6, 4], [1, 5, 7, 3], [2, 3, 7, 6], [0, 4, 5, 1]]:
		var mid: Vector3 = (v[face[0]] + v[face[1]] + v[face[2]] + v[face[3]]) * 0.25
		_quad(key, v[face[0]], v[face[1]], v[face[2]], v[face[3]], mid - c)


func _quad(key: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	_tri(key, a, b, c, outward)
	_tri(key, a, c, d, outward)


## One flat triangle facing `outward` (Godot's front faces wind clockwise).
func _tri(key: StringName, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.length_squared() < 1e-10:
		return
	if n.dot(outward) < 0.0:
		var t: Vector3 = b
		b = c
		c = t
		n = -n
	n = n.normalized()
	if not _tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = st
	var tool: SurfaceTool = _tools[key]
	for p: Vector3 in [a, b, c]:
		tool.set_normal(n)
		tool.set_uv(Vector2(p.x + p.z, -p.y))
		tool.add_vertex(p)


func _collide(at: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = at
	_body.add_child(c)


## One MeshInstance3D per material, plus its ink line for the wall work.
func _commit(prefix: String, walls: bool) -> void:
	for key: StringName in _tools:
		var mi := MeshInstance3D.new()
		mi.name = "%s_%s" % [prefix, key]
		var mesh: ArrayMesh = (_tools[key] as SurfaceTool).commit()
		mesh.surface_set_material(0, _mats.get(key))
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if walls else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if walls and layout != &"gap":
			InkHullUtil.add_hulls(mi, 0.022, func(_s: int, _k: String) -> bool: return true)
	_tools.clear()


func _wall_mat(path: String) -> Material:
	var n: Node = get_node_or_null("../" + path if not path.begins_with("..") else path)
	if n is CSGBox3D:
		return (n as CSGBox3D).material
	var mi := n as MeshInstance3D
	if mi == null or mi.mesh == null:
		push_warning("arena_relief: no wall material at %s" % path)
		return null
	return mi.get_active_material(0)


func _girder_mat(base: Material) -> Material:
	var m := base.duplicate() as ShaderMaterial
	if m == null:
		return base
	m.set_shader_parameter("albedo_color", Color(0.2, 0.17, 0.16))
	m.set_shader_parameter("detail_strength", 0.0)
	return m


# --- beyond the walls --------------------------------------------------------------------------------------

## Footprints of every piece standing in the same level, as [inverse transform, rect, floor world y].
func _footprints() -> Array:
	var piece: Node3D = get_parent() as Node3D
	var out: Array = []
	var level: Node = piece.get_parent()
	var assembled: bool = level != null and level.get_node_or_null(^"A2WindmillBasin") != null
	if assembled:
		for key: String in FOOTPRINTS:
			var n: Node3D = level.get_node_or_null(key) as Node3D
			if n != null:
				out.append(_footprint(n.global_transform, FOOTPRINTS[key]))
	else:
		var key: String = LAYOUT_PIECE[layout]
		out.append(_footprint(piece.global_transform, GAP_STANDALONE if layout == &"gap" else FOOTPRINTS[key]))
	return out


func _footprint(xform: Transform3D, r: Array) -> Array:
	return [xform, Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]), xform.origin.y + float(r[4])]


## Height of the sand at a world point: just under the nearest floors beside the walls, rising into dunes.
func ground_height(x: float, z: float, prints: Array) -> float:
	var sum: float = 0.0
	var weight: float = 0.0
	var nearest: float = INF
	for p: Array in prints:
		var local: Vector3 = (p[0] as Transform3D).affine_inverse() * Vector3(x, 0.0, z)
		var rect: Rect2 = p[1]
		var q := Vector2(local.x, local.z)
		var d: float = q.distance_to(q.clamp(rect.position, rect.end))
		nearest = minf(nearest, d)
		var w: float = 1.0 / pow(d + 2.0, 3.0)
		sum += float(p[2]) * w
		weight += w
	var rise: float = clampf((nearest - 3.0) / 16.0, 0.0, 1.0)
	var dune: float = 2.6 + 2.2 * sin(x * 0.11 + sin(z * 0.047) * 2.0) + 1.4 * sin(z * 0.083 + x * 0.031)
	return sum / weight - 0.6 + rise * maxf(dune, 0.0)


func _inside(x: float, z: float, prints: Array) -> int:
	for i: int in prints.size():
		var local: Vector3 = (prints[i][0] as Transform3D).affine_inverse() * Vector3(x, 0.0, z)
		if (prints[i][1] as Rect2).grow(-0.05).has_point(Vector2(local.x, local.z)):
			return i
	return -1


## A grid point; inside a footprint it slides out to that footprint's nearest edge, so the sand meets the wall.
func _ground_point(x: float, z: float, prints: Array) -> Vector3:
	var i: int = _inside(x, z, prints)
	if i >= 0:
		var xform: Transform3D = prints[i][0]
		var rect: Rect2 = prints[i][1]
		var local: Vector3 = xform.affine_inverse() * Vector3(x, 0.0, z)
		var best: float = local.x - rect.position.x
		var to := Vector2(rect.position.x, local.z)
		if rect.end.x - local.x < best:
			best = rect.end.x - local.x
			to = Vector2(rect.end.x, local.z)
		if local.z - rect.position.y < best:
			best = local.z - rect.position.y
			to = Vector2(local.x, rect.position.y)
		if rect.end.y - local.z < best:
			to = Vector2(local.x, rect.end.y)
		var w: Vector3 = xform * Vector3(to.x, 0.0, to.y)
		x = w.x
		z = w.z
	return Vector3(x, ground_height(x, z, prints), z)


func _ground() -> void:
	var piece: Node3D = get_parent() as Node3D
	var prints: Array = _footprints()
	var sand := ShaderMaterial.new()
	sand.shader = SAND_SHADER
	sand.set_shader_parameter("surface_kind", 3)
	sand.set_shader_parameter("albedo_color", Color(0.71, 0.55, 0.39))
	sand.set_shader_parameter("roughness_value", 0.97)
	sand.set_shader_parameter("specular_strength", 0.0)
	L1Detail.apply_greybox(sand, "")
	_mats[&"sand"] = sand

	var mid := Vector3(0.0, 0.0, -110.0 if layout == &"gap" else 0.0)
	var centre: Vector3 = piece.global_transform * mid
	var to_local: Transform3D = global_transform.affine_inverse()
	var n: int = int(GROUND_RADIUS_M / GROUND_CELL_M)
	var cx: float = snappedf(centre.x, GROUND_CELL_M)
	var cz: float = snappedf(centre.z, GROUND_CELL_M)
	for ix: int in range(-n, n):
		for iz: int in range(-n, n):
			var x: float = cx + ix * GROUND_CELL_M
			var z: float = cz + iz * GROUND_CELL_M
			if Vector2(x - centre.x, z - centre.z).length() > GROUND_RADIUS_M:
				continue
			var a := _ground_point(x, z, prints)
			var b := _ground_point(x + GROUND_CELL_M, z, prints)
			var c := _ground_point(x + GROUND_CELL_M, z + GROUND_CELL_M, prints)
			var d := _ground_point(x, z + GROUND_CELL_M, prints)
			for t: Array in [[a, b, c], [a, c, d]]:
				var g: Vector3 = (t[0] + t[1] + t[2]) / 3.0
				if _inside(g.x, g.z, prints) < 0:
					_tri(&"sand", to_local * t[0], to_local * t[1], to_local * t[2], Vector3.UP)
	_ruins(prints, centre, to_local)
	_wrecks(prints)


## Broken walls, dead power poles and water tanks standing in the dunes, so a high jump never finds bare sand.
func _ruins(prints: Array, centre: Vector3, to_local: Transform3D) -> void:
	var stone: StringName = &"stone" if _mats.has(&"stone") else &"wall"
	var sheet: StringName = &"tin" if _mats.has(&"tin") else (&"hi" if _mats.has(&"hi") else &"rust" if _mats.has(&"rust") else &"stone2")
	var placed: int = 0
	for attempt: int in 90:
		if placed >= (10 if layout == &"gap" else 18):
			return
		var angle: float = attempt * 2.39996
		var far: float = _rng.randf_range(24.0, 62.0)
		var x: float = centre.x + cos(angle) * far
		var z: float = centre.z + sin(angle) * far
		var clear: bool = true
		for off: Vector2 in [Vector2(-6, -6), Vector2(6, -6), Vector2(-6, 6), Vector2(6, 6), Vector2.ZERO]:
			clear = clear and _inside(x + off.x, z + off.y, prints) < 0
		if not clear:
			continue
		var at := to_local * Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)),
				Vector3(x, ground_height(x, z, prints) - 0.4, z))
		match placed % 3:
			0:  # a broken wall with a leaning end
				var run: float = -5.0
				for i: int in 5:
					var w: float = _rng.randf_range(1.6, 2.6)
					var h: float = _rng.randf_range(1.5, 7.5)
					_block(stone if i % 2 == 0 else sheet, _local(at, run + w * 0.5, h * 0.5, 0.0), Vector3(w, h, 0.8),
							Vector2(_rng.randf_range(0.4, 1.0), 1.0))
					run += w
			1:  # a power pole with crossbars, leaning
				var lean := at * Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.2, 0.2)), Vector3.ZERO)
				var tall: float = _rng.randf_range(9.0, 15.0)
				_block(&"metal", _local(lean, 0.0, tall * 0.5, 0.0), Vector3(0.45, tall, 0.45))
				_block(&"metal", _local(lean, 0.0, tall - 0.5, 0.0), Vector3(3.6, 0.28, 0.28))
				_block(&"metal", _local(lean, 0.0, tall - 1.8, 0.0), Vector3(2.4, 0.24, 0.24))
			2:  # a tank on four legs
				var legs: float = _rng.randf_range(5.0, 9.0)
				for sx: float in [-1.4, 1.4]:
					for sz: float in [-1.4, 1.4]:
						_block(&"metal", _local(at, sx, legs * 0.5, sz), Vector3(0.3, legs, 0.3))
				_block(sheet, _local(at, 0.0, legs + 1.6, 0.0), Vector3(4.2, 3.2, 4.2), Vector2(0.92, 0.92))
				_block(&"metal", _local(at, 0.0, legs + 3.5, 0.0), Vector3(4.4, 0.6, 4.4), Vector2(0.2, 0.2))
		placed += 1


## Wrecks, masts and containers out on the sand: [glb, prop script, local x, z, yaw, scale, sink].
func _wrecks(prints: Array) -> void:
	var spots: Array = []
	match layout:
		&"cistern":
			spots = [
				[WRECK_HAULER, CisternProp, -34.0, -4.0, 1.1, 1.8, 0.6], [MAST, CrusherProp, -28.0, -30.0, 0.3, 2.2, 0.5],
				[WRECK_PICKUP, CisternProp, 31.0, 10.0, -0.8, 1.8, 0.4], [MILL_TOWER, BasinProp, 33.0, -20.0, 0.0, 1.2, 0.5],
				[CONTAINER_RUST, CrusherProp, -27.0, 24.0, 0.7, 1.6, 1.0], [SCRAP_A, CrusherProp, 27.0, 29.0, 2.0, 2.0, 0.4],
			]
		&"basin":
			spots = [
				[WRECK_HAULER, CisternProp, 34.0, 8.0, 2.3, 1.9, 0.6], [MILL_TOWER, BasinProp, -30.0, -12.0, 0.6, 1.3, 0.5],
				[MAST, CrusherProp, -28.0, 26.0, 0.0, 2.0, 0.5], [CONTAINER_TEAL, CrusherProp, -34.0, 6.0, 1.2, 1.7, 1.2],
				[WRECK_PICKUP, CisternProp, 30.0, 30.0, 0.4, 1.8, 0.3], [SCRAP_A, CrusherProp, 4.0, 34.0, 1.0, 2.4, 0.5],
			]
		&"pit":
			spots = [
				[WRECK_HAULER, CisternProp, -32.0, -12.0, 0.8, 2.0, 0.6], [MAST, CrusherProp, 28.0, -26.0, 0.2, 2.6, 0.5],
				[CONTAINER_RUST, CrusherProp, 29.0, 6.0, 1.9, 2.0, 1.2], [CONTAINER_TEAL, CrusherProp, 30.0, 14.0, 0.3, 2.0, 1.6],
				[MILL_TOWER, BasinProp, -30.0, 24.0, 0.0, 1.4, 0.5], [WRECK_PICKUP, CisternProp, 8.0, -36.0, -0.4, 2.0, 0.4],
			]
		&"gap":
			spots = [
				[MAST, CrusherProp, -30.0, -84.0, 0.2, 3.0, 0.5], [WRECK_PICKUP, CisternProp, 32.0, -100.0, 0.5, 2.6, 0.5],
				[WRECK_HAULER, CisternProp, -30.0, -128.0, 1.4, 2.2, 0.8], [WRECK_HAULER, CisternProp, 30.0, -146.0, -0.3, 2.6, 0.5],
			]
	var piece: Node3D = get_parent() as Node3D
	for s: Array in spots:
		var world: Vector3 = piece.global_transform * Vector3(s[2], 0.0, s[3])
		if _inside(world.x, world.z, prints) >= 0:
			continue
		world.y = ground_height(world.x, world.z, prints) - float(s[6])
		var prop := Node3D.new()
		prop.set_script(s[1])
		prop.set("glb_path", s[0])
		prop.name = "Wreck%d" % get_child_count()
		add_child(prop)
		# far off and small on screen: no ink copy of the model
		for hull: Node in prop.find_children(InkHullUtil.HULL_NAME, "", true, false):
			hull.free()
		var basis := piece.global_transform.basis * Basis(Vector3.UP, s[4]) * Basis(Vector3.BACK, 0.07)
		prop.global_transform = Transform3D(basis.scaled_local(Vector3.ONE * float(s[5])), world)
