class_name BossCable
extends Node3D
## One of the four black siphon cables that feed the final boss's core (D-004 Phase 3, contract
## `boss`). Origin = the cable's base on the floor; the amber `Anchor` sits
## `boss_anchor_height_m` above it (where the cable meets the ring girder); the other end is the core point.
## Rigid cylinder segments only: no physics bodies, no rope or soft-body simulation.
##
## - `set_taut(true)`: the 1.5 s groan and tightening that tells the pendulum swing.
## - `lash()`: 0.5 s cyan tell on the tip (`ParryableAttack`), then the tip whips across the floor
##   through the player. A parry severs the last segment and hits the anchor for bonus damage.
## - The amber `Anchor` weakpoint: at 0 HP the cable falls and lies slack, `cut` is emitted once.
##   The controller staggers the core for `get_cut_stagger_s()` (1.5 s).
## Numbers: `Tune.data.boss_cable_*`.

## The anchor died: the cable has dropped. Emitted exactly once.
signal cut
## A lash tell started (`lash()` was accepted).
signal lash_started
## Audio/controller aliases (contract `boss`): `lashed` fires with `lash_started`, `taut_changed` on `set_taut`.
signal lashed
signal taut_changed(on: bool)
signal lash_parried
signal lash_landed
## The lash is over and the tip is back up.
signal lash_finished
## The groan is over: the cable is fully taut.
signal taut_ready

enum State { HANG, TELL, SWING, WHIP, RECOVER, FALL, SLACK }

const AMBER := Color(1.0, 0.6980, 0.1216, 1.0) # #ffb21f, weakpoint only
const AMBER_EMISSION := Color(1.0, 0.4824, 0.0, 1.0) # #ff7b00
const CABLE_COLOR := Color(0.09, 0.075, 0.1, 1.0)
const TAUT_COLOR := Color(0.3, 0.27, 0.32, 1.0)
const TELL_SEGMENTS := 2
const FLOOR_LIE_M := 0.16

@export var part_id: StringName = &"anchor_0"

var state: State = State.HANG
var floor_y: float = 0.0
## Optional node the lower end follows (the core); otherwise `set_core_point`'s value.
var core_target: Node3D

var _core_point: Vector3 = Vector3.INF
var _length: float = 0.0
var _taut: bool = false
var _taut_amount: float = 0.0
var _time: float = 0.0
var _state_t: float = 0.0
var _severed: int = 0
var _struck: bool = false
var _cut_done: bool = false
var _flash_left: float = 0.0
var _lash_target: Node3D
var _whip_start: Vector3
var _whip_end: Vector3
var _tip: Vector3
var _points: PackedVector3Array = PackedVector3Array()
var _fall_from: PackedVector3Array = PackedVector3Array()
var _fall_to: PackedVector3Array = PackedVector3Array()
var _segments: Array[MeshInstance3D] = []
var _cable_mat: StandardMaterial3D
var _anchor_mat: StandardMaterial3D
## The amber weakpoint hurtbox (alias of `$Anchor`, for the boss controller).
var anchor: Area3D

@onready var _damageable: Damageable = $Damageable
@onready var _anchor: Area3D = $Anchor
@onready var _anchor_mesh: MeshInstance3D = $Anchor/AnchorMesh
@onready var _attack: ParryableAttack = $Attack
@onready var _tell: ParryTell = $ParryTell
@onready var _segment_root: Node3D = $Segments


func _ready() -> void:
	anchor = _anchor
	floor_y = global_position.y
	_anchor.position = Vector3.UP * Tune.data.boss_anchor_height_m
	_damageable.max_health = Tune.data.boss_anchor_hp
	_damageable.damaged.connect(_on_anchor_damaged)
	_damageable.died.connect(_on_anchor_died)
	_attack.attacker = self
	_attack.parried.connect(_on_lash_parried)
	_attack.landed.connect(_on_lash_landed)
	_segment_root.top_level = true
	_build_visuals()
	if not _core_point.is_finite():
		_core_point = _anchor_point() + Vector3.DOWN * Tune.data.boss_cable_hang_m
	_tip = _core_end()
	_recompute_length()
	_pose_chain()


func _process(delta: float) -> void:
	advance(delta)


# --- public API (contract `boss`) -----------------------------------------------------------------

