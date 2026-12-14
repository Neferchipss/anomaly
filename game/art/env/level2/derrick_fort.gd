extends Node3D
## #2292: the Hanging Derrick's walls drawn as a scrap fort, and the world seen over them.
## The arena's box walls stay as the collision (hidden here), so routes, cover and the navmesh are unchanged.
## Nothing built here has collision the arena can reach: panels sit on or behind the wall faces.
## Everything is deterministic (fixed seed) and merged into one mesh per material.

const PROP := preload("res://art/env/level2/crusher_pit_prop.gd")
const BATCH := preload("res://levels/level2/kit_lite/crusher_pit_batch.gd")
const ART := "res://art/env/level2/"

## Inner face of the side walls (x) and the end walls (z), arena space.
const FACE_X := 19.0
const FACE_Z := 17.0
## The wall tops the arena had: the highest a panel reaches.
const TOP_M := 15.8
## Every stretch is solid to at least this, well above what the player sees past from the floor.
const BASE_M := 5.5
## Panel heights along a wall, walked in order: peaks, shoulders and broken notches.
const HEIGHTS: Array[float] = [13.5, 8.0, 15.5, 10.5, 5.5, 12.0, 14.5, 7.0, 11.5, 15.0, 6.0, 9.5]
const HIDE: Array[String] = [
	"WestWall", "EastWall", "NorthWallWest", "NorthWallEast", "NorthWallHeader",
	"SouthWallWest", "SouthWallEast", "SouthWallHeader",
]
## Outside ground: no dunes inside the arena, nor north of it where the next arena stands.
const DUNE_STEP_M := 4.0
const DUNE_EXTENT_M := 132.0

@export var panel_materials: Array[Material] = []
@export var frame_material: Material
@export var dune_material: Material
@export var cloth_materials: Array[Material] = []

var _tools: Dictionary = {}
var _box := BoxMesh.new()
var _props: Node3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2292
	var walls: Node = get_parent().get_node_or_null(^"Geometry/Walls")
	if walls != null:
		for wall_name: String in HIDE:
			(walls.get_node(wall_name) as Node3D).visible = false
	_props = BATCH.new()
	_props.name = "Props"
	# runs: start corner, direction along the wall, outward normal, length, doorway [along from, along to, height]
	_wall(Vector3(-FACE_X, 0, -FACE_Z), Vector3.BACK, Vector3.LEFT, FACE_Z * 2.0, [], 0)
	_wall(Vector3(FACE_X, 0, -FACE_Z), Vector3.BACK, Vector3.RIGHT, FACE_Z * 2.0, [], 5)
	_wall(Vector3(-FACE_X, 0, -FACE_Z), Vector3.RIGHT, Vector3.FORWARD, FACE_X * 2.0, [FACE_X - 1.7, FACE_X + 1.7, 4.0], 2)
	_wall(Vector3(-FACE_X, 0, FACE_Z), Vector3.RIGHT, Vector3.BACK, FACE_X * 2.0, [FACE_X - 1.7, FACE_X + 1.7, 6.7], 8)
	_dunes()
	_camp()
	_cables()
	for mat: Material in _tools:
		var mesh := MeshInstance3D.new()
		mesh.name = "Fort%d" % get_child_count()
		mesh.mesh = (_tools[mat] as SurfaceTool).commit()
		mesh.material_override = mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
	_tools.clear()
	add_child(_props)


