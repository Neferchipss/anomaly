extends Node
## Parry and melee on one button (`Player/Abilities/Parry`, DESIGN → Parry / melee, D-002).
## The swing starts on the press: its first `parry_window_s` parries, and the blade connects at
## `melee_connect_s`. A swing that parried nothing leaves a recovery before the next press.

## Mirrors `Events.parry_succeeded`.
signal parry_succeeded(attacker: Node)
signal swing_started()
signal melee_landed(target: Node)

const AttackScript := preload("res://combat/parryable_attack.gd")
const DamageTargets := preload("res://combat/damage_targets.gd")
const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")
const BUS_SIGNAL := &"parry_succeeded"
## Summed physics deltas land a hair above or below the exact time.
const TIME_EPSILON := 0.0001
const CHEST_M := 1.2


## A strike that arrived just before the press, waiting out the late grace.
class Held:
	## Null for a hit from an enemy with its own `try_parry()` hook.
	var attack: AttackScript
	var attacker: Node3D
	var damage: float
	var age: float = 0.0


var rage_active := false

## Seconds since the press; negative when not swinging.
var _swing_t: float = -1.0
var _window_s: float = 0.0
var _parried_this_swing := false
var _connected := true
var _recovery_left: float = 0.0
var _held: Array[Held] = []
var _blade: Node3D
var _blade_tween: Tween

@onready var _player: Player = owner as Player
@onready var _camera: Camera3D = _player.get_node(^"Camera")


func _ready() -> void:
	add_to_group(&"parry_ability") # CombatAudio hears the swing and the melee smack through this
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)
	Events.player_died.connect(reset)
	_build_blade()


func _physics_process(delta: float) -> void:
	step(delta)
	if Input.is_action_just_pressed(&"parry"):
		press()


## Advances the swing, the recovery and any held strike.
func step(delta: float) -> void:
	for held: Held in _held.duplicate():
		held.age += delta
		if held.age > Tune.data.parry_late_grace_s + TIME_EPSILON:
			_held.erase(held)
			_let_through(held)
	if _recovery_left > 0.0:
		_recovery_left -= delta
		if _recovery_left <= TIME_EPSILON:
			_recovery_left = 0.0
	if _swing_t < 0.0:
		return
	_swing_t += delta
	if not _connected and _swing_t >= Tune.data.melee_connect_s - TIME_EPSILON:
		_connected = true
		_strike_melee()
	if _swing_t > _window_s + TIME_EPSILON and _connected:
		_swing_t = -1.0
		# Rage has no miss lockout
		if not _parried_this_swing and not rage_active:
			_recovery_left = Tune.data.melee_recovery_s


func can_press() -> bool:
	return _player.input_enabled and _recovery_left <= 0.0 \
			and (_swing_t < 0.0 or _parried_this_swing)


func is_window_open() -> bool:
	return _swing_t >= 0.0 and _swing_t <= _window_s + TIME_EPSILON


func is_recovering() -> bool:
	return _recovery_left > 0.0


func press() -> bool:
	if not can_press():
		return false
	_swing_t = 0.0
	_window_s = Tune.data.parry_window_rage_s if rage_active else Tune.data.parry_window_s
	_parried_this_swing = false
	_connected = false
	_animate_blade()
	swing_started.emit()
	for held: Held in _held.duplicate():
		_held.erase(held)
		_parry(held.attack, held.attacker)
	return true


## Called by `ParryableAttack.strike`: the hit has reached the player, coming from `from`.
func receive_attack(attack: AttackScript, _target: Node, from: Vector3) -> void:
	if not _in_front(from):
		attack.land(_player, attack.damage, attack.attacker)
	elif is_window_open():
		_parry(attack, attack.attacker)
	else:
		var held := Held.new()
		held.attack = attack
		held.attacker = attack.attacker
		held.damage = attack.damage
		_held.append(held)