## Starts a cable lash at `target` (default: the player). Ignored while cut, lashing or hauling back.
func lash(target: Node3D = null) -> void:
	if state != State.HANG or _cut_done:
		return
	_lash_target = target
	_enter(State.TELL)
	_struck = false
	_attack.damage = Tune.data.boss_cable_lash_damage
	_attack.arm()
	var tip_meshes: Array[MeshInstance3D] = []
	for i: int in TELL_SEGMENTS:
		var idx: int = _live_segment_count() - 1 - i
		if idx >= 0:
			tip_meshes.append(_segments[idx])
	_tell.start_tell(Tune.data.boss_cable_lash_tell_s, tip_meshes)
	lash_started.emit()
	lashed.emit()


## The groan and tightening before the pendulum swing. `false` lets the cable go loose again.
func set_taut(on: bool) -> void:
	if _cut_done:
		return
	if on != _taut:
		_taut = on
		taut_changed.emit(on)


## Controller hook: puts the cable back to a fresh, intact, hanging state (anchor at full health).
func reset() -> void:
	_cut_done = false
	_taut = false
	_taut_amount = 0.0
	_severed = 0
	_struck = false
	_flash_left = 0.0
	_attack.disarm()
	_tell.stop_tell()
	_damageable.max_health = Tune.data.boss_anchor_hp
	_damageable.health = _damageable.max_health
	for child: Node in _anchor.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred(&"disabled", false)
	for seg: MeshInstance3D in _segments:
		seg.visible = true
	_anchor_mat.albedo_color = AMBER
	_anchor_mat.emission_enabled = true
	_enter(State.HANG)
	_tip = _core_end()
	_pose_chain()


## Controller hook: the cable is done for the fight. Drops it slack without emitting `cut()`.
func retire() -> void:
	if _cut_done:
		return
	_cut_done = true
	_taut = false
	_attack.disarm()
	_tell.stop_tell()
	for child: Node in _anchor.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred(&"disabled", true)
	_fall_from = _points.duplicate()
	_fall_to = _slack_pose()
	_enter(State.FALL)


## Where the lower end (the core) hangs, in world space.
func set_core_point(point: Vector3) -> void:
	_core_point = point
	_recompute_length()


func set_floor_y(y: float) -> void:
	floor_y = y
	_recompute_length()


func is_cut() -> bool:
	return _cut_done


func is_taut() -> bool:
	return _taut


func is_lashing() -> bool:
	return state in [State.TELL, State.SWING, State.WHIP, State.RECOVER]


## 0 (loose) to 1 (fully taut, groan finished).
func get_taut_amount() -> float:
	return _taut_amount


func get_cut_stagger_s() -> float:
	return Tune.data.boss_cable_cut_stagger_s


func get_tip_position() -> Vector3:
	return _tip


func get_segment_meshes() -> Array[MeshInstance3D]:
	return _segments


## Segments cut off by parried lashes so far.
func get_severed_count() -> int:
	return _severed


func get_anchor_health() -> float:
	return _damageable.health


## Steps the cable by `delta`. `_process` calls this; tests may switch processing off and call it.
func advance(delta: float) -> void:
	_time += delta
	_state_t += delta
	_flash_left = maxf(0.0, _flash_left - delta)
	_update_taut(delta)
	_update_anchor_glow()
	match state:
		State.HANG:
			_tip = _core_end()
		State.TELL:
			_tip = _core_end()
			if _state_t >= Tune.data.boss_cable_lash_tell_s:
				_begin_swing()
		State.SWING:
			var t: float = clampf(_state_t / Tune.data.boss_cable_lash_swing_s, 0.0, 1.0)
			_tip = _core_end().lerp(_whip_start, t * t * (3.0 - 2.0 * t))
			if t >= 1.0:
				_enter(State.WHIP)
		State.WHIP:
			var t: float = clampf(_state_t / Tune.data.boss_cable_lash_whip_s, 0.0, 1.0)
			_tip = _whip_start.lerp(_whip_end, t)
			_check_whip_hit()
			if t >= 1.0 and state == State.WHIP:
				_attack.disarm()
				_enter(State.RECOVER)
		State.RECOVER:
			var rest: float = Tune.data.boss_cable_lash_recover_s
			var haul: float = Tune.data.boss_cable_lash_swing_s
			var t: float = clampf((_state_t - rest) / haul, 0.0, 1.0)
			_tip = _whip_end.lerp(_core_end(), t * t * (3.0 - 2.0 * t))
			if _state_t >= rest + haul:
				_enter(State.HANG)
				lash_finished.emit()
		State.FALL:
			_advance_fall()
		State.SLACK:
			pass
	if state != State.FALL and state != State.SLACK:
		_pose_chain()


