extends Node3D
## The Multi-F Gun: hitscan shots (including multi-pellet volley), magazines, reserve ammo,
## reloading (also of stowed modes) and mode switching with a transform delay. Child of the player camera.
## It only talks to the rest of the game through `Events`, Hurtboxes (contract `damage`) and a
## plain target's `apply_damage(amount, source)`.

const WeaponMode := preload("res://weapons/multi_f/weapon_mode.gd")
const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")
## Summed physics deltas land a hair above or below the exact time.
const TIME_EPSILON := 0.0001
## Small, because the viewmodel is drawn at about a third of its size, close to the camera.
const TRANSFORM_DIP := Vector3(0.0, -0.025, 0.014)
const TRANSFORM_PITCH_RAD := -0.35


class Ammo:
	var in_mag: int
	var reserve: int
	## Seconds until this mode may fire again; runs down whether or not the mode is out.
	var cooldown: float = 0.0
	## Seconds until a put-away mode refills itself; 0 when not waiting.
	var stow_left: float = 0.0


## The first one is equipped at the start; `mode_next`/`mode_prev` cycle in this order.
@export var modes: Array[WeaponMode] = []

var _mode: WeaponMode
var _ammo: Dictionary[StringName, Ammo] = {}
var _reload_left: float = 0.0
var _switch_left: float = 0.0
var _wheel_handled_frame: int = -1
var _viewmodel_rest: Vector3 = Vector3.ZERO
var _barrel: Node3D
var _barrel_rest: Vector3 = Vector3.ZERO
## How far the barrel reaches either side of its pivot, in model space.
var _barrel_half_m: float = 0.0
var _muzzle_rest: Vector3 = Vector3.ZERO
var _transform_tween: Tween
## The body holding the gun: the damage source, never hit by its own shots.
var _holder: CollisionObject3D
var _rage_shot_ready: bool = false

@onready var _viewmodel: Node3D = %Viewmodel
@onready var _muzzle: Marker3D = %Muzzle


func _ready() -> void:
	var node: Node = get_parent()
	while node != null and not node is CollisionObject3D:
		node = node.get_parent()
	_holder = node as CollisionObject3D
	_viewmodel_rest = _viewmodel.position
	_muzzle_rest = _muzzle.position
	# the model is loaded by now: children are ready before their parent
	var barrel := _viewmodel.find_child("barrel", true, false) as MeshInstance3D
	if barrel != null:
		_barrel = barrel
		_barrel_rest = barrel.position
		_barrel_half_m = barrel.get_aabb().size.z * 0.5
	for mode: WeaponMode in modes:
		var ammo := Ammo.new()
		ammo.in_mag = mode.mag_size()
		ammo.reserve = mode.reserve_max()
		_ammo[mode.id] = ammo
	_mode = modes[0]
	_update_visual(0.0)
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)
	# deferred, so a HUD that enters the tree after the player still hears it
	_announce.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	# Mouse wheel clicks press and release inside one poll; handle them on the event so fast
	# frames never miss a scroll, then mark this physics frame so polling won't double-cycle.
	if not (event is InputEventMouseButton and event.is_pressed()):
		return
	if event.is_action_pressed(&"mode_next"):
		_wheel_handled_frame = Engine.get_physics_frames()
		cycle_mode(1)
	elif event.is_action_pressed(&"mode_prev"):
		_wheel_handled_frame = Engine.get_physics_frames()
		cycle_mode(-1)


func _physics_process(delta: float) -> void:
	for mode: WeaponMode in modes:
		_tick_mode(mode, delta)
	if _switch_left > 0.0:
		_switch_left -= delta
		if _switch_left <= TIME_EPSILON:
			_switch_left = 0.0
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= TIME_EPSILON:
			_finish_reload()
	_handle_mode_input()
	if Input.is_action_just_pressed(&"reload"):
		reload()
	var trigger: bool = Input.is_action_pressed(&"fire") if _mode.automatic \
			else Input.is_action_just_pressed(&"fire")
	if trigger and _ammo[_mode.id].cooldown <= TIME_EPSILON and _reload_left <= 0.0 and _switch_left <= 0.0 \
			and (_rage_shot_ready or _ammo[_mode.id].in_mag > 0):
		_shoot()


