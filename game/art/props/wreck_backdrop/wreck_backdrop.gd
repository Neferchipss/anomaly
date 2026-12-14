@tool
extends Node3D
## Horizon wreck: a fallen machine whose dead pump still beats (#2065). `scale_factor` is the share of the sky
## above the horizon its BODY fills (L1 0.35, L2 0.50, L3 0.65) when seen level from `view_distance_m`; the torn
## arm and the loose parts lie on the ground beside it.
## The spine and head pulse amber in one double beat every BEAT_PERIOD_S; `beat` fires on the first thud and
## `set_alive(false)` puts it out (the ending, the opening's dark shots).

## The first thud of each double beat.
signal beat

## Height of the body above the ground in model units (the arm and cables are lower).
const MODEL_HEIGHT_M := 100.0
const BEAT_PERIOD_S := 2.4
## The second thud follows this long after the first.
const BEAT_SECOND_S := 0.34
## Glow between beats.
const BEAT_DIM := 0.13
const AMBER := Color("ffb21f")
const SHADER: Shader = preload("res://art/props/wreck_backdrop/wreck_backdrop.gdshader")
const CORE_SHADER: Shader = preload("res://art/props/wreck_backdrop/wreck_core.gdshader")
const HALO_SHADER: Shader = preload("res://art/props/wreck_backdrop/wreck_halo.gdshader")
const HORIZON_SHADER: Shader = preload("res://art/props/wreck_backdrop/wreck_horizon.gdshader")
## The body's and the fallen arm's footprint across, the height the feet and ankles end at, the model's nearest
## point to the viewer (without the cables) and the middle of the glowing spine, all in model units.
const FOOTPRINT := Vector2(-69.0, 115.0)
const FEET_TOP := 18.0
const MODEL_FRONT := 64.0
const CORE_AT := Vector3(5.2, 63.8, 2.2)
const HALO_SIZE := 50.0
const RIDGE_COLUMNS := 180
const RIDGE_BOTTOM_M := -600.0
const RIDGE_MIN_RADIUS_M := 50.0
## The black cables running over the ridge towards the viewer.
const CABLES := 5
const CABLE_SEGMENTS := 20
const CABLE_WIDTH := 5.0
const CABLE_END_Y := -40.0
const CABLE_COLOR := Color("0b080a")
## Model material name -> [lit, shadow] colours.
const COLOURS := {
	"wreck_hull": [Color("472221"), Color("2b1617")],
	"wreck_ink": [Color("1a1113"), Color("1a1113")],
	"wreck_core": [AMBER, AMBER],
	"wreck_ember": [Color("d96743"), Color("d96743")],
	"wreck_cable": [CABLE_COLOR, CABLE_COLOR],
}

@export_range(0.05, 1.0, 0.01) var scale_factor: float = 0.35:
	set(value):
		scale_factor = value
		_apply_scale()
## Horizontal distance from the viewer the level places the wreck at.
@export var view_distance_m: float = 300.0:
	set(value):
		view_distance_m = value
		_apply_scale()
## Vertical camera FOV the sky share is measured with (the player's).
@export var view_fov_deg: float = 68.0:
	set(value):
		view_fov_deg = value
		_apply_scale()
## Hides the wreck's base behind a distant ridge, so it stands on the horizon instead of floating (#1950).
@export var ridge: bool = false
@export var ridge_color: Color = Color("a3664f")
## The ridge fades to this towards eye level.
@export var haze_color: Color = Color("c29475")
## The sky's colour, catching one edge of the hull.
@export var sky_edge_color: Color = Color("d96743")

var _alive: bool = true
var _time: float = 0.0
var _core_materials: Array[ShaderMaterial] = []
var _halo_material: ShaderMaterial = null
## The far ridge's height as built.
var _crest: float = 0.0
## The near dune's crest at each column, where the landmarks stand.
var _dune_crest := PackedFloat32Array()


func _ready() -> void:
	_apply_scale()
	_core_materials.clear()
	_apply_materials(self)
	_build_halo()
	_show_glow(pulse_at(_time))
	if ridge:
		_build_ridge()
		place_ridge(global_position + Vector3.BACK * view_distance_m)


func _process(delta: float) -> void:
	advance(delta)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if ridge and camera != null:
		place_ridge(camera.global_position)


