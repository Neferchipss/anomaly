extends Node
## Rage dash (`Player/Abilities/RageDash`, DESIGN → Signature mechanic, D-002): a short burst on
## `dash`, only while Rage is active, on the ground or in the air. No invulnerability.
## Contract `player-motion`: holds `motion_locked` for the burst, then `launch()`es.

## Emitted before the dash takes over `motion_locked`, so another movement ability can let go first.
signal started(direction: Vector3)
signal ended()

## Summed physics deltas land a hair above or below the exact time.
const TIME_EPSILON := 0.0001

var rage_active := false

var _time_left: float = 0.0
var _cooldown_left: float = 0.0
var _direction := Vector3.ZERO
var _entry_speed: float = 0.0

@onready var _player: Player = owner as Player


func _ready() -> void:
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)
	Events.player_died.connect(cancel)
	Events.enemy_killed.connect(_on_enemy_killed)


func _physics_process(delta: float) -> void:
	step(delta)
	if Input.is_action_just_pressed(&"dash"):
		try_dash()


## Moves a running dash and counts the cooldown down.
func step(delta: float) -> void:
	if delta <= 0.0:
		return
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _time_left <= 0.0:
		return
	var tune := Tune.data
	var slice: float = minf(delta, _time_left)
	# `move_and_slide` moves by the physics delta, so a part-tick is a slower tick
	_player.velocity = _direction * (tune.rage_dash_distance_m / tune.rage_dash_time_s) * (slice / delta)
	_player.move_and_slide()
	_time_left -= slice
	if _time_left <= TIME_EPSILON:
		_finish()


func is_dashing() -> bool:
	return _time_left > 0.0


func can_dash() -> bool:
	return rage_active and _player.input_enabled and not is_dashing() \
			and _cooldown_left <= TIME_EPSILON


## Starts a dash toward the move input, or the way the player faces without any.
func try_dash() -> bool:
	if not can_dash():
		return false
	var input: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if input == Vector2.ZERO:
		input = Vector2(0.0, -1.0)
	# flat even when looking up: a pitched dash on this cooldown would let the player fly
	_direction = (Basis(Vector3.UP, _player.rotation.y) * Vector3(input.x, 0.0, input.y)).normalized()
	_entry_speed = Vector2(_player.velocity.x, _player.velocity.z).length()
	_time_left = Tune.data.rage_dash_time_s
	_cooldown_left = Tune.data.rage_dash_cooldown_s
	started.emit(_direction)
	_player.motion_locked = true
	return true


## Makes the dash ready again (a mid-air grapple does this, D-002).
func rearm() -> void:
	_cooldown_left = 0.0


## Ends a running dash for another movement ability: no launch, `motion_locked` is theirs now.
func interrupt() -> void:
	if not is_dashing():
		return
	_time_left = 0.0
	ended.emit()


## Drops a running dash without launching.
func cancel() -> void:
	_cooldown_left = 0.0
	if not is_dashing():
		return
	_time_left = 0.0
	_player.motion_locked = false
	_player.velocity = Vector3.ZERO
	ended.emit()


func _finish() -> void:
	_time_left = 0.0
	_player.motion_locked = false
	# a dash never slows a faster launch down
	_player.launch(_direction * maxf(Tune.data.rage_dash_exit_speed_mps, _entry_speed))
	# a satchel that went off mid-dash launches now (#1826)
	var satchel: Node = get_parent().get_node_or_null(^"Satchel")
	if satchel != null:
		satchel.call(&"apply_held_blast")
	ended.emit()


## D-005 Blood Rush: during Rage, a weakpoint kill resets the dash cooldown.
func _on_enemy_killed(_enemy: Node, by_weakpoint: bool) -> void:
	if by_weakpoint and rage_active and Skills.owns(&"blood_rush"):
		rearm()


func _on_rage_activated() -> void:
	rage_active = true


func _on_rage_ended() -> void:
	rage_active = false