## For attackers that call `Player.apply_damage` directly but offer `is_parryable()` and
## `try_parry()` (Jackal Claw). True when the hit is taken over: parried now, or held.
func intercept(amount: float, source: Node) -> bool:
	var enemy := source as Node3D
	if enemy == null or not enemy.has_method(&"try_parry") or not enemy.call(&"is_parryable") \
			or not _in_front(enemy.global_position):
		return false
	if is_window_open():
		_parry(null, enemy)
	else:
		var held := Held.new()
		held.attacker = enemy
		held.damage = amount
		_held.append(held)
	return true


func reset() -> void:
	_swing_t = -1.0
	_recovery_left = 0.0
	_held.clear()


func _let_through(held: Held) -> void:
	var source: Node = held.attacker if is_instance_valid(held.attacker) else null
	if is_instance_valid(held.attack):
		held.attack.land(_player, held.damage, source)
	else:
		# straight to health: `Player.apply_damage` would intercept it again
		_player.get_node(^"Health").call(&"apply_damage", held.damage, source)


func _in_front(from: Vector3) -> bool:
	if not from.is_finite():
		return true
	var to := Vector3(from.x - _player.global_position.x, 0.0, from.z - _player.global_position.z)
	if to.length_squared() < TIME_EPSILON:
		return true
	return rad_to_deg(_forward().angle_to(to)) <= Tune.data.parry_arc_deg * 0.5


func _forward() -> Vector3:
	var ahead: Vector3 = -_player.global_basis.z
	return Vector3(ahead.x, 0.0, ahead.z).normalized()


func _parry(attack: AttackScript, attacker: Node3D) -> void:
	_parried_this_swing = true
	var who: Node3D = attacker if is_instance_valid(attacker) else null
	if is_instance_valid(attack):
		attack.disarm()
		if attack.kind == AttackScript.Kind.MELEE and who != null and who.has_method(&"apply_stagger"):
			var stagger: float = attack.stagger_s if attack.stagger_s > 0.0 else Tune.data.parry_stagger_s
			who.call(&"apply_stagger", stagger, Tune.data.parry_weakpoint_mult)
		attack.parried.emit(_player)
	elif who != null and who.has_method(&"try_parry"):
		who.call(&"try_parry", _player)
	_mark_parry_staggered(who)
	var rage: Node = _player.get_node_or_null(^"Rage")
	if rage != null and rage.has_method(&"register_parry"):
		rage.call(&"register_parry")
		rage.call(&"mark_cold_read", who)
	var gun: Node = _camera.get_node_or_null(^"MultiF")
	if gun != null:
		gun.call(&"refill_mag")
	HurtboxScript.hit_stop(get_tree(), Tune.data.parry_hitstop_s, Tune.data.parry_hitstop_time_scale)
	parry_succeeded.emit(who)
	# the bus signal belongs to lane core; forwarded as soon as it is declared
	if Events.has_signal(BUS_SIGNAL):
		Events.emit_signal(BUS_SIGNAL, who)


## Flags a parried enemy for `SatchelDrops` while its stagger lasts.
func _mark_parry_staggered(who: Node3D) -> void:
	if who == null or not who.has_method(&"is_staggered") or not who.call(&"is_staggered"):
		return
	who.set_meta(AttackScript.PARRY_STAGGER_META, true)
	if who.has_signal(&"stagger_ended") and not who.is_connected(&"stagger_ended", _clear_mark.bind(who)):
		who.connect(&"stagger_ended", _clear_mark.bind(who), CONNECT_ONE_SHOT)


func _clear_mark(who: Node) -> void:
	if is_instance_valid(who):
		who.remove_meta(AttackScript.PARRY_STAGGER_META)


