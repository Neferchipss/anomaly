class_name PumpCable
extends MeshInstance3D
## One stretch of the pump's black cable (#2138), laid along `points` (floor spots in this node's space, listed
## from the player's end to the wreck's end). Half buried, ribbed, clamped; one mesh, one material shared by
## every cable, no collision, never above 0.3 m on flat floor. All cables beat together on one clock, taken
## from the wreck's `beat` signal when the level has one (#2065) and own otherwise; near a cable (12 m) the
## beat is heard as a low thump, except during a fight.

const SHADER: Shader = preload("res://art/props/pump_cable/pump_cable.gdshader")
const Thump := preload("res://audio/sfx/pump_cable_thump.gd")

const GROUP := &"pump_cable"
const BEAT_PERIOD_S := 2.4
const RADIUS_M := 0.34
## The centre line lies this far under the floor: half buried.
const SINK_M := 0.1
## A clamp every this far, this wide, this much fatter than the rubber.
const CLAMP_EVERY_M := 4.2
const CLAMP_WIDTH_M := 0.22
const CLAMP_SCALE := 1.09
const RING_STEP_M := 0.7
const SIDES := 8
## The ends go into the ground over the last stretch, so a cable never stops in a cut face.
const DIVE_M := 0.7
const HEAR_M := 12.0
const THUMP_DB := -14.0

## Floor spots along the run, player end first.
@export var points := PackedVector3Array()
## Metres of route from this stretch's far end to the wreck end of the level: keeps the swell continuous.
@export var tail_m: float = 0.0
## Whether each end goes into the ground: off where the next stretch carries on.
@export var dive_start: bool = true
@export var dive_end: bool = true

static var _material: ShaderMaterial = null
static var _clock: float = 0.0
static var _clock_frame: int = -1
static var _fighting: bool = false
static var _thump: AudioStreamPlayer3D = null


static func shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter(&"beat_period_s", BEAT_PERIOD_S)
	return _material


## Seconds since the last beat: the clock every cable swells on (the wreck may drive it with `sync_beat`).
static func beat_time() -> float:
	return _clock


static func sync_beat() -> void:
	_clock = 0.0


static func is_fighting() -> bool:
	return _fighting


func _ready() -> void:
	add_to_group(GROUP)
	_fighting = false
	mesh = build_mesh(points, tail_m, dive_start, dive_end)
	material_override = shared_material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Events.arena_started.connect(_on_fight_started)
	Events.boss_started.connect(_on_boss_started)
	Events.arena_cleared.connect(_on_fight_over)
	Events.player_respawned.connect(_on_respawned)
	Events.boss_defeated.connect(_on_respawned)
	_follow_wreck.call_deferred()


func _on_fight_started(_arena_id: StringName) -> void:
	_fighting = true


func _on_boss_started(_weakpoints: Array[int]) -> void:
	_fighting = true


func _on_fight_over(_arena_id: StringName) -> void:
	_fighting = false


func _on_respawned() -> void:
	_fighting = false


## The wreck's heart leads: each of its beats restarts the cables' clock.
func _follow_wreck() -> void:
	if owner == null:
		return
	var level: Node = owner if owner.owner == null else owner.owner
	for node: Node in level.find_children("Wreck*", "Node3D", true, false):
		if node.has_signal(&"beat") and not node.is_connected(&"beat", PumpCable.sync_beat):
			node.connect(&"beat", PumpCable.sync_beat)


func _process(delta: float) -> void:
	# Once per frame, whichever cable gets there first.
	var frame: int = Engine.get_process_frames()
	if frame == _clock_frame:
		return
	_clock_frame = frame
	advance(delta)


## Moves the shared clock on; on each beat the nearest cable within earshot thumps.
func advance(delta: float) -> void:
	_clock += delta
	if _clock >= BEAT_PERIOD_S:
		_clock = fposmod(_clock, BEAT_PERIOD_S)
		thump()
	shared_material().set_shader_parameter(&"beat_time", _clock)


## Plays the beat at the cable spot nearest the camera. Returns false (silent) in a fight or out of earshot.
func thump() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or _fighting:
		return false
	var ear: Vector3 = camera.global_position
	var best := Vector3.ZERO
	var best_m: float = HEAR_M
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var cable := node as PumpCable
		if cable == null or not cable.is_visible_in_tree():
			continue
		var spot: Vector3 = cable.nearest_point(ear)
		if spot.distance_to(ear) <= best_m:
			best_m = spot.distance_to(ear)
			best = spot
	if best_m >= HEAR_M:
		return false
	if not is_instance_valid(_thump) or not _thump.is_inside_tree():
		_thump = AudioStreamPlayer3D.new()
		_thump.name = "CableThump"
		_thump.stream = Thump.stream()
		_thump.volume_db = THUMP_DB
		_thump.unit_size = 5.0
		_thump.max_distance = HEAR_M + 2.0
		if AudioServer.get_bus_index(&"SFX") >= 0:
			_thump.bus = &"SFX"
		add_child(_thump)
	_thump.global_position = best
	_thump.play()
	return true


