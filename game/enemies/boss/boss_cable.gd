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
const MODEL := "res://art/enemies/boss/siphon_cable.glb"
## The model's hanging segment is this long (m), top at y=0, hanging down -Y.
const MODEL_SEGMENT_M := 1.5
## Width scale of the model's segment collar so ten of them read as one cable (see `boss_cable_thickness_m`).
const MODEL_WIDTH_SCALE := 0.45
const DEAD_ANCHOR := Color(0.12, 0.1, 0.1)
## The rigged runtime model (#989): ten rigid 1.5 m segments hanging down -Y from the anchor at its origin.
## Its clips are seeked from the game's own timing (the game drives the animation, never the reverse).
const RIG_PATH := "res://art/enemies/boss/boss_siphon_cable_rigged_runtime.glb"
const RIG_LENGTH_M := 15.0
const RIG_IDLE := &"idle"
const RIG_LASH := &"lash"
const RIG_SNAP := &"snap"
## Clip times (s) of `lash`: the 0.5 s tell ends at 0.5, the whip runs to ~0.8, the recoil to the end.
const RIG_LASH_TELL_END_S := 0.5
const RIG_LASH_WHIP_END_S := 0.8
const RIG_LASH_END_S := 2.6
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
## Where the dead cable's tip hangs above the floor.
const RIG_DEAD_TIP_M := 0.9

## Meshes pulled out of the glb once and shared by every cable: `segment`, `end_clamp`, `anchor`,
## `anchor_broken` (name -> Mesh). Empty if the model cannot load.
static var _model_meshes: Dictionary = {}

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
## The lash's cyan cue has started.
var _cued: bool = false
var _driven: bool = false
var _lash_target: Node3D
var _whip_start: Vector3
var _whip_end: Vector3
var _tip: Vector3
## Where the cyan tell was last shown (the parry arc is measured toward it).
var _flash_point: Vector3
var _points: PackedVector3Array = PackedVector3Array()
var _fall_from: PackedVector3Array = PackedVector3Array()
var _fall_to: PackedVector3Array = PackedVector3Array()
var _segments: Array[MeshInstance3D] = []
var _end_clamp: MeshInstance3D
var _cable_mat: StandardMaterial3D
var _rig: Node3D
var _rig_player: AnimationPlayer
var _rig_body: MeshInstance3D
var _rig_anchor: MeshInstance3D
var _rig_cable_mats: Array[ShaderMaterial] = []
var _rig_clip: StringName = &""
var _rig_dir: Vector3 = Vector3.DOWN
var _rig_face: Vector3 = Vector3.FORWARD
var _snap_t: float = 0.0
var _anchor_mat: StandardMaterial3D
## Paints the anchor's joined hardware; shared by every cable (the glb's own colours).
static var _hardware_mat: StandardMaterial3D
var _rope_color: Color = CABLE_COLOR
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
	BossTellLight.attach(_tell)
	_segment_root.top_level = true
	_build_visuals()
	_build_rig()
	if not _core_point.is_finite():
		_core_point = _anchor_point() + Vector3.DOWN * Tune.data.boss_cable_hang_m
	_tip = _core_end()
	_recompute_length()
	_pose_chain()


func _process(delta: float) -> void:
	if not _driven:
		_step(delta)


## The shared meshes of `siphon_cable.glb` (loaded once, the same resources for every cable), each joined
## to one surface (plus the anchor's weakpoint) by `BossCablePalette`.
static func get_model_meshes() -> Dictionary:
	if not _model_meshes.is_empty():
		return _model_meshes
	var root: Node = _load_model()
	if root == null:
		return _model_meshes
	for pair: Array in [["segment", "siphon_segment"], ["end_clamp", "siphon_end_clamp"],
			["anchor", "siphon_anchor"], ["anchor_broken", "siphon_anchor_broken"]]:
		var src: MeshInstance3D = root.find_child(pair[1], true, false) as MeshInstance3D
		if src != null:
			# the segment's surface keeps the rope's name: the taut tint is applied to it
			var carrier: String = "siphon_cable" if pair[0] == "segment" else "siphon_hardware"
			_model_meshes[pair[0]] = BossCablePalette.join(src.mesh, carrier)
	root.free()
	return _model_meshes


static func _load_model() -> Node:
	if ResourceLoader.exists(MODEL, "PackedScene"):
		var packed: PackedScene = ResourceLoader.load(MODEL, "PackedScene") as PackedScene
		if packed != null:
			return packed.instantiate()
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(MODEL)
	if bytes.is_empty():
		return null
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_buffer(bytes, MODEL.get_base_dir(), state) != OK:
		return null
	return doc.generate_scene(state)