## One wall run: panels of different heights, posts, raking buttresses, leaning sheets, decks and stacks.
func _wall(start: Vector3, along: Vector3, out: Vector3, length: float, door: Array, offset: int) -> void:
	var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	var at := 0.0
	var i: int = offset
	while at < length - 0.01:
		var width: float = _rng.randf_range(3.0, 5.2)
		if length - at - width < 3.0:
			width = length - at
		var height: float = HEIGHTS[i % HEIGHTS.size()]
		var mat: Material = panel_materials[(i * 5 + offset) % panel_materials.size()]
		var mid: Vector3 = start + along * (at + width * 0.5)
		var floor_y := 0.0
		if not door.is_empty() and at < float(door[1]) and at + width > float(door[0]):
			# the piece over a doorway: split around it
			_panel(start, along, out, basis, at, float(door[0]), 0.0, height, mat)
			_panel(start, along, out, basis, float(door[1]), at + width, 0.0, height, mat)
			_panel(start, along, out, basis, maxf(at, float(door[0])), minf(at + width, float(door[1])),
					float(door[2]), maxf(height, float(door[2]) + 2.0), mat)
			floor_y = float(door[2])
		else:
			_panel(start, along, out, basis, at, at + width, 0.0, height, mat)
		# ribs of the corrugated sheet, and a welded seam band
		var rib := 0.45
		while rib < width - 0.3 and floor_y == 0.0:
			_add(mat, start + along * (at + rib) - out * 0.02 + Vector3.UP * height * 0.5, Vector3(0.14, height, 0.12), basis)
			rib += 0.9
		var seam_y: float = height * _rng.randf_range(0.55, 0.75)
		if floor_y > 0.0:
			seam_y = maxf(seam_y, floor_y + 0.8)
		_add(frame_material, mid + out * 0.02 + Vector3.UP * seam_y,
				Vector3(width, 0.22, 0.2), basis * Basis(Vector3.BACK, _rng.randf_range(-0.07, 0.07)))
		# the alcove and the exit corridor stand behind the end walls: nothing deep there
		var deep_ok: bool = out.z == 0.0 or absf(mid.x) - width * 0.5 > 6.0
		# jagged teeth along the broken top
		for tooth: int in 3:
			var th: float = _rng.randf_range(0.2, 1.3) if height < TOP_M - 1.3 else 0.3
			_add(mat, start + along * (at + width * (0.17 + 0.33 * tooth)) + out * 0.25 + Vector3.UP * (height + th * 0.3),
					Vector3(width * 0.2, th, 0.3), basis * Basis(Vector3.BACK, _rng.randf_range(-0.4, 0.4)))
		# post at the joint, and every other joint a raking buttress
		var post_at: Vector3 = start + along * at
		if floor_y == 0.0:
			_beam(post_at - out * 0.05, post_at - out * 0.05 + Vector3.UP * (height + _rng.randf_range(0.4, 1.6)), 0.32)
			if i % 2 == 0:
				_beam(post_at - out * 0.2, post_at + out * 0.05 + Vector3.UP * minf(height - 1.0, 8.0), 0.26)
				if deep_ok:
					_beam(post_at + out * 3.2, post_at + out * 0.3 + Vector3.UP * (height - 0.6), 0.4)
		# a sheet bolted on askew, above head height
		if i % 3 == 1 and height > 8.0:
			var sheet: Material = panel_materials[(i + 2) % panel_materials.size()]
			_add(sheet, mid - out * 0.12 + Vector3.UP * (height - 2.2), Vector3(width * 0.75, 3.2, 0.12),
					basis * Basis(Vector3.BACK, _rng.randf_range(-0.22, 0.22)))
		# a sheet on top, leaning out
		if i % 4 == 2 and height < TOP_M - 2.0:
			var lean := Basis(along, -0.35 if along.cross(out).y > 0.0 else 0.35)
			_add(panel_materials[(i + 3) % panel_materials.size()], mid + out * 0.8 + Vector3.UP * (height + 0.9),
					Vector3(width * 0.6, 2.2, 0.14), lean * basis)
		# a look-out deck with a rail, high on the wall
		if i % 4 == 0 and floor_y == 0.0:
			var deck_y: float = minf(height - 0.4, 10.5)
			_add(frame_material, mid - out * 0.4 + Vector3.UP * deck_y, Vector3(width * 0.9, 0.18, 0.9), basis)
			_add(frame_material, mid - out * 0.82 + Vector3.UP * (deck_y + 1.0), Vector3(width * 0.9, 0.09, 0.09), basis)
			for post: int in 4:
				var p: Vector3 = start + along * (at + width * (0.08 + 0.28 * post)) - out * 0.82
				_beam(p + Vector3.UP * deck_y, p + Vector3.UP * (deck_y + 1.0), 0.09)
			_beam(mid - out * 0.75 + Vector3.UP * deck_y, mid + Vector3.UP * (deck_y - 1.4), 0.16)
		# containers stacked behind the sheet, and a crest on some tops
		if i % 3 == 0 and deep_ok:
			var colours: Array[String] = ["rust", "teal", "ochre"]
			var stack: int = maxi(1, int(height / 2.677))
			for level: int in stack:
				var shift: float = _rng.randf_range(-0.5, 0.5)
				_prop("cp_container_%s" % colours[(i + level) % 3],
						Transform3D(basis, mid + along * shift + out * 3.6 + Vector3.UP * level * 2.677))
		elif i % 3 == 2 and height <= TOP_M - 2.9:
			_prop("dd_wall_crest", Transform3D(basis.scaled_local(Vector3(width / 8.4, 1.0, 1.0)),
					mid + out * 0.3 + Vector3.UP * height))
		at += width
		i += 1


