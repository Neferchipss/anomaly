extends RefCounted
## The mouse hand of the filmed player: turns toward a wanted view angle the way a good player does.
## A new target far off gets a fast flick on a smooth (minimum-jerk) curve that slightly overshoots and
## settles back; a target already close is tracked smoothly. A small drift keeps it from being a machine.
## Angles are degrees, x = yaw to the right, y = pitch up.

const MAX_SPEED_DEG_S := 900.0
const FLICK_FROM_DEG := 9.0
const FLICK_MIN_S := 0.11
const FLICK_MAX_S := 0.34
const TRACK_RATE := 17.0
const OVERSHOOT_MIN := 0.035
const OVERSHOOT_MAX := 0.075
const DRIFT_DEG := 0.12

var angles := Vector2.ZERO

var _rng := RandomNumberGenerator.new()
var _target_key: StringName = &""
var _flick_t: float = -1.0
var _flick_s: float = 0.0
var _flick_from := Vector2.ZERO
var _overshoot: float = 0.0
var _clock: float = 0.0
var _last_wanted := Vector2.ZERO


func setup(seed_value: int, start: Vector2) -> void:
	_rng.seed = seed_value
	angles = start
	_last_wanted = start
	_target_key = &""
	_flick_t = -1.0


## True while a flick is still under way.
func is_flicking() -> bool:
	return _flick_t >= 0.0


## Degrees left to the wanted angle of the last step.
func error_deg() -> float:
	return _delta(angles, _last_wanted).length()


## One tick toward `wanted` (the target named `key`; a change of key may start a flick). Returns the
## turn to apply this tick.
func step(wanted: Vector2, key: StringName, dt: float) -> Vector2:
	_clock += dt
	var distance: float = _delta(angles, wanted).length()
	if key != _target_key:
		_target_key = key
		_last_wanted = wanted
		_flick_t = -1.0
		if distance >= FLICK_FROM_DEG:
			_flick_t = 0.0
			_flick_from = angles
			_flick_s = clampf(0.08 + 0.06 * log(1.0 + distance / 6.0) / log(2.0), FLICK_MIN_S, FLICK_MAX_S)
			_overshoot = _rng.randf_range(OVERSHOOT_MIN, OVERSHOOT_MAX)
	var moved: Vector2 = _delta(_last_wanted, wanted)
	_last_wanted = wanted

	var next: Vector2
	if _flick_t >= 0.0:
		_flick_t = minf(_flick_t + dt, _flick_s)
		var p: float = _flick_t / _flick_s
		var eased: float = p * p * p * (10.0 + p * (-15.0 + 6.0 * p))
		# the overshoot swells past the target near the end and is gone when the flick ends
		var past: float = _overshoot * sin(clampf((p - 0.55) / 0.45, 0.0, 1.0) * PI)
		next = _flick_from + _delta(_flick_from, wanted) * (eased + past)
		if _flick_t >= _flick_s:
			_flick_t = -1.0
	else:
		# follow the target's own motion (lead), then close what is left
		var lead: Vector2 = moved if moved.length() < 6.0 else Vector2.ZERO
		next = angles + lead * 0.8
		next += _delta(next, wanted) * (1.0 - exp(-TRACK_RATE * dt))

	var turn: Vector2 = _delta(angles, next).limit_length(MAX_SPEED_DEG_S * dt)
	turn += Vector2(
			sin(_clock * 5.3) + 0.6 * sin(_clock * 11.1),
			0.7 * sin(_clock * 4.1 + 1.7)) * DRIFT_DEG * dt * 4.0
	angles += turn
	return turn


static func _delta(from: Vector2, to: Vector2) -> Vector2:
	return Vector2(wrapf(to.x - from.x, -180.0, 180.0), to.y - from.y)


## The view angles that look from `eye` at `point`.
static func angles_to(eye: Vector3, point: Vector3) -> Vector2:
	var d: Vector3 = point - eye
	var flat: float = Vector2(d.x, d.z).length()
	return Vector2(rad_to_deg(-atan2(-d.x, -d.z)), rad_to_deg(atan2(d.y, maxf(flat, 0.0001))))