## Index of the surface of `mesh` whose material is called `material_name` (-1 if none).
static func surface_index(mesh: Mesh, material_name: String) -> int:
	for i: int in mesh.get_surface_count():
		var mat: Material = mesh.surface_get_material(i)
		if mat != null and mat.resource_name == material_name:
			return i
	return -1


# --- public API (contract `boss`) -----------------------------------------------------------------

## Starts a cable lash at `target` (default: the player). Ignored while cut, lashing or hauling back.
func lash(target: Node3D = null) -> void:
	if state != State.HANG or _cut_done:
		return
	_lash_target = target
	_enter(State.TELL)
	_struck = false
	_cued = false
	_attack.damage = Tune.data.boss_cable_lash_damage
	_aim_rig_lean()
	lash_started.emit()
	lashed.emit()
	_try_cue()


## Seconds from `lash()` until the tip reaches a player standing in the middle of the whip's path.
static func lash_contact_s() -> float:
	var d := Tune.data
	var reach: float = maxf(0.1, d.boss_cable_lash_reach_m)
	var share: float = clampf((reach - d.boss_cable_lash_hit_radius_m) / (2.0 * reach), 0.0, 1.0)
	return d.boss_cable_lash_tell_s + d.boss_cable_lash_swing_s + d.boss_cable_lash_whip_s * share


## The cyan cue (and the parry chime, which hears the arm) comes `enemy_tell_fast_s` before contact;
## the wind-up before it is not cyan.
func _try_cue() -> void:
	var elapsed: float = _state_t
	if state == State.SWING:
		elapsed += Tune.data.boss_cable_lash_tell_s
	elif state != State.TELL:
		return
	if _cued or elapsed < lash_contact_s() - Tune.data.enemy_tell_fast_s - 0.001:
		return
	_cued = true
	_attack.arm()
	var tip_meshes: Array[MeshInstance3D] = []
	if _rig_body != null:
		tip_meshes.append(_rig_body) # the whole rig glows cyan: it is one skinned mesh
	else:
		for i: int in TELL_SEGMENTS:
			var idx: int = _live_segment_count() - 1 - i
			if idx >= 0:
				tip_meshes.append(_segments[idx])
	_tell.start_tell(Tune.data.enemy_tell_fast_s, tip_meshes)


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
	_show_live_anchor()
	_snap_t = 0.0
	_rig_clip = &""
	_rig_dir = Vector3.DOWN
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
	# The boss's death snaps every cable this way (`reset` then `retire`): no anchor stays amber (#2392).
	_show_dead_anchor()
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


## The controller steps the cable with this; once it does, the cable stops stepping itself in
## `_process` so time is never counted twice (the 0.5 s lash tell lasted 0.25 s, #1819).
func advance(delta: float) -> void:
	_driven = true
	_step(delta)


func _step(delta: float) -> void:
	_time += delta
	_state_t += delta
	_flash_left = maxf(0.0, _flash_left - delta)
	_update_taut(delta)
	_update_anchor_glow()
	_try_cue()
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
	_pose_rig(delta)


# --- lash -------------------------------------------------------------------------------------------

func _live_segment_count() -> int:
	return _segments.size() - _severed


func _lash_target_node() -> Node3D:
	if is_instance_valid(_lash_target):
		return _lash_target
	return get_tree().get_first_node_in_group(&"player") as Node3D


func _begin_swing() -> void:
	_flash_point = _core_end()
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
		_attack.strike(target, _parry_point(target))


## The point the lash's parry arc is measured toward: where the cyan flash appeared, so answering the
## tell works although the whip comes in from the side. A player facing outside that arc is measured
## toward the tip instead, so turning to follow the whip works too.
func _parry_point(target: Node3D) -> Vector3:
	var to: Vector3 = _flash_point - target.global_position
	to.y = 0.0
	var ahead: Vector3 = -target.global_basis.z
	ahead.y = 0.0
	if rad_to_deg(ahead.angle_to(to)) <= Tune.data.parry_arc_deg * 0.5:
		return _flash_point
	return _tip


