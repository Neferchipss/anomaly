extends MeshInstance3D
## The grapple rope's looks (#731): shoot-out, latch ring burst, tension and retract.
## Visual only: the grapple ability feeds it the hand, the point and the pull progress and never waits for it.

enum Mode { IDLE, OUT, RETRACT }

const ROPE_COLOR := Color(0.6157, 1.0, 0.2902, 1.0) # #9dff4a (art bible)
const INK_COLOR := Color(0.0784, 0.0627, 0.0706, 1.0) # #141012 (art bible)
const ROPE_RADIUS_M := 0.022
const OUTLINE_GROW := 0.014
const MIN_LENGTH_M := 0.05
const EPSILON := 0.0001

const BURST_NAME := "GrappleLatchBurst"
## The ring's final radius grows with its distance, so it reads at 5 m and at 20 m.
const BURST_RADIUS_PER_M := 0.09
const BURST_MIN_RADIUS_M := 0.5
const BURST_MAX_RADIUS_M := 2.0
## Radius the ring snaps out from, and its band width, as shares of the final radius.
const BURST_START_SHARE := 0.3
const BURST_WIDTH_SHARE := 0.14
const BURST_SPARKS := 6
## The ring sits this far toward the hand so the hook's own model does not swallow it.
const BURST_TOWARD_HAND_M := 0.3

var _mode: Mode = Mode.IDLE
var _hand: Vector3 = Vector3.ZERO
var _end: Vector3 = Vector3.ZERO
var _progress: float = 0.0
## Seconds since the shot (OUT) or since the release (RETRACT).
var _elapsed: float = 0.0
## Share of the way from hand to point that the rope's free end has reached.
var _extension: float = 0.0
var _retract_from: float = 0.0
var _latched: bool = false
var _bursts: Array[Dictionary] = []
var _ring_material: StandardMaterial3D = null


func _init() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = ROPE_RADIUS_M
	cyl.bottom_radius = ROPE_RADIUS_M
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	cyl.material = _comic_material(1.6)
	mesh = cyl
	top_level = true
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	step(delta)


## Starts a fresh shoot-out from `hand` toward `end`, also in the middle of a retract.
func shoot(hand: Vector3, end: Vector3) -> void:
	_mode = Mode.OUT
	_hand = hand
	_end = end
	_progress = 0.0
	_elapsed = 0.0
	_extension = 0.0
	_latched = false
	visible = false


## Per-frame positions; `progress` is the pull's share done (0..1). The point is kept after a release.
func feed(hand: Vector3, end: Vector3, progress: float) -> void:
	_hand = hand
	if _mode == Mode.OUT:
		_end = end
		_progress = clampf(progress, 0.0, 1.0)


## The pull is over: the free end comes back to the hand from wherever it is.
func release() -> void:
	if _mode != Mode.OUT:
		return
	_mode = Mode.RETRACT
	_retract_from = _extension
	_elapsed = 0.0


## A straight rope with no animation (the failed-press flick, #726).
func draw_straight(from: Vector3, to: Vector3) -> void:
	_mode = Mode.IDLE
	_place(from, to, 1.0)


## Gone at once, bursts too (death, respawn).
func clear() -> void:
	_mode = Mode.IDLE
	visible = false
	for burst: Dictionary in _bursts:
		(burst["node"] as Node).queue_free()
	_bursts.clear()


## Advances the rope and its bursts by `delta` seconds and redraws.
func step(delta: float) -> void:
	_step_bursts(delta)
	if _mode == Mode.IDLE:
		return
	_elapsed += delta
	if _mode == Mode.OUT:
		_extension = _share(_elapsed, Tune.data.grapple_rope_shoot_s)
		var thin: float = Tune.data.grapple_rope_thin_pct * 0.01 * sin(PI * _progress)
		_place(_hand, _hand.lerp(_end, _extension), 1.0 - thin)
		if not _latched and _extension >= 1.0:
			_latched = true
			_spawn_burst()
		return
	var done: float = _share(_elapsed, Tune.data.grapple_rope_retract_s)
	_extension = _retract_from * (1.0 - done)
	if done >= 1.0:
		_mode = Mode.IDLE
		visible = false
		return
	_place(_hand, _hand.lerp(_end, _extension), 1.0)