## Moves the heartbeat on by `delta` seconds.
func advance(delta: float) -> void:
	if not _alive:
		return
	var before: float = _time
	_time += delta
	if floorf(_time / BEAT_PERIOD_S) > floorf(before / BEAT_PERIOD_S):
		beat.emit()
	_show_glow(pulse_at(_time))


## Alive the pump beats; dead the spine and head go dark. Coming alive starts with a beat.
func set_alive(alive: bool) -> void:
	if alive == _alive:
		return
	_alive = alive
	_time = 0.0
	_show_glow(pulse_at(0.0) if alive else 0.0)
	if alive:
		beat.emit()


func is_alive() -> bool:
	return _alive


## Glow (BEAT_DIM between beats, 1 on the first thud) `time_s` after a beat.
func pulse_at(time_s: float) -> float:
	var t: float = fposmod(time_s, BEAT_PERIOD_S)
	var thud: float = exp(-t * 5.5)
	if t >= BEAT_SECOND_S:
		thud = maxf(thud, 0.8 * exp(-(t - BEAT_SECOND_S) * 4.5))
	return BEAT_DIM + (1.0 - BEAT_DIM) * thud


func _show_glow(level: float) -> void:
	for material: ShaderMaterial in _core_materials:
		material.set_shader_parameter("glow", level)
	if _halo_material != null:
		# No halo round a core that a cinematic has darkened.
		var lit: float = 1.0
		if not _core_materials.is_empty():
			var colour: Color = _core_materials[0].get_shader_parameter("lit_color")
			lit = clampf((colour.r - 0.3) / 0.7, 0.0, 1.0)
		_halo_material.set_shader_parameter("glow", level * lit)


## Keeps the ridge ring centred on the viewer, turned to the wreck and just in front of it, so it has no end
## at any yaw.
func place_ridge(viewer: Vector3) -> void:
	var toward := Vector2(global_position.x - viewer.x, global_position.z - viewer.z)
	var yaw := Basis(Vector3.UP, atan2(-toward.x, -toward.y))
	# Closer in, a ridge of fixed height would climb over the body: keep the crest on the line of sight to the feet.
	var near: float = clampf(toward.length() - (MODEL_FRONT + 4.0) * scale.x, RIDGE_MIN_RADIUS_M, view_distance_m)
	var feet: float = global_position.y + FEET_TOP * scale.x
	var sight: float = viewer.y + (feet - viewer.y) * near / maxf(toward.length(), near)
	var rise: float = clampf((sight + 8.0) / _crest, 0.3, 1.0) if _crest > 0.0 else 1.0
	for layer: Array in [["Ridge", 0.0], ["Dune", 6.0], ["Landmarks", 6.5], ["Cables", 0.0]]:
		var node: Node3D = get_node_or_null(NodePath(layer[0])) as Node3D
		if node == null:
			continue
		var front_m: float = (MODEL_FRONT + 4.0 + layer[1]) * scale.x
		var radius: float = clampf(toward.length() - front_m, RIDGE_MIN_RADIUS_M, view_distance_m - front_m)
		node.global_transform = Transform3D(yaw * Basis.from_scale(Vector3(radius, rise, radius)),
				Vector3(viewer.x, 0.0, viewer.z))


func height_m() -> float:
	return scale_factor * view_distance_m * tan(deg_to_rad(view_fov_deg) * 0.5)


func _apply_scale() -> void:
	scale = Vector3.ONE * (height_m() / MODEL_HEIGHT_M)


func _apply_materials(node: Node) -> void:
	var mesh_node := node as MeshInstance3D
	if mesh_node != null and mesh_node.mesh != null:
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i: int in mesh_node.mesh.get_surface_count():
			var source: Material = mesh_node.mesh.surface_get_material(i)
			var key: String = source.resource_name if source != null else "wreck_hull"
			var colours: Array = COLOURS.get(key, COLOURS["wreck_hull"])
			var material := ShaderMaterial.new()
			if key == "wreck_core":
				material.shader = CORE_SHADER
				# The same two parameters as the hull, so whoever darkens the wreck darkens its glow with them.
				material.set_shader_parameter("lit_color", colours[0])
				material.set_shader_parameter("shadow_color", colours[1])
				_core_materials.append(material)
			else:
				material.shader = SHADER
				material.set_shader_parameter("lit_color", colours[0])
				material.set_shader_parameter("shadow_color", colours[1])
				material.set_shader_parameter("edge_color", sky_edge_color)
				material.set_shader_parameter("edge_strength", 0.55 if key == "wreck_hull" else 0.0)
				# The ridge draws its own cables: the model's, and their end cuffs, would hang in the air before it.
				if ridge:
					material.set_shader_parameter("clip_front", -100000.0 if key == "wreck_cable" else 50.0)
			mesh_node.set_surface_override_material(i, material)
	for child: Node in node.get_children():
		_apply_materials(child)