func _on_lash_parried(by: Node) -> void:
	if _cut_done or not is_lashing():
		return
	_attack.disarm()
	_tell.stop_tell()
	if _live_segment_count() > 1:
		_segments[_live_segment_count() - 1].visible = false
		_severed += 1
	lash_parried.emit()
	# bonus damage straight to the anchor (no weakpoint multiplier); may cut the cable
	var bonus: float = Tune.data.boss_cable_parry_anchor_damage
	var dealt: float = _damageable.damage_for(bonus, false)
	if dealt > 0.0:
		# the damage number pops at the anchor, like a shot (#1571); not a weakpoint hit, so no Rage
		var at: Vector3 = _anchor.global_position
		var from: Vector3 = (by as Node3D).global_position if by is Node3D else at + Vector3.UP
		var normal: Vector3 = from.direction_to(at) if not from.is_equal_approx(at) else Vector3.UP
		Events.hit_landed.emit(self, at, normal, dealt, false, false)
	_damageable.apply_damage(bonus, self, false)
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
	_show_dead_anchor()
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
	_set_rope_color(CABLE_COLOR.lerp(TAUT_COLOR, _taut_amount))


func _set_rope_color(color: Color) -> void:
	if color == _rope_color:
		return
	_rope_color = color
	for mat: ShaderMaterial in _rig_cable_mats:
		mat.set_shader_parameter(&"albedo_color", color)
	if _cable_mat.albedo_texture != null:
		BossCablePalette.set_rope_color(_cable_mat, color)
	else:
		_cable_mat.albedo_color = color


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
	var modelled: bool = get_model_meshes().has("segment")
	var width: float = thin * (MODEL_WIDTH_SCALE if modelled else 1.0)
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
		if modelled:
			# the model hangs down -Y from its origin: flip so its length runs a -> b
			mesh.global_transform = Transform3D(
					Basis(x * width, -y * seg_len / MODEL_SEGMENT_M, z * width), a)
		else:
			mesh.global_transform = Transform3D(Basis(x * width, y * seg_len, z * width), (a + b) * 0.5)
	if _end_clamp != null:
		var live: int = _segments.size() - _severed
		var tail: Vector3 = _points[live]
		var dir: Vector3 = tail - _points[live - 1]
		if dir.length() > 0.001:
			dir = dir.normalized()
			var ref2: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
			var cx: Vector3 = dir.cross(ref2).normalized()
			_end_clamp.global_transform = Transform3D(
					Basis(cx * MODEL_WIDTH_SCALE, -dir * 0.8, cx.cross(dir) * MODEL_WIDTH_SCALE), tail)


func _build_visuals() -> void:
	var thick: float = Tune.data.boss_cable_thickness_m
	var models: Dictionary = get_model_meshes()
	var seg_mesh: Mesh = models.get("segment", null)
	if seg_mesh == null:
		_cable_mat = StandardMaterial3D.new()
		_cable_mat.albedo_color = CABLE_COLOR
		_cable_mat.roughness = 0.55
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = thick * 0.5
		cyl.bottom_radius = thick * 0.5
		cyl.height = 1.0
		cyl.radial_segments = 8
		cyl.rings = 1
		seg_mesh = cyl
	else:
		_cable_mat = BossCablePalette.material(CABLE_COLOR, 0.55)
		# the segments are mirrored to hang a -> b: two-sided shading would light the rope from the wrong side
		_cable_mat.cull_mode = BaseMaterial3D.CULL_BACK
	for i: int in Tune.data.boss_cable_segments:
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.name = "Segment%d" % i
		mesh.mesh = seg_mesh
		_paint_chain_part(mesh)
		_segment_root.add_child(mesh)
		_segments.append(mesh)
	if models.has("end_clamp"):
		_end_clamp = MeshInstance3D.new()
		_end_clamp.name = "EndClamp"
		_end_clamp.mesh = models["end_clamp"]
		_paint_chain_part(_end_clamp)
		_segment_root.add_child(_end_clamp)
	_points.resize(_segments.size() + 1)
	_anchor_mat = StandardMaterial3D.new()
	_anchor_mat.albedo_color = AMBER
	_anchor_mat.emission_enabled = true
	_anchor_mat.emission = AMBER_EMISSION
	_anchor_mat.emission_energy_multiplier = 0.55
	_show_live_anchor()


## The modelled anchor with its amber weakpoint surface (primitive sphere if the glb is missing).
func _show_live_anchor() -> void:
	var models: Dictionary = get_model_meshes()
	if models.has("anchor"):
		_anchor_mesh.mesh = models["anchor"]
		_paint_anchor(models["anchor"])
		var idx: int = surface_index(models["anchor"], "siphon_weakpoint")
		if idx >= 0:
			_anchor_mesh.set_surface_override_material(idx, _anchor_mat)
	else:
		_anchor_mesh.material_override = _anchor_mat


