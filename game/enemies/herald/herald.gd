class_name Herald
extends "res://enemies/base/enemy_base.gd"
## Herald (D-001 force multiplier, debuts Level 4, #442): a gaunt ~3.5 m preacher on piston stilts
## that hangs back 14-19 m behind its allies and wires up to 3 nearby ground enemies (never Kites)
## with cables. A cabled ally takes `Tune.data.herald_cabled_body_scale` (25%) of body and blast
## damage and full weakpoint damage (through `EnemyBase.body_damage_scale`), wears a violet shield
## (`HeraldShieldFx`, #2254) and moves and attacks a little faster. Each cable is a visible
## tether from the horns to the ally; one is re-cast `herald_recable_delay_s` after a cabled ally died.
## The horn crown (amber, `CrownHitbox`) breaks after 375 weakpoint damage (5 pistol shots): every cable snaps for
## good and the ex-cabled allies get a 2 s feedback stagger. A Rage Burst snaps the cables for 4 s;
## they come back afterwards while the crown is intact. Close horn blast: player within 4 m ->
## 0.7 s dust-ring tell -> knockback + light damage. Never parryable. At most 1 Herald alive.

const HeraldVisualScript := preload("res://enemies/herald/herald_visual.gd")

const HeraldCableScript := preload("res://enemies/herald/herald_cable.gd")
const HeraldShieldFxScript := preload("res://enemies/herald/herald_shield_fx.gd")
## Ally cooldowns (claw, brute, pouncer) the cable winds down faster (#2254).
const ALLY_COOLDOWNS: Array[StringName] = [
	&"_attack_cooldown", &"_cooldown_left", &"_melee_cooldown_left", &"_charge_cooldown_left"]
## Faster than this an ally is charging or leaping: the cable adds nothing then.
const BOOST_MAX_SPEED_MPS := 10.5
const GROUP_ENEMIES := &"enemies"
const GROUP_HERALD := &"herald"
const GROUP_KITE := &"scrap_kite"
const GROUP_BRUTE := &"brute"
const CROWN_ID := &"horn_crown"
const CABLE_COLOR := Color(0.851, 0.8, 1.0, 1.0) # pale violet-white #d9ccff, never cyan
const DUST_COLOR := Color(0.78, 0.68, 0.52, 0.8)
const NAV_REFRESH_S := 0.2
## Height of the line the horn blast is checked along (chest height, see `_blast_blocked_by_wall`).
const BLAST_LINE_HEIGHT_M := 0.9
const CABLE_SCAN_S := 0.25
const LINE_MARGIN_M := 1.0
const CABLE_RADIUS_M := 0.05
const BACKOFF_SPEED_SCALE := 0.8
const META_PREV_SCALE := &"herald_prev_body_scale"
## Rage Burst reach (#1583): a body counts from its feet + 1 m, and a ray skips at most this many non-world colliders.
const BURST_BODY_CENTRE_M := 1.0
const BURST_RAY_MAX_STEPS := 8

enum State {
	HOLD,
	BLAST_TELL,
	BLAST_RECOVER,
	STAGGERED,
	DEAD,
}

## A cable went out to `ally`.
signal cable_attached(ally: Node)
## A cable to `ally` was removed. `reason`: &"died", &"stretched", &"crown_broken", &"burst",
## &"herald_died" or &"invalid".
signal cable_removed(ally: Node, reason: StringName)
signal crown_broken()
signal blast_tell_started(duration_s: float)
signal blast_fired(hit_target: bool)

@export var target_path: NodePath = NodePath("")
## Disables autonomous movement, blast and automatic cabling when false (staged inspection, tests).
@export var ai_enabled: bool = true

var _state: State = State.HOLD
var _state_timer: float = 0.0
var _blast_cooldown_left: float = 0.0
var _blasts_fired: int = 0
var _tells_started: int = 0
var _crown_is_broken: bool = false
var _first_cast_left: float = 0.0
var _recable_wait_left: float = 0.0
var _burst_snap_left: float = 0.0
var _scan_left: float = 0.0
var _cabled: Array[Node] = []
var _lines: Dictionary = {} # ally -> MeshInstance3D
var _cable_mat: StandardMaterial3D
var _target: Node3D
var _ai_velocity: Vector3 = Vector3.ZERO
var _nav_refresh_left: float = 0.0
var _dust_ring: MeshInstance3D
var _rejected_duplicate: bool = false
var _shield_fx: HeraldShieldFxScript

