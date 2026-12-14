extends Node3D
## The world moves (#2079): one per level. It owns the level's one wind, builds the sand, cloth, steam and the
## rest into the pieces named in `_place_*` (so a streamed-off piece takes its effects with it) and feeds every
## material the same time, wind and beat. No physics, no shadows, a couple of hundred triangles per effect.

const Wind := preload("res://vfx/ambient/ambient_wind.gd")
const Beat := preload("res://vfx/ambient/ambient_beat.gd")
const LightningScript := preload("res://vfx/ambient/ambient_lightning.gd")
const BirdsScript := preload("res://vfx/ambient/ambient_birds.gd")
const CeilingDustScript := preload("res://vfx/ambient/ambient_ceiling_dust.gd")

const DRIFT := preload("res://vfx/ambient/drift.gdshader")
const PARTICLES := preload("res://vfx/ambient/particles.gdshader")
const SWAY := preload("res://vfx/ambient/sway.gdshader")
const SWELL := preload("res://vfx/ambient/swell.gdshader")
const BIRDS := preload("res://vfx/ambient/birds.gdshader")
const DEVIL := preload("res://vfx/ambient/devil.gdshader")
const LIGHTNING := preload("res://vfx/ambient/lightning.gdshader")

const SAND := Color("efd9b2")
const CANVAS := Color("8d8268")
const RUST := Color("7a3b32")
const TEAL := Color("3f5a5c")
const PAPER := Color("cfc6ae")
const SCRAP := Color("54423c")
const IRON := Color("2a2224")
const SPARK := Color("fff0d0")
const STEAM := Color(0.81, 0.78, 0.73, 0.5)
const OIL := Color("17100f")
const CEILING := Color(0.66, 0.58, 0.49, 0.8)

## Which level's table to build: &"l1".."l5" or &"boss".
@export var level_key: StringName = &"l1"

var wind: Wind = Wind.new()
var time_s: float = 0.0
## Integral of the wind, so a gust speeds things up without making them jump.
var travel: float = 0.0

var _effects: Dictionary = {}  # kind -> Array[Node3D]
var _materials: Array[ShaderMaterial] = []
var _snaps: Array = []  # [node, from (local), direction (local), stand-off]
var _rotor_owner: Node = null
var _rotor_speed: float = 0.38
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = hash(level_key)
	# after the level's own `_ready` has stripped and placed its pieces
	_build.call_deferred()


func _process(delta: float) -> void:
	step(delta)


## Advances the wind and hands it to everything that moves.
func step(delta: float) -> void:
	time_s += delta
	var blow: float = wind.value_at(time_s)
	var gust: float = wind.gust_at(time_s)
	travel += blow * delta
	for m: ShaderMaterial in _materials:
		m.set_shader_parameter(&"time_s", time_s)
		m.set_shader_parameter(&"wind_travel", travel)
		m.set_shader_parameter(&"gust", gust)
	for kind: StringName in [&"birds", &"ceiling_dust"]:
		for n: Node in get_effects(kind):
			n.call(&"set_time", time_s)
	if _rotor_owner != null and is_instance_valid(_rotor_owner):
		_rotor_owner.set(&"rotor_angular_speed_rad", _rotor_speed * (0.2 + 0.8 * blow))


func get_effects(kind: StringName) -> Array:
	return _effects.get(kind, [])


func get_all_effects() -> Array:
	var out: Array = []
	for kind: StringName in _effects:
		if kind != &"windmill":
			out.append_array(_effects[kind])
	return out


