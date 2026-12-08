class_name JackalClaw
extends CharacterBody3D
## Jackal Claw (fodder A, Level 1) — melee swarm rusher from council D-001 Proposal A.
## Rushes slightly slower than player run speed, fans into a front half-ring in packs,
## respects the global melee attack-token cap, and executes a parryable 2-swipe claw combo
## with a ~0.5 s electric cyan (`#36f0ff`) tell on each swipe.
## Distinct hot amber (`#ffb21f`) mask hitbox deals `weakpoint_multiplier` (×2.5) and
## emits `Events.hit_landed(..., is_weakpoint=true)` + `Events.enemy_killed(self, by_weakpoint)`.

const MeleeTokenPoolScript := preload("res://enemies/base/melee_token_pool.gd")
const JackalClawVisualScript := preload("res://enemies/jackal_claw/jackal_claw_visual.gd")
const WeakpointHitboxScript := preload("res://enemies/base/weakpoint_hitbox.gd")

const GROUP_ENEMIES := &"enemies"
const GROUP_JACKAL_CLAW := &"jackal_claw"
const DEAD_BELOW := 0.001
const NAV_REFRESH_S := 0.15
const TELL_YAW_LOCK_TAIL_S := 0.12
const PACK_COHESION_RANGE_M := 30.0
const SLOT_ARRIVE_TOLERANCE_M := 0.35
const SWIPE_FRONT_DOT_MIN := 0.25

enum State {
	CHASE,
	SWIPE_1_TELL,
	SWIPE_1_ACTIVE,
	COMBO_GAP,
	SWIPE_2_TELL,
	SWIPE_2_ACTIVE,
	RECOVERY,
	STAGGERED,
	DEAD,
}

signal damaged(amount: float, source: Node, is_weakpoint: bool)
signal died(source: Node, by_weakpoint: bool)
signal swipe_tell_started(swipe_index: int, duration_s: float)
signal swipe_tell_ended(swipe_index: int, parried: bool)
signal swipe_struck(swipe_index: int, hit_target: bool)
signal parried(parrier: Node, stagger_s: float)
signal stagger_ended()

## Optional explicit target node; if empty, auto-discovers `Player` in the active scene tree.
@export var target_path: NodePath = NodePath("")
## Disables autonomous movement/attacking when false (useful for staged inspection).
@export var ai_enabled: bool = true

var max_health: float = 60.0
var health: float = 60.0
var is_dead: bool = false
var is_staggered: bool = false

var _state: State = State.CHASE
var _state_timer: float = 0.0
var _state_duration: float = 0.0
var _attack_cooldown: float = 0.0
var _nav_refresh_left: float = 0.0
var _current_swipe_index: int = 0
var _swipe_hit_checked: bool = false
var _target: Node3D
var _last_slot_position: Vector3 = Vector3.ZERO
var _knockback_velocity: Vector3 = Vector3.ZERO

@onready var _nav_agent: NavigationAgent3D = %NavAgent
@onready var _visual: JackalClawVisualScript = %VisualRoot as JackalClawVisualScript
@onready var _mask_hitbox: WeakpointHitboxScript = %MaskHitbox as WeakpointHitboxScript
@onready var _body_collider: CollisionShape3D = %BodyCollision
@onready var _mask_collider: CollisionShape3D = %MaskCollision


func _ready() -> void:
	add_to_group(GROUP_ENEMIES)
	add_to_group(GROUP_JACKAL_CLAW)
	max_health = Tune.data.jackal_claw_max_health
	health = max_health
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		_target = _find_player_target()
	_last_slot_position = global_position
	Events.explosion.connect(_on_explosion)


func _exit_tree() -> void:
	MeleeTokenPoolScript.release_token(self)
	if Events.explosion.is_connected(_on_explosion):
		Events.explosion.disconnect(_on_explosion)