@onready var _nav_agent: NavigationAgent3D = %NavAgent
@onready var _visual: HeraldVisualScript = %VisualRoot as HeraldVisualScript
@onready var _crown_hitbox: Node = %CrownHitbox


## Herald nodes currently alive in `tree` (rejected duplicates and dead ones don't count).
static func count_alive(tree: SceneTree) -> int:
	var n: int = 0
	if tree == null:
		return 0
	for h: Node in tree.get_nodes_in_group(GROUP_HERALD):
		if is_instance_valid(h) and not h.is_queued_for_deletion() and not bool(h.get(&"is_dead")):
			n += 1
	return n


const DEATH_FREE_S := 3.5


func _ready() -> void:
	auto_cleanup_on_death = false
	if max_health <= 0.0:
		max_health = Tune.data.herald_max_health
	# Max 1 Herald alive: a second one never spawns (it is removed again straight away).
	_rejected_duplicate = count_alive(get_tree()) > 0
	if not _rejected_duplicate:
		add_to_group(GROUP_HERALD)
		add_to_group(GROUP_ENEMIES)
	super._ready()
	if _rejected_duplicate:
		_die(null, false)
		queue_free()
		return
	if body_meshes.is_empty() and _visual != null:
		body_meshes.assign(_visual.get_body_meshes())
	if _crown_hitbox != null:
		_crown_hitbox.set(&"weakpoint_id", CROWN_ID)
		_crown_hitbox.set(&"break_health", Tune.data.herald_crown_break_damage)
		_crown_hitbox.set(&"stays_weakpoint_when_broken", true)
		_crown_hitbox.connect(&"weakpoint_broken", _on_crown_hitbox_broken)
	_shield_fx = HeraldShieldFxScript.new()
	add_child(_shield_fx)
	_first_cast_left = Tune.data.herald_first_cast_s
	Events.rage_burst.connect(_on_rage_burst)
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		_target = _find_player_target()


func _exit_tree() -> void:
	if Events.rage_burst.is_connected(_on_rage_burst):
		Events.rage_burst.disconnect(_on_rage_burst)
	_clear_all_cables(&"herald_died", false)
	super._exit_tree()


func _physics_process(delta: float) -> void:
	if _rejected_duplicate:
		return
	if not is_dead:
		if _blast_cooldown_left > 0.0:
			_blast_cooldown_left = maxf(0.0, _blast_cooldown_left - delta)
		if not is_instance_valid(_target):
			_target = _find_player_target()
		_tick_cables(delta)
		_boost_allies(delta)
	super._physics_process(delta)
	if _visual != null:
		var speed_ratio: float = 0.0
		if not is_dead:
			speed_ratio = Vector2(velocity.x, velocity.z).length() / maxf(0.1, Tune.data.herald_walk_speed)
		_visual.update_pose(delta, speed_ratio)
	_update_cable_lines()


func get_effective_max_health() -> float:
	return max_health if max_health > 0.0 else Tune.data.herald_max_health


func set_target(node: Node3D) -> void:
	_target = node


func get_target() -> Node3D:
	return _target


func get_state() -> State:
	return _state


func get_visual() -> HeraldVisualScript:
	return _visual


func get_crown_hitbox() -> Node:
	return _crown_hitbox


func is_crown_broken() -> bool:
	return _crown_is_broken


func is_rejected_duplicate() -> bool:
	return _rejected_duplicate


## Cabled allies, in the order they were wired up.
func get_cabled_allies() -> Array[Node]:
	return _cabled


func get_cable_count() -> int:
	return _cabled.size()


func is_cabled(ally: Node) -> bool:
	return _cabled.has(ally)


## True while a Rage Burst keeps the cables snapped.
func is_burst_snapped() -> bool:
	return _burst_snap_left > 0.0


func get_shield_fx() -> HeraldShieldFxScript:
	return _shield_fx


func get_blasts_fired() -> int:
	return _blasts_fired