func current_mode() -> StringName:
	return _mode.id


func in_mag(mode: StringName) -> int:
	return _ammo[mode].in_mag


## `-1` is infinite.
func reserve(mode: StringName) -> int:
	return _ammo[mode].reserve


## `-1` is infinite (or unknown mode).
func reserve_max(mode: StringName) -> int:
	var weapon_mode: WeaponMode = _find_mode(mode)
	return weapon_mode.reserve_max() if weapon_mode != null else -1


## Adds up to `amount` rounds into `mode`'s reserve, clamped at `reserve_max`.
## Returns false, changing nothing, when `amount <= 0`, reserve is infinite, or already full.
func add_reserve(mode: StringName, amount: int) -> bool:
	if amount <= 0 or not _ammo.has(mode):
		return false
	var cap: int = reserve_max(mode)
	if cap < 0:
		return false
	var ammo: Ammo = _ammo[mode]
	if ammo.reserve >= cap:
		return false
	ammo.reserve = mini(ammo.reserve + amount, cap)
	Events.ammo_changed.emit(mode, ammo.in_mag, ammo.reserve)
	return true


func is_switching() -> bool:
	return _switch_left > 0.0


func is_reloading() -> bool:
	return _reload_left > 0.0


## Equips a mode at once (no transform delay) and cancels a reload. Unknown modes are ignored.
func set_mode(id: StringName) -> void:
	for mode: WeaponMode in modes:
		if mode.id == id and mode != _mode:
			_equip(mode, 0.0)
			return


## Switches to `id` with the `mode_switch_s` transform delay, cancelling any reload.
## Unknown modes and the currently equipped mode are ignored.
func switch_mode(id: StringName) -> void:
	for mode: WeaponMode in modes:
		if mode.id == id and mode != _mode:
			_equip(mode, Tune.data.mode_switch_s)
			return


## Cycles forward (`+1`) or backward (`-1`) through `modes` with the transform delay.
func cycle_mode(step: int) -> void:
	if modes.size() <= 1 or step == 0:
		return
	var current_idx: int = modes.find(_mode)
	var next_idx: int = posmod(current_idx + step, modes.size())
	if next_idx != current_idx:
		_equip(modes[next_idx], Tune.data.mode_switch_s)


## Magazine and reserve of every mode, for a checkpoint.
func ammo_snapshot() -> Dictionary:
	var snapshot: Dictionary = {}
	for id: StringName in _ammo:
		snapshot[id] = Vector2i(_ammo[id].in_mag, _ammo[id].reserve)
	return snapshot


## Puts back an `ammo_snapshot()`, cancelling any reload and clearing the fire cooldowns.
func restore_ammo(snapshot: Dictionary) -> void:
	_reload_left = 0.0
	for id: StringName in snapshot:
		var saved: Vector2i = snapshot[id]
		_ammo[id].in_mag = saved.x
		_ammo[id].reserve = saved.y
		_ammo[id].cooldown = 0.0
		_ammo[id].stow_left = 0.0 if id == _mode.id else Tune.data.stowed_reload_s
		Events.ammo_changed.emit(id, saved.x, saved.y)


## Fills the current magazine from reserve at once (a parry's reward), ending any reload.
func refill_mag() -> void:
	_finish_reload()


func reload() -> void:
	var ammo: Ammo = _ammo[_mode.id]
	if _reload_left > 0.0 or _switch_left > 0.0 or ammo.in_mag >= _mode.mag_size() or ammo.reserve == 0:
		return
	_reload_left = _mode.reload_s()