# --- lash -------------------------------------------------------------------------------------------

func _live_segment_count() -> int:
	return _segments.size() - _severed


func _lash_target_node() -> Node3D:
	if is_instance_valid(_lash_target):
		return _lash_target
	return get_tree().get_first_node_in_group(&"player") as Node3D


func _begin_swing() -> void:
	_tell.stop_tell()
	var target: Node3D = _lash_target_node()
	var aim: Vector3 = _core_end()
	if target != null:
		aim = target.global_position
	aim.y = floor_y + FLOOR_LIE_M
	var from_root: Vector3 = aim - _anchor_point()
	from_root.y = 0.0
	var across: Vector3 = Vector3.RIGHT
	if from_root.length() > 0.01:
		across = Vector3.UP.cross(from_root.normalized())
	var reach: float = Tune.data.boss_cable_lash_reach_m
	_whip_start = aim - across * reach
	_whip_end = aim + across * reach
	_enter(State.SWING)


func _check_whip_hit() -> void:
	if _struck:
		return
	var target: Node3D = _lash_target_node()
	if target == null:
		return
	if target.global_position.y - floor_y >= Tune.data.boss_cable_lash_clear_height_m:
		return # jumped over it
	var flat: Vector3 = target.global_position - _tip
	flat.y = 0.0
	if flat.length() <= Tune.data.boss_cable_lash_hit_radius_m:
		_struck = true
		_attack.strike(target, _tip)


func _on_lash_parried(_by: Node) -> void:
	if _cut_done or not is_lashing():
		return
	_attack.disarm()
	_tell.stop_tell()
	if _live_segment_count() > 1:
		_segments[_live_segment_count() - 1].visible = false
		_severed += 1
	lash_parried.emit()
	# bonus damage straight to the anchor (no weakpoint multiplier); may cut the cable
	_damageable.apply_damage(Tune.data.boss_cable_parry_anchor_damage, self, false)
	if not _cut_done:
		_enter(State.RECOVER)


func _on_lash_landed(_target: Node) -> void:
	lash_landed.emit()


# --- anchor / cut -----------------------------------------------------------------------------------

func _on_anchor_damaged(_amount: float, _source: Node, _is_weakpoint: bool) -> void:
	_flash_left = 0.25


func _on_anchor_died(_source: Node, _by_weakpoint: bool) -> void:
	if _cut_done:
		return
	_cut_done = true
	_taut = false
	_attack.disarm()
	_tell.stop_tell()
	for child: Node in _anchor.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred(&"disabled", true)
	_anchor_mat.albedo_color = Color(0.12, 0.1, 0.1)
	_anchor_mat.emission_enabled = false
	_fall_from = _points.duplicate()
	_fall_to = _slack_pose()
	_enter(State.FALL)
	cut.emit()


func _advance_fall() -> void:
	var dur: float = Tune.data.boss_cable_fall_s
	var n: int = _fall_from.size()
	for i: int in n:
		# a little stagger down the chain so it collapses instead of dropping as one piece
		var delay: float = 0.3 * float(i) / float(n - 1)
		var t: float = clampf((_state_t / dur - delay) / (1.0 - 0.3), 0.0, 1.0)
		_points[i] = _fall_from[i].lerp(_fall_to[i], t * t)
	_tip = _points[n - 1]
	_apply_points()
	if _state_t >= dur:
		_enter(State.SLACK)


## The cable lying on the floor in a lazy S, built with equal segment lengths.
func _slack_pose() -> PackedVector3Array:
	var n: int = _segments.size()
	var step: float = _length / float(n)
	var pose: PackedVector3Array = PackedVector3Array()
	var p: Vector3 = Vector3(global_position.x, floor_y + FLOOR_LIE_M, global_position.z)
	pose.append(p)
	for i: int in n:
		var heading: float = 0.4 + 0.9 * sin(float(i) * 0.7)
		p += Vector3(cos(heading), 0.0, sin(heading)) * step * 0.78 # shortened: it lies in loops
		pose.append(p)
	return pose


# --- taut / groan ----------------------------------------------------------------------------------

func _update_taut(delta: float) -> void:
	var rate: float = 1.0 / Tune.data.boss_cable_groan_s
	var before: float = _taut_amount
	_taut_amount = move_toward(_taut_amount, 1.0 if _taut else 0.0, delta * rate)
	if before < 1.0 and _taut_amount >= 1.0:
		taut_ready.emit()
	_cable_mat.albedo_color = CABLE_COLOR.lerp(TAUT_COLOR, _taut_amount)