func get_blast_tells_started() -> int:
	return _tells_started


func is_blast_telling() -> bool:
	return _state == State.BLAST_TELL


## The horn blast is a push, never a parry window (D-001).
func is_parryable() -> bool:
	return false


## World position cables leave from (the horn crown).
func get_cable_origin() -> Vector3:
	if _visual != null:
		return _visual.get_crown_world_position()
	return global_position + Vector3(0.0, 3.15, 0.0)


## Whether `node` could be cabled right now: a living ground enemy that is not a Kite or a Herald,
## within `herald_cable_range_m`.
func is_eligible_ally(node: Node) -> bool:
	if node == self or not is_instance_valid(node) or node.is_queued_for_deletion():
		return false
	if not (node is Node3D) or not node.is_in_group(EnemyBase.ENEMY_GROUP):
		return false
	if node.is_in_group(GROUP_KITE) or node.is_in_group(GROUP_HERALD):
		return false
	if not (&"body_damage_scale" in node):
		return false
	if node.has_method(&"is_alive") and not bool(node.call(&"is_alive")):
		return false
	var d: float = (node as Node3D).global_position.distance_to(global_position)
	return d <= Tune.data.herald_cable_range_m


## Runs one cable pass immediately: drops invalid cables, then fills free slots (Brute first, then
## nearest to the player). Does nothing while the crown is broken or a Rage Burst keeps cables snapped.
func refresh_cables_now() -> void:
	_validate_cables()
	if is_dead or _crown_is_broken or _burst_snap_left > 0.0:
		return
	var free_slots: int = Tune.data.herald_max_cables - _cabled.size()
	if free_slots <= 0:
		return
	var candidates: Array[Node] = []
	for e: Node in get_tree().get_nodes_in_group(EnemyBase.ENEMY_GROUP):
		if not _cabled.has(e) and is_eligible_ally(e):
			candidates.append(e)
	var ref_pos: Vector3 = _target.global_position if is_instance_valid(_target) else global_position
	candidates.sort_custom(func(a: Node, b: Node) -> bool:
		var a_brute: bool = a.is_in_group(GROUP_BRUTE)
		var b_brute: bool = b.is_in_group(GROUP_BRUTE)
		if a_brute != b_brute:
			return a_brute
		return (a as Node3D).global_position.distance_squared_to(ref_pos) \
				< (b as Node3D).global_position.distance_squared_to(ref_pos))
	for i: int in mini(free_slots, candidates.size()):
		_attach_cable(candidates[i])


## Starts the horn-blast tell now (tests, proof scenes). Respects the cooldown, not the 4 m trigger.
func start_blast_now() -> bool:
	if is_dead or is_staggered() or _state != State.HOLD or _blast_cooldown_left > 0.0:
		return false
	return _begin_blast_tell()


func _compute_ai_velocity(delta: float) -> Vector3:
	if not ai_enabled:
		_steer(Vector3.ZERO, delta)
		return _ai_velocity
	match _state:
		State.HOLD:
			_tick_hold(delta)
		State.BLAST_TELL:
			_tick_blast_tell(delta)
		State.BLAST_RECOVER:
			_tick_blast_recover(delta)
		_:
			_steer(Vector3.ZERO, delta)
	return _ai_velocity


func _on_damaged(_amount: float, _source: Node, is_weakpoint: bool) -> void:
	if _visual != null:
		_visual.flash(is_weakpoint)


func _on_stagger_started(_duration_s: float, _extra_wp_mult: float) -> void:
	_cancel_blast()
	_state = State.STAGGERED
	_ai_velocity = Vector3.ZERO


func _on_stagger_ended() -> void:
	if not is_dead:
		_state = State.HOLD


func _on_died(_source: Node, by_weakpoint: bool) -> void:
	_cancel_blast()
	if _visual != null and not _rejected_duplicate:
		# The topple needs the whole body: keep it until the fall and pieces are done (#478).
		_visual.play_death(by_weakpoint)
	if not _rejected_duplicate:
		# Own cleanup (auto_cleanup_on_death is off): topple + pieces last ~1.2 s, freed by 3.5 s.
		get_tree().create_timer(DEATH_FREE_S).timeout.connect(queue_free)
	_state = State.DEAD
	_ai_velocity = Vector3.ZERO
	_clear_all_cables(&"herald_died", false)