## The broken housing with its weakpoint dark: an anchor shot out, or a cable retired. `reset` brings the
## intact one back through `_show_live_anchor`.
func _show_dead_anchor() -> void:
	_anchor_mat.albedo_color = DEAD_ANCHOR
	_anchor_mat.emission_enabled = false
	var models: Dictionary = get_model_meshes()
	if models.has("anchor_broken"):
		_anchor_mesh.mesh = models["anchor_broken"]
		_paint_anchor(models["anchor_broken"])


## One material for the whole chain; the taut tint repaints the rope's palette pixel only.
func _paint_chain_part(part: MeshInstance3D) -> void:
	if part.mesh is CylinderMesh:
		part.material_override = _cable_mat
	else:
		part.set_surface_override_material(0, _cable_mat)


func _paint_anchor(mesh: Mesh) -> void:
	if _hardware_mat == null:
		_hardware_mat = BossCablePalette.material()
	for i: int in _anchor_mesh.get_surface_override_material_count():
		_anchor_mesh.set_surface_override_material(i, null)
	_anchor_mesh.set_surface_override_material(0, _hardware_mat)


func _update_anchor_glow() -> void:
	if _cut_done:
		return
	_anchor_mat.emission_energy_multiplier = 0.55 + (3.0 if _flash_left > 0.0 else 0.0) + 0.5 * _taut_amount


# --- rigged model ----------------------------------------------------------------------------------

## Instances the runtime glb under the (top-level) segment root and hides the procedural cylinders.
## Without the glb (not imported) the procedural chain stays drawn.
func _build_rig() -> void:
	if not ResourceLoader.exists(RIG_PATH, "PackedScene"):
		push_warning("BossCable: %s is not imported; the procedural chain stays drawn" % RIG_PATH)
		return
	_rig = (ResourceLoader.load(RIG_PATH, "PackedScene") as PackedScene).instantiate() as Node3D
	_rig.name = "Rig"
	_segment_root.add_child(_rig)
	_rig_player = _rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_rig_body = _rig.find_child("boss_siphon_cable", true, false) as MeshInstance3D
	_rig_anchor = _rig.find_child("boss_siphon_cable_anchor", true, false) as MeshInstance3D
	if _rig_player == null or _rig_body == null or _rig_anchor == null:
		push_warning("BossCable: the rigged cable model is missing its player or meshes")
		_segment_root.remove_child(_rig)
		_rig.free()
		_rig = null
		_rig_body = null
		return
	for mesh: MeshInstance3D in _segments:
		mesh.layers = 0
		mesh.mesh = null # nothing to draw (and none counted by the perf budget); the nodes still carry the chain's pose
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _end_clamp != null:
		_end_clamp.layers = 0
		_end_clamp.mesh = null
		_end_clamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anchor_mesh.layers = 0
	_rig_anchor.add_to_group(&"weakpoint") # it draws the amber weakpoint in the rig's place
	_apply_rig_materials()


## The glb's materials go to the comic shader by name; the amber weakpoint keeps `_anchor_mat`
## (so the hit flash, the lights-out and the 'cut' darkening work as before).
func _apply_rig_materials() -> void:
	var made: Dictionary = {}
	for mesh_node: MeshInstance3D in [_rig_body, _rig_anchor]:
		for i: int in mesh_node.mesh.get_surface_count():
			var source: Material = mesh_node.mesh.surface_get_material(i)
			var mat_name: String = source.resource_name if source != null else ""
			if mat_name == "siphon_weakpoint":
				mesh_node.set_surface_override_material(i, _anchor_mat)
				continue
			if not (source is BaseMaterial3D):
				continue
			if not made.has(mat_name):
				var mat := ShaderMaterial.new()
				mat.shader = COMIC_SHADER
				mat.set_shader_parameter(&"albedo_color", (source as BaseMaterial3D).albedo_color)
				CharacterLook.apply(mat)
				mat.set_shader_parameter(&"specular_strength", 0.06)
				mat.set_shader_parameter(&"specular_exponent", 18.0)
				made[mat_name] = mat
				if mat_name == "siphon_cable":
					mat.set_shader_parameter(&"albedo_color", CABLE_COLOR)
					_rig_cable_mats.append(mat)
			mesh_node.set_surface_override_material(i, made[mat_name])


## Which way the lash leans (the clip's whip leans toward the rig's -Z): at the lash target.
func _aim_rig_lean() -> void:
	var target: Node3D = _lash_target_node()
	if target == null:
		return
	var flat: Vector3 = target.global_position - global_position
	flat.y = 0.0
	if flat.length() > 0.01:
		_rig_face = flat.normalized()


