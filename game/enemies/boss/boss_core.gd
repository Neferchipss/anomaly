class_name BossCore
extends Node3D
## The final boss's Core (contract `boss`, D-004 proposal A), built from `core.glb`. Sits on the plinth wrapped in
## 4 armour petals; drops them in Phase 2 and fires parryable plasma while the player climbs to its
## 3 valves; in Phase 3 it hangs from cables, breathes flame and finally opens its iris for a Rage
## shot. The glb parts are regrouped under `Body` so the part is testable alone: `Petal0..3`, `Valve0..2`
## (with `Vent` and `VentBroken`), `Iris` (hitbox pivot; the lids are the glb's `iris_lid_up/down`).
##
## Hang height: metres the core's base is lifted above the plinth (0 = sitting on it).
## Weakpoints are `EnemyWeakpointHurtbox` colliders (layer 3) with their own `BossPartDamageable`.

const DamageableScript := preload("res://combat/damageable.gd")
const PartDamageable := preload("res://enemies/boss/boss_part_damageable.gd")
const BoltScene := preload("res://enemies/boss/boss_plasma_bolt.tscn")

## Tells and weakpoints use the shared palette (art bible): cyan = parryable, amber = weakpoint.
const PARRY_CYAN := Color(0.2118, 0.9412, 1.0, 1.0) # #36f0ff
const AMBER := Color(1.0, 0.6980, 0.1216, 1.0) # #ffb21f
const AMBER_EMISSION := Color(1.0, 0.4824, 0.0, 1.0) # #ff7b00
const ROAR_WHITE := Color(1.0, 0.96, 0.88, 1.0)
const SHELL_IDLE_EMISSION := Color(0.55, 0.06, 0.04, 1.0)
## Low, so the shell's painted steel stays readable between attacks.
const SHELL_IDLE_ENERGY := 0.1
const WEAKPOINT_LAYER := 4
const PETAL_COUNT := 4
const VALVE_COUNT := 3
const BREATH_EYE_HEIGHT_M := 1.0
const MODEL_PATH := "res://art/enemies/boss/core.glb"
## The rigged Core (#988, wired in #1014): its clips are what the player sees. `core.glb` stays under
## it, unseen, as the frame the petal pivots, valve vents and hitboxes hang on.
const RIG_PATH := "res://art/enemies/boss/boss_core_rigged_runtime.glb"
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const RIG_SKELETON_PATH := "boss_core_rig/Skeleton3D"
const CLIP_IDLE := &"idle"
const CLIP_BRACE := &"petals_brace"
const CLIP_FALL := &"petals_fall"
const CLIP_GLARE := &"iris_glare"
const VALVE_CLIPS: Array[StringName] = [&"valve_vent", &"valve_vent_1", &"valve_vent_2"]
## A hit this big on a valve or the iris makes the petals brace.
const HEAVY_HIT_DAMAGE := 40.0
const FALL_CLIP_S := 1.5
## The valve's glow surface in the rig (the amber discharge funnel) and its tint while it is not live.
const RIG_VALVE_GLOW := "core_glow"
const VALVE_DARK := Color(0.12, 0.1, 0.1, 1.0)
const WEAKPOINT_EMISSION_ENERGY := 0.55
## The petals, iris and lids are always shown together: one merged mesh (2 draws instead of 8).
const RIG_FRAME := "frame"
const RIG_FRAME_PARTS: Array[String] = ["petal_0", "petal_1", "petal_2", "petal_3", "iris", "iris_lid_up",
		"iris_lid_down"]
## Only the big shapes get the ink outline pass; the Core stays inside its draw budget (#1014).
const RIG_INKED_PARTS: Array[String] = ["body", "frame"]
## core.glb is 8.1 m tall; this scale puts its valves on the design's valve ring and height. The
## Core's base sits on the plinth top, 1.5 m above the hall floor (#1604): at 1.16 the valves are
## about 9.2 m above the base and 10.7 m above the floor, both inside the design's 9-11 m.
const MODEL_SCALE := 1.16
## Valve hitbox node height above the valve's base: the discharge funnel (bots and the slag aim here).
const VALVE_HITBOX_LIFT_M := 1.4
## The valve's hit area is an upright cylinder over the whole wheel and funnel (#2296): how far below the
## hitbox node its centre is, its radius and height, measured on the rig's valve mesh.
const VALVE_HITBOX_DROP_M := 0.63
const VALVE_HITBOX_RADIUS_M := 0.75
const VALVE_HITBOX_HEIGHT_M := 1.75
## The shell the player cannot walk into (#1970): [bottom, top, radius] in metres above the Core's
## base, measured on `core.glb` at MODEL_SCALE. The petals' band is wider while they are on.
const SHELL_BANDS: Array[Vector3] = [Vector3(0.0, 1.0, 4.2), Vector3(1.0, 2.0, 3.8),
		Vector3(2.0, 3.0, 3.2), Vector3(3.0, 9.5, 2.3)]
const PETAL_BAND := Vector3(3.5, 7.5, 2.8)
const PLAYER_RADIUS_M := 0.4
## How fast the lids snap for the breath, and how fast they open for the finish.
const IRIS_SNAP_SPEED := 20.0
const IRIS_SLOW_SPEED := 3.0
## The wake (#1577): on `boss_started` the lids open for the title card, then close. Visual only.
const WAKE_EYE_S := 2.0
const LID_OPEN_DEG := 100.0

signal valve_destroyed(index: int)
signal iris_killed()
signal attack_started(kind: StringName)
signal petals_dropped()
signal iris_opened()
## A plasma bolt left the Core (tests and the controller follow it from here).
signal bolt_fired(bolt: Node3D)
## One flame tick reached `target`.
signal breath_hit(target: Node3D)
## The pendulum swing (#566): the tell is over and the core starts to move; then it is home again
## (also emitted when a swing is cancelled, so the cables can be let go).
signal swing_started(direction: Vector3)
signal swing_ended()

## Stages of the fixed arc, as fractions of `boss_swing_s`: wind back and drop, sweep out, come home.
const SWING_WIND_END := 0.25
const SWING_OUT_END := 0.65
## Metres the core pulls back away from the side it is about to sweep, as a fraction of the arc.
const SWING_WIND_BACK := 0.15
## The core comes all the way down to head height when the arc is at least this long; shorter arcs dip less.
const SWING_FULL_DIP_ARC_M := 6.0
const PLAYER_HEIGHT_M := 1.8

enum State { IDLE, PLASMA_TELL, BREATH_TELL, BREATH_FLAME }

var _state: State = State.IDLE
var _state_left: float = 0.0
## Seconds left of a cable-cut stagger: no attack starts while it runs.
var _stagger_left: float = 0.0
var _tick_left: float = 0.0
var _target: Node3D
var _breath_dir := Vector3.FORWARD
var _petals_down: bool = false
var _hang_target_m: float = 0.0
var _hang_m: float = 0.0
## Horizontal offset and height change the swing adds to the hang position (heart space).
var _swing_offset := Vector3.ZERO
var _swinging: bool = false
var _swing_tell_left: float = 0.0
var _swing_time: float = 0.0
var _swing_dir := Vector3.FORWARD
var _swing_arc_m: float = 0.0
var _swing_floor_y: float = 0.0
var _swing_struck: bool = false
var _iris_timer: float = 0.0
var _iris_amount: float = 0.0
var _iris_dead: bool = false
var _wake_eye_left: float = 0.0
## After `boss_defeated` the core is scrap: no glow, no turning, no clips, no attacks (#1577).
var _dead: bool = false
var _valve_dead: Array[bool] = [false, false, false]
var _valves_enabled: bool = true
var _petal_rest: Array[Transform3D] = []
var _petal_tweens: Array[Tween] = []