# --- cables -----------------------------------------------------------------------------------

func _tick_cables(delta: float) -> void:
	if _burst_snap_left > 0.0:
		_burst_snap_left = maxf(0.0, _burst_snap_left - delta)
	if _recable_wait_left > 0.0:
		_recable_wait_left = maxf(0.0, _recable_wait_left - delta)
	if _first_cast_left > 0.0:
		_first_cast_left = maxf(0.0, _first_cast_left - delta)
	if not ai_enabled:
		return
	_scan_left -= delta
	if _scan_left > 0.0:
		return
	_scan_left = CABLE_SCAN_S
	if _first_cast_left > 0.0 or _recable_wait_left > 0.0:
		_validate_cables()
		return
	refresh_cables_now()


## Cabled allies cover a bit more ground each tick and their attacks come back sooner. Their tells
## are untouched, so parry and dodge windows stay the same.
func _boost_allies(delta: float) -> void:
	var extra_move: float = Tune.data.herald_cabled_speed_scale - 1.0
	var extra_cool: float = Tune.data.herald_cabled_attack_rate_scale - 1.0
	for ally: Node in _cabled:
		var body := ally as EnemyBase
		if body == null or not is_instance_valid(body) or body.is_dead or body.is_staggered():
			continue
		for cooldown: StringName in ALLY_COOLDOWNS:
			if cooldown in body:
				body.set(cooldown, maxf(0.0, float(body.get(cooldown)) - delta * extra_cool))
		var flat := Vector3(body.velocity.x, 0.0, body.velocity.z)
		if flat.length() > 0.1 and flat.length() <= BOOST_MAX_SPEED_MPS \
				and (not body.apply_gravity or body.is_on_floor()):
			body.move_and_collide(flat * extra_move * delta)


func _validate_cables() -> void:
	var break_d: float = Tune.data.herald_cable_break_m
	for ally: Node in _cabled.duplicate():
		if not is_instance_valid(ally) or ally.is_queued_for_deletion():
			_remove_cable(ally, &"invalid", false)
		elif (ally as Node3D).global_position.distance_to(global_position) > break_d:
			_remove_cable(ally, &"stretched", false)


func _attach_cable(ally: Node) -> void:
	_cabled.append(ally)
	if not ally.has_meta(META_PREV_SCALE):
		ally.set_meta(META_PREV_SCALE, float(ally.get(&"body_damage_scale")))
	ally.set(&"body_damage_scale", Tune.data.herald_cabled_body_scale)
	if ally.has_signal(&"died"):
		ally.connect(&"died", _on_ally_died.bind(ally))
	_lines[ally] = _make_line()
	if _visual != null:
		_visual.play_cast()
	cable_attached.emit(ally)


func _on_ally_died(_source: Node, _by_weakpoint: bool, ally: Node) -> void:
	if _cabled.has(ally):
		_remove_cable(ally, &"died", false)
		_recable_wait_left = Tune.data.herald_recable_delay_s


func _remove_cable(ally: Node, reason: StringName, stagger: bool) -> void:
	if not _cabled.has(ally):
		return
	_cabled.erase(ally)
	if is_instance_valid(ally):
		if ally.has_meta(META_PREV_SCALE):
			ally.set(&"body_damage_scale", float(ally.get_meta(META_PREV_SCALE)))
			ally.remove_meta(META_PREV_SCALE)
		for conn: Dictionary in ally.get_signal_connection_list(&"died"):
			var callable: Callable = conn["callable"]
			if callable.get_object() == self:
				ally.disconnect(&"died", callable)
	var line: Variant = _lines.get(ally)
	_lines.erase(ally)
	if line is HeraldCableScript and is_instance_valid(line):
		(line as HeraldCableScript).snap()
	if stagger and is_instance_valid(ally) and ally.has_method(&"apply_stagger"):
		ally.call(&"apply_stagger", Tune.data.herald_crown_break_stagger_s, 1.0)
	cable_removed.emit(ally, reason)


func _clear_all_cables(reason: StringName, stagger: bool) -> void:
	for ally: Node in _cabled.duplicate():
		_remove_cable(ally, reason, stagger)


