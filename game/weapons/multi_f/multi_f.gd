extends Node3D
## The Multi-F Gun: hitscan shots, magazines, reserve ammo and reloading. Child of the player camera.
## It only talks to the rest of the game through `Events` and a target's `apply_damage(amount, source)`.

const WeaponMode := preload("res://weapons/multi_f/weapon_mode.gd")
## Summed physics deltas land a hair above or below the exact time.
const TIME_EPSILON := 0.0001


class Ammo:
	var in_mag: int
	var reserve: int


## The first one is equipped at the start.
@export var modes: Array[WeaponMode] = []

var _mode: WeaponMode
var _ammo: Dictionary[StringName, Ammo] = {}
var _cooldown: float = 0.0
var _reload_left: float = 0.0
## The body holding the gun: the damage source, never hit by its own shots.
var _holder: CollisionObject3D
var _rage_shot_ready: bool = false


func _ready() -> void:
	var node: Node = get_parent()
	while node != null and not node is CollisionObject3D:
		node = node.get_parent()
	_holder = node as CollisionObject3D
	for mode: WeaponMode in modes:
		var ammo := Ammo.new()
		ammo.in_mag = mode.mag_size()
		ammo.reserve = mode.reserve_max()
		_ammo[mode.id] = ammo
	_mode = modes[0]
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)
	# deferred, so a HUD that enters the tree after the player still hears it
	_announce.call_deferred()


func _exit_tree() -> void:
	if Events.rage_activated.is_connected(_on_rage_activated):
		Events.rage_activated.disconnect(_on_rage_activated)
	if Events.rage_ended.is_connected(_on_rage_ended):
		Events.rage_ended.disconnect(_on_rage_ended)


func _physics_process(delta: float) -> void:
	if _cooldown > TIME_EPSILON:
		_cooldown -= delta
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= TIME_EPSILON:
			_finish_reload()
	if Input.is_action_just_pressed(&"reload"):
		reload()
	var trigger: bool = Input.is_action_pressed(&"fire") if _mode.automatic \
			else Input.is_action_just_pressed(&"fire")
	if trigger and _cooldown <= TIME_EPSILON and _reload_left <= 0.0 and _ammo[_mode.id].in_mag > 0:
		_shoot()


func current_mode() -> StringName:
	return _mode.id


func in_mag(mode: StringName) -> int:
	return _ammo[mode].in_mag


## `-1` is infinite.
func reserve(mode: StringName) -> int:
	return _ammo[mode].reserve


## Equips a mode at once and cancels a reload. Unknown modes are ignored.
func set_mode(id: StringName) -> void:
	for mode: WeaponMode in modes:
		if mode.id == id and mode != _mode:
			_mode = mode
			_cooldown = 0.0
			_reload_left = 0.0
			_announce()


func reload() -> void:
	var ammo: Ammo = _ammo[_mode.id]
	if _reload_left > 0.0 or ammo.in_mag >= _mode.mag_size() or ammo.reserve == 0:
		return
	_reload_left = _mode.reload_s()


func _finish_reload() -> void:
	_reload_left = 0.0
	var ammo: Ammo = _ammo[_mode.id]
	var rounds: int = _mode.mag_size() - ammo.in_mag
	if ammo.reserve >= 0:
		rounds = mini(rounds, ammo.reserve)
		ammo.reserve -= rounds
	ammo.in_mag += rounds
	_announce_ammo()


func _shoot() -> void:
	# adding to the leftover keeps the average rate right when it isn't a whole number of ticks
	_cooldown += 1.0 / _mode.fire_rate()
	_ammo[_mode.id].in_mag -= 1
	var is_rage_shot: bool = _rage_shot_ready
	_rage_shot_ready = false
	var aim: Node3D = get_parent() as Node3D
	var origin: Vector3 = aim.global_position
	var direction: Vector3 = _scatter(aim.global_basis.orthonormalized(), _mode.spread_deg())
	Events.weapon_fired.emit(_mode.id, origin, direction)
	_announce_ammo()

	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * Tune.data.weapon_range_m)
	if _holder != null:
		query.exclude = [_holder.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var target: Node = hit["collider"]
	var damageable: bool = target.has_method(&"apply_damage")
	var multiplier: float = Tune.data.rage_shot_multiplier if is_rage_shot else 1.0
	var damage: float = _mode.damage() * multiplier if damageable else 0.0
	# announced before the damage lands, so listeners still get a living target
	Events.hit_landed.emit(target, hit["position"], hit["normal"], damage, false, is_rage_shot)
	if damageable:
		target.call(&"apply_damage", damage, _holder if _holder != null else self)


## A random direction at most `spread_deg` away from where `aim` looks.
func _scatter(aim: Basis, spread_deg: float) -> Vector3:
	var off: float = deg_to_rad(spread_deg) * sqrt(randf())
	var roll: float = randf() * TAU
	return aim * Vector3(sin(off) * cos(roll), sin(off) * sin(roll), -cos(off))


func _announce() -> void:
	Events.weapon_mode_changed.emit(_mode.id)
	_announce_ammo()


func _announce_ammo() -> void:
	var ammo: Ammo = _ammo[_mode.id]
	Events.ammo_changed.emit(_mode.id, ammo.in_mag, ammo.reserve)


func _on_rage_activated() -> void:
	_rage_shot_ready = true


func _on_rage_ended() -> void:
	_rage_shot_ready = false