func _build() -> void:
	match level_key:
		&"l1":
			wind = Wind.new(Vector2(1.0, -0.35), 1.0, 1.4, 8.0)
			_place_l1()
		&"l2":
			wind = Wind.new(Vector2(-1.0, -0.2), 0.9, 1.1, 6.5)
			_place_l2()
		&"l3":
			wind = Wind.new(Vector2(0.8, 0.6), 1.5, 1.2, 5.0)
			_place_l3()
		&"l4":
			wind = Wind.new(Vector2(1.0, 0.0), 0.5, 0.6, 9.0)
			_deadpump_hall(_piece("C4BArmoryGallery"), Vector3(0.0, 0.0, -20.0), Vector2(8.0, 14.0), 8.0, false)
		&"l5":
			wind = Wind.new(Vector2(1.0, 0.0), 0.4, 0.5, 9.0)
			_deadpump_hall(_piece("A1Foundry"), Vector3.ZERO, Vector2(19.0, 16.0), 14.6, true)
		&"boss":
			wind = Wind.new(Vector2(1.0, 0.0), 0.4, 0.5, 9.0)
			_place_boss()
	step(0.0)
	_snap_when_physics_is_ready()


func _piece(piece_name: String) -> Node3D:
	var n: Node3D = get_parent().get_node_or_null(piece_name) as Node3D
	if n == null:
		push_warning("AmbientLife: no piece %s" % piece_name)
		return self
	return n


# --- what stands where (piece-local metres) ------------------------------------------------------

func _place_l1() -> void:
	var start: Node3D = _piece("Onboarding")
	_sand(start, Vector3(-6.0, 0.05, -44.0), Vector3(12.0, 0.45, 46.0), 46)
	for spot: Array in [[Vector3(0.0, 3.4, -14.0), Vector3.LEFT], [Vector3(0.0, 3.0, -26.0), Vector3.RIGHT]]:
		_snap(_cloth(&"cloth", start, spot[0], Vector2(0.9, 1.6), RUST), spot[0], spot[1])
	var cistern: Node3D = _piece("A1DryCistern")
	_sand(cistern, Vector3(-11.0, 0.05, -9.0), Vector3(22.0, 0.45, 18.0), 38)
	_cloth(&"cloth", cistern, Vector3(-13.3, 2.15, -11.0), Vector2(0.7, 1.2), CANVAS, PI / 2.0)
	_cloth(&"cloth", cistern, Vector3(13.3, 2.15, -8.6), Vector2(0.7, 1.0), RUST, PI / 2.0)
	var basin: Node3D = _piece("A2WindmillBasin")
	_sand(basin, Vector3(-13.0, 0.08, -15.0), Vector3(26.0, 0.6, 30.0), 56)
	_cloth(&"cloth", basin, Vector3(-1.3, 7.4, 2.2), Vector2(1.0, 2.2), RUST)
	_cloth(&"cloth", basin, Vector3(0.9, 5.6, 2.2), Vector2(0.8, 1.6), CANVAS)
	_chain(&"cable_end", basin, Vector3(1.2, 9.4, 2.2), 4.6, 0.18, 0.0)
	_chain(&"cable_end", basin, Vector3(-1.6, 8.8, 2.2), 3.4, 0.18, 0.0)
	if basin != self:
		_rotor_owner = basin
		_rotor_speed = 0.38
		_keep(&"windmill", basin)
	var gap: Node3D = _piece("RiggersGap")
	_sand(gap, Vector3(-9.0, 0.05, -112.0), Vector3(18.0, 0.45, 48.0), 40)
	var pit: Node3D = _piece("CrusherPit")
	_sand(pit, Vector3(-14.0, 0.05, -12.0), Vector3(28.0, 0.45, 24.0), 34)
	_dust_devil(self, Vector3(-62.0, -10.0, -330.0))


