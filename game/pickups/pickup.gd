class_name Pickup
extends Area3D
## Base class for arena pickups (health, rifle ammo, volley shells, satchel charge).
## Handles gentle bob/spin, polling overlap so a player standing on it collects as soon as
## they have room, and emitting `Events.pickup_collected(pickup_kind, amount)`.

## Seconds the return pop-in takes.
const POP_S: float = 0.25

## Local signal for any scene or test watching a specific pickup instance.
signal collected(amount: float)

## Contract `event-bus` kind: `&"health"`, `&"ammo_rifle"`, `&"ammo_volley"`, `&"satchel"`.
@export var pickup_kind: StringName = &""
## Name of the `Tuning` field in `Tune.data` holding the pickup amount.
@export var amount_field: StringName = &""

@export_group("Visual Motion")
## Vertical bob distance in meters around the visual's starting height.
@export_range(0.0, 0.5, 0.01) var bob_amplitude_m: float = 0.08
## Bob angular speed in radians per second.
@export_range(0.0, 10.0, 0.1) var bob_speed_rad: float = 2.4
## Y-axis spin speed in radians per second.
@export_range(0.0, 10.0, 0.1) var spin_speed_rad: float = 1.4
## Child node rotated and bobbed each frame; falls back to `Mesh` if unset or missing.
@export var visual_path: NodePath = ^"Visual"

var _visual: Node3D
var _base_y: float = 0.0
var _elapsed_s: float = 0.0
var _phase: float = 0.0
## Seconds left until a taken pickup returns; < 0 means it is available (or gone for good).
var _respawn_left_s: float = -1.0
var _visual_base_scale: Vector3 = Vector3.ONE
var _pop_t: float = 1.0


func _ready() -> void:
	_visual = get_node_or_null(visual_path) as Node3D
	if _visual == null:
		_visual = get_node_or_null(^"Mesh") as Node3D
	if _visual != null:
		_base_y = _visual.position.y
		_phase = (global_position.x + global_position.z) * 0.35
		_visual_base_scale = _visual.scale
	if respawn_delay_s() > 0.0:
		Events.player_respawned.connect(restore_now)


func _process(delta: float) -> void:
	if _visual == null:
		return
	if _pop_t < 1.0:
		_pop_t = minf(_pop_t + delta / POP_S, 1.0)
		# Overshoot ease-out: pops past full size, then settles.
		var k: float = _pop_t - 1.0
		_visual.scale = _visual_base_scale * maxf(1.0 + 2.2 * k * k * k + 1.2 * k * k, 0.0)
	elif _visual.scale != _visual_base_scale:
		_visual.scale = _visual_base_scale
	_elapsed_s += delta
	_visual.position.y = _base_y + sin(_elapsed_s * bob_speed_rad + _phase) * bob_amplitude_m
	_visual.rotate_y(spin_speed_rad * delta)


func _physics_process(delta: float) -> void:
	if _respawn_left_s >= 0.0:
		tick_respawn(delta)
		return
	var amount: float = pickup_amount()
	if amount <= 0.0:
		return
	# Polled, so someone standing on the pickup takes it as soon as they have room.
	for body: Node3D in get_overlapping_bodies():
		if _is_body_dead(body):
			continue
		if _try_collect(body, amount):
			collected.emit(amount)
			if pickup_kind != &"":
				Events.pickup_collected.emit(pickup_kind, amount)
			var delay: float = respawn_delay_s()
			if delay > 0.0:
				_hide_for_respawn(delay)
				return
			set_physics_process(false)
			set_process(false)
			queue_free()
			return


## Seconds before a taken pickup returns. 0 (default) = one-shot, freed when taken.
func respawn_delay_s() -> float:
	return 0.0


## True while the pickup is visible and can be taken.
func is_available() -> bool:
	return _respawn_left_s < 0.0 and visible


## Advances the return timer by `delta` seconds (called every physics frame; tests call it directly).
func tick_respawn(delta: float) -> void:
	if _respawn_left_s < 0.0:
		return
	_respawn_left_s -= delta
	if _respawn_left_s <= 0.0:
		restore_now()


## Makes a taken pickup available again right away (timer end or arena restart).
func restore_now() -> void:
	if _respawn_left_s < 0.0 and visible:
		return
	_respawn_left_s = -1.0
	visible = true
	monitoring = true
	set_process(true)
	if _visual != null:
		_pop_t = 0.0
		_visual.scale = _visual_base_scale * 0.001


func _hide_for_respawn(delay: float) -> void:
	_respawn_left_s = delay
	visible = false
	monitoring = false
	set_process(false)


## Reads the configured pickup amount from `Tune.data`.
func pickup_amount() -> float:
	if amount_field == &"" or Tune.data == null:
		return 0.0
	var raw: Variant = Tune.data.get(amount_field)
	return float(raw) if raw != null else 0.0


## Override in subclasses to apply the pickup to `body`. Return false to leave it in place.
func _try_collect(_body: Node3D, _amount: float) -> bool:
	return false


func _is_body_dead(body: Node3D) -> bool:
	var health: Node = body.get_node_or_null(^"Health")
	return health != null and bool(health.get(&"is_dead"))