var _body: Node3D
var _model: Node3D
var _glb: Node3D
var _shell: MeshInstance3D
var _shell_mat: StandardMaterial3D
var _petals: Array[Node3D] = []
var _valves: Array[Node3D] = []
var _valve_boxes: Array[Node3D] = []
var _valve_health: Array[BossPartDamageable] = []
## The glb's broken-vent meshes. A `VentBroken` node holds its mesh only while that valve is broken, so
## three hidden meshes are not carried (and counted) beside the intact ones.
var _broken_meshes: Array[Mesh] = []
var _iris: Node3D
var _iris_health: BossPartDamageable
var _iris_box: Node3D
var _lid_up: Node3D
var _lid_down: Node3D
var _glow_light: OmniLight3D
var _bolt_glow: OmniLight3D
var _flame: Node3D
var _iris_pos_local := Vector3.ZERO

# rigged visual (#1014)
var _rig: Node3D
var _flame_mesh: Mesh
var _flame_cone: MeshInstance3D
var _rig_player: AnimationPlayer
var _rig_skeleton: Skeleton3D
var _rig_shell_mat: ShaderMaterial
var _rig_meshes: Dictionary = {} # part name -> MeshInstance3D
var _rig_valve_vented: Array[bool] = [false, false, false]
var _vent_queue: Array[int] = []
var _vent_playing: int = -1
var _clip_busy: bool = false
var _glaring: bool = false
var _snapping: bool = false
var _variant_lib: AnimationLibrary
var _rig_start_pending: bool = false
var _lid_bones: Array[int] = []
var _lid_closed: Array[Quaternion] = []
var _lid_open: Array[Quaternion] = []
var _glow_mats: Dictionary = {} # "mesh:surface" -> [its plain material, amber, dark]
var _iris_shown_lit: bool = false


func _ready() -> void:
	_build()
	var push := ShellPush.new()
	push.core = self
	add_child(push)
	set_physics_process(true)
	Events.boss_phase_changed.connect(_on_boss_phase_changed)
	Events.boss_started.connect(_on_boss_started)
	Events.boss_defeated.connect(_on_boss_defeated)


func _exit_tree() -> void:
	if Events.boss_phase_changed.is_connected(_on_boss_phase_changed):
		Events.boss_phase_changed.disconnect(_on_boss_phase_changed)
	if Events.boss_started.is_connected(_on_boss_started):
		Events.boss_started.disconnect(_on_boss_started)
	if Events.boss_defeated.is_connected(_on_boss_defeated):
		Events.boss_defeated.disconnect(_on_boss_defeated)
	if is_instance_valid(_rig_player):
		_rig_player.stop(true) # keep the pose: applying the first frame to nodes already out of the tree crashes Godot


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for i: int in VALVE_COUNT: # stumps not yet shown are outside the tree: free them with the Core
			var stump: Variant = _rig_meshes.get("valve_%d_broken" % i)
			if is_instance_valid(stump) and (stump as Node).get_parent() == null:
				(stump as Node).free()


# ---- contract API ---------------------------------------------------------------------------

## Detaches the 4 petals onto the floor ring; they fall and then lie still.
func drop_petals() -> void:
	if _petals_down:
		return
	_petals_down = true
	var ring: float = Tune.data.boss_core_petal_ring_radius_m
	for petal: Node3D in _petals:
		var from: Transform3D = petal.global_transform
		var out: Vector3 = from.origin - global_position
		out.y = 0.0
		out = out.normalized() if out.length() > 0.01 else Vector3.RIGHT
		petal.reparent(self, true)
		var end_origin: Vector3 = global_position + out * ring + Vector3.UP * 0.25
		var end_basis: Basis = from.basis * Basis(Vector3.RIGHT, deg_to_rad(90.0))
		var tween: Tween = petal.create_tween()
		_petal_tweens.append(tween)
		tween.tween_method(_fall_petal.bind(petal, from, end_origin, end_basis), 0.0, 1.0,
				Tune.data.boss_core_petal_fall_s)
	_rig_play(CLIP_FALL, FALL_CLIP_S / maxf(Tune.data.boss_core_petal_fall_s, 0.1))
	petals_dropped.emit()


## `&"plasma"` or `&"breath"`. False when busy, or when there is nobody to aim at.
func attack(kind: StringName) -> bool:
	if _dead or _state != State.IDLE or _stagger_left > 0.0 or _get_target() == null:
		return false
	match kind:
		&"plasma":
			_state = State.PLASMA_TELL
			_state_left = Tune.data.boss_core_plasma_tell_s
		&"breath":
			_state = State.BREATH_TELL
			_state_left = Tune.data.boss_core_breath_tell_s
			_breath_dir = _iris_global_position().direction_to(_chest_of(_get_target()))
		_:
			return false
	attack_started.emit(kind)
	return true


## Metres the core's base hangs above the plinth; it glides there.
func set_hang_height(m: float) -> void:
	_hang_target_m = maxf(m, 0.0)


func get_hang_height() -> float:
	return _hang_m


## The iris takes damage for `s` seconds (and shows itself), then closes again.
func open_iris(s: float) -> void:
	if _iris_dead or s <= 0.0:
		return
	_iris_timer = s
	_iris_health.locked = false
	_iris_box.set(&"collision_layer", WEAKPOINT_LAYER)
	iris_opened.emit()


# ---- controller API (BossController, #553) --------------------------------------------------

func petals_down() -> bool:
	return _petals_down


func is_attacking() -> bool:
	return _state != State.IDLE or _swinging


## The pendulum swing: after `tell_s` of standing still (the cables groan) the core sweeps along the
## horizontal `direction` for `arc_m` metres at head height above `floor_y` (world), then comes home.
## Stepped by `advance()`. False while busy.
func swing(direction: Vector3, arc_m: float, tell_s: float, floor_y: float) -> bool:
	if _dead or is_attacking() or _stagger_left > 0.0 or _swing_offset != Vector3.ZERO:
		return false
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length() < 0.01:
		return false
	_swinging = true
	_swing_dir = flat.normalized()
	_swing_arc_m = arc_m
	_swing_tell_left = tell_s
	_swing_time = 0.0
	_swing_floor_y = floor_y
	_swing_struck = false
	return true


## True from the tell until the core is home again.
func is_swinging() -> bool:
	return _swinging


func is_swing_telegraphing() -> bool:
	return _swinging and _swing_tell_left > 0.0


func swing_direction() -> Vector3:
	return _swing_dir


## A cable was cut: the core is knocked off its attack for `seconds`. Any wind-up is cancelled and no
## attack starts until the stagger is over.
func stagger(seconds: float) -> void:
	if seconds <= 0.0:
		return
	_stagger_left = maxf(_stagger_left, seconds)
	cancel_wind_up()