func _physics_process(delta: float) -> void:
	var tune := Tune.data
	if not is_on_floor():
		velocity.y -= tune.jackal_claw_gravity_mps2 * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	if is_dead:
		velocity.x = move_toward(velocity.x, 0.0, tune.jackal_claw_accel_mps2 * delta)
		velocity.z = move_toward(velocity.z, 0.0, tune.jackal_claw_accel_mps2 * delta)
		move_and_slide()
		if _visual != null:
			_visual.update_pose(delta, 0.0)
		return

	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)

	if not is_instance_valid(_target):
		_target = _find_player_target()

	if ai_enabled:
		_tick_state_machine(delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, tune.jackal_claw_accel_mps2 * delta)
		velocity.z = move_toward(velocity.z, 0.0, tune.jackal_claw_accel_mps2 * delta)

	if _knockback_velocity.length_squared() > 0.0001:
		velocity += _knockback_velocity
		_knockback_velocity = Vector3.ZERO

	move_and_slide()

	if _visual != null:
		var flat_speed: float = Vector2(velocity.x, velocity.z).length()
		var speed_ratio: float = flat_speed / maxf(0.1, tune.jackal_claw_run_speed)
		_visual.update_pose(delta, speed_ratio)


## Assigns the pursuit/combat target explicitly (used by spawners, proof scenes, and tests).
func set_target(node: Node3D) -> void:
	_target = node


## Returns the current target node, if any.
func get_target() -> Node3D:
	return _target


## Returns the active AI state enum value.
func get_state() -> State:
	return _state


## Returns `1` or `2` during a swipe tell/strike, or `0` outside active swipes.
func get_current_swipe_index() -> int:
	return _current_swipe_index


## Returns `true` while the electric cyan (`#36f0ff`) parryable swipe tell is active.
func is_cyan_tell_active() -> bool:
	return _state == State.SWIPE_1_TELL or _state == State.SWIPE_2_TELL


## Parryable hook (D-001 / Task #125): true during either swipe's cyan tell or active strike.
func is_parryable() -> bool:
	return (
		_state == State.SWIPE_1_TELL
		or _state == State.SWIPE_1_ACTIVE
		or _state == State.SWIPE_2_TELL
		or _state == State.SWIPE_2_ACTIVE
	)


## Parryable hook: interrupts the current swipe combo, releases the melee token, and staggers
## for `Tune.data.parry_stagger_s` (1.5 s) with extra weakpoint vulnerability.
func try_parry(parrier: Node = null) -> bool:
	if is_dead or not is_parryable():
		return false
	var interrupted_swipe: int = _current_swipe_index
	var was_tell: bool = is_cyan_tell_active()
	MeleeTokenPoolScript.release_token(self)
	_current_swipe_index = 0
	_swipe_hit_checked = false
	_state = State.STAGGERED
	is_staggered = true
	_state_duration = Tune.data.parry_stagger_s
	_state_timer = _state_duration
	_attack_cooldown = Tune.data.jackal_claw_attack_cooldown_s
	if _visual != null:
		_visual.set_swipe_tell(false, interrupted_swipe, 0.0)
		_visual.set_swipe_strike(false, interrupted_swipe, 0.0)
		_visual.set_staggered(true)
	if was_tell:
		swipe_tell_ended.emit(interrupted_swipe, true)
	parried.emit(parrier, _state_duration)
	return true


## Computes damage that a hit of `amount` would deal, without modifying health.
func damage_for(amount: float, is_weakpoint: bool = false) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var mult: float = 1.0
	if is_weakpoint:
		mult = Tune.data.weakpoint_multiplier
		if is_staggered:
			mult *= Tune.data.parry_weakpoint_mult
	return minf(health, amount * mult)


## Applies damage from a body hit (`is_weakpoint = false`) or mask weakpoint hit (`is_weakpoint = true`).
## Emits `Events.hit_landed` with `is_weakpoint`, `damaged`, and on kill `died` + `Events.enemy_killed`.
func apply_damage(
	amount: float,
	source: Node = null,
	is_weakpoint: bool = false,
	hit_point: Vector3 = Vector3.ZERO,
	hit_normal: Vector3 = Vector3.UP,
) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var dealt: float = damage_for(amount, is_weakpoint)
	if dealt <= 0.0:
		return 0.0
	var resolved_point: Vector3 = hit_point
	if resolved_point == Vector3.ZERO:
		resolved_point = _mask_hitbox.global_position if (is_weakpoint and _mask_hitbox != null) else global_position + Vector3(0.0, 1.0, 0.0)

	health = maxf(0.0, health - dealt)
	if health < DEAD_BELOW:
		health = 0.0

	Events.hit_landed.emit(self, resolved_point, hit_normal, dealt, is_weakpoint, false)
	damaged.emit(dealt, source, is_weakpoint)
	if _visual != null:
		_visual.trigger_hit_flash(is_weakpoint)

	if health <= 0.0 and not is_dead:
		_die(source, is_weakpoint)
	return dealt