## A soft amber glow round the spine, so the beat reads from the far end of a level.
func _build_halo() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * HALO_SIZE
	_halo_material = ShaderMaterial.new()
	_halo_material.shader = HALO_SHADER
	_halo_material.set_shader_parameter("amber", AMBER)
	var node := MeshInstance3D.new()
	node.name = "Halo"
	node.mesh = quad
	node.material_override = _halo_material
	node.position = CORE_AT
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Two rings all the way round the viewer: a far one whose crest covers the base, a lower, darker one in front,
## and the cables that come over the crest towards the viewer.
## Vertices are (unit direction x, world height, unit direction z) with -Z towards the wreck; heights are fixed
## at build time, so the levels may only move the wreck sideways afterwards.
func _build_ridge() -> void:
	var base_y: float = global_position.y
	var front: float = MODEL_FRONT + 4.0
	# The ridge stands nearer than the wreck, so it looks taller: pull the crest towards eye level to match.
	var nearer: float = (view_distance_m - front * scale.x) / view_distance_m
	var crest: float = 6.0 + (base_y + FEET_TOP * scale.x - 6.0) * nearer
	_crest = crest
	_add_layer("Ridge", crest, 0.0, ridge_color)
	_add_layer("Dune", maxf(8.0, crest * 0.55), 2.1, ridge_color.darkened(0.18))
	_add_landmarks()
	_add_cables(crest, view_distance_m - front * scale.x)


func _add_layer(layer_name: String, plateau_y: float, phase: float, color: Color) -> void:
	var left: float = FOOTPRINT.x * scale.x - 30.0
	var right: float = FOOTPRINT.y * scale.x + 30.0
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	# UV.y is the height below the crest, which the dune drawing follows.
	var uvs := PackedVector2Array()
	for i: int in RIDGE_COLUMNS + 1:
		var angle: float = TAU * float(i) / RIDGE_COLUMNS - PI
		# Metres along the ring outside the wreck's footprint: the massif under it falls away to broken ground.
		var x: float = angle * view_distance_m
		var out: float = maxf(maxf(left - x, x - right), 0.0)
		var away: float = smoothstep(0.0, 350.0, out)
		# Whole numbers of waves per turn, so the ring closes on itself.
		var peaks: float = absf(sin(angle * 8.0 + phase)) * 0.6 + absf(sin(angle * 19.0 + phase * 2.3)) * 0.4
		var side_y: float = 6.0 + maxf(plateau_y - 6.0, 0.0) * 0.55 * peaks
		# Under the wreck the peaks only add height, so the base is never uncovered.
		var crest_y: float = lerpf(plateau_y + 6.0 * peaks, side_y, away)
		var direction := Vector3(sin(angle), 0.0, -cos(angle))
		vertices.append(direction + Vector3.UP * RIDGE_BOTTOM_M)
		vertices.append(direction + Vector3.UP * crest_y)
		uvs.append(Vector2(0.0, crest_y - RIDGE_BOTTOM_M))
		uvs.append(Vector2.ZERO)
		if layer_name == "Dune":
			_dune_crest.append(crest_y)
		if i < RIDGE_COLUMNS:
			var at: int = i * 2
			indices.append_array(PackedInt32Array([at, at + 1, at + 2, at + 2, at + 1, at + 3]))
	var node := _add_ring_mesh(layer_name, vertices, indices, color, haze_color, maxf(plateau_y * 0.8, 20.0), uvs)
	var material := node.material_override as ShaderMaterial
	material.set_shader_parameter("detail", 1.0)
	material.set_shader_parameter("ring_m", view_distance_m)
	material.set_shader_parameter("seed", phase)