## Ends a plasma or breath wind-up (or a breath in progress) now. Starts no stagger.
func cancel_wind_up() -> void:
	_cancel_swing()
	if _state == State.IDLE:
		return
	_show_flame(false)
	_end_attack()


func is_staggered() -> bool:
	return _stagger_left > 0.0


func hang_height() -> float:
	return get_hang_height()


## Shows or hides the valves as targets. While off (Phase 1, and a Phase 2 resume until the controller
## opens them) they take no damage, no shot or blast can reach them and their amber funnels go dark.
func set_valves_enabled(on: bool) -> void:
	_valves_enabled = on
	for i: int in VALVE_COUNT:
		_valve_health[i].locked = not on or _valve_dead[i]
		if not _valve_dead[i]:
			_valve_boxes[i].set(&"collision_layer", WEAKPOINT_LAYER if on else 0)
		_rig_light_valve(i, on)


## True while valve `index` shows its amber weakpoint glow (live and enabled).
func is_valve_lit(index: int) -> bool:
	return _valves_enabled and not _valve_dead[index]


## The controller's per-frame call. The core ticks its attacks in `_physics_process`; only the swing
## runs on the controller's clock (so its tell and arc step deterministically).
func advance(delta: float) -> void:
	if not _swinging:
		return
	if _swing_tell_left > 0.0:
		_swing_tell_left -= delta
		if _swing_tell_left > 0.0001:
			return
		_swing_tell_left = 0.0
		swing_started.emit(_swing_dir)
		return
	_swing_time += delta
	var u: float = clampf(_swing_time / Tune.data.boss_swing_s, 0.0, 1.0)
	_swing_offset = _swing_pose(u)
	_apply_body_position()
	_swing_hit_check()
	if u >= 1.0:
		_end_swing()


## Petals back on, valves and iris restored (checkpoint resume at the start of Phase 2).
func reset() -> void:
	_clear_bolts()
	for tween: Tween in _petal_tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_petal_tweens.clear()
	_dead = false
	_wake_eye_left = 0.0
	_petals_down = false
	for i: int in PETAL_COUNT:
		_petals[i].reparent(_body, false)
		_petals[i].transform = _petal_rest[i]
		_petals[i].visible = true
	for i: int in VALVE_COUNT:
		_valve_dead[i] = false
		_valve_health[i].max_health = Tune.data.boss_valve_hp
		_valve_boxes[i].set(&"collision_layer", WEAKPOINT_LAYER)
		_valves[i].visible = true
		_show_valve_broken(i, false)
	set_valves_enabled(false)
	_iris_dead = false
	_iris_timer = 0.0
	_iris_health.max_health = Tune.data.boss_iris_hp
	_iris_health.locked = true
	_iris_box.set(&"collision_layer", 0)
	_stagger_left = 0.0
	_cancel_swing()
	_swing_offset = Vector3.ZERO # a restart may snap
	_hang_m = 0.0
	_hang_target_m = 0.0
	_apply_body_position()
	_state = State.IDLE
	_show_flame(false)
	_end_attack()
	_rig_reset()


## Frees this Core's plasma bolts still in flight, parried ones too. They are stopped at once:
## `queue_free` alone would let one land later in the same frame.
func _clear_bolts() -> void:
	if get_parent() == null:
		return
	for node: Node in get_parent().get_children():
		var bolt := node as BossPlasmaBolt
		if bolt != null and bolt.core == self:
			bolt.process_mode = Node.PROCESS_MODE_DISABLED
			bolt.queue_free()


## Petals gone and valves dead without events (debug start at Phase 3).
func retire_valves() -> void:
	drop_petals()
	for i: int in VALVE_COUNT:
		_valve_dead[i] = true
		_valve_health[i].locked = true
		_valve_boxes[i].set(&"collision_layer", 0)
		_valves[i].visible = false
		_rig_valve_vented[i] = true
		_rig_show_valve(i, false)
	_rig_snap_fallen()


func kill_valve(index: int) -> void:
	if not _petals_down:
		drop_petals()
	_valve_health[index].locked = false
	_valve_health[index].apply_damage(_valve_health[index].health * 10.0, self, true)


func kill_iris() -> void:
	_iris_health.locked = false
	_iris_health.apply_damage(_iris_health.health * 10.0, self, true)


# ---- queries --------------------------------------------------------------------------------

func set_target(target: Node3D) -> void:
	_target = target


func is_iris_open() -> bool:
	return _iris_timer > 0.0 and not _iris_dead


func is_petals_dropped() -> bool:
	return _petals_down


func get_petals() -> Array[Node3D]:
	return _petals


func is_busy() -> bool:
	return _state != State.IDLE


func valves_alive() -> int:
	return _valve_dead.count(false)


func get_valve_hitbox(index: int) -> Node3D:
	return _valve_boxes[index]


func get_valve_health(index: int) -> BossPartDamageable:
	return _valve_health[index]


func get_iris_hitbox() -> Node3D:
	return _iris_box


func get_iris_health() -> BossPartDamageable:
	return _iris_health