func _place_l2() -> void:
	var derrick: Node3D = _piece("A2HangingDerrick")
	_scraps(&"scraps", derrick, Vector3(-16.0, 0.12, -13.0), Vector3(32.0, 0.1, 26.0), 26, SCRAP, 0.42)
	_falling(&"sparks", derrick, [Vector3(-9.6, 10.6, -5.6), Vector3(9.6, 10.6, -5.6), Vector3(0.0, 10.6, 11.2)],
			48, 0.14, SPARK, {"life_s": 1.1, "cycle_s": 2.3, "rise_m": -6.5, "spread_m": 0.5})
	for spot: Vector3 in [Vector3(-7.4, 10.0, -4.3), Vector3(5.9, 10.0, -3.4), Vector3(0.0, 10.0, 8.8),
			Vector3(-3.2, 10.0, -1.9)]:
		_chain(&"chains", derrick, spot, 4.4, 0.24, 14.0)
	_birds(derrick, [Vector3(-7.4, 11.0, -4.3), Vector3(-4.0, 10.9, -2.4), Vector3(4.8, 10.9, -2.8),
			Vector3(7.5, 11.0, -4.4), Vector3(0.0, 10.9, 5.5), Vector3(0.0, 11.0, 8.8)], Vector3(0.0, 20.0, -6.0), 26)
	var bazaar: Node3D = _piece("A1SlantedBazaar")
	_scraps(&"scraps", bazaar, Vector3(-11.0, 0.12, -24.0), Vector3(22.0, 0.1, 46.0), 30, SCRAP, 0.34)
	var cloth_colors: Array[Color] = [RUST, CANVAS, TEAL, PAPER]
	for line: Array in [[Vector3(0.0, 5.85, -9.8), 3.0], [Vector3(0.0, 7.1, 13.2), 3.0],
			[Vector3(-9.0, 5.95, 1.2), 1.2], [Vector3(9.0, 5.8, -1.8), 1.2]]:
		for i: int in 3:
			_cloth(&"laundry", bazaar, (line[0] as Vector3) + Vector3((i - 1) * float(line[1]), 0.0, 0.1),
					Vector2(0.9, 1.1 + 0.25 * i), cloth_colors[(i + _effects.get(&"laundry", []).size()) % 4])
	var plaza: Node3D = _piece("A2OverpassPlaza")
	_scraps(&"scraps", plaza, Vector3(-16.0, 0.12, -16.0), Vector3(32.0, 0.1, 32.0), 28, SCRAP, 0.34)


func _place_l3() -> void:
	var rampart: Node3D = _piece("A1CheckpointRampart")
	_scraps(&"paper", rampart, Vector3(-12.0, 0.1, -14.0), Vector3(24.0, 0.3, 28.0), 30, PAPER, 0.46)
	for spot: Array in [[Vector3(0.0, 4.2, -6.0), Vector3.LEFT, RUST], [Vector3(0.0, 4.2, 6.0), Vector3.RIGHT, TEAL],
			[Vector3(-7.0, 4.4, 0.0), Vector3.FORWARD, CANVAS], [Vector3(7.0, 4.4, 0.0), Vector3.FORWARD, RUST]]:
		_snap(_awning(rampart, spot[0], spot[1], spot[2]), spot[0], spot[1])
	_line(rampart, Vector3(0.0, 5.4, -9.0), 11.0)
	var yard: Node3D = _piece("A2KillingYard")
	_scraps(&"paper", yard, Vector3(-18.0, 0.1, -20.0), Vector3(36.0, 0.3, 40.0), 34, PAPER, 0.46)
	for spot: Array in [[Vector3(0.0, 4.6, -4.0), Vector3.LEFT, CANVAS], [Vector3(0.0, 4.6, 8.0), Vector3.LEFT, RUST],
			[Vector3(-12.0, 4.6, 0.0), Vector3.FORWARD, TEAL]]:
		_snap(_awning(yard, spot[0], spot[1], spot[2]), spot[0], spot[1])
	_line(yard, Vector3(0.0, 5.6, -13.0), 12.0)
	var wreck: Node3D = get_parent().get_node_or_null("WreckBackdrop") as Node3D
	var behind: Vector3 = wreck.position if wreck != null else Vector3(0.0, 4.0, -702.0)
	_bolt(self, behind + Vector3(45.0, 120.0, -140.0), Vector2(300.0, 260.0))
	_deadpump_hall(_piece("A1Foundry"), Vector3.ZERO, Vector2(19.0, 16.0), 14.6, true)