## Applies an instant velocity impulse (e.g., from satchel explosions or Rage Burst).
func apply_knockback(impulse: Vector3) -> void:
	if is_dead:
		return
	_knockback_velocity += impulse


## Returns the world-space half-ring slot position assigned to this Claw around its target.
func get_ring_slot_position() -> Vector3:
	if not is_instance_valid(_target):
		return global_position
	_last_slot_position = _compute_half_ring_slot()
	return _last_slot_position


## Forces the visual and state directly into a swipe tell for proof/inspection scenes.
func start_combo_now() -> bool:
	if is_dead or is_staggered:
		return false
	if not MeleeTokenPoolScript.request_token(self):
		return false
	_enter_swipe_tell(1)
	return true


func _tick_state_machine(delta: float) -> void:
	match _state:
		State.CHASE:
			_tick_chase(delta)
		State.SWIPE_1_TELL:
			_tick_swipe_tell(delta, 1, State.SWIPE_1_ACTIVE)
		State.SWIPE_1_ACTIVE:
			_tick_swipe_active(delta, 1, State.COMBO_GAP)
		State.COMBO_GAP:
			_tick_combo_gap(delta)
		State.SWIPE_2_TELL:
			_tick_swipe_tell(delta, 2, State.SWIPE_2_ACTIVE)
		State.SWIPE_2_ACTIVE:
			_tick_swipe_active(delta, 2, State.RECOVERY)
		State.RECOVERY:
			_tick_recovery(delta)
		State.STAGGERED:
			_tick_staggered(delta)
		State.DEAD:
			pass


func _tick_chase(delta: float) -> void:
	var tune := Tune.data
	if not is_instance_valid(_target):
		_steer_horizontal(Vector3.ZERO, delta)
		return

	var to_target: Vector3 = _target.global_position - global_position
	var flat_to_target := Vector3(to_target.x, 0.0, to_target.z)
	var dist_to_target: float = flat_to_target.length()

	# Check whether we can initiate the 2-swipe combo (range + cooldown + on-screen + melee token).
	if (
		_attack_cooldown <= 0.0
		and dist_to_target <= tune.jackal_claw_attack_range_m
		and _is_allowed_to_start_attack()
		and MeleeTokenPoolScript.request_token(self)
	):
		_enter_swipe_tell(1)
		return

	var slot_pos: Vector3 = _compute_half_ring_slot()
	_last_slot_position = slot_pos
	var move_goal: Vector3 = _resolve_navigation_waypoint(slot_pos, delta)
	var to_goal := Vector3(move_goal.x - global_position.x, 0.0, move_goal.z - global_position.z)
	var dist_to_slot: float = Vector2(slot_pos.x - global_position.x, slot_pos.z - global_position.z).length()

	var desired_dir := Vector3.ZERO
	if dist_to_slot > SLOT_ARRIVE_TOLERANCE_M and to_goal.length_squared() > 0.0004:
		desired_dir = to_goal.normalized()

	var separation: Vector3 = _compute_pack_separation()
	var combined: Vector3 = desired_dir + separation
	var desired_vel := Vector3.ZERO
	if combined.length_squared() > 0.0004:
		var speed_scale: float = 1.0
		if dist_to_slot <= SLOT_ARRIVE_TOLERANCE_M:
			# Holding half-ring slot: only apply gentle separation nudge.
			speed_scale = clampf(separation.length(), 0.0, 0.45)
		desired_vel = combined.normalized() * (tune.jackal_claw_run_speed * speed_scale)

	_steer_horizontal(desired_vel, delta)
	if flat_to_target.length_squared() > 0.001:
		_face_direction(flat_to_target.normalized(), delta)


func _enter_swipe_tell(swipe_index: int) -> void:
	_state = State.SWIPE_1_TELL if swipe_index == 1 else State.SWIPE_2_TELL
	_current_swipe_index = swipe_index
	_swipe_hit_checked = false
	_state_duration = Tune.data.jackal_claw_swipe_tell_s
	_state_timer = _state_duration
	if _visual != null:
		_visual.set_swipe_tell(true, swipe_index, 0.0)
	swipe_tell_started.emit(swipe_index, _state_duration)