## The hitbox of the live valve closest to `from`, or null when all three are gone.
func nearest_live_valve_hitbox(from: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d: float = INF
	for i: int in VALVE_COUNT:
		if _valve_dead[i]:
			continue
		var d: float = from.distance_to(_valve_boxes[i].global_position)
		if d < best_d:
			best_d = d
			best = _valve_boxes[i]
	return best


## True when `point` is inside the flame cone locked at the start of the breath and nothing solid
## stands between it and the iris.
func is_in_breath(point: Vector3) -> bool:
	var origin: Vector3 = _iris_global_position()
	var to_point: Vector3 = point - origin
	if to_point.length() > Tune.data.boss_core_breath_range_m or to_point.length() < 0.01:
		return false
	if rad_to_deg(_breath_dir.angle_to(to_point)) > Tune.data.boss_core_breath_half_angle_deg:
		return false
	var query := PhysicsRayQueryParameters3D.create(origin, point, 1)
	var target: CollisionObject3D = _get_target() as CollisionObject3D
	if target != null: # the player is on layer 1 too: their own body is not a wall
		query.exclude = [target.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# ---- per frame ------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _rig_start_pending:
		_rig_start_pending = false
		_rig_rest()
	_stagger_left = maxf(_stagger_left - delta, 0.0)
	_hang_m = move_toward(_hang_m, _hang_target_m, Tune.data.boss_core_hang_speed_mps * delta)
	if not _swinging: # a cancelled swing eases home; it hits nobody on the way
		_swing_offset = _swing_offset.move_toward(Vector3.ZERO, Tune.data.boss_swing_return_mps * delta)
	_apply_body_position()
	_update_iris(delta)
	if _dead:
		return
	if _state == State.IDLE or _state == State.PLASMA_TELL:
		_turn_to_target(delta)
	match _state:
		State.PLASMA_TELL:
			_state_left -= delta
			var progress: float = 1.0 - clampf(_state_left / Tune.data.boss_core_plasma_tell_s, 0.0, 1.0)
			_set_glow(PARRY_CYAN, lerpf(0.6, 4.0, progress), lerpf(2.0, 9.0, progress))
			if _state_left <= 0.0:
				_launch_bolt()
				_end_attack()
		State.BREATH_TELL:
			_state_left -= delta
			var progress: float = 1.0 - clampf(_state_left / Tune.data.boss_core_breath_tell_s, 0.0, 1.0)
			_set_glow(ROAR_WHITE, lerpf(0.6, 4.5, progress), lerpf(2.0, 12.0, progress))
			if _state_left <= 0.0:
				_state = State.BREATH_FLAME
				_state_left = Tune.data.boss_core_breath_flame_s
				_tick_left = 0.0
				_show_flame(true)
		State.BREATH_FLAME:
			_state_left -= delta
			_tick_left -= delta
			if _tick_left <= 0.0:
				_tick_left = Tune.data.boss_core_breath_tick_s
				_breath_tick()
			if _state_left <= 0.0:
				_show_flame(false)
				_end_attack()


# ---- solid shell (#1970) --------------------------------------------------------------------

## Pushes the player out after they have moved. A collider would also stop shots, bolts and enemy
## sight rays, several of which use a full mask.
class ShellPush extends Node:
	var core: BossCore

	func _ready() -> void:
		process_physics_priority = 1 # after the player's own move

	func _physics_process(_delta: float) -> void:
		core.push_out_of_shell()


## Moves a player who is inside the shell horizontally back to its surface. Not while the heart
## sweeps: the swing has to reach them to hit them.
func push_out_of_shell() -> void:
	if _swinging and _swing_tell_left <= 0.0:
		return
	var player := _get_target() as CharacterBody3D
	if player == null:
		return
	var from_axis: Vector3 = player.global_position - _body.global_position
	var radius: float = _shell_radius(from_axis.y, from_axis.y + PLAYER_HEIGHT_M)
	if radius <= 0.0:
		return
	var reach: float = radius + PLAYER_RADIUS_M
	var flat := Vector3(from_axis.x, 0.0, from_axis.z)
	var dist: float = flat.length()
	if dist >= reach:
		return
	var out: Vector3 = flat / dist if dist > 0.01 else global_basis.z
	player.global_position += out * (reach - dist)
	var inward: float = minf(player.velocity.dot(out), 0.0)
	player.velocity -= out * inward


## The widest part of the shell between heights `low` and `high` above the base; 0 when clear of it.
func _shell_radius(low: float, high: float) -> float:
	var radius: float = 0.0
	for band: Vector3 in SHELL_BANDS:
		if high > band.x and low < band.y:
			radius = maxf(radius, band.z)
	if not _petals_down and high > PETAL_BAND.x and low < PETAL_BAND.y:
		radius = maxf(radius, PETAL_BAND.z)
	return radius


# ---- pendulum swing -------------------------------------------------------------------------

## Offset from the hang position at fraction `u` of the swing: a fixed scripted arc, no rope physics.
func _swing_pose(u: float) -> Vector3:
	var arc: float = _swing_arc_m
	var back: float = -arc * SWING_WIND_BACK
	var head_y: float = _swing_floor_y + Tune.data.boss_swing_head_height_m - global_position.y
	var drop: float = (head_y - _hang_m) * clampf(arc / SWING_FULL_DIP_ARC_M, 0.0, 1.0)
	var x: float
	var dip: float
	if u < SWING_WIND_END:
		var t: float = smoothstep(0.0, 1.0, u / SWING_WIND_END)
		x = back * t
		dip = t
	elif u < SWING_OUT_END:
		var t: float = smoothstep(0.0, 1.0, (u - SWING_WIND_END) / (SWING_OUT_END - SWING_WIND_END))
		x = lerpf(back, arc, t)
		dip = 1.0
	else:
		var t: float = smoothstep(0.0, 1.0, (u - SWING_OUT_END) / (1.0 - SWING_OUT_END))
		x = arc * (1.0 - t)
		dip = 1.0 - pow(t, 4.0) # stays low until it is nearly home
	var dir: Vector3 = global_transform.basis.inverse() * _swing_dir
	return dir * x + Vector3.UP * drop * dip


func _apply_body_position() -> void:
	_body.position = Vector3(0.0, _hang_m, 0.0) + _swing_offset


## The hull hits a player once per swing: inside the radius, and neither under nor over it.
func _swing_hit_check() -> void:
	if _swing_struck:
		return
	var target: Node3D = _get_target()
	if target == null or not target.has_method(&"apply_damage"):
		return
	var base: Vector3 = _body.global_position
	var flat: Vector3 = target.global_position - base
	flat.y = 0.0
	var feet: float = target.global_position.y
	if flat.length() > Tune.data.boss_swing_hit_radius_m or feet + PLAYER_HEIGHT_M < base.y \
			or feet > base.y + Tune.data.boss_swing_hit_height_m:
		return
	_swing_struck = true
	target.call(&"apply_damage", Tune.data.boss_swing_damage, self)
	if target.has_method(&"launch"):
		var away: Vector3 = flat.normalized() if flat.length() > 0.01 else _swing_dir
		target.call(&"launch", away * Tune.data.boss_swing_knockback_mps + Vector3.UP * 4.0)


func _cancel_swing() -> void:
	if _swinging:
		_end_swing()


func _end_swing() -> void:
	_swinging = false
	_swing_tell_left = 0.0
	swing_ended.emit()


func _end_attack() -> void:
	_state = State.IDLE
	_state_left = 0.0
	_set_glow(SHELL_IDLE_EMISSION, 0.0 if _dead else SHELL_IDLE_ENERGY, 0.0)


func _update_iris(delta: float) -> void:
	if _wake_eye_left > 0.0:
		_wake_eye_left = maxf(_wake_eye_left - delta, 0.0)
	if _iris_timer > 0.0:
		_iris_timer -= delta
		if _iris_timer <= 0.0 and not _iris_dead:
			_iris_timer = 0.0
			_iris_health.locked = true
			_iris_box.set(&"collision_layer", 0)
	var wide: bool = _iris_dead or _iris_timer > 0.0 or _wake_eye_left > 0.0 \
			or _state == State.BREATH_TELL or _state == State.BREATH_FLAME
	var speed: float = IRIS_SNAP_SPEED if (_state == State.BREATH_TELL \
			or _state == State.BREATH_FLAME) else IRIS_SLOW_SPEED
	_iris_amount = move_toward(_iris_amount, 1.0 if wide else 0.0, speed * delta)
	if is_iris_open() != _iris_shown_lit:
		_light_iris(is_iris_open())
	_lid_up.rotation.x = deg_to_rad(LID_OPEN_DEG) * _iris_amount
	_lid_down.rotation.x = -deg_to_rad(LID_OPEN_DEG) * _iris_amount
	_rig_pose_lids()


func _turn_to_target(delta: float) -> void:
	var target: Node3D = _get_target()
	if target == null:
		return
	var flat: Vector3 = target.global_position - global_position
	flat.y = 0.0
	if flat.length() < 0.5:
		return
	# the iris is on local +Z, so facing the player means yaw = atan2(x, z) in the core's frame
	var local: Vector3 = global_transform.basis.inverse() * flat
	var want: float = atan2(local.x, local.z)
	var step: float = deg_to_rad(Tune.data.boss_core_turn_deg_s) * delta
	_body.rotation.y += clampf(angle_difference(_body.rotation.y, want), -step, step)


func _breath_tick() -> void:
	var target: Node3D = _get_target()
	if target == null or not target.has_method(&"apply_damage"):
		return
	if is_in_breath(_chest_of(target)):
		target.call(&"apply_damage", Tune.data.boss_core_breath_tick_damage, self)
		breath_hit.emit(target)


func _launch_bolt() -> void:
	var target: Node3D = _get_target()
	if target == null or get_parent() == null:
		return
	var bolt: BossPlasmaBolt = BoltScene.instantiate()
	bolt.core = self
	bolt.radius_m = Tune.data.boss_core_plasma_radius_m
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = bolt.radius_m
	sphere.height = bolt.radius_m * 2.0
	orb.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = PARRY_CYAN
	mat.emission_enabled = true
	mat.emission = PARRY_CYAN
	mat.emission_energy_multiplier = 3.0
	orb.material_override = mat
	bolt.add_child(orb)
	# One lamp for the bolts (#798): a bolt takes it only if no other bolt is carrying it; it dies with its bolt.
	if not is_instance_valid(_bolt_glow) or _bolt_glow.is_queued_for_deletion():
		_bolt_glow = OmniLight3D.new()
		_bolt_glow.add_to_group(&"effect_light")
		_bolt_glow.light_color = PARRY_CYAN
		_bolt_glow.light_energy = 3.0
		_bolt_glow.omni_range = 7.0
		bolt.add_child(_bolt_glow)
	get_parent().add_child(bolt)
	bolt.attack.damage = Tune.data.boss_core_plasma_damage
	bolt.fire(self, _iris_global_position(), target, Tune.data.boss_core_plasma_speed_mps)
	bolt_fired.emit(bolt)


# ---- rigged visual (#1014) ---------------------------------------------------------------------
# The game's timing decides when; the clips only show it. Colliders, health and the petal
# tween keep running on the core.glb frame, which is just not drawn.

func _on_boss_phase_changed(phase: int) -> void:
	if phase < 4 and _dead:
		_revive() # a restart of the fight (debug start or checkpoint resume)
	if phase == 3 and is_node_ready() and not is_queued_for_deletion():
		_rig_glare()


## The wake (#1577): the lids open for the title card, then close. The iris stays locked.
func _on_boss_started(_per_phase: Array) -> void:
	if _dead:
		_revive()
	_wake_eye_left = WAKE_EYE_S


## The wreck is scrap (#1577): glow off, no flame, idle motion and turning stopped.
func _on_boss_defeated() -> void:
	_dead = true
	_cancel_swing()
	_wake_eye_left = 0.0
	_show_flame(false)
	_end_attack()
	_clear_bolts()
	if _rig_player != null:
		_rig_player.pause()


func _revive() -> void:
	_dead = false
	_end_attack()
	_rig_rest()


func _on_part_damaged(amount: float, _source: Node, _is_weakpoint: bool) -> void:
	if amount >= HEAVY_HIT_DAMAGE and not _petals_down:
		_rig_play(CLIP_BRACE, 1.0, false)


## Hides the core.glb meshes and shows the rigged model in the same place: same turn and scale.
func _build_rig() -> void:
	var frame_meshes: Array[Node] = _body.find_children("*", "MeshInstance3D", true, false)
	for node: Node in frame_meshes:
		(node as MeshInstance3D).layers = 0
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not ResourceLoader.exists(RIG_PATH, "PackedScene"):
		push_warning("BossCore: %s is not imported; the Core stays undrawn" % RIG_PATH)
		return
	# The frame is never drawn under the rig, so it carries no mesh data either: only the valves'
	# `Vent` meshes stay, because the hitbox placement and test_boss_core_model read them.
	for node: Node in frame_meshes:
		if node.name != &"Vent":
			(node as MeshInstance3D).mesh = null
	_rig = (ResourceLoader.load(RIG_PATH, "PackedScene") as PackedScene).instantiate() as Node3D
	_rig.name = "Rig"
	_rig.rotation.y = PI
	_rig.scale = Vector3.ONE * MODEL_SCALE
	_body.add_child(_rig)
	_rig_player = _rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_rig_skeleton = _rig.find_child("Skeleton3D", true, false) as Skeleton3D
	_variant_lib = AnimationLibrary.new()
	_rig_player.add_animation_library(&"v", _variant_lib) # this core's own copies; the glb's library is shared
	for node: Node in _rig_skeleton.get_children():
		if node is MeshInstance3D:
			_rig_meshes[String(node.name).trim_suffix("_mesh")] = node
	_skin_parts()
	# Parts that are always shown together draw as one mesh per material (same skin, same bones).
	_merge_rig_parts(RIG_FRAME, RIG_FRAME_PARTS)
	for i: int in VALVE_COUNT:
		_merge_rig_parts("valve_%d" % i, ["valve_%d" % i, "valve_%d_cap" % i])
	_apply_rig_materials()
	for i: int in VALVE_COUNT:
		# A stump joins the skeleton only when its valve breaks (`_rig_show_valve`).
		var stump := _rig_meshes["valve_%d_broken" % i] as MeshInstance3D
		stump.visible = false
		_rig_skeleton.remove_child(stump)
	var idle: Animation = _rig_player.get_animation(CLIP_IDLE)
	var glare: Animation = _rig_player.get_animation(CLIP_GLARE)
	for bone_name: String in ["iris_lid_up", "iris_lid_down"]:
		_lid_bones.append(_rig_skeleton.find_bone(bone_name))
		var path := NodePath("%s:%s" % [RIG_SKELETON_PATH, bone_name])
		_lid_closed.append(idle.rotation_track_interpolate(idle.find_track(path, Animation.TYPE_ROTATION_3D), 0.0))
		_lid_open.append(glare.rotation_track_interpolate(glare.find_track(path, Animation.TYPE_ROTATION_3D),
				glare.length))
	_rig_player.animation_finished.connect(_on_rig_clip_finished)
	for part: Node3D in [_valves[0], _valves[1], _valves[2], _iris]:
		(part.get_node(^"Health") as Damageable).damaged.connect(_on_part_damaged)
	_light_iris(false)
	_rig_start_pending = true # idle starts on the first physics frame


## The detailed SAM 3D shells over the rig's own: same bones, same space (`BossPartSkin`). The valves' caps and
## the eye stay the rig's: they carry the glow.
func _skin_parts() -> void:
	BossPartSkin.swap(_rig_meshes["body"] as MeshInstance3D, "body")
	BossPartSkin.use_sheet(_rig_meshes["iris"] as MeshInstance3D)
	for i: int in VALVE_COUNT:
		BossPartSkin.use_sheet(_rig_meshes["valve_%d_cap" % i] as MeshInstance3D)
	for lid: String in ["lid_up", "lid_down"]:
		BossPartSkin.swap(_rig_meshes["iris_" + lid] as MeshInstance3D, lid)
	for spec: Array in [["petal_", 4], ["valve_", VALVE_COUNT]]:
		var first: Mesh = (_rig_meshes[spec[0] + "0"] as MeshInstance3D).mesh
		for i: int in int(spec[1]):
			BossPartSkin.swap(_rig_meshes[spec[0] + str(i)] as MeshInstance3D,
					String(spec[0]).trim_suffix("_"), first)


## The glb's materials under the comic shader by name. The body keeps its own so the tell glow
## (cyan, roar white) lights it alone.
func _apply_rig_materials() -> void:
	var shared: Dictionary = {}
	for part_name: String in _rig_meshes:
		var mesh_node := _rig_meshes[part_name] as MeshInstance3D
		var inked: bool = RIG_INKED_PARTS.has(part_name)
		for i: int in mesh_node.mesh.get_surface_count():
			var source := mesh_node.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null:
				continue
			var mat: ShaderMaterial
			if part_name == "body":
				mat = _make_comic_mat(source, inked)
				mat.set_shader_parameter(&"emissive_enabled", true)
				mat.set_shader_parameter(&"emissive_color", SHELL_IDLE_EMISSION)
				mat.set_shader_parameter(&"emissive_energy", SHELL_IDLE_ENERGY)
				mat.set_shader_parameter(&"emissive_lighting_weight", 1.0)
				_rig_shell_mat = mat
			else:
				var key := "%d:%s" % [source.get_instance_id(), inked]
				if not shared.has(key):
					shared[key] = _make_comic_mat(source, inked)
				mat = shared[key]
			mesh_node.set_surface_override_material(i, mat)


## `inked` adds the #141012 outline pass: one more draw per surface, so only the big shapes get it.
func _make_comic_mat(source: BaseMaterial3D, inked: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	mat.set_shader_parameter(&"albedo_color", Color.WHITE if source.albedo_texture != null else source.albedo_color)
	if source.albedo_texture != null:
		mat.set_shader_parameter(&"albedo_texture", source.albedo_texture)
	CharacterLook.apply(mat)
	mat.set_shader_parameter(&"specular_strength", 0.06)
	mat.set_shader_parameter(&"specular_exponent", 18.0)
	if not inked:
		return mat
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = 0.03
	ink.albedo_color = Color(0.0784, 0.0627, 0.0706, 1.0) # #141012
	mat.next_pass = ink
	return mat


## Replaces the rig meshes `parts` with one mesh named `merged`: one surface per material, the parts'
## vertices appended in order. All rig meshes share one skin and sit at the skeleton's origin, so
## bone indices and weights carry over unchanged.
func _merge_rig_parts(merged: String, parts: Array) -> void:
	var skin: Skin = (_rig_meshes[parts[0]] as MeshInstance3D).skin
	var groups: Dictionary = {} # source material -> {arrays, format}
	var order: Array[Material] = []
	for part: String in parts:
		var node := _rig_meshes[part] as MeshInstance3D
		for i: int in node.mesh.get_surface_count():
			var source: Material = node.mesh.surface_get_material(i)
			var arrays: Array = node.mesh.surface_get_arrays(i)
			if not groups.has(source):
				groups[source] = {"arrays": arrays, "format": node.mesh.surface_get_format(i)}
				order.append(source)
			else:
				_append_surface(groups[source]["arrays"], arrays)
		_rig_meshes.erase(part)
		_rig_skeleton.remove_child(node)
		node.free()
	var mesh := ArrayMesh.new()
	for source: Material in order:
		var flags: int = int(groups[source]["format"]) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, groups[source]["arrays"], [], {}, flags)
		mesh.surface_set_material(mesh.get_surface_count() - 1, source)
	var merged_node := MeshInstance3D.new()
	merged_node.name = "%s_mesh" % merged
	merged_node.mesh = mesh
	merged_node.skin = skin
	_rig_skeleton.add_child(merged_node)
	merged_node.skeleton = merged_node.get_path_to(_rig_skeleton)
	_rig_meshes[merged] = merged_node


static func _append_surface(into: Array, more: Array) -> void:
	var base: int = (into[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for k: int in Mesh.ARRAY_MAX:
		if into[k] == null or more[k] == null:
			continue
		if k == Mesh.ARRAY_INDEX:
			var idx: PackedInt32Array = into[k]
			for v: int in (more[k] as PackedInt32Array):
				idx.append(v + base)
			into[k] = idx
		else:
			var joined: Variant = into[k]
			joined.append_array(more[k])
			into[k] = joined


## `clip`, minus the tracks of bones whose pose the game holds: fallen petals, vented valves and
## (except in the glare) the lids, which follow the iris code. Cached in the player's library.
func _variant(clip: StringName) -> StringName:
	var frozen: PackedStringArray = []
	if _petals_down and clip != CLIP_FALL:
		for i: int in PETAL_COUNT:
			frozen.append("petal_%d" % i)
	for i: int in VALVE_COUNT:
		if _rig_valve_vented[i]:
			frozen.append("valve_%d" % i)
			frozen.append("valve_%d_cap" % i)
	if clip != CLIP_GLARE:
		frozen.append("iris_lid_up")
		frozen.append("iris_lid_down")
	if frozen.is_empty():
		return clip
	var key := StringName("%s+%s" % [clip, "+".join(frozen)])
	var full := StringName("v/%s" % key)
	if _variant_lib.has_animation(key):
		return full
	var copy: Animation = (_rig_player.get_animation(clip) as Animation).duplicate()
	for track: int in range(copy.get_track_count() - 1, -1, -1):
		if frozen.has(String(copy.track_get_path(track).get_concatenated_subnames())):
			copy.remove_track(track)
	# Adding moves the player's animation table, and the playing clip is held by address: the next
	# play() would read freed memory (signal 11). Let go of it first; the pose stays.
	_rig_player.stop(true)
	_variant_lib.add_animation(key, copy)
	return full


func _rig_rest() -> void:
	if _rig_player == null or _dead:
		return
	_clip_busy = false
	_glaring = false
	_rig_player.speed_scale = 1.0
	_rig_player.play(_variant(CLIP_IDLE))


## A one-shot clip. A `forced` one cuts whatever plays; the brace only plays on an idle core.
func _rig_play(clip: StringName, speed: float, forced: bool = true) -> void:
	if _rig_player == null or not _rig_player.is_inside_tree():
		return
	if _clip_busy and not forced:
		return
	_clip_busy = true
	_rig_player.speed_scale = speed
	_play_clip_deferred.call_deferred(_variant(clip))


## Played on the idle frame, so a clip never starts from inside a physics, signal or test step.
func _play_clip_deferred(clip: StringName) -> void:
	if not _dead and is_instance_valid(_rig_player) and _rig_player.is_inside_tree():
		_rig_player.play(clip)


func _rig_vent(index: int) -> void:
	if _rig_player == null:
		return
	if _vent_playing >= 0 or _glaring:
		_vent_queue.append(index)
		return
	_rig_start_vent(index)


func _rig_start_vent(index: int) -> void:
	_vent_playing = index
	_rig_show_valve(index, false)
	_rig_play(VALVE_CLIPS[index], 1.0)


## The valve's intact body and cap, or its broken stump (the cap stays gone once vented).
func _rig_show_valve(index: int, intact: bool) -> void:
	if _rig_player == null:
		return
	(_rig_meshes["valve_%d" % index] as MeshInstance3D).visible = intact # body and cap, merged
	var stump := _rig_meshes["valve_%d_broken" % index] as MeshInstance3D
	if not intact and stump.get_parent() == null:
		_rig_skeleton.add_child(stump)
	stump.visible = not intact


## The eye glows amber only while it can be shot; the lids also open for the wake and the breath.
func _light_iris(on: bool) -> void:
	_iris_shown_lit = on
	_rig_tint(RIG_FRAME, on, true)


## A live valve is amber all over, so it reads from any side; while it cannot be shot it has its own
## paint and a dark funnel (art bible: amber is for weakpoints only). Without the rig there is nothing
## to tint.
func _rig_light_valve(index: int, lit: bool) -> void:
	_rig_tint("valve_%d" % index, lit, false)


## Surfaces of the rig mesh `part` called `core_glow` are amber when `lit`, else dark. The other
## surfaces are amber when `lit` too, unless `glow_only`, and keep their own paint when not.
func _rig_tint(part: String, lit: bool, glow_only: bool) -> void:
	if _rig_player == null:
		return
	var node := _rig_meshes.get(part) as MeshInstance3D
	if node == null:
		return
	for s: int in node.mesh.get_surface_count():
		var source: Material = node.mesh.surface_get_material(s)
		var glow: bool = source != null and source.resource_name == RIG_VALVE_GLOW
		if glow_only and not glow:
			continue
		var key := "%s:%d" % [part, s]
		if not _glow_mats.has(key):
			var plain := node.get_surface_override_material(s) as ShaderMaterial
			if plain == null:
				continue
			var amber := plain.duplicate() as ShaderMaterial
			amber.set_shader_parameter(&"albedo_color", AMBER)
			amber.set_shader_parameter(&"emissive_enabled", true)
			amber.set_shader_parameter(&"emissive_color", AMBER)
			amber.set_shader_parameter(&"emissive_energy", WEAKPOINT_EMISSION_ENERGY)
			amber.set_shader_parameter(&"emissive_lighting_weight", 1.0)
			var dark: ShaderMaterial = plain
			if glow:
				dark = plain.duplicate() as ShaderMaterial
				dark.set_shader_parameter(&"albedo_color", VALVE_DARK)
			_glow_mats[key] = [plain, amber, dark]
		node.set_surface_override_material(s, _glow_mats[key][1 if lit else 2])


func _rig_glare() -> void:
	if _rig_player == null:
		return
	_glaring = true
	_iris_amount = 1.0
	_rig_play(CLIP_GLARE, 1.0)


func _on_rig_clip_finished(anim_name: StringName) -> void:
	if _snapping:
		return
	var finished := String(anim_name)
	if finished.begins_with(String(CLIP_IDLE)):
		return
	if _vent_playing >= 0 and finished.begins_with("valve_vent"):
		_rig_valve_vented[_vent_playing] = true
		_vent_playing = -1
	_clip_busy = false
	_glaring = false
	if not _vent_queue.is_empty():
		_rig_start_vent(_vent_queue.pop_front())
		return
	_rig_rest()


## Jumps the petals to where `petals_fall` ends (checkpoint resume and debug starts).
func _rig_snap_fallen() -> void:
	if _rig_player == null or not is_inside_tree():
		return
	_snapping = true
	_rig_player.play(CLIP_FALL)
	_rig_player.advance(FALL_CLIP_S) # may emit animation_finished: ignored while snapping
	_snapping = false
	_rig_rest()


func _rig_reset() -> void:
	if _rig_player == null:
		return
	_vent_queue.clear()
	_vent_playing = -1
	for i: int in VALVE_COUNT:
		_rig_valve_vented[i] = false
		_rig_show_valve(i, true)
	_rig_player.play(CLIP_IDLE) # the plain clip keys every petal: they stand back up
	_rig_player.seek(0.0, true)
	_rig_rest()


## The lids follow the iris amount the game computes: closed pose to the glare's open pose.
func _rig_pose_lids() -> void:
	if _rig_skeleton == null or _glaring:
		return
	for k: int in _lid_bones.size():
		_rig_skeleton.set_bone_pose_rotation(_lid_bones[k], _lid_closed[k].slerp(_lid_open[k], _iris_amount))


# ---- parts ----------------------------------------------------------------------------------

func _on_valve_died(_source: Node, _by_weakpoint: bool, index: int) -> void:
	if _valve_dead[index]:
		return
	_valve_dead[index] = true
	_valve_boxes[index].set(&"collision_layer", 0)
	_show_valve_broken(index, true)
	_rig_vent(index)
	valve_destroyed.emit(index)


func _show_valve_broken(index: int, broken: bool) -> void:
	(_valves[index].get_node(^"Vent") as Node3D).visible = not broken
	var vent_broken := _valves[index].get_node(^"VentBroken") as MeshInstance3D
	vent_broken.visible = broken
	vent_broken.mesh = _broken_meshes[index] if broken else null


func _on_iris_died(_source: Node, _by_weakpoint: bool) -> void:
	if _iris_dead:
		return
	_iris_dead = true
	_iris_timer = 0.0
	_iris_box.set(&"collision_layer", 0)
	iris_killed.emit()


func _fall_petal(t: float, petal: Node3D, from: Transform3D, end_origin: Vector3,
		end_basis: Basis) -> void:
	if not is_instance_valid(petal):
		return
	var fall: float = t * t
	var origin := Vector3(lerpf(from.origin.x, end_origin.x, t), lerpf(from.origin.y, end_origin.y, fall),
			lerpf(from.origin.z, end_origin.z, t))
	petal.global_transform = Transform3D(from.basis.orthonormalized().slerp(end_basis.orthonormalized(), fall),
			origin)


func _get_target() -> Node3D:
	if is_instance_valid(_target):
		return _target
	if is_inside_tree():
		return get_tree().get_first_node_in_group(&"player") as Node3D
	return null


func _chest_of(node: Node3D) -> Vector3:
	return node.global_position + Vector3.UP * BREATH_EYE_HEIGHT_M


func _iris_global_position() -> Vector3:
	return _iris.global_position


## The tell lamp exists only while an attack glows (#798).
func _set_tell_light(color: Color, energy: float) -> void:
	if energy <= 0.0:
		if _glow_light != null:
			_body.remove_child(_glow_light)
			_glow_light.queue_free()
			_glow_light = null
		return
	if _glow_light == null:
		_glow_light = OmniLight3D.new()
		_glow_light.name = "TellLight"
		_glow_light.add_to_group(&"effect_light")
		_glow_light.position = _iris.position + Vector3(0.0, 0.0, 1.0)
		_glow_light.omni_range = 16.0
		_body.add_child(_glow_light)
	_glow_light.light_color = color
	_glow_light.light_energy = energy


func _set_glow(color: Color, shell_energy: float, light_energy: float) -> void:
	_shell_mat.emission = color
	_shell_mat.emission_energy_multiplier = shell_energy
	_set_tell_light(color, light_energy)
	if _rig_shell_mat != null:
		_rig_shell_mat.set_shader_parameter(&"emissive_color", color)
		_rig_shell_mat.set_shader_parameter(&"emissive_energy", shell_energy)


func _show_flame(on: bool) -> void:
	_flame.visible = on
	if not on:
		return
	if _flame_cone.mesh == null:
		_flame_cone.mesh = _flame_mesh
	var up: Vector3 = Vector3.UP if absf(_breath_dir.y) < 0.99 else Vector3.RIGHT
	_flame.global_transform = Transform3D(Basis.looking_at(_breath_dir, up), _iris_global_position())


# ---- model build ----------------------------------------------------------------------------

func _build() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_model = Node3D.new()
	_model.name = "Model"
	_glb = _load_model()
	_model.add_child(_glb)
	# core.glb faces glTF -Z; the iris must face local +Z, so the model turns half a circle
	_model.rotation.y = PI
	_model.scale = Vector3.ONE * MODEL_SCALE
	_body.add_child(_model)

	_shell = _part("body") as MeshInstance3D
	_shell.name = "Shell"
	var source := _shell.mesh.surface_get_material(0) as BaseMaterial3D
	_shell_mat = source.duplicate() as BaseMaterial3D
	_shell_mat.emission_enabled = true
	_shell_mat.emission = SHELL_IDLE_EMISSION
	_shell_mat.emission_energy_multiplier = SHELL_IDLE_ENERGY
	_shell.set_surface_override_material(0, _shell_mat)

	_build_petals()
	_build_valves()
	_build_iris()
	_build_rig()

	_build_flame()


## Instances `core.glb`; falls back to reading the file when the import cache is missing (fresh
## headless runs).
func _load_model() -> Node3D:
	if ResourceLoader.exists(MODEL_PATH, "PackedScene"):
		var packed := ResourceLoader.load(MODEL_PATH, "PackedScene") as PackedScene
		if packed != null:
			return packed.instantiate() as Node3D
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: Error = doc.append_from_buffer(FileAccess.get_file_as_bytes(MODEL_PATH),
			MODEL_PATH.get_base_dir(), state)
	assert(err == OK, "boss_core: cannot load %s" % MODEL_PATH)
	return doc.generate_scene(state) as Node3D


func _part(part_name: String) -> Node3D:
	var found := _glb.find_child(part_name, true, false) as Node3D
	assert(found != null, "core.glb has no part named %s" % part_name)
	return found


## Where a glb part's origin lands in the Body's frame.
func _body_pos(part: Node3D) -> Vector3:
	return _model.transform * part.position


func _build_petals() -> void:
	for i: int in PETAL_COUNT:
		var part := _part("petal_%d" % i) as Node3D
		var at: Vector3 = _body_pos(part)
		var pivot := Node3D.new()
		pivot.name = "Petal%d" % i
		# local +Z points out from the core, so the petal can fall outward
		pivot.position = at
		pivot.rotation.y = atan2(at.x, at.z)
		_body.add_child(pivot)
		part.reparent(pivot, true)
		_petals.append(pivot)
		_petal_rest.append(pivot.transform)


func _build_valves() -> void:
	for i: int in VALVE_COUNT:
		var part := _part("valve_%d" % i) as Node3D
		var broken := _part("valve_%d_broken" % i) as Node3D
		var valve := Node3D.new()
		valve.name = "Valve%d" % i
		valve.position = _body_pos(part)
		_body.add_child(valve)
		var health := PartDamageable.new()
		health.name = "Health"
		health.max_health = Tune.data.boss_valve_hp
		valve.add_child(health)
		health.died.connect(_on_valve_died.bind(i))
		part.reparent(valve, true)
		part.name = "Vent"
		broken.reparent(valve, true)
		broken.name = "VentBroken"
		broken.visible = false
		_broken_meshes.append((broken as MeshInstance3D).mesh)
		(broken as MeshInstance3D).mesh = null
		var cylinder := CylinderShape3D.new()
		var box: Node3D = _make_hitbox(&"valve_%d" % i, health, cylinder, VALVE_HITBOX_RADIUS_M)
		cylinder.height = VALVE_HITBOX_HEIGHT_M
		box.position.y = VALVE_HITBOX_LIFT_M
		(box.get_child(box.get_child_count() - 1) as CollisionShape3D).position.y = -VALVE_HITBOX_DROP_M
		valve.add_child(box)
		_valves.append(valve)
		_valve_health.append(health)
		_valve_boxes.append(box)


func _build_iris() -> void:
	var part := _part("iris")
	_lid_up = _part("iris_lid_up")
	_lid_down = _part("iris_lid_down")
	_iris = Node3D.new()
	_iris.name = "Iris"
	_iris.position = _body_pos(part)
	_body.add_child(_iris)
	_iris_health = PartDamageable.new()
	_iris_health.name = "Health"
	_iris_health.max_health = Tune.data.boss_iris_hp
	_iris_health.locked = true
	_iris.add_child(_iris_health)
	_iris_health.died.connect(_on_iris_died)
	var cylinder := CylinderShape3D.new()
	_iris_box = _make_hitbox(&"iris", _iris_health, cylinder, 1.3)
	cylinder.height = 0.3
	_iris_box.rotation_degrees.x = 90.0
	_iris_box.set(&"collision_layer", 0) # closed: nothing can hit it
	_iris.add_child(_iris_box)


func _build_flame() -> void:
	var range_m: float = Tune.data.boss_core_breath_range_m
	var base_r: float = range_m * tan(deg_to_rad(Tune.data.boss_core_breath_half_angle_deg))
	_flame = Node3D.new()
	_flame.name = "Flame"
	_flame.top_level = true
	_flame.visible = false
	var cone := MeshInstance3D.new()
	_flame_mesh = SlagGeyser.jet_mesh() # given to the cone on the first breath, so an idle Core carries no flame draw
	var mat := ShaderMaterial.new()
	mat.shader = SlagGeyser.JET_SHADER
	mat.set_shader_parameter(&"cone", 1.0)
	mat.set_shader_parameter(&"radius_m", base_r)
	mat.set_shader_parameter(&"height_m", range_m)
	mat.set_shader_parameter(&"flow_mps", 26.0)
	cone.material_override = mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the shader moves the vertices, so the unit mesh's own box is too small to cull by
	cone.custom_aabb = AABB(Vector3(-base_r * 1.3, 0.0, -base_r * 1.3), Vector3(base_r * 2.6, range_m, base_r * 2.6))
	# apex at the node origin, opening along -Z
	cone.rotation_degrees.x = -90.0
	_flame_cone = cone
	_flame.add_child(cone)
	add_child(_flame)


## A weakpoint collider for `health` (a `StaticBody3D` carrying `EnemyWeakpointHurtbox`).
func _make_hitbox(id: StringName, health: Damageable, shape: Shape3D, size: float) -> Node3D:
	var box: Node3D = EnemyWeakpoint.create_static_body()
	box.name = "Hitbox"
	box.set(&"weakpoint_id", id)
	box.set(&"damageable", health)
	if shape is SphereShape3D:
		(shape as SphereShape3D).radius = size
	elif shape is CylinderShape3D:
		(shape as CylinderShape3D).radius = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	box.add_child(collision)
	return box


## Where the attack visibly starts; the shared token pool's on-screen check reads it.
func get_attack_visibility_point() -> Vector3:
	return _iris_global_position() # hangs with `_body`; the root stays on the plinth