func _place_boss() -> void:
	var hall: Node3D = _piece("BossHall")
	var steam: Array[Vector3] = []
	var drips: Array[Vector3] = []
	for i: int in 8:
		var a: float = TAU * (i + 0.5) / 8.0
		var out := Vector3(cos(a), 0.0, sin(a))
		var spot: Vector3 = out * 27.0 + Vector3.UP * (4.6 if i % 2 == 0 else 9.0)
		steam.append(spot)
		_pipe(hall, spot, out)
		if i % 2 == 0:
			drips.append(out.rotated(Vector3.UP, 0.5) * 23.0 + Vector3.UP * 18.0)
	_steam(hall, steam, 120)
	_drips(hall, drips, 16.0, 20)
	for i: int in 6:
		var a: float = TAU * (i + 0.25) / 6.0
		var out := Vector3(cos(a), 0.0, sin(a))
		_cable(hall, out * 27.0 + Vector3.UP * 13.0, out * 9.0 + Vector3.UP * 20.0, 3.0, 0.22)
	_ceiling_dust(hall, 21.0)


## Steam, drips, pump cables and ceiling dust for an enclosed hall of half-size `half` around `center`.
func _deadpump_hall(piece: Node3D, center: Vector3, half: Vector2, height: float, walls: bool) -> void:
	var steam: Array[Vector3] = []
	for spot: Array in [[-1.0, -0.45], [1.0, -0.45], [-1.0, 0.5], [1.0, 0.5]]:
		var out := Vector3(spot[0], 0.0, 0.0)
		var at: Vector3 = center + Vector3(spot[0] * half.x, height * 0.42, spot[1] * half.y)
		steam.append(at)
		var pipe: Node3D = _pipe(piece, at, out)
		if walls:
			var from := Vector3(center.x, at.y, at.z)
			_snap(pipe, from, out, 0.5, steam.size() - 1)
	_steam(piece, steam, 72 if height > 10.0 else 40)
	var drips: Array[Vector3] = []
	for spot: Vector2 in [Vector2(-0.8, -0.7), Vector2(0.8, -0.2), Vector2(-0.75, 0.35), Vector2(0.75, 0.8)]:
		drips.append(center + Vector3(spot.x * half.x, height - 0.4, spot.y * half.y))
	_drips(piece, drips, height - 0.6, 14)
	for z: float in [-0.55, 0.15, 0.75]:
		var a: Vector3 = center + Vector3(-half.x, height - 0.9, z * half.y)
		var b: Vector3 = center + Vector3(half.x, height - 1.4, (z - 0.2) * half.y)
		_cable(piece, a, b, height * 0.12, 0.13)
	_ceiling_dust(piece, center.y + height)


# --- builders ------------------------------------------------------------------------------------

func _keep(kind: StringName, node: Node) -> void:
	if not _effects.has(kind):
		_effects[kind] = []
	_effects[kind].append(node)