func _on_crown_hitbox_broken(_weakpoint_id: StringName) -> void:
	if _crown_is_broken:
		return
	_crown_is_broken = true
	_clear_all_cables(&"crown_broken", true)
	if _visual != null:
		_visual.break_crown()
	crown_broken.emit()


func _on_rage_burst(burst_origin: Vector3, burst_radius: float) -> void:
	if is_dead or _crown_is_broken:
		return
	if not _burst_reaches_cables(burst_origin, burst_radius):
		return
	_burst_snap_left = Tune.data.herald_burst_snap_s
	_clear_all_cables(&"burst", false)


## A Burst snaps the cables only when its shockwave reaches the Herald or a cabled ally: within
## `radius` of `origin`, with no world geometry between `origin` and the body centre (#1583).
func _burst_reaches_cables(origin: Vector3, radius: float) -> bool:
	var bodies: Array[Node3D] = [self]
	for ally: Node in _cabled:
		if ally is Node3D and is_instance_valid(ally):
			bodies.append(ally as Node3D)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() else null
	for body: Node3D in bodies:
		var centre: Vector3 = body.global_position + Vector3.UP * BURST_BODY_CENTRE_M
		if origin.distance_to(centre) > radius:
			continue
		if space == null or _burst_ray_clear(space, origin, centre, body):
			return true
	return false


## Same idea as `rage_burst.gd` `_ray_clear`: only world geometry blocks; the body itself, other
## characters and areas do not.
func _burst_ray_clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, body: Node3D) -> bool:
	if from.distance_squared_to(to) < 0.0001:
		return true
	var exclude: Array[RID] = []
	for _i: int in BURST_RAY_MAX_STEPS:
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		query.exclude = exclude
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return true
		var hit_node := hit["collider"] as Node
		if hit_node == body or body.is_ancestor_of(hit_node):
			return true
		if hit_node is StaticBody3D or hit_node is CSGShape3D or hit_node is GridMap:
			return false
		exclude.append(hit["rid"] as RID)
	return true


func _make_line() -> MeshInstance3D:
	if _cable_mat == null:
		_cable_mat = HeraldCableScript.make_material()
	var line := HeraldCableScript.new()
	line.setup(_cable_mat, float(_lines.size()) * 0.37)
	line.set_endpoints(get_cable_origin(), _ally_anchor(_cabled.back() as Node3D))
	add_child(line)
	return line


func _update_cable_lines() -> void:
	if _lines.is_empty():
		return
	var from: Vector3 = get_cable_origin()
	for ally: Variant in _lines.keys():
		var line: Variant = _lines[ally]
		if not (line is HeraldCableScript) or not is_instance_valid(line) or not is_instance_valid(ally):
			continue
		var cable := line as HeraldCableScript
		cable.set_endpoints(from, _ally_anchor(ally as Node3D))
		var shield: Node = _shield_fx.get_shield(ally as Node) if _shield_fx != null else null
		if shield != null and cable.pulse_arriving():
			shield.call(&"flash", 0.55)


func _ally_anchor(ally: Node3D) -> Vector3:
	if ally.has_method(&"get_hit_center"):
		return (ally.call(&"get_hit_center") as Vector3) + Vector3(0.0, 0.5, 0.0)
	return ally.global_position + Vector3(0.0, 1.5, 0.0)


# --- horn blast -------------------------------------------------------------------------------

## The blast takes a melee attack token: refused while the pool is full or the Herald is off-screen.
func _begin_blast_tell() -> bool:
	if not request_attack_token(AttackTokenPoolScript.AttackKind.MELEE, _get_target_camera()):
		return false
	_state = State.BLAST_TELL
	_state_timer = Tune.data.herald_blast_tell_s
	_tells_started += 1
	if _visual != null:
		_visual.set_blast_lean(true)
	_show_dust_ring()
	blast_tell_started.emit(_state_timer)
	return true