func _handle_mode_input() -> void:
	if Input.is_action_just_pressed(&"mode_pistol"):
		switch_mode(&"pistol")
	elif Input.is_action_just_pressed(&"mode_rifle"):
		switch_mode(&"rifle")
	elif Input.is_action_just_pressed(&"mode_volley"):
		switch_mode(&"volley")
	elif _wheel_handled_frame != Engine.get_physics_frames():
		if Input.is_action_just_pressed(&"mode_next"):
			cycle_mode(1)
		elif Input.is_action_just_pressed(&"mode_prev"):
			cycle_mode(-1)


func _find_mode(id: StringName) -> WeaponMode:
	for mode: WeaponMode in modes:
		if mode.id == id:
			return mode
	return null


func _equip(mode: WeaponMode, delay_s: float) -> void:
	_ammo[_mode.id].stow_left = Tune.data.stowed_reload_s
	_mode = mode
	_ammo[_mode.id].stow_left = 0.0
	_reload_left = 0.0
	_switch_left = maxf(delay_s, 0.0)
	_update_visual(_switch_left)
	_announce()


func _finish_reload() -> void:
	_reload_left = 0.0
	_fill_magazine(_mode)
	_announce_ammo()


func _tick_mode(mode: WeaponMode, delta: float) -> void:
	var ammo: Ammo = _ammo[mode.id]
	if ammo.cooldown > TIME_EPSILON:
		ammo.cooldown -= delta
	if ammo.stow_left <= 0.0:
		return
	ammo.stow_left -= delta
	if ammo.stow_left <= TIME_EPSILON:
		ammo.stow_left = 0.0
		if _fill_magazine(mode):
			Events.ammo_changed.emit(mode.id, ammo.in_mag, ammo.reserve)


## Moves rounds from the reserve into the magazine; false if none moved.
func _fill_magazine(mode: WeaponMode) -> bool:
	var ammo: Ammo = _ammo[mode.id]
	var rounds: int = mode.mag_size() - ammo.in_mag
	if ammo.reserve >= 0:
		rounds = mini(rounds, ammo.reserve)
		ammo.reserve -= rounds
	ammo.in_mag += rounds
	return rounds > 0


func _shoot() -> void:
	# adding to the leftover keeps the average rate right when it isn't a whole number of ticks
	_ammo[_mode.id].cooldown += 1.0 / _mode.fire_rate()
	# the Rage shot costs no ammo
	var is_rage_shot: bool = _rage_shot_ready
	_rage_shot_ready = false
	if not is_rage_shot:
		_ammo[_mode.id].in_mag -= 1
	var aim: Node3D = get_parent() as Node3D
	var origin: Vector3 = aim.global_position
	var aim_basis: Basis = aim.global_basis.orthonormalized()
	var pellet_count: int = maxi(_mode.pellets(), 1)
	var spread: float = _mode.spread_deg()
	var directions: Array[Vector3] = []
	directions.resize(pellet_count)
	for i: int in pellet_count:
		directions[i] = _scatter(aim_basis, spread)

	var shot_dir: Vector3 = directions[0] if pellet_count == 1 else -aim_basis.z
	Events.weapon_fired.emit(_mode.id, origin, shot_dir)
	_announce_ammo()

	var base_amount: float = Tune.data.rage_shot_damage / pellet_count if is_rage_shot else _mode.damage()
	for direction: Vector3 in directions:
		var hit: Dictionary = _cast(origin, direction)
		if hit.is_empty() or not is_instance_valid(hit["collider"]):
			continue
		# Rage shots ignore range falloff (DESIGN.md -> Rage).
		var amount: float = base_amount if is_rage_shot else base_amount * _mode.falloff(origin.distance_to(hit["position"]))
		_damage(hit["collider"], hit["position"], hit["normal"], amount, is_rage_shot)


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
	if body is HurtboxScript:
		return false
	var health: DamageableScript = DamageableScript.find_on(body)
	if health != null and health.has_hurtboxes:
		# an enemy is hit only through its Hurtboxes; a plain target keeps its own body hits
		return body.is_in_group(&"enemy") or not body.has_method(&"apply_damage")
	return body is Area3D and not body.has_method(&"apply_damage")