## What is left of people out there, as flat shapes on the near dune's crest: a leaning telegraph line all the
## way round, with pump jacks, dead trees, ruins and cars between the poles. Drawn in metres at `view_distance_m`.
func _add_landmarks() -> void:
	var shapes := PackedVector3Array()
	var indices := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2271
	var ring: float = TAU * view_distance_m
	var count: int = int(ring / 58.0)
	var tops: Array[Vector2] = []
	for i: int in count:
		var x: float = -ring * 0.5 + ring * (i + 0.5) / count + rng.randf_range(-11.0, 11.0)
		var ground: float = _dune_y(x) - 1.5
		var lean: float = rng.randf_range(-0.16, 0.16)
		var top := Vector2(x + lean * 24.0, ground + 24.0 + rng.randf_range(-4.0, 2.0))
		_stroke(shapes, indices, Vector2(x, ground), top, 1.0)
		var across := Vector2(cos(lean), -sin(lean)) * 4.0
		_stroke(shapes, indices, top - across + Vector2(0.0, -2.6), top + across + Vector2(0.0, -2.6), 0.8)
		tops.append(top + Vector2(0.0, -2.4))
		# The wire to the last pole, sagging; some have come down.
		if i > 0 and rng.randf() < 0.62:
			var from: Vector2 = tops[i - 1]
			var last: Vector2 = from
			for k: int in range(1, 9):
				var f: float = k / 8.0
				var next: Vector2 = from.lerp(tops[i], f) + Vector2(0.0, -20.0 * f * (1.0 - f))
				_stroke(shapes, indices, last, next, 0.4)
				last = next
		if rng.randf() < 0.7:
			var spot: float = x + rng.randf_range(16.0, 42.0)
			_landmark(shapes, indices, rng, spot, _dune_y(spot) - 1.2, rng.randf_range(1.5, 2.6))
	var color: Color = ridge_color.darkened(0.62)
	_add_ring_mesh("Landmarks", shapes, indices, color, haze_color.lerp(color, 0.55), 20.0)


func _landmark(shapes: PackedVector3Array, indices: PackedInt32Array, rng: RandomNumberGenerator, x: float, y: float,
		size: float) -> void:
	var at := Vector2(x, y)
	var first: int = shapes.size()
	var side: float = 1.0 if rng.randf() < 0.5 else -1.0
	match rng.randi() % 6:
		0: # a pump jack, stopped
			_stroke(shapes, indices, at + Vector2(-2.4, 0.0), at + Vector2(0.0, 8.0), 0.9)
			_stroke(shapes, indices, at + Vector2(2.4, 0.0), at + Vector2(0.0, 8.0), 0.9)
			_stroke(shapes, indices, at + Vector2(-6.5 * side, 6.0), at + Vector2(6.0 * side, 10.0), 1.0)
			_stroke(shapes, indices, at + Vector2(6.0 * side, 11.6), at + Vector2(7.0 * side, 6.6), 2.0)
			_stroke(shapes, indices, at + Vector2(7.0 * side, 7.0), at + Vector2(7.0 * side, 0.0), 0.3)
		1: # a dead tree
			var fork := at + Vector2(0.8 * side, 5.0)
			_stroke(shapes, indices, at, fork, 1.1)
			for tip: Vector2 in [Vector2(-3.6, 4.6), Vector2(-0.6, 6.2), Vector2(3.4, 3.6), Vector2(5.2, 1.6)]:
				_stroke(shapes, indices, fork, fork + Vector2(tip.x * side, tip.y), 0.5)
		2: # a ruin: two walls and what is left of a roof
			_stroke(shapes, indices, at + Vector2(-5.0, 0.0), at + Vector2(-5.0, 7.0), 2.6)
			_stroke(shapes, indices, at + Vector2(3.0, 0.0), at + Vector2(3.0, 4.6), 3.4)
			_stroke(shapes, indices, at + Vector2(-6.0, 0.8), at + Vector2(5.0, 0.8), 3.0)
			_stroke(shapes, indices, at + Vector2(-5.5 * side, 7.0), at + Vector2(2.6 * side, 4.4), 0.7)
		3: # a car on its wheels
			_stroke(shapes, indices, at + Vector2(-3.8, 1.7), at + Vector2(3.8, 1.7), 1.9)
			_stroke(shapes, indices, at + Vector2(-0.4 * side, 3.2), at + Vector2(-2.6 * side, 3.2), 1.8)
		4: # a water tower
			for leg: float in [-2.2, 0.0, 2.2]:
				_stroke(shapes, indices, at + Vector2(leg * 1.25, 0.0), at + Vector2(leg, 9.0), 0.5)
			_stroke(shapes, indices, at + Vector2(-3.0, 11.2), at + Vector2(3.0, 11.2), 4.6)
		_: # fence posts
			for i: int in 6:
				_stroke(shapes, indices, at + Vector2(i * 2.4 - 6.0, 0.0), at + Vector2(i * 2.4 - 6.0 + rng.randf_range(-0.5, 0.5), 2.8), 0.45)
	# Grown about its foot: heights straight up, widths along the ring.
	for i: int in range(first, shapes.size()):
		var along: float = atan2(shapes[i].x, -shapes[i].z) * view_distance_m
		var angle: float = (x + (along - x) * size) / view_distance_m
		shapes[i] = Vector3(sin(angle), y + (shapes[i].y - y) * size, -cos(angle))