func _tick_blast_tell(delta: float) -> void:
	_steer(Vector3.ZERO, delta)
	_face_target(delta)
	# Keep the lease fresh; losing it (off-screen, pool cleared) aborts the blast.
	if not request_attack_token(AttackTokenPoolScript.AttackKind.MELEE, _get_target_camera()):
		_cancel_blast()
		_state = State.HOLD
		return
	_state_timer -= delta
	var total: float = maxf(0.001, Tune.data.herald_blast_tell_s)
	var progress: float = 1.0 - clampf(_state_timer / total, 0.0, 1.0)
	if _dust_ring != null:
		# Dust is drawn inward from the 4 m edge.
		var s: float = lerpf(1.0, 0.35, progress)
		_dust_ring.scale = Vector3(s, 1.0, s)
	if _visual != null:
		_visual.set_blast_progress(progress)
	if _state_timer <= 0.0:
		_fire_blast()


## The horn reaches only targets within this height of the Herald (same band as the Brute charge).
const HORN_REACH_HEIGHT_M := 2.5


func _in_horn_height(target: Node3D) -> bool:
	return absf(target.global_position.y - global_position.y) < HORN_REACH_HEIGHT_M


func _fire_blast() -> void:
	_blasts_fired += 1
	var hit: bool = false
	if is_instance_valid(_target):
		var flat: Vector3 = _target.global_position - global_position
		flat.y = 0.0
		if flat.length() <= Tune.data.herald_blast_trigger_m and _in_horn_height(_target) \
				and not _blast_blocked_by_wall():
			hit = true
			var away: Vector3 = flat.normalized() if flat.length_squared() > 0.0001 else -global_basis.z
			if _target.has_method(&"apply_damage"):
				_target.call(&"apply_damage", Tune.data.herald_blast_damage, self)
			if _target.has_method(&"launch"):
				_target.call(&"launch", away * Tune.data.herald_blast_knockback_mps
						+ Vector3.UP * Tune.data.herald_blast_lift_mps)
	_hide_dust_ring()
	if _visual != null:
		_visual.play_blast()
	_state = State.BLAST_RECOVER
	_state_timer = Tune.data.herald_blast_recovery_s
	_blast_cooldown_left = Tune.data.herald_blast_cooldown_s
	blast_fired.emit(hit)


## True when level geometry stands between the Herald's body and the player at chest height, so
## the horn blast misses (#1632). Characters and loose props (RigidBody3D) never block; the ray is
## cast at chest height so a floor edge or a kerb does not cancel the blast.
func _blast_blocked_by_wall() -> bool:
	if not is_instance_valid(_target) or not is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from: Vector3 = global_position + Vector3.UP * BLAST_LINE_HEIGHT_M
	var to: Vector3 = _target.global_position + Vector3.UP * BLAST_LINE_HEIGHT_M
	var exclude: Array[RID] = [get_rid()]
	for _i: int in 8:
		var query := PhysicsRayQueryParameters3D.create(from, to, 1, exclude)
		var result: Dictionary = space.intersect_ray(query)
		if result.is_empty():
			return false
		var collider: Object = result.get("collider")
		if collider is CharacterBody3D or collider is RigidBody3D \
				or (collider is Node and is_ancestor_of(collider as Node)):
			exclude.append(result.get("rid") as RID)
			continue
		return true
	return false