## The closest point (world) on this stretch's line to `from`.
func nearest_point(from: Vector3) -> Vector3:
	var best := Vector3.INF
	var here: Vector3 = to_local(from)
	for i: int in points.size() - 1:
		var spot: Vector3 = Geometry3D.get_closest_point_to_segment(here, points[i], points[i + 1])
		if best == Vector3.INF or spot.distance_squared_to(here) < best.distance_squared_to(here):
			best = spot
	return to_global(best) if best != Vector3.INF else global_position


## The centre line: the floor spots cut into `RING_STEP_M` pieces, sunk, with both ends diving under.
static func centre_line(spots: PackedVector3Array, dive_in: bool = true,
		dive_out: bool = true) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in spots.size() - 1:
		var steps: int = maxi(1, ceili(spots[i].distance_to(spots[i + 1]) / RING_STEP_M))
		for s: int in steps:
			out.append(spots[i].lerp(spots[i + 1], float(s) / steps))
	if spots.size() > 1:
		out.append(spots[spots.size() - 1])
	var along := 0.0
	var from_start := PackedFloat32Array()
	for i: int in out.size():
		if i > 0:
			along += out[i].distance_to(out[i - 1])
		from_start.append(along)
	for i: int in out.size():
		var to_end: float = minf(from_start[i] if dive_in else INF, along - from_start[i] if dive_out else INF)
		out[i].y -= SINK_M + (RADIUS_M * 1.4) * clampf(1.0 - to_end / DIVE_M, 0.0, 1.0)
	return out


static func build_mesh(spots: PackedVector3Array, tail: float, dive_in: bool = true,
		dive_out: bool = true) -> ArrayMesh:
	var line: PackedVector3Array = centre_line(spots, dive_in, dive_out)
	var result := ArrayMesh.new()
	if line.size() < 2:
		return result
	var length := 0.0
	for i: int in line.size() - 1:
		length += line[i].distance_to(line[i + 1])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	# Rubber: one ring per centre point.
	var rubber: Array = []
	var along := 0.0
	for i: int in line.size():
		if i > 0:
			along += line[i].distance_to(line[i - 1])
		var dir: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		rubber.append([line[i], dir, RADIUS_M, along])
	_add_tube(rubber, tail + length, 0.0, verts, normals, colors, uvs, indices)
	# Clamps: short fatter sleeves.
	var next: float = CLAMP_EVERY_M * 0.5
	along = 0.0
	for i: int in line.size() - 1:
		var seg: float = line[i].distance_to(line[i + 1])
		while next < along + seg and next < length - DIVE_M:
			var dir: Vector3 = (line[i + 1] - line[i]).normalized()
			var mid: Vector3 = line[i] + dir * (next - along)
			var r: float = RADIUS_M * CLAMP_SCALE
			var half: Vector3 = dir * CLAMP_WIDTH_M * 0.5
			_add_tube([[mid - half, dir, RADIUS_M * 0.9, next - 0.12], [mid - half, dir, r, next - 0.11],
					[mid + half, dir, r, next + 0.11], [mid + half, dir, RADIUS_M * 0.9, next + 0.12]],
					tail + length, 1.0, verts, normals, colors, uvs, indices)
			next += CLAMP_EVERY_M
		along += seg
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


## `rings`: [centre, direction, radius, metres along]. UV.x counts down to the wreck end.
static func _add_tube(rings: Array, end_m: float, steel: float, verts: PackedVector3Array,
		normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		indices: PackedInt32Array) -> void:
	var base: int = verts.size()
	for ring: Array in rings:
		var dir: Vector3 = ring[1]
		var side: Vector3 = dir.cross(Vector3.UP)
		side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
		var up: Vector3 = side.cross(dir).normalized()
		for k: int in SIDES:
			var angle: float = TAU * k / SIDES
			var normal: Vector3 = up * cos(angle) + side * sin(angle)
			verts.append((ring[0] as Vector3) + normal * float(ring[2]))
			normals.append(normal)
			colors.append(Color(steel, 0.0, 0.0))
			uvs.append(Vector2(end_m - float(ring[3]), float(k) / SIDES))
	for i: int in rings.size() - 1:
		for k: int in SIDES:
			var a: int = base + i * SIDES + k
			var b: int = base + i * SIDES + (k + 1) % SIDES
			var c: int = a + SIDES
			var d: int = b + SIDES
			indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