## The near dune's crest `x` metres along the ring.
func _dune_y(x: float) -> float:
	var f: float = fposmod(x / (TAU * view_distance_m) + 0.5, 1.0) * RIDGE_COLUMNS
	var i: int = mini(int(f), RIDGE_COLUMNS - 1)
	return lerpf(_dune_crest[i], _dune_crest[i + 1], f - i)


## A straight bar from `a` to `b` (metres along the ring, height), `wide` across.
func _stroke(shapes: PackedVector3Array, indices: PackedInt32Array, a: Vector2, b: Vector2, wide: float) -> void:
	var out: Vector2 = (b - a).orthogonal().normalized() * wide * 0.5
	var first: int = shapes.size()
	for p: Vector2 in [a - out, a + out, b - out, b + out]:
		var angle: float = p.x / view_distance_m
		shapes.append(Vector3(sin(angle), p.y, -cos(angle)))
	indices.append_array(PackedInt32Array([first, first + 1, first + 2, first + 2, first + 1, first + 3]))


## Flat black ribbons on the near face of the ridge: from the crest under the body, snaking down and fanning out,
## wider as they come nearer, until they leave the picture past the level's edges.
func _add_cables(crest: float, radius_m: float) -> void:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for n: int in CABLES:
		var t: float = float(n) / (CABLES - 1) * 2.0 - 1.0
		var first: int = vertices.size()
		for i: int in CABLE_SEGMENTS + 1:
			var f: float = float(i) / CABLE_SEGMENTS
			var across: float = t * (22.0 + 100.0 * f) + 9.0 * sin(f * 8.0 + n * 2.1) * f
			var angle: float = across * scale.x / radius_m
			var half: float = CABLE_WIDTH * (0.6 + 0.8 * f) * (1.0 if n % 2 == 0 else 0.7) * scale.x * 0.5 / radius_m
			var y: float = lerpf(crest + 4.0 * scale.x, CABLE_END_Y, f)
			# Just inside the ridge's radius, so they lie in front of its face.
			for side: float in [-1.0, 1.0]:
				var at: float = angle + side * half
				vertices.append(Vector3(sin(at) * 0.985, y, -cos(at) * 0.985))
			if i < CABLE_SEGMENTS:
				var v: int = first + i * 2
				indices.append_array(PackedInt32Array([v, v + 1, v + 2, v + 2, v + 1, v + 3]))
	_add_ring_mesh("Cables", vertices, indices, CABLE_COLOR, CABLE_COLOR, 20.0)


func _add_ring_mesh(mesh_name: String, vertices: PackedVector3Array, indices: PackedInt32Array, color: Color,
		haze: Color, haze_top: float, uvs := PackedVector2Array()) -> MeshInstance3D:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	if not uvs.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = HORIZON_SHADER
	material.set_shader_parameter("rock_color", color)
	material.set_shader_parameter("haze_color", haze)
	material.set_shader_parameter("haze_top_m", haze_top)
	var node := MeshInstance3D.new()
	node.name = mesh_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	return node