# --- geometry --------------------------------------------------------------------------------------

## The ceiling anchor in world space: `boss_anchor_height_m` above the cable's floor base.
func _anchor_point() -> Vector3:
	return global_position + Vector3.UP * Tune.data.boss_anchor_height_m


func _core_end() -> Vector3:
	if is_instance_valid(core_target):
		return core_target.global_position
	return _core_point


func _recompute_length() -> void:
	if not is_inside_tree():
		return
	var h: float = Tune.data.boss_anchor_height_m
	var needed: float = sqrt(h * h + pow(Tune.data.boss_cable_lash_reach_m, 2.0))
	_length = maxf(_anchor_point().distance_to(_core_end()), needed) * 1.04


## Points from the anchor to `_tip`: a drooping line whose sag soaks up the spare length.
func _pose_chain() -> void:
	var root: Vector3 = _anchor_point()
	var n: int = _segments.size()
	var chord: float = root.distance_to(_tip)
	var live: int = n - _severed
	var length: float = _length * float(live) / float(n)
	var sag: float = 0.0
	if chord > 0.01 and length > chord:
		sag = sqrt((length - chord) * 3.0 * chord / 8.0)
	sag *= 1.0 - _taut_amount
	var side: Vector3 = Vector3.UP.cross(_tip - root)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	_points.resize(n + 1)
	for i: int in n + 1:
		var s: float = minf(float(i), float(live)) / float(live)
		var p: Vector3 = root.lerp(_tip, s)
		p += Vector3.DOWN * sag * 4.0 * s * (1.0 - s)
		var shake: float = Tune.data.boss_cable_taut_shake_m * _taut_amount * sin(PI * s)
		if shake > 0.0:
			p += side * shake * sin(_time * 38.0 + float(i) * 1.7)
		_points[i] = p
	_tell.global_position = _points[live]
	_apply_points()


func _apply_points() -> void:
	var thin: float = 1.0 - 0.3 * _taut_amount
	for i: int in _segments.size():
		var mesh: MeshInstance3D = _segments[i]
		if not mesh.visible:
			continue
		var a: Vector3 = _points[i]
		var b: Vector3 = _points[i + 1]
		var d: Vector3 = b - a
		var seg_len: float = d.length()
		if seg_len < 0.001:
			continue
		var y: Vector3 = d / seg_len
		var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
		var x: Vector3 = y.cross(ref).normalized()
		var z: Vector3 = x.cross(y)
		mesh.global_transform = Transform3D(Basis(x * thin, y * seg_len, z * thin), (a + b) * 0.5)


func _build_visuals() -> void:
	var thick: float = Tune.data.boss_cable_thickness_m
	_cable_mat = StandardMaterial3D.new()
	_cable_mat.albedo_color = CABLE_COLOR
	_cable_mat.roughness = 0.55
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = thick * 0.5
	cyl.bottom_radius = thick * 0.5
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	for i: int in Tune.data.boss_cable_segments:
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.name = "Segment%d" % i
		mesh.mesh = cyl
		mesh.material_override = _cable_mat
		_segment_root.add_child(mesh)
		_segments.append(mesh)
	_points.resize(_segments.size() + 1)
	_anchor_mat = StandardMaterial3D.new()
	_anchor_mat.albedo_color = AMBER
	_anchor_mat.emission_enabled = true
	_anchor_mat.emission = AMBER_EMISSION
	_anchor_mat.emission_energy_multiplier = 0.55
	_anchor_mesh.material_override = _anchor_mat


func _update_anchor_glow() -> void:
	if _cut_done:
		return
	_anchor_mat.emission_energy_multiplier = 0.55 + (3.0 if _flash_left > 0.0 else 0.0) + 0.5 * _taut_amount


func _enter(next: State) -> void:
	state = next
	_state_t = 0.0


## Controller hook: the anchor can only be shot while the phase has it live.
func set_weakpoint_enabled(on: bool) -> void:
	if _cut_done:
		return
	_anchor.collision_layer = 4 if on else 0
	_anchor.visible = on


## Kills the anchor through the damage contract (what a lethal shot does).
func kill_weakpoint() -> void:
	if _damageable.health > 0.0:
		_damageable.apply_damage(_damageable.health, null, true)
