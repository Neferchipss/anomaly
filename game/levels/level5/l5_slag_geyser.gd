class_name SlagGeyser
extends Node3D
## One slag geyser in the boss hall's floor ring (D-004 Phase 2, task #563).
## Cycle: idle, then `tell_s` (1.5 s) of orange glow in the floor cracks, then `active_s` of a slag
## column that burns anything standing in it, then idle again. Origin = the crack on the floor.
## Time runs only through `step(delta)`, so tests drive it by hand; the stage calls it every frame.

enum State { IDLE, TELL, ACTIVE }

## Emitted once each time the geyser changes into its tell (the crack starts), at its floor point.
signal geyser_started(at: Vector3)

## Seconds of orange crack glow before the column (DESIGN: 1.5 s).
@export_range(0.2, 5.0, 0.1) var tell_s: float = 1.5
## Seconds the column stands.
@export_range(0.2, 5.0, 0.1) var active_s: float = 1.2
## Seconds of rest between one column and the next tell.
@export_range(0.0, 20.0, 0.1) var rest_s: float = 3.3
## Where in the cycle this geyser starts, so the ring never fires all at once.
@export_range(0.0, 20.0, 0.1) var start_offset_s: float = 0.0
@export_range(0.3, 4.0, 0.1) var column_radius_m: float = 1.4
@export_range(1.0, 20.0, 0.5) var column_height_m: float = 9.0
## Damage per second to a player standing in the column.
@export_range(0.0, 200.0, 1.0) var column_dps: float = 45.0

var _running: bool = false
var _clock_s: float = 0.0
var _state: State = State.IDLE
var _suppressed: bool = false

var _crack: MeshInstance3D
var _column: MeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	_build_visuals()
	_apply_visuals()


## Builds the floor crack, the column and the glow in code, one set of materials per geyser, so
## the scene stays small and each geyser glows on its own clock.
func _build_visuals() -> void:
	var crack_mat := StandardMaterial3D.new()
	# Unshaded like the floor veins: emission on top of albedo washes out towards amber.
	crack_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crack_mat.albedo_color = Color(0.82, 0.33, 0.17)
	var disc := CylinderMesh.new()
	disc.top_radius = column_radius_m
	disc.bottom_radius = column_radius_m
	disc.height = 0.04
	disc.rings = 1
	_crack = MeshInstance3D.new()
	_crack.name = &"Crack"
	_crack.mesh = disc
	_crack.material_override = crack_mat
	_crack.position = Vector3(0.0, 0.08, 0.0)
	add_child(_crack)
	var col_mat := StandardMaterial3D.new()
	col_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	col_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	col_mat.albedo_color = Color(0.82, 0.33, 0.17, 0.78)
	var pillar := CylinderMesh.new()
	pillar.top_radius = column_radius_m * 0.8
	pillar.bottom_radius = column_radius_m
	pillar.height = column_height_m
	pillar.rings = 1
	_column = MeshInstance3D.new()
	_column.name = &"Column"
	_column.mesh = pillar
	_column.material_override = col_mat
	_column.position = Vector3(0.0, column_height_m * 0.5, 0.0)
	add_child(_column)


## Starts cycling from `start_offset_s`. Idempotent.
func start() -> void:
	if _running:
		return
	_running = true
	_suppressed = false
	_clock_s = start_offset_s
	_refresh_state()


## Stops cycling and goes quiet.
func stop() -> void:
	_running = false
	_clock_s = 0.0
	_state = State.IDLE
	_apply_visuals()


## While suppressed (a broken valve cleared this sector) the geyser is idle and its clock stands still.
func set_suppressed(on: bool) -> void:
	if on == _suppressed:
		return
	_suppressed = on
	if on:
		_state = State.IDLE
	else:
		_refresh_state()
	_apply_visuals()


func is_suppressed() -> bool:
	return _suppressed


func is_running() -> bool:
	return _running


func state() -> State:
	return _state


func is_telling() -> bool:
	return _state == State.TELL


func is_active() -> bool:
	return _state == State.ACTIVE


func cycle_s() -> float:
	return rest_s + tell_s + active_s


## 0..1 progress through the tell (for the crack glow).
func tell_progress() -> float:
	if _state != State.TELL:
		return 0.0
	return clampf((fmod(_clock_s, cycle_s()) - rest_s) / tell_s, 0.0, 1.0)


## True when world position `p` stands in the live column.
func column_contains(p: Vector3) -> bool:
	if _state != State.ACTIVE:
		return false
	var d := Vector2(p.x - global_position.x, p.z - global_position.z)
	var rel_y: float = p.y - global_position.y
	return d.length() <= column_radius_m and rel_y >= -0.1 and rel_y <= column_height_m


## Advances the cycle by `delta` seconds and burns `target` (anything with `apply_damage`) if it
## stands in the column.
func step(delta: float, target: Node3D = null) -> void:
	if not _running or _suppressed:
		return
	_clock_s += delta
	_refresh_state()
	_apply_visuals()
	if _state == State.ACTIVE and target != null and is_instance_valid(target) \
			and target.has_method(&"apply_damage") and column_contains(target.global_position):
		target.call(&"apply_damage", column_dps * delta, self)


func _refresh_state() -> void:
	var prev: State = _state
	var t: float = fmod(_clock_s, cycle_s())
	if t < rest_s:
		_state = State.IDLE
	elif t < rest_s + tell_s:
		_state = State.TELL
	else:
		_state = State.ACTIVE
	if _state == State.TELL and prev != State.TELL:
		geyser_started.emit(global_position)


func _apply_visuals() -> void:
	var glow: float = 0.0
	match _state:
		State.TELL:
			glow = 0.25 + 0.75 * tell_progress()
		State.ACTIVE:
			glow = 1.0
	if _crack != null:
		_crack.visible = _running and _state != State.IDLE
		var mat := _crack.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color(0.82, 0.33, 0.17).darkened(0.55 * (1.0 - glow))
	if _column != null:
		_column.visible = _state == State.ACTIVE
	# The glow lamp exists only while the geyser tells or erupts: eight idle lamps are 8 of the level's light budget.
	if _running and _state != State.IDLE:
		if _light == null:
			_light = OmniLight3D.new()
			_light.name = &"Glow"
			_light.light_color = Color(0.85, 0.36, 0.2)
			_light.omni_range = 7.0
			_light.position = Vector3(0.0, 1.2, 0.0)
			add_child(_light)
		_light.light_energy = 0.6 + 3.0 * glow
	elif _light != null:
		_light.queue_free()
		_light = null