## `hit_landed` is announced before the damage lands, so listeners still get a living target.
func _damage(body: Node, point: Vector3, normal: Vector3, amount: float, is_rage_shot: bool) -> void:
	var source: Node = _holder if _holder != null else self
	var hurtbox := body as HurtboxScript
	if hurtbox != null and hurtbox.damageable != null:
		var weak: bool = hurtbox.is_weakpoint
		var dealt: float = hurtbox.damageable.damage_for(amount, weak)
		Events.hit_landed.emit(hurtbox.damageable.get_parent(), point, normal, dealt, weak, is_rage_shot)
		hurtbox.hit(amount, source)
		return
	var health: DamageableScript = DamageableScript.find_on(body)
	if body.has_method(&"apply_damage"):
		Events.hit_landed.emit(body, point, normal, amount, false, is_rage_shot)
		body.call(&"apply_damage", amount, source)
	elif health != null:
		Events.hit_landed.emit(body, point, normal, health.damage_for(amount), false, is_rage_shot)
		health.apply_damage(amount, source)
	else:
		Events.hit_landed.emit(body, point, normal, 0.0, false, is_rage_shot)


## A random direction at most `spread_deg` away from where `aim` looks.
func _scatter(aim: Basis, spread_deg: float) -> Vector3:
	var off: float = deg_to_rad(spread_deg) * sqrt(randf())
	var roll: float = randf() * TAU
	return aim * Vector3(sin(off) * cos(roll), sin(off) * sin(roll), -cos(off))


## Until the transform animation exists, the barrel shows the mode: long for the rifle,
## wide for the volley gun.
func _update_visual(delay_s: float) -> void:
	var barrel_scale := Vector3.ONE
	match _mode.id:
		&"rifle":
			barrel_scale = Vector3(1.0, 1.0, 1.45)
		&"volley":
			barrel_scale = Vector3(1.9, 1.9, 1.0)
	# the barrel grows forwards from its rear end, and the muzzle goes with the tip
	var extension: float = _barrel_half_m * (barrel_scale.z - 1.0)
	var barrel_position: Vector3 = _barrel_rest + Vector3(0.0, 0.0, -extension)
	var muzzle_position: Vector3 = _muzzle_rest
	if _barrel != null:
		var to_gun: Transform3D = global_transform.affine_inverse() 				* (_barrel.get_parent() as Node3D).global_transform
		muzzle_position += to_gun.basis * Vector3(0.0, 0.0, -2.0 * extension)

	if _transform_tween != null and _transform_tween.is_valid():
		_transform_tween.kill()
	if delay_s <= 0.0:
		_viewmodel.position = _viewmodel_rest
		_viewmodel.rotation = Vector3.ZERO
		_muzzle.position = muzzle_position
		if _barrel != null:
			_barrel.scale = barrel_scale
			_barrel.position = barrel_position
		return

	var half: float = delay_s * 0.5
	_transform_tween = create_tween()
	_transform_tween.set_parallel(true)
	_transform_tween.tween_property(_viewmodel, "position", _viewmodel_rest + TRANSFORM_DIP, half)
	_transform_tween.tween_property(_viewmodel, "rotation:x", TRANSFORM_PITCH_RAD, half)
	_transform_tween.tween_property(_viewmodel, "position", _viewmodel_rest, half).set_delay(half)
	_transform_tween.tween_property(_viewmodel, "rotation:x", 0.0, half).set_delay(half)
	_transform_tween.tween_property(_muzzle, "position", muzzle_position, delay_s)
	if _barrel != null:
		_transform_tween.tween_property(_barrel, "scale", barrel_scale, delay_s)
		_transform_tween.tween_property(_barrel, "position", barrel_position, delay_s)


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