func _material(shader: Shader, tint: Color, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter(&"tint", tint)
	m.set_shader_parameter(&"wind_dir", wind.direction)
	for key: String in params:
		m.set_shader_parameter(StringName(key), params[key])
	_materials.append(m)
	return m


func _add(kind: StringName, parent: Node3D, node: GeometryInstance3D, at: Vector3 = Vector3.ZERO) -> GeometryInstance3D:
	node.name = "Ambient_%s_%d" % [kind, _effects.get(kind, []).size()]
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	_keep(kind, node)
	return node


func _multimesh(node: MultiMeshInstance3D, mesh: Mesh, count: int, bounds: AABB) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for i: int in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	node.multimesh = mm
	node.custom_aabb = bounds
	return node


func _quad(size: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	return q


func _sand(parent: Node3D, box_min: Vector3, box_size: Vector3, count: int) -> void:
	var node := MultiMeshInstance3D.new()
	_multimesh(node, _quad(Vector2(3.4, 0.26)), count, AABB(box_min, box_size).grow(2.0))
	node.material_override = _material(DRIFT, Color(SAND, 0.9),
			{"box_min": box_min, "box_size": box_size, "speed": 3.2, "streak": 1.0})
	_add(&"sand", parent, node)


func _scraps(kind: StringName, parent: Node3D, box_min: Vector3, box_size: Vector3, count: int, color: Color,
		size: float) -> void:
	var node := MultiMeshInstance3D.new()
	_multimesh(node, _quad(Vector2(size, size * 0.75)), count, AABB(box_min, box_size).grow(2.0))
	node.material_override = _material(DRIFT, color,
			{"box_min": box_min, "box_size": box_size, "speed": 1.3, "hop": 0.45, "tumble": 1.0})
	_add(kind, parent, node)


func _particles(node: MultiMeshInstance3D, spots: Array, count: int, size: float, color: Color,
		params: Dictionary) -> MultiMeshInstance3D:
	var emitters := PackedVector3Array()
	var bounds := AABB(spots[0], Vector3.ZERO)
	for s: Vector3 in spots:
		emitters.append(s)
		bounds = bounds.expand(s)
		bounds = bounds.expand(s + Vector3.UP * float(params.get("rise_m", 0.0)))
	while emitters.size() < 8:
		emitters.append(spots[0])
	_multimesh(node, _quad(Vector2(size, size)), count, bounds.grow(3.0))
	var all: Dictionary = {"emitters": emitters, "emitter_count": spots.size()}
	all.merge(params)
	node.material_override = _material(PARTICLES, color, all)
	return node


func _falling(kind: StringName, parent: Node3D, spots: Array, count: int, size: float, color: Color,
		params: Dictionary) -> void:
	_add(kind, parent, _particles(MultiMeshInstance3D.new(), spots, count, size, color, params))


func _steam(parent: Node3D, spots: Array, count: int) -> void:
	_falling(&"steam", parent, spots, count, 0.55, STEAM, {"life_s": 1.5, "rise_m": 2.6, "curve": 0.6,
			"spread_m": 0.3, "grow": 2.2, "beat_period": Beat.PERIOD_S, "beat_second": Beat.SECOND_S})


func _drips(parent: Node3D, spots: Array, drop_m: float, count: int) -> void:
	_falling(&"drips", parent, spots, count, 0.11, OIL,
			{"life_s": 1.3, "cycle_s": 2.4, "rise_m": -drop_m, "spread_m": 0.03})


func _ceiling_dust(parent: Node3D, ceiling_m: float) -> void:
	var node: MultiMeshInstance3D = CeilingDustScript.new()
	node.set(&"ceiling_m", ceiling_m)
	_particles(node, [Vector3(0.0, ceiling_m, 0.0)], 80, 0.2, CEILING, {"only_burst": 1.0, "life_s": 1.8,
			"cycle_s": 0.9, "rise_m": -8.0, "curve": 1.4, "spread_m": 0.7, "grow": 1.0})
	node.custom_aabb = AABB(Vector3(-50.0, ceiling_m - 12.0, -50.0), Vector3(100.0, 13.0, 100.0))
	_add(&"ceiling_dust", parent, node)


## A sheet pinned along its top edge at `at`, hanging down.
func _strip(size: Vector2, rows: int, out: Vector3, down: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in rows + 1:
		var v: float = float(r) / rows
		for c: int in 2:
			st.set_uv(Vector2(c, v))
			st.add_vertex(out * (c - 0.5) * size.x + down * v * size.y)
	for r: int in rows:
		var i: int = r * 2
		for k: int in [i, i + 1, i + 2, i + 2, i + 1, i + 3]:
			st.add_index(k)
	return st.commit()


func _cloth(kind: StringName, parent: Node3D, at: Vector3, size: Vector2, color: Color, yaw: float = 0.0) -> Node3D:
	var node := MeshInstance3D.new()
	node.mesh = _strip(size, 4, Vector3.RIGHT, Vector3.DOWN)
	node.material_override = _material(SWAY, color, {"amount_m": size.y * 0.3, "lift_m": size.y * 0.1})
	node.rotation.y = yaw
	node.extra_cull_margin = 1.0
	return _add(kind, parent, node, at)


## A flapping awning that sticks out of the wall found at `toward`.
func _awning(parent: Node3D, at: Vector3, toward: Vector3, color: Color) -> Node3D:
	var node := MeshInstance3D.new()
	var out: Vector3 = -toward
	node.mesh = _strip(Vector2(3.2, 1.7), 4, Vector3(-out.z, 0.0, out.x), (out + Vector3.DOWN * 0.45).normalized())
	node.material_override = _material(SWAY, color, {"amount_m": 0.08, "lift_m": 0.32, "flutter": 4.0})
	node.extra_cull_margin = 1.0
	return _add(&"awnings", parent, node, at)


## A thin washing line along x with three things on it.
func _line(parent: Node3D, at: Vector3, width: float) -> void:
	var rope := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, 0.04, 0.04)
	rope.mesh = box
	rope.material_override = _material(SWAY, IRON, {"amount_m": 0.0})
	_add(&"laundry", parent, rope, at)
	var colors: Array[Color] = [PAPER, RUST, TEAL]
	for i: int in 3:
		_cloth(&"laundry", parent, at + Vector3((i - 1) * width * 0.28, 0.0, 0.0), Vector2(1.1, 1.3 + 0.2 * i),
				colors[i])


func _chain(kind: StringName, parent: Node3D, at: Vector3, length: float, width: float, links: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _strip(Vector2(width, length), 6, Vector3.RIGHT, Vector3.DOWN)
	node.material_override = _material(SWAY, IRON, {"amount_m": length * 0.14, "flutter": 1.1, "links": links})
	node.extra_cull_margin = 1.5
	_add(kind, parent, node, at)


func _pipe(parent: Node3D, mouth: Vector3, out: Vector3) -> Node3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.22
	mesh.bottom_radius = 0.22
	mesh.height = 1.2
	mesh.radial_segments = 6
	mesh.rings = 0
	node.mesh = mesh
	node.material_override = _material(SWELL, IRON, {"swell_m": 0.0})
	node.basis = Basis(Quaternion(Vector3.UP, out.normalized()))
	return _add(&"pipes", parent, node, mouth + out.normalized() * 0.45)


## A sagging cable from `a` to `b` whose skin swells with the pump.
func _cable(parent: Node3D, a: Vector3, b: Vector3, sag: float, radius: float) -> void:
	const SEGMENTS := 8
	const SIDES := 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side: Vector3 = (b - a).cross(Vector3.UP).normalized()
	for s: int in SEGMENTS + 1:
		var u: float = float(s) / SEGMENTS
		var p: Vector3 = a.lerp(b, u) + Vector3.DOWN * sag * 4.0 * u * (1.0 - u)
		var up: Vector3 = side.cross((b - a).normalized()).normalized()
		for k: int in SIDES + 1:
			var angle: float = TAU * k / SIDES
			var n: Vector3 = side * cos(angle) + up * sin(angle)
			st.set_uv(Vector2(u, float(k) / SIDES))
			st.set_normal(n)
			st.add_vertex(p + n * radius)
	for s: int in SEGMENTS:
		for k: int in SIDES:
			var i: int = s * (SIDES + 1) + k
			var j: int = i + SIDES + 1
			for v: int in [i, j, i + 1, i + 1, j, j + 1]:
				st.add_index(v)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = _material(SWELL, IRON, {"swell_m": radius * 0.55, "beat_period": Beat.PERIOD_S,
			"beat_second": Beat.SECOND_S})
	_add(&"cables", parent, node)


func _birds(parent: Node3D, perches: Array, center: Vector3, count: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3(0.0, 0.0, -0.22), Vector3(-0.55, 0.05, 0.14), Vector3(0.0, 0.0, 0.16),
			Vector3(0.0, 0.0, -0.22), Vector3(0.0, 0.0, 0.16), Vector3(0.55, 0.05, 0.14)]:
		st.add_vertex(v)
	var spots := PackedVector3Array()
	for p: Vector3 in perches:
		spots.append(p)
	while spots.size() < 8:
		spots.append(perches[0])
	var node: MultiMeshInstance3D = BirdsScript.new()
	_multimesh(node, st.commit(), count, AABB(center, Vector3.ZERO).grow(30.0))
	node.material_override = _material(BIRDS, Color("1a1113"),
			{"perches": spots, "perch_count": perches.size(), "orbit_center": center})
	_add(&"birds", parent, node)


func _dust_devil(parent: Node3D, base: Vector3) -> void:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 7.0
	mesh.bottom_radius = 1.6
	mesh.height = 44.0
	mesh.radial_segments = 10
	mesh.rings = 6
	mesh.cap_top = false
	mesh.cap_bottom = false
	node.mesh = mesh
	node.material_override = _material(DEVIL, Color(SAND.darkened(0.35), 0.9))
	node.extra_cull_margin = 12.0
	_add(&"dust_devil", parent, node, base + Vector3.UP * 22.0)


func _bolt(parent: Node3D, at: Vector3, size: Vector2) -> void:
	var node: MeshInstance3D = LightningScript.new()
	node.mesh = _quad(size)
	node.material_override = _material(LIGHTNING, Color("dfe4f2"))
	_add(&"lightning", parent, node, at)


# --- walls ---------------------------------------------------------------------------------------

## Once the level's collision exists, `node` moves to the wall found from `from` along `toward`.
func _snap(node: Node3D, from: Vector3, toward: Vector3, off: float = 0.12, steam_index: int = -1) -> void:
	_snaps.append([node, from, toward, off, steam_index])


## Waits `ticks` physics frames by signal, not by `await`: a level freed meanwhile then drops the call quietly.
func _snap_when_physics_is_ready(ticks: int = 3) -> void:
	if _snaps.is_empty():
		return
	if ticks > 0:
		get_tree().physics_frame.connect(_snap_when_physics_is_ready.bind(ticks - 1), CONNECT_ONE_SHOT)
		return
	for s: Array in _snaps:
		var node: Node3D = s[0]
		if not is_instance_valid(node) or not node.is_inside_tree():
			continue
		var parent := node.get_parent() as Node3D
		var from: Vector3 = parent.global_transform * (s[1] as Vector3)
		var toward: Vector3 = (parent.global_transform.basis * (s[2] as Vector3)).normalized()
		var query := PhysicsRayQueryParameters3D.create(from, from + toward * 40.0, 1)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			continue
		var at: Vector3 = parent.global_transform.affine_inverse() * ((hit["position"] as Vector3) - toward * float(s[3]))
		node.position = at
		if int(s[4]) >= 0:
			_move_emitter(parent, int(s[4]), at - (s[2] as Vector3).normalized() * 0.6)
	_snaps.clear()


## A pipe found its wall: the steam leaves from its mouth.
func _move_emitter(piece: Node3D, index: int, mouth: Vector3) -> void:
	for n: Node in get_effects(&"steam"):
		if n.get_parent() == piece:
			var mat := (n as MultiMeshInstance3D).material_override as ShaderMaterial
			var emitters: PackedVector3Array = mat.get_shader_parameter(&"emitters")
			emitters[index] = mouth
			mat.set_shader_parameter(&"emitters", emitters)