func _share(elapsed: float, duration: float) -> float:
	if duration <= EPSILON or elapsed >= duration - EPSILON:
		return 1.0
	return clampf(elapsed / duration, 0.0, 1.0)


func _place(from: Vector3, to: Vector3, width: float) -> void:
	var span: Vector3 = to - from
	var length: float = span.length()
	if length < MIN_LENGTH_M:
		visible = false
		return
	var up: Vector3 = span / length
	var right: Vector3 = _side_of(up)
	var forward: Vector3 = right.cross(up).normalized()
	global_transform = Transform3D(
			Basis(right * width, up * length, forward * width), (from + to) * 0.5)
	visible = true


func _side_of(axis: Vector3) -> Vector3:
	var ref: Vector3 = Vector3.RIGHT if absf(axis.dot(Vector3.UP)) > 0.98 else Vector3.UP
	return axis.cross(ref).normalized()


func _comic_material(glow: float) -> StandardMaterial3D:
	var outline := StandardMaterial3D.new()
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.albedo_color = INK_COLOR
	outline.grow = true
	outline.grow_amount = OUTLINE_GROW

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = ROPE_COLOR
	mat.emission_enabled = true
	mat.emission = ROPE_COLOR
	mat.emission_energy_multiplier = glow
	mat.next_pass = outline
	return mat


## An acid-green ring with spark ticks at the point, facing back along the rope.
func _spawn_burst() -> void:
	if Tune.data.grapple_rope_latch_s <= EPSILON:
		return
	if _ring_material == null:
		_ring_material = _comic_material(2.4)

	var burst := Node3D.new()
	burst.name = BURST_NAME
	burst.top_level = true

	var torus := TorusMesh.new()
	torus.inner_radius = 1.0 - BURST_WIDTH_SHARE
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 6
	_add_part(burst, torus, Transform3D.IDENTITY)

	var tick := BoxMesh.new()
	tick.size = Vector3(0.1, 0.06, 0.45)
	for i: int in BURST_SPARKS:
		# a torus lies in its local XZ plane; the ticks radiate in that plane, outside the ring
		var turn := Basis(Vector3.UP, TAU * (float(i) + 0.5) / BURST_SPARKS)
		_add_part(burst, tick, Transform3D(turn, turn * Vector3(0.0, 0.0, 1.35)))

	add_child(burst)
	var toward_hand: Vector3 = (_hand - _end).normalized()
	var side: Vector3 = _side_of(toward_hand)
	var facing := Basis(side, toward_hand, side.cross(toward_hand).normalized())
	burst.global_transform = Transform3D(facing, _end + toward_hand * BURST_TOWARD_HAND_M)
	var radius: float = clampf(
			_hand.distance_to(_end) * BURST_RADIUS_PER_M, BURST_MIN_RADIUS_M, BURST_MAX_RADIUS_M)
	_bursts.append({"node": burst, "age": 0.0, "basis": facing, "radius": radius})
	_size_burst(_bursts.back())


func _add_part(burst: Node3D, part_mesh: PrimitiveMesh, at: Transform3D) -> void:
	part_mesh.material = _ring_material
	var part := MeshInstance3D.new()
	part.mesh = part_mesh
	part.transform = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.add_child(part)


func _step_bursts(delta: float) -> void:
	for i: int in range(_bursts.size() - 1, -1, -1):
		var burst: Dictionary = _bursts[i]
		burst["age"] = float(burst["age"]) + delta
		if float(burst["age"]) >= Tune.data.grapple_rope_latch_s - EPSILON:
			(burst["node"] as Node).queue_free()
			_bursts.remove_at(i)
		else:
			_size_burst(burst)


## Snaps out fast and eases into its full size.
func _size_burst(burst: Dictionary) -> void:
	var t: float = _share(float(burst["age"]), Tune.data.grapple_rope_latch_s)
	var grown: float = lerpf(BURST_START_SHARE, 1.0, 1.0 - (1.0 - t) * (1.0 - t))
	var radius: float = float(burst["radius"]) * grown
	var node: Node3D = burst["node"]
	node.global_basis = (burst["basis"] as Basis).scaled_local(Vector3.ONE * radius)