## A flat panel between two distances along the run, its front on the wall face.
func _panel(start: Vector3, along: Vector3, out: Vector3, basis: Basis, from: float, to: float,
		bottom: float, top: float, mat: Material) -> void:
	if to - from < 0.05 or top - bottom < 0.05:
		return
	var at: Vector3 = start + along * ((from + to) * 0.5) + out * 0.3 + Vector3.UP * ((bottom + top) * 0.5)
	_add(mat, at, Vector3(to - from, top - bottom, 0.5), basis)


func _add(mat: Material, at: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	if not _tools.has(mat):
		_tools[mat] = SurfaceTool.new()
	(_tools[mat] as SurfaceTool).append_from(_box, 0, Transform3D(basis * Basis.from_scale(size), at))


func _beam(from: Vector3, to: Vector3, thick: float, mat: Material = null) -> void:
	var span: Vector3 = to - from
	var side: Vector3 = span.cross(Vector3.RIGHT if absf(span.normalized().x) < 0.9 else Vector3.BACK).normalized()
	var basis := Basis(side, span.normalized(), side.cross(span.normalized()))
	_add(frame_material if mat == null else mat, from + span * 0.5, Vector3(thick, span.length(), thick), basis)


func _prop(glb: String, at: Transform3D) -> void:
	var prop: Node3D = PROP.new()
	prop.set("glb_path", ART + glb + ".glb")
	prop.set("ink_hull", true)
	prop.transform = at
	_props.add_child(prop)


## True where the outside ground may stand.
func _outside(x: float, z: float) -> bool:
	if absf(x) < 26.0 and z < -18.0:
		return false
	return absf(x) > FACE_X + 2.0 or z > 27.0 or z < -FACE_Z - 2.0


func _dune_height(x: float, z: float) -> float:
	var far: float = clampf((maxf(absf(x) - 22.0, absf(z) - 26.0)) / 30.0, 0.0, 1.0)
	return -0.4 + far * (3.2 + 3.0 * sin(x * 0.071 + z * 0.043) + 1.8 * sin(z * 0.113 - x * 0.059))


func _dunes() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x: float = -DUNE_EXTENT_M
	while x < DUNE_EXTENT_M:
		var z: float = -DUNE_EXTENT_M
		while z < DUNE_EXTENT_M:
			if _outside(x + DUNE_STEP_M * 0.5, z + DUNE_STEP_M * 0.5):
				var quad: Array[Vector3] = []
				for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					var cx: float = x + corner.x * DUNE_STEP_M
					var cz: float = z + corner.y * DUNE_STEP_M
					quad.append(Vector3(cx, _dune_height(cx, cz), cz))
				for v: int in [0, 1, 2, 0, 2, 3]:
					st.add_vertex(quad[v])
			z += DUNE_STEP_M
		x += DUNE_STEP_M
	st.generate_normals()
	var ground := MeshInstance3D.new()
	ground.name = "Dunes"
	ground.mesh = st.commit()
	ground.material_override = dune_material
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)


