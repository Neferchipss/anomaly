class_name Rage
extends Node
## Player Rage meter (0–100) and activation state machine. Child of `Player`.
## Listens only to `Events` (contract `event-bus`) and reads every number from `Tune.data` (contract `tuning`).

## Summed physics deltas can land slightly above or below an exact duration.
const TIME_EPSILON := 0.0001

## Current meter value in `[0, Tune.data.rage_max]`.
var meter: float = 0.0
## True while the Rage power spike is running.
var is_active: bool = false
## Seconds remaining in the current Rage activation (`0.0` when inactive).
var active_time_left: float = 0.0
## True once `meter` has reached `Tune.data.rage_drain_floor`; cleared when Rage ends.
var has_passed_floor: bool = false
## True from activation until the next shot is fired or Rage ends.
var rage_shot_ready: bool = false

var _time_since_gain: float = 0.0
var _last_fired_mode: StringName = &""
var _volley_shot_gain: float = 0.0


func _ready() -> void:
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.weapon_mode_changed.connect(_on_weapon_mode_changed)
	Events.hit_landed.connect(_on_hit_landed)
	Events.enemy_killed.connect(_on_enemy_killed)
	# TODO(parry): connect to the parry signal on `Events` once the parry contract exists,
	# routing it to `register_parry()` (+Tune.data.rage_gain_parry).


func _exit_tree() -> void:
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if Events.weapon_mode_changed.is_connected(_on_weapon_mode_changed):
		Events.weapon_mode_changed.disconnect(_on_weapon_mode_changed)
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)


func _physics_process(delta: float) -> void:
	# Contract `input-actions` names the activate-Rage action `&"rage"`.
	if InputMap.has_action(&"rage") and Input.is_action_just_pressed(&"rage"):
		if try_activate():
			return
	step(delta)


## Activates Rage if the meter is full and Rage is not already active.
func try_activate() -> bool:
	var tune := Tune.data
	if is_active or meter < tune.rage_max - TIME_EPSILON:
		return false
	is_active = true
	active_time_left = tune.rage_duration_s
	rage_shot_ready = true
	_time_since_gain = 0.0
	Events.rage_activated.emit()
	return true


## Awards Rage for a successful parry.
## TODO(parry): connect the future parry signal on `Events` to this method.
func register_parry() -> void:
	if is_active:
		return
	_add_gain(Tune.data.rage_gain_parry)


## Advances active duration or idle drain by `delta` seconds.
func step(delta: float) -> void:
	if delta <= 0.0:
		return
	var tune := Tune.data
	if is_active:
		active_time_left -= delta
		if active_time_left <= TIME_EPSILON:
			_end_rage()
		return

	if meter <= 0.0:
		return
	var floor_value: float = tune.rage_drain_floor if has_passed_floor else 0.0
	if meter <= floor_value + TIME_EPSILON:
		return

	var prev_time: float = _time_since_gain
	_time_since_gain += delta
	if _time_since_gain > tune.rage_drain_delay_s + TIME_EPSILON:
		var drain_dt: float = _time_since_gain - maxf(prev_time, tune.rage_drain_delay_s)
		var next_meter: float = maxf(floor_value, meter - tune.rage_drain_per_s * drain_dt)
		_set_meter(next_meter)


func _add_gain(amount: float) -> void:
	if is_active or amount <= 0.0:
		return
	var tune := Tune.data
	_time_since_gain = 0.0
	var next_meter: float = minf(meter + amount, tune.rage_max)
	if next_meter >= tune.rage_drain_floor - TIME_EPSILON:
		has_passed_floor = true
	_set_meter(next_meter)


func _set_meter(new_value: float) -> void:
	var clamped: float = clampf(new_value, 0.0, Tune.data.rage_max)
	if is_equal_approx(clamped, meter):
		meter = clamped
		return
	meter = clamped
	Events.rage_changed.emit(meter)


func _end_rage() -> void:
	is_active = false
	active_time_left = 0.0
	rage_shot_ready = false
	has_passed_floor = false
	_time_since_gain = 0.0
	_set_meter(0.0)
	Events.rage_ended.emit()


func _on_weapon_fired(mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	_last_fired_mode = mode
	_volley_shot_gain = 0.0
	if is_active and rage_shot_ready:
		rage_shot_ready = false


func _on_weapon_mode_changed(mode: StringName) -> void:
	_last_fired_mode = mode
	_volley_shot_gain = 0.0


func _on_hit_landed(
	_target: Node,
	_point: Vector3,
	_normal: Vector3,
	_damage: float,
	is_weakpoint: bool,
	_is_rage_shot: bool,
) -> void:
	if is_active or not is_weakpoint:
		return
	var tune := Tune.data
	if _last_fired_mode == &"volley":
		var remaining: float = maxf(0.0, tune.rage_gain_volley_shot_max - _volley_shot_gain)
		var gain: float = minf(tune.rage_gain_volley_pellet, remaining)
		if gain > 0.0:
			_volley_shot_gain += gain
			_add_gain(gain)
	else:
		_add_gain(tune.rage_gain_weakpoint_hit)


func _on_enemy_killed(_enemy: Node, by_weakpoint: bool) -> void:
	if is_active or not by_weakpoint:
		return
	_add_gain(Tune.data.rage_gain_weakpoint_kill)
