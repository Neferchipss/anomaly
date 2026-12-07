extends Node3D
## The Multi-F Gun: hitscan shots, magazines, reserve ammo and reloading. Child of the player camera.
## It only talks to the rest of the game through `Events`, Hurtboxes (contract `damage`) and a
## plain target's `apply_damage(amount, source)`.

const WeaponMode := preload("res://weapons/multi_f/weapon_mode.gd")
const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")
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
	# deferred, so a HUD that enters the tree after the player still hears it
	_announce.call_deferred()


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
	var aim: Node3D = get_parent() as Node3D
	var origin: Vector3 = aim.global_position
	var direction: Vector3 = _scatter(aim.global_basis.orthonormalized(), _mode.spread_deg())
	Events.weapon_fired.emit(_mode.id, origin, direction)
	_announce_ammo()

	var hit: Dictionary = _cast(origin, direction)
	if hit.is_empty():
		return
	_damage(hit["collider"], hit["position"], hit["normal"])


## The first thing a bullet stops on. It passes through areas that aren't targets, and through the
## movement body of anything that has Hurtboxes, so a weakpoint inside that body can be hit.
func _cast(origin: Vector3, direction: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * Tune.data.weapon_range_m)
	query.collide_with_areas = true
	var skipped: Array[RID] = []
	if _holder != null:
		skipped.append(_holder.get_rid())
	while true:
		query.exclude = skipped
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or not _passes_through(hit["collider"]):
			return hit
		skipped.append(hit["rid"])
	return {}


func _passes_through(body: Node) -> bool:
	if body is HurtboxScript or body.has_method(&"apply_damage"):
		return false
	var health: DamageableScript = DamageableScript.find_on(body)
	return body is Area3D or (health != null and health.has_hurtboxes)


## `hit_landed` is announced before the damage lands, so listeners still get a living target.
func _damage(body: Node, point: Vector3, normal: Vector3) -> void:
	var source: Node = _holder if _holder != null else self
	var amount: float = _mode.damage()
	var hurtbox := body as HurtboxScript
	if hurtbox != null and hurtbox.damageable != null:
		var weak: bool = hurtbox.is_weakpoint
		var dealt: float = hurtbox.damageable.damage_for(amount, weak)
		Events.hit_landed.emit(hurtbox.damageable.get_parent(), point, normal, dealt, weak, false)
		hurtbox.hit(amount, source)
		return
	var health: DamageableScript = DamageableScript.find_on(body)
	if body.has_method(&"apply_damage"):
		Events.hit_landed.emit(body, point, normal, amount, false, false)
		body.call(&"apply_damage", amount, source)
	elif health != null:
		Events.hit_landed.emit(body, point, normal, health.damage_for(amount), false, false)
		health.apply_damage(amount, source)
	else:
		Events.hit_landed.emit(body, point, normal, 0.0, false, false)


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