## The rig camp and the wrecks, west, east and south of the walls.
func _camp() -> void:
	# tents: [x, z, yaw]
	var tents: Array = [[-31, -6, 0.3], [-34, 2, -0.2], [-29, 14, 1.2], [30, -10, -0.4], [35, 1, 0.5],
			[29, 12, 1.7], [-12, 37, 1.5], [2, 41, 1.7], [15, 36, 1.4], [-48, 24, 0.8], [47, 30, -0.7]]
	for i: int in tents.size():
		var t: Array = tents[i]
		var base := Vector3(t[0], _dune_height(t[0], t[1]), t[1])
		var yaw := Basis(Vector3.UP, t[2])
		var cloth: Material = cloth_materials[i % cloth_materials.size()]
		for side: float in [-1.0, 1.0]:
			_add(cloth, base + yaw * Vector3(side * 1.3, 1.5, 0), Vector3(3.6, 0.1, 5.0),
					yaw * Basis(Vector3.BACK, -side * 0.85))
		_beam(base + yaw * Vector3(0, 0, 2.6), base + yaw * Vector3(0, 3.6, 2.6), 0.18)
		_prop("cp_scrap_pile_%s" % ("a" if i % 2 == 0 else "b"),
				Transform3D(yaw, base + yaw * Vector3(4.2, 0, 1.0)))
		for barrel: int in 3:
			_add(panel_materials[(i + barrel) % panel_materials.size()],
					base + yaw * Vector3(-3.6, 0.55, barrel * 0.95 - 1.0), Vector3(0.7, 1.1, 0.7), yaw)
	# drill rigs: lattice masts with a jib and a flag, tall enough to show over the broken walls
	var rigs: Array = [[-42, -18, 1.9], [-38, 30, 1.4], [44, -14, 2.1], [34, 34, 1.5], [-6, 55, 1.8]]
	for i: int in rigs.size():
		var r: Array = rigs[i]
		var base := Vector3(r[0], _dune_height(r[0], r[1]) - 2.2 * float(r[2]), r[1])
		var yaw := Basis(Vector3.UP, i * 1.3)
		_prop("dd_mast", Transform3D(yaw.scaled_local(Vector3.ONE * float(r[2])), base))
		var head: Vector3 = base + Vector3.UP * 11.0 * float(r[2])
		_prop("dd_jib", Transform3D(yaw * Basis(Vector3.RIGHT, -0.25), head))
		_prop("dd_tarp_flag", Transform3D(yaw.scaled_local(Vector3.ONE * 1.8), head + Vector3.UP * 2.0))
	# wrecks half sunk in the sand: [glb, x, z, yaw, tilt, scale]
	var wrecks: Array = [["cp_press_head", -55, -8, 0.6, 0.5, 2.2], ["cp_cage_half", -44, 12, 2.0, -0.4, 3.0],
			["cp_container_rust", -30, 38, 0.9, 0.35, 1.3], ["cp_press_head", 52, 14, -0.9, -0.6, 2.6],
			["cp_container_teal", 36, -26, 0.4, -0.3, 1.4], ["cp_cage_half", 22, 48, -0.5, 0.45, 3.4],
			["cp_container_ochre", -52, 44, -1.2, -0.25, 1.6], ["cp_container_rust", 58, -34, 1.6, 0.5, 1.8]]
	for w: Array in wrecks:
		var basis := Basis(Vector3.UP, w[3]) * Basis(Vector3.BACK, w[4])
		_prop(w[0], Transform3D(basis.scaled_local(Vector3.ONE * float(w[5])),
				Vector3(w[1], _dune_height(w[1], w[2]) - 1.0, w[2])))


## Cables sagging out to the fallen machine in the north, and between the rigs and the wall.
func _cables() -> void:
	var runs: Array = [
		[Vector3(-19.4, 14.0, -12), Vector3(-30, 26, -128)], [Vector3(19.4, 15.0, -10), Vector3(26, 30, -132)],
		[Vector3(-42, 18, -18), Vector3(-44, 16, -120)], [Vector3(44, 20, -14), Vector3(46, 22, -124)],
		[Vector3(-42, 19, -18), Vector3(-19.4, 13.0, 4)], [Vector3(44, 21, -14), Vector3(19.4, 12.0, 6)],
		[Vector3(-38, 13, 30), Vector3(-19.4, 11.0, 14)], [Vector3(34, 14, 34), Vector3(19.4, 9.0, 13)],
		[Vector3(-6, 17, 55), Vector3(-9, 14.5, 17.4)],
	]
	for run: Array in runs:
		var from: Vector3 = run[0]
		var to: Vector3 = run[1]
		var last: Vector3 = from
		var thick: float = 0.35 if from.distance_to(to) > 60.0 else 0.14
		for s: int in range(1, 13):
			var t: float = s / 12.0
			var next: Vector3 = from.lerp(to, t) + Vector3.DOWN * 4.0 * t * (1.0 - t) * (from.distance_to(to) * 0.08)
			_beam(last, next, thick)
			last = next