## Hits everything damageable in the short cone ahead, once each.
func _strike_melee() -> void:
	var shape := SphereShape3D.new()
	shape.radius = Tune.data.melee_range_m
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, _player.global_position + Vector3.UP * CHEST_M)
	query.collide_with_areas = true
	query.exclude = [_player.get_rid()]
	var done: Array[Node] = []
	for found: Dictionary in _player.get_world_3d().direct_space_state.intersect_shape(query, 32):
		var collider: Node3D = found["collider"] as Node3D
		if collider == null:
			continue
		var target: Node = DamageTargets.of(collider)
		if target == null or done.has(target) or not _in_cone(target as Node3D) \
				or _is_walled_off(target as Node3D):
			continue
		done.append(target)
		_hit_with_blade(target as Node3D)


func _in_cone(target: Node3D) -> bool:
	if target == null:
		return false
	var to: Vector3 = target.global_position - _player.global_position
	to.y = 0.0
	if to.length_squared() < TIME_EPSILON:
		return true
	return rad_to_deg(_forward().angle_to(to)) <= Tune.data.melee_cone_deg * 0.5


func _is_walled_off(target: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
			_player.global_position + Vector3.UP * CHEST_M, target.global_position + Vector3.UP * CHEST_M)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider: Node = hit["collider"]
	return collider != target and not target.is_ancestor_of(collider)


func _hit_with_blade(target: Node3D) -> void:
	var amount: float = Tune.data.melee_damage
	var health: DamageableScript = DamageableScript.find_on(target)
	var dealt: float = amount
	if health != null:
		dealt = health.damage_for(amount)
	elif target.has_method(&"damage_for"):
		dealt = target.call(&"damage_for", amount)
	# decided before the damage: a swing never interrupts a cyan attack
	var staggers: bool = _can_stagger(target)
	Events.hit_landed.emit(target, target.global_position + Vector3.UP * CHEST_M,
			-_forward(), dealt, false, false)
	if target.has_method(&"apply_damage"):
		target.call(&"apply_damage", amount, _player)
	else:
		health.apply_damage(amount, _player)
	if staggers and is_instance_valid(target):
		target.call(&"apply_stagger", Tune.data.melee_stagger_s, 1.0)
	melee_landed.emit(target)


## Fodder only, and not one that is winding up a parryable attack.
func _can_stagger(target: Node) -> bool:
	if not target.has_method(&"apply_stagger") or AttackScript.is_attacking(target):
		return false
	if target.has_method(&"is_parry_tell_active") and target.call(&"is_parry_tell_active"):
		return false
	return target.has_method(&"get_effective_max_health") \
			and target.call(&"get_effective_max_health") <= Tune.data.melee_stagger_max_health


## Placeholder forearm blade, until the viewmodel exists.
func _build_blade() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.05, 0.09, 0.55)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.75, 0.76, 0.8)
	material.metallic = 0.6
	material.roughness = 0.35
	mesh.material = material
	var blade := MeshInstance3D.new()
	blade.mesh = mesh
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blade.position = Vector3(0.0, 0.0, -0.25)
	_blade = Node3D.new()
	_blade.name = "ParryBlade"
	_blade.add_child(blade)
	_blade.visible = false
	_camera.add_child.call_deferred(_blade)


func _animate_blade() -> void:
	if _blade_tween != null:
		_blade_tween.kill()
	_blade.visible = true
	_blade.position = Vector3(-0.38, -0.22, -0.45)
	_blade.rotation = Vector3(0.1, -0.2, 0.9)
	_blade_tween = create_tween()
	_blade_tween.set_parallel(true)
	_blade_tween.tween_property(_blade, ^"position", Vector3(0.16, -0.12, -0.55), Tune.data.melee_connect_s)
	_blade_tween.tween_property(_blade, ^"rotation", Vector3(0.0, 1.0, 0.5), Tune.data.melee_connect_s)
	_blade_tween.chain().tween_interval(Tune.data.melee_connect_s)
	_blade_tween.chain().tween_callback(_blade.hide)


func _on_rage_activated() -> void:
	rage_active = true


func _on_rage_ended() -> void:
	rage_active = false