## The clip and the time in it for the current game state: [clip, seconds].
func _rig_clip_time() -> Array:
	var swing_s: float = Tune.data.boss_cable_lash_swing_s
	var lash_s: float = swing_s + Tune.data.boss_cable_lash_whip_s
	var recover_s: float = Tune.data.boss_cable_lash_recover_s + swing_s
	if _cut_done:
		return [RIG_SNAP, _snap_t]
	match state:
		State.TELL:
			var tell: float = clampf(_state_t / Tune.data.boss_cable_lash_tell_s, 0.0, 1.0)
			return [RIG_LASH, RIG_LASH_TELL_END_S * tell]
		State.SWING:
			var u: float = clampf(_state_t / lash_s, 0.0, 1.0)
			return [RIG_LASH, lerpf(RIG_LASH_TELL_END_S, RIG_LASH_WHIP_END_S, u)]
		State.WHIP:
			var w: float = clampf((swing_s + _state_t) / lash_s, 0.0, 1.0)
			return [RIG_LASH, lerpf(RIG_LASH_TELL_END_S, RIG_LASH_WHIP_END_S, w)]
		State.RECOVER:
			var r: float = clampf(_state_t / recover_s, 0.0, 1.0)
			return [RIG_LASH, lerpf(RIG_LASH_WHIP_END_S, RIG_LASH_END_S, r)]
	# each cable sways on its own phase so four of them do not move as one
	var idle_len: float = _rig_player.get_animation(RIG_IDLE).length
	return [RIG_IDLE, fmod(_time + float(get_instance_id() % 40) * 0.1, idle_len)]


func _pose_rig(delta: float) -> void:
	if _rig == null:
		return
	if _cut_done:
		_snap_t += delta
	var ct: Array = _rig_clip_time()
	var clip: StringName = ct[0]
	if clip != _rig_clip:
		_rig_clip = clip
		_rig_player.play(clip)
		_rig_player.pause()
	_rig_player.seek(minf(ct[1], _rig_player.get_animation(clip).length), true)
	# the rig hangs from the anchor toward the tip (the game's own chain end), stretched to reach it
	var root: Vector3 = _anchor_point()
	var dir: Vector3 = Vector3.DOWN
	var length: float = maxf(Tune.data.boss_anchor_height_m - RIG_DEAD_TIP_M, 1.0)
	if not _cut_done:
		var chord: Vector3 = _tip - root
		if chord.length() > 0.5:
			dir = chord.normalized()
			length = clampf(chord.length(), 2.0, RIG_LENGTH_M * 1.5)
	if _cut_done and _rig_dir.dot(dir) < 0.9999:
		_rig_dir = _rig_dir.slerp(dir, clampf(delta * 6.0, 0.0, 1.0)) # the snapped cable swings down
	else:
		_rig_dir = dir
	var down: Vector3 = _rig_dir.normalized()
	var face: Vector3 = _rig_face - down * _rig_face.dot(down)
	if face.length() < 0.05:
		face = Vector3.FORWARD
	face = face.normalized()
	var y_axis: Vector3 = -down
	var z_axis: Vector3 = -face
	var x_axis: Vector3 = y_axis.cross(z_axis)
	_rig.global_transform = Transform3D(Basis(x_axis, y_axis * (length / RIG_LENGTH_M), z_axis), root)


func _enter(next: State) -> void:
	state = next
	_state_t = 0.0


## Controller hook: the anchor can only be shot while the phase has it live.
func set_weakpoint_enabled(on: bool) -> void:
	if _cut_done:
		return
	_anchor.collision_layer = 4 if on else 0
	# no blast or stray hit reaches it either while it is not live (#1568)
	(_damageable as BossPartDamageable).locked = not on
	# the modelled housing stays; only the amber weakpoint goes dark when it cannot be shot
	_anchor_mat.emission_enabled = on
	_anchor_mat.albedo_color = AMBER if on else DEAD_ANCHOR


## True while the anchor shows its amber weakpoint glow (the phase has it live).
func is_weakpoint_lit() -> bool:
	return not _cut_done and _anchor_mat != null and _anchor_mat.emission_enabled


## Kills the anchor through the damage contract (what a lethal shot does).
func kill_weakpoint() -> void:
	if _damageable.health > 0.0:
		_damageable.apply_damage(_damageable.health, null, true)


## Where the attack visibly starts; the shared token pool's on-screen check reads it.
func get_attack_visibility_point() -> Vector3:
	return _tip