func _tick_swipe_tell(delta: float, swipe_index: int, next_state: State) -> void:
	_steer_horizontal(Vector3.ZERO, delta)
	# Track target yaw early in wind-up, then lock in final 0.12 s so sidestepping works fairly.
	if is_instance_valid(_target) and _state_timer > TELL_YAW_LOCK_TAIL_S:
		var flat_to_target := Vector3(
			_target.global_position.x - global_position.x,
			0.0,
			_target.global_position.z - global_position.z,
		)
		if flat_to_target.length_squared() > 0.001:
			_face_direction(flat_to_target.normalized(), delta)

	_state_timer -= delta
	var progress: float = 1.0 - clampf(_state_timer / maxf(0.001, _state_duration), 0.0, 1.0)
	if _visual != null:
		_visual.set_swipe_tell(true, swipe_index, progress)

	if _state_timer <= 0.0:
		swipe_tell_ended.emit(swipe_index, false)
		_state = next_state
		_state_duration = Tune.data.jackal_claw_swipe_active_s
		_state_timer = _state_duration
		_swipe_hit_checked = false
		if _visual != null:
			_visual.set_swipe_strike(true, swipe_index, 0.0)


func _tick_swipe_active(delta: float, swipe_index: int, next_state: State) -> void:
	var tune := Tune.data
	var forward := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z)
	if forward.length_squared() > 0.0001:
		forward = forward.normalized()
	_steer_horizontal(forward * tune.jackal_claw_lunge_speed_mps, delta)

	if not _swipe_hit_checked:
		_swipe_hit_checked = true
		var did_hit: bool = _try_hit_target()
		swipe_struck.emit(swipe_index, did_hit)

	_state_timer -= delta
	var progress: float = 1.0 - clampf(_state_timer / maxf(0.001, _state_duration), 0.0, 1.0)
	if _visual != null:
		_visual.set_swipe_strike(true, swipe_index, progress)

	if _state_timer <= 0.0:
		if _visual != null:
			_visual.set_swipe_strike(false, swipe_index, 0.0)
		_state = next_state
		if next_state == State.COMBO_GAP:
			_state_duration = tune.jackal_claw_combo_gap_s
			_state_timer = _state_duration
		else:
			MeleeTokenPoolScript.release_token(self)
			_current_swipe_index = 0
			_state_duration = tune.jackal_claw_recovery_s
			_state_timer = _state_duration
			_attack_cooldown = tune.jackal_claw_attack_cooldown_s


