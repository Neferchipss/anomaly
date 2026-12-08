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
const TRANSFORM_DIP := Vector3(0.0, -0.07, 0.04)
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
var _placeholder_rest: Vector3 = Vector3.ZERO
var _transform_tween: Tween
## The body holding the gun: the damage source, never hit by its own shots.
var _holder: CollisionObject3D

@onready var _placeholder: Node3D = get_node_or_null("%Placeholder") as Node3D
@onready var _body: MeshInstance3D = get_node_or_null("%Body") as MeshInstance3D
@onready var _barrel: MeshInstance3D = get_node_or_null("%Barrel") as MeshInstance3D
@onready var _accent: MeshInstance3D = get_node_or_null("%Accent") as MeshInstance3D


func _ready() -> void:
	var node: Node = get_parent()
	while node != null and not node is CollisionObject3D:
		node = node.get_parent()
	_holder = node as CollisionObject3D
	if _placeholder != null:
		_placeholder_rest = _placeholder.position
	for mode: WeaponMode in modes:
		var ammo := Ammo.new()
		ammo.in_mag = mode.mag_size()
		ammo.reserve = mode.reserve_max()
		_ammo[mode.id] = ammo
	_mode = modes[0]
	_update_visual(0.0)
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
			and _ammo[_mode.id].in_mag > 0:
		_shoot()


func current_mode() -> StringName:
	return _mode.id


func in_mag(mode: StringName) -> int:
	return _ammo[mode].in_mag


## `-1` is infinite.
func reserve(mode: StringName) -> int:
	return _ammo[mode].reserve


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

	for direction: Vector3 in directions:
		var hit: Dictionary = _cast(origin, direction)
		if hit.is_empty() or not is_instance_valid(hit["collider"]):
			continue
		_damage(hit["collider"], hit["position"], hit["normal"], origin.distance_to(hit["position"]))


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
func _damage(body: Node, point: Vector3, normal: Vector3, distance: float) -> void:
	var source: Node = _holder if _holder != null else self
	var amount: float = _mode.damage() * _mode.falloff(distance)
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


func _update_visual(delay_s: float) -> void:
	if _placeholder == null:
		return
	var body_scale := Vector3.ONE
	var barrel_scale := Vector3.ONE
	var accent_color := Color(0.95, 0.65, 0.05)
	match _mode.id:
		&"rifle":
			body_scale = Vector3(1.0, 1.0, 1.35)
			barrel_scale = Vector3(0.9, 0.9, 2.2)
			accent_color = Color(0.22, 0.78, 0.92)
		&"volley":
			body_scale = Vector3(1.35, 1.15, 1.1)
			barrel_scale = Vector3(2.3, 1.6, 1.25)
			accent_color = Color(0.92, 0.28, 0.16)
	var accent_mat: StandardMaterial3D = null
	if _accent != null:
		accent_mat = _accent.get_surface_override_material(0) as StandardMaterial3D

	if _transform_tween != null and _transform_tween.is_valid():
		_transform_tween.kill()
	if delay_s <= 0.0:
		_placeholder.position = _placeholder_rest
		_placeholder.rotation = Vector3.ZERO
		if _body != null:
			_body.scale = body_scale
		if _barrel != null:
			_barrel.scale = barrel_scale
		if accent_mat != null:
			accent_mat.albedo_color = accent_color
		return

	var half: float = delay_s * 0.5
	_transform_tween = create_tween()
	_transform_tween.set_parallel(true)
	_transform_tween.tween_property(_placeholder, "position", _placeholder_rest + TRANSFORM_DIP, half)
	_transform_tween.tween_property(_placeholder, "rotation:x", TRANSFORM_PITCH_RAD, half)
	_transform_tween.tween_property(_placeholder, "position", _placeholder_rest, half).set_delay(half)
	_transform_tween.tween_property(_placeholder, "rotation:x", 0.0, half).set_delay(half)
	if _body != null:
		_transform_tween.tween_property(_body, "scale", body_scale, delay_s)
	if _barrel != null:
		_transform_tween.tween_property(_barrel, "scale", barrel_scale, delay_s)
	if accent_mat != null:
		_transform_tween.tween_property(accent_mat, "albedo_color", accent_color, delay_s)


func _announce() -> void:
	Events.weapon_mode_changed.emit(_mode.id)
	_announce_ammo()


func _announce_ammo() -> void:
	var ammo: Ammo = _ammo[_mode.id]
	Events.ammo_changed.emit(_mode.id, ammo.in_mag, ammo.reserve)