func _tick_blast_recover(delta: float) -> void:
	_steer(Vector3.ZERO, delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		release_attack_token()
		_state = State.HOLD


func _cancel_blast() -> void:
	release_attack_token()
	_hide_dust_ring()
	if _visual != null:
		_visual.set_blast_lean(false)


func _show_dust_ring() -> void:
	if _dust_ring == null:
		var ring := MeshInstance3D.new()
		ring.name = "DustRing"
		var torus := TorusMesh.new()
		var radius: float = Tune.data.herald_blast_trigger_m
		torus.inner_radius = radius - 0.12
		torus.outer_radius = radius + 0.12
		torus.rings = 40
		torus.ring_segments = 4
		ring.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = DUST_COLOR
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(0.0, 0.08, 0.0)
		add_child(ring)
		_dust_ring = ring
	_dust_ring.scale = Vector3.ONE
	_dust_ring.visible = true


func _hide_dust_ring() -> void:
	if _dust_ring != null:
		_dust_ring.visible = false


# --- movement ---------------------------------------------------------------------------------

func _tick_hold(delta: float) -> void:
	if not is_instance_valid(_target):
		_steer(Vector3.ZERO, delta)
		return
	var tune := Tune.data
	var to_target: Vector3 = _target.global_position - global_position
	var flat := Vector3(to_target.x, 0.0, to_target.z)
	var dist: float = flat.length()
	var dir: Vector3 = flat.normalized() if dist > 0.01 else Vector3.ZERO

	if dist <= tune.herald_blast_trigger_m and _blast_cooldown_left <= 0.0 and _in_horn_height(_target):
		if _begin_blast_tell():
			_steer(Vector3.ZERO, delta)
			return

	# Stay behind the line: never nearer the player than the farthest cabled ally.
	var line_m: float = _ally_line_distance()
	var desired := Vector3.ZERO
	if dist < tune.herald_hold_min_m or (line_m > 0.0 and dist < line_m + LINE_MARGIN_M):
		desired = -dir * tune.herald_walk_speed * BACKOFF_SPEED_SCALE
	elif dist > tune.herald_hold_max_m or not _has_line_of_sight():
		if line_m <= 0.0 or dist > line_m + LINE_MARGIN_M + 0.5:
			desired = _nav_dir(_target.global_position, delta, dir) * tune.herald_walk_speed
	_steer(desired, delta)
	if dir != Vector3.ZERO:
		_face(dir, delta)


## Flat distance from the player to the farthest living cabled ally, or 0 with none.
func _ally_line_distance() -> float:
	var far: float = 0.0
	for ally: Node in _cabled:
		if not is_instance_valid(ally) or not (ally is Node3D):
			continue
		var d: Vector3 = (ally as Node3D).global_position - _target.global_position
		far = maxf(far, Vector2(d.x, d.z).length())
	return far


func _get_target_camera() -> Camera3D:
	if not is_instance_valid(_target):
		return null
	return _target.get_node_or_null(^"Camera") as Camera3D


func _has_line_of_sight() -> bool:
	if not is_instance_valid(_target) or not is_inside_tree():
		return true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		get_cable_origin(), _target.global_position + Vector3(0.0, 1.5, 0.0), 1)
	var exclude: Array[RID] = [get_rid()]
	if _target is CollisionObject3D:
		# The player's own body is on layer 1: it must not count as blocking the view of itself.
		exclude.append((_target as CollisionObject3D).get_rid())
	query.exclude = exclude
	return space.intersect_ray(query).is_empty()


func _face_target(delta: float) -> void:
	if not is_instance_valid(_target):
		return
	var flat: Vector3 = _target.global_position - global_position
	flat.y = 0.0
	if flat.length_squared() > 0.001:
		_face(flat.normalized(), delta)


func _nav_dir(goal: Vector3, delta: float, fallback: Vector3) -> Vector3:
	if _nav_agent == null or not is_inside_tree():
		return fallback
	var nav_map: RID = _nav_agent.get_navigation_map()
	if not EnemyBase.nav_map_has_regions(nav_map):
		return fallback
	_nav_refresh_left -= delta
	if _nav_refresh_left <= 0.0 or _nav_agent.target_position.distance_squared_to(goal) > 0.16:
		_nav_agent.target_position = goal
		_nav_refresh_left = NAV_REFRESH_S
	if _nav_agent.is_navigation_finished():
		return fallback
	var step: Vector3 = _nav_agent.get_next_path_position() - global_position
	step.y = 0.0
	return step.normalized() if step.length_squared() > 0.0004 else fallback


func _steer(desired_vel: Vector3, delta: float) -> void:
	var flat := Vector3(_ai_velocity.x, 0.0, _ai_velocity.z)
	flat = flat.move_toward(Vector3(desired_vel.x, 0.0, desired_vel.z), Tune.data.herald_accel_mps2 * delta)
	_ai_velocity = flat


func _face(flat_dir: Vector3, delta: float) -> void:
	var target_yaw: float = atan2(-flat_dir.x, -flat_dir.z)
	var diff: float = wrapf(target_yaw - rotation.y, -PI, PI)
	var max_step: float = 2.0 * delta
	rotation.y = wrapf(rotation.y + clampf(diff, -max_step, max_step), -PI, PI)


func _find_player_target() -> Node3D:
	return EnemyBase.find_player_cached(get_tree())