func _tick_combo_gap(delta: float) -> void:
	_steer_horizontal(Vector3.ZERO, delta)
	if is_instance_valid(_target):
		var flat_to_target := Vector3(
			_target.global_position.x - global_position.x,
			0.0,
			_target.global_position.z - global_position.z,
		)
		if flat_to_target.length_squared() > 0.001:
			_face_direction(flat_to_target.normalized(), delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_enter_swipe_tell(2)


func _tick_recovery(delta: float) -> void:
	_steer_horizontal(Vector3.ZERO, delta)
	if is_instance_valid(_target):
		var flat_to_target := Vector3(
			_target.global_position.x - global_position.x,
			0.0,
			_target.global_position.z - global_position.z,
		)
		if flat_to_target.length_squared() > 0.001:
			_face_direction(flat_to_target.normalized(), delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_state = State.CHASE


func _tick_staggered(delta: float) -> void:
	_steer_horizontal(Vector3.ZERO, delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		is_staggered = false
		_state = State.CHASE
		if _visual != null:
			_visual.set_staggered(false)
		stagger_ended.emit()


func _try_hit_target() -> bool:
	if not is_instance_valid(_target):
		return false
	var tune := Tune.data
	var to_target: Vector3 = _target.global_position - global_position
	var flat := Vector3(to_target.x, 0.0, to_target.z)
	var dist: float = flat.length()
	if dist > tune.jackal_claw_hit_reach_m or absf(to_target.y) > 2.0:
		return false
	var forward := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z).normalized()
	if dist > 0.05 and forward.dot(flat.normalized()) < SWIPE_FRONT_DOT_MIN:
		return false
	if _target.has_method(&"apply_damage"):
		_target.call(&"apply_damage", tune.jackal_claw_swipe_damage, self)
		return true
	return false


func _die(source: Node, by_weakpoint: bool) -> void:
	is_dead = true
	is_staggered = false
	var was_tell: bool = is_cyan_tell_active()
	var prev_swipe: int = _current_swipe_index
	_current_swipe_index = 0
	_state = State.DEAD
	MeleeTokenPoolScript.release_token(self)
	if _body_collider != null:
		_body_collider.set_deferred(&"disabled", true)
	if _mask_collider != null:
		_mask_collider.set_deferred(&"disabled", true)
	if _visual != null:
		_visual.play_death(by_weakpoint)
	if was_tell:
		swipe_tell_ended.emit(prev_swipe, false)
	died.emit(source, by_weakpoint)
	Events.enemy_killed.emit(self, by_weakpoint)


func _compute_half_ring_slot() -> Vector3:
	var tune := Tune.data
	var target_pos: Vector3 = _target.global_position
	var pack: Array[JackalClaw] = _gather_packmates()
	if pack.size() <= 1:
		var direct := Vector3(global_position.x - target_pos.x, 0.0, global_position.z - target_pos.z)
		var dir: Vector3 = direct.normalized() if direct.length_squared() > 0.001 else _target_front_axis()
		return Vector3(target_pos.x, global_position.y, target_pos.z) + dir * tune.jackal_claw_ring_radius_m

	var center_axis: Vector3 = _ring_center_axis(pack, target_pos)
	var right_axis: Vector3 = Vector3.UP.cross(center_axis).normalized()
	if right_axis.length_squared() < 0.001:
		right_axis = Vector3.RIGHT

	# Sort packmates smoothly by signed angle around `center_axis` so slots never cross over.
	var entries: Array[Dictionary] = []
	for mate: JackalClaw in pack:
		var rel := Vector3(mate.global_position.x - target_pos.x, 0.0, mate.global_position.z - target_pos.z)
		var angle: float = 0.0
		if rel.length_squared() > 0.0004:
			var rel_dir: Vector3 = rel.normalized()
			angle = atan2(center_axis.cross(rel_dir).y, center_axis.dot(rel_dir))
		var lateral: float = right_axis.dot(rel)
		entries.append({
			"node": mate,
			"angle": angle,
			"lateral": lateral,
			"id": mate.get_instance_id(),
		})
	entries.sort_custom(_sort_pack_entry)

	var my_idx: int = 0
	for i: int in entries.size():
		if entries[i]["node"] == self:
			my_idx = i
			break

	var half_arc_rad: float = deg_to_rad(tune.jackal_claw_ring_half_arc_deg)
	var t: float = float(my_idx) / float(maxi(1, entries.size() - 1))
	var slot_angle: float = lerpf(-half_arc_rad, half_arc_rad, t)
	var slot_dir: Vector3 = center_axis.rotated(Vector3.UP, slot_angle).normalized()
	return Vector3(target_pos.x, global_position.y, target_pos.z) + slot_dir * tune.jackal_claw_ring_radius_m


func _ring_center_axis(pack: Array[JackalClaw], target_pos: Vector3) -> Vector3:
	# If the target is a live Player with an active camera, fan across the player's front view.
	var cam: Camera3D = _get_target_camera()
	if cam != null and cam.current:
		return _target_front_axis()
	# Otherwise (headless tests or fixed rig cameras), center the half-ring on the pack's approach side.
	var centroid := Vector3.ZERO
	for mate: JackalClaw in pack:
		centroid += mate.global_position
	centroid /= float(pack.size())
	var from_target := Vector3(centroid.x - target_pos.x, 0.0, centroid.z - target_pos.z)
	if from_target.length_squared() > 0.01:
		return from_target.normalized()
	return _target_front_axis()


func _target_front_axis() -> Vector3:
	var f := Vector3(-_target.global_basis.z.x, 0.0, -_target.global_basis.z.z)
	if f.length_squared() > 0.0001:
		return f.normalized()
	return Vector3.FORWARD


func _gather_packmates() -> Array[JackalClaw]:
	var result: Array[JackalClaw] = []
	var tree: SceneTree = get_tree()
	if tree == null:
		result.append(self)
		return result
	var target_pos: Vector3 = _target.global_position
	for node: Node in tree.get_nodes_in_group(GROUP_JACKAL_CLAW):
		if not (node is JackalClaw):
			continue
		var mate: JackalClaw = node as JackalClaw
		if mate.is_dead or not mate.is_inside_tree():
			continue
		if mate.global_position.distance_to(target_pos) <= PACK_COHESION_RANGE_M:
			result.append(mate)
	if not result.has(self):
		result.append(self)
	return result


func _compute_pack_separation() -> Vector3:
	var tune := Tune.data
	var sep_radius: float = tune.jackal_claw_separation_radius_m
	var push := Vector3.ZERO
	var tree: SceneTree = get_tree()
	if tree == null or sep_radius <= 0.0:
		return push
	for node: Node in tree.get_nodes_in_group(GROUP_JACKAL_CLAW):
		if node == self or not (node is JackalClaw):
			continue
		var mate: JackalClaw = node as JackalClaw
		if mate.is_dead or not mate.is_inside_tree():
			continue
		var diff := Vector3(global_position.x - mate.global_position.x, 0.0, global_position.z - mate.global_position.z)
		var d: float = diff.length()
		if d < sep_radius:
			var away: Vector3
			if d > 0.001:
				away = diff / d
			else:
				# Deterministic lateral tie-break if two packmates spawn on identical coordinates.
				var sign_x: float = 1.0 if get_instance_id() > mate.get_instance_id() else -1.0
				away = Vector3(sign_x, 0.0, 0.0)
			var strength: float = (sep_radius - d) / sep_radius
			push += away * (strength * tune.jackal_claw_separation_weight)
	return push


func _resolve_navigation_waypoint(goal: Vector3, delta: float) -> Vector3:
	if _nav_agent == null or not is_inside_tree():
		return goal
	var nav_map: RID = _nav_agent.get_navigation_map()
	if not nav_map.is_valid() or NavigationServer3D.map_get_regions(nav_map).is_empty():
		return goal
	_nav_refresh_left -= delta
	if _nav_refresh_left <= 0.0 or _nav_agent.target_position.distance_squared_to(goal) > 0.16:
		_nav_agent.target_position = goal
		_nav_refresh_left = NAV_REFRESH_S
	if _nav_agent.is_navigation_finished():
		return goal
	return _nav_agent.get_next_path_position()


func _is_allowed_to_start_attack() -> bool:
	var cam: Camera3D = _get_target_camera()
	if cam == null or not cam.current:
		return true
	return cam.is_position_in_frustum(global_position + Vector3(0.0, 1.0, 0.0))


func _get_target_camera() -> Camera3D:
	if not is_instance_valid(_target):
		return null
	return _target.get_node_or_null(^"Camera") as Camera3D


func _steer_horizontal(desired_vel: Vector3, delta: float) -> void:
	var accel: float = Tune.data.jackal_claw_accel_mps2 * delta
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.move_toward(Vector3(desired_vel.x, 0.0, desired_vel.z), accel)
	velocity.x = flat.x
	velocity.z = flat.z


func _face_direction(flat_dir: Vector3, delta: float) -> void:
	var target_yaw: float = atan2(-flat_dir.x, -flat_dir.z)
	var diff: float = wrapf(target_yaw - rotation.y, -PI, PI)
	var max_step: float = Tune.data.jackal_claw_turn_speed_rad * delta
	rotation.y = wrapf(rotation.y + clampf(diff, -max_step, max_step), -PI, PI)


func _find_player_target() -> Node3D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var by_group: Node3D = tree.get_first_node_in_group(&"player") as Node3D
	if by_group != null:
		return by_group
	var current_scene: Node = tree.current_scene
	if current_scene != null:
		var found: Node = current_scene.find_child("Player", true, false)
		if found is Node3D:
			return found as Node3D
	return null


func _on_explosion(origin: Vector3, radius: float, force: float, _source: Node) -> void:
	if is_dead or radius <= 0.0:
		return
	var offset: Vector3 = global_position - origin
	var dist: float = offset.length()
	if dist >= radius:
		return
	var falloff: float = 1.0 - (dist / radius)
	var dir: Vector3 = offset.normalized() if dist > 0.01 else Vector3.UP
	apply_knockback((dir + Vector3(0.0, 0.4, 0.0)).normalized() * (force * falloff))


static func _sort_pack_entry(a: Dictionary, b: Dictionary) -> bool:
	var angle_a: float = float(a["angle"])
	var angle_b: float = float(b["angle"])
	if not is_equal_approx(angle_a, angle_b):
		return angle_a < angle_b
	var lat_a: float = float(a["lateral"])
	var lat_b: float = float(b["lateral"])
	if not is_equal_approx(lat_a, lat_b):
		return lat_a < lat_b
	return int(a["id"]) < int(b["id"])
