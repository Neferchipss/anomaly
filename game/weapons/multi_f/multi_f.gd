extends Node3D
## The Multi-F Gun: hitscan shots (including multi-pellet volley), magazines, reserve ammo,
## reloading (also of stowed modes) and mode switching with a transform delay. Child of the player camera.
## It only talks to the rest of the game through `Events`, Hurtboxes (contract `damage`) and a
## plain target's `apply_damage(amount, source)`.

const WeaponMode := preload("res://weapons/multi_f/weapon_mode.gd")
const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")
const BreakableScript := preload("res://systems/breakable/breakable.gd")
const PadlockScript := preload("res://systems/secret/secret_padlock.gd")
## Summed physics deltas land a hair above or below the exact time.
const TIME_EPSILON := 0.0001
## Small, because the viewmodel is drawn at about a third of its size, close to the camera.
## The parry bash (#1291): the gun thrusts toward the crosshair and snaps back in the swing time.
const BASH_S := 0.30
const BASH_THRUST := Vector3(0.0, 0.02, -0.16)
const BASH_PITCH_RAD := 0.18
## Extra snap when a parry lands (at the hit-stop).
const BASH_SNAP := Vector3(0.0, 0.0, -0.05)
const TRANSFORM_DIP := Vector3(0.0, -0.025, 0.014)
const TRANSFORM_PITCH_RAD := -0.35
## Golden angle in radians (`PI * (3 - sqrt(5))`) for even wide-cone Volley Rage pellets.
const GOLDEN_ANGLE_RAD := 2.399963229728653
## Extra weakpoint multiplier passed to `apply_stagger` on Rage hits (`1.0` preserves any existing parry bonus).
const RAGE_STAGGER_WP_MULT := 1.0
const DEADEYE_STREAK_SCENE := "res://vfx/skills/deadeye_streak.tscn"
const DEADEYE_PIERCE_SCENE := "res://vfx/skills/deadeye_pierce.tscn"


## A reload of the current mode just started (heard by the child `WeaponAudio`, #843).
signal reload_started(mode: StringName)
## The trigger was pulled on an empty magazine and nothing fired (heard as a dry click, #843).
signal dry_fired(mode: StringName)
## The magazine was filled at once (`refill_mag`) and rounds were added.
signal mag_refilled(mode: StringName)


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
## Viewmodel recoil (#742): the kick of the last shot and the reload roll, added on top of the rest pose.
var _kick_back_m: float = 0.0
var _kick_pitch_rad: float = 0.0
var _kick_yaw_rad: float = 0.0
var _kick_settle_s: float = 0.0
var _kick_age_s: float = 999.0
var _kick_pump_rad: float = 0.0
var _kick_pump_s: float = 0.0
var _reload_roll_total_s: float = 0.0
var _reload_roll_age_s: float = 0.0
var _reload_roll_now_rad: float = 0.0
var _recoil_applied_pos: Vector3 = Vector3.ZERO
var _recoil_applied_rot: Vector3 = Vector3.ZERO
var _ammo: Dictionary[StringName, Ammo] = {}
var _reload_left: float = 0.0
## A reload announced on `Events` is running (`_reload_left` is already spent when it finishes).
var _reload_active: bool = false
var _switch_left: float = 0.0
## Empty with no reserve: seconds until the gun swaps to a mode that has ammo (-1 when not waiting).
var _empty_swap_left: float = -1.0
## Quick Hands: seconds left of the faster switch after a weakpoint kill.
var _quick_hands_left: float = 0.0
var _wheel_handled_frame: int = -1
var _viewmodel_rest: Vector3 = Vector3.ZERO
var _barrel: Node3D
var _barrel_rest: Vector3 = Vector3.ZERO
## How far the barrel reaches either side of its pivot, in model space.
var _barrel_half_m: float = 0.0
var _muzzle_rest: Vector3 = Vector3.ZERO
var _transform_tween: Tween
var _bash_tween: Tween
## True for the swing time after a parry press.
var bashing: bool = false
## The body holding the gun: the damage source, never hit by its own shots.
var _holder: CollisionObject3D
var _rage_shot_ready: bool = false
## Second Round (D-005): the loaded shot is the bonus one (scaled), it loads once per activation.
var _bonus_loaded: bool = false
var _bonus_used: bool = false
var _rage_scale: float = 1.0
## True while a Rage shot's hit is being applied, so a kill it causes can be told apart.
var _applying_rage_hit: bool = false
var _rage_burst_left: int = 0
var _fire_was_down: bool = false
var _fire_pressed_this_tick: bool = false
var _rage_burst_timer: float = 0.0
var _rage_burst_interval: float = 0.0
var _rage_burst_round_damage: float = 0.0
## Deadeye (#530): pistol weakpoint hits in a row; the shot after enough of them pierces.
var _deadeye_streak: int = 0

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
	Events.parry_succeeded.connect(_on_parry_succeeded)
	_connect_parry.call_deferred()
	Events.rage_ended.connect(_on_rage_ended)
	Events.reload_started.connect(_on_reload_started_feel)
	Events.reload_cancelled.connect(_on_reload_stopped_feel)
	Events.reload_finished.connect(_on_reload_stopped_feel)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.enemy_killed.connect(_on_marksman_kill)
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
	# our own edge detector: a press is "fresh" on the first tick the trigger is down, however it arrived
	var fire_down: bool = Input.is_action_pressed(&"fire")
	_fire_pressed_this_tick = fire_down and not _fire_was_down
	_fire_was_down = fire_down
	for mode: WeaponMode in modes:
		_tick_mode(mode, delta)
	_quick_hands_left = maxf(_quick_hands_left - delta, 0.0)
	_step_viewmodel_recoil(delta)
	if _switch_left > 0.0:
		_switch_left -= delta
		if _switch_left <= TIME_EPSILON:
			_switch_left = 0.0
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= TIME_EPSILON:
			_finish_reload()
	_handle_mode_input()
	_tick_empty_swap(delta)
	if _rage_burst_left > 0:
		_step_rage_burst(delta)
		return
	if InteractGate.just_pressed(&"reload"):
		reload()
	# Volley: a trigger press cancels its long reload when the magazine still has rounds
	if _reload_left > 0.0 and _mode.id == &"volley" and _ammo[_mode.id].in_mag > 0 \
			and Input.is_action_just_pressed(&"fire"):
		_cancel_reload()
	var fresh_press: bool = _fire_pressed_this_tick or Input.is_action_just_pressed(&"fire")
	var trigger: bool = Input.is_action_pressed(&"fire") if _mode.automatic \
			else Input.is_action_just_pressed(&"fire")
	# the Rage shot costs no ammo, so a reload never holds it back: the press that fires it cancels
	# the reload (#1580). The fire cooldown and a mode switch still block it, as for any shot.
	if _rage_shot_ready and fresh_press and trigger and _reload_left > 0.0 \
			and _ammo[_mode.id].cooldown <= TIME_EPSILON and _switch_left <= 0.0:
		_cancel_reload()
	var can_fire: bool = _ammo[_mode.id].cooldown <= TIME_EPSILON and _reload_left <= 0.0 and _switch_left <= 0.0
	# the Rage shot needs a fresh press; a trigger held from before waits (normal rounds still fire)
	var rage_now: bool = _rage_shot_ready and fresh_press
	if trigger and can_fire and (rage_now or _ammo[_mode.id].in_mag > 0):
		_shoot(rage_now)
	elif can_fire and _ammo[_mode.id].in_mag <= 0 and not _rage_shot_ready \
			and Input.is_action_just_pressed(&"fire"):
		dry_fired.emit(_mode.id)
		if _ammo[_mode.id].reserve != 0:
			reload()
		else:
			_empty_swap_left = Tune.data.empty_swap_delay_s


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
	# a gun put away dry stays dry at stow_left 0; fresh rounds fill it at once
	if _mode == null or mode != _mode.id:
		if ammo.stow_left <= 0.0:
			_fill_magazine(_find_mode(mode))
	Events.ammo_changed.emit(mode, ammo.in_mag, ammo.reserve)
	return true


func is_switching() -> bool:
	return _switch_left > 0.0


func is_reloading() -> bool:
	return _reload_left > 0.0


func is_rage_shot_ready() -> bool:
	return _rage_shot_ready


func is_rage_burst_active() -> bool:
	return _rage_burst_left > 0


## Equips a mode at once (no transform delay) and cancels a reload. Unknown modes are ignored.
func set_mode(id: StringName) -> void:
	for mode: WeaponMode in modes:
		if mode.id == id and mode != _mode and _mode_allowed(mode):
			_equip(mode, 0.0)
			return


## Switches to `id` with the transform delay (`_switch_delay_s`), cancelling any reload.
## Unknown modes and the currently equipped mode are ignored.
func switch_mode(id: StringName) -> void:
	for mode: WeaponMode in modes:
		if mode.id == id and mode != _mode and _mode_allowed(mode):
			_equip(mode, _switch_delay_s())
			return


## Cycles forward (`+1`) or backward (`-1`) through `modes` with the transform delay.
func cycle_mode(step: int) -> void:
	if modes.size() <= 1 or step == 0:
		return
	var current_idx: int = modes.find(_mode)
	var next_idx: int = current_idx
	for i: int in modes.size():
		next_idx = posmod(next_idx + step, modes.size())
		if _mode_allowed(modes[next_idx]):
			break
	if next_idx != current_idx and _mode_allowed(modes[next_idx]):
		_equip(modes[next_idx], _switch_delay_s())


## `mode_switch_s`, or Quick Hands' shorter time inside its window.
func _switch_delay_s() -> float:
	if _quick_hands_left > TIME_EPSILON and Skills.owns(&"quick_hands"):
		return Tune.data.skill_quick_hands_switch_s
	return Tune.data.mode_switch_s


## Marksman nodes (D-005) that reward a weakpoint kill.
func _on_marksman_kill(_enemy: Node, by_weakpoint: bool) -> void:
	if not by_weakpoint:
		return
	if Skills.owns(&"quick_hands"):
		_quick_hands_left = Tune.data.skill_quick_hands_window_s
	if Skills.owns(&"chain_feed"):
		refill_mag()


## Contract `tool-unlocks`: the volley gun stays out of reach until it is unlocked.
func _mode_allowed(mode: WeaponMode) -> bool:
	return mode.id != &"volley" or ToolUnlocks.allows(self, &"volley")


## Magazine and reserve of every mode, for a checkpoint.
func ammo_snapshot() -> Dictionary:
	var snapshot: Dictionary = {}
	for id: StringName in _ammo:
		snapshot[id] = Vector2i(_ammo[id].in_mag, _ammo[id].reserve)
	return snapshot


## Puts back an `ammo_snapshot()`, cancelling any reload or active Rage burst and clearing the fire cooldowns.
func restore_ammo(snapshot: Dictionary) -> void:
	_cancel_rage_burst()
	_cancel_reload()
	_empty_swap_left = -1.0
	for id: StringName in snapshot:
		var saved: Vector2i = snapshot[id]
		_ammo[id].in_mag = saved.x
		_ammo[id].reserve = saved.y
		_ammo[id].cooldown = 0.0
		_ammo[id].stow_left = 0.0 if id == _mode.id else Tune.data.stowed_reload_s
		Events.ammo_changed.emit(id, saved.x, saved.y)


## Like `restore_ammo`, but never takes rounds away: each magazine and reserve ends at the larger of
## what the player holds and what the snapshot has (`-1`, infinite, counts as largest).
func top_up_ammo(snapshot: Dictionary) -> void:
	var merged: Dictionary = {}
	for id: StringName in snapshot:
		if not _ammo.has(id):
			continue
		var saved: Vector2i = snapshot[id]
		var have_reserve: int = _ammo[id].reserve
		var reserve: int = -1 if (saved.y < 0 or have_reserve < 0) else maxi(saved.y, have_reserve)
		merged[id] = Vector2i(maxi(saved.x, _ammo[id].in_mag), reserve)
	restore_ammo(merged)


## Fills the current magazine from reserve at once (a parry's reward, or Chain Feed), ending any reload.
func refill_mag() -> void:
	var before: int = _ammo[_mode.id].in_mag
	_finish_reload()
	if _ammo[_mode.id].in_mag > before:
		mag_refilled.emit(_mode.id)


func reload() -> void:
	var ammo: Ammo = _ammo[_mode.id]
	if _rage_burst_left > 0 or _reload_left > 0.0 or _switch_left > 0.0 \
			or ammo.in_mag >= _mode.mag_size() or ammo.reserve == 0:
		return
	_reload_left = _mode.reload_s()
	_reload_active = true
	reload_started.emit(_mode.id)
	Events.reload_started.emit(_mode.id, _reload_left)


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
	_cancel_rage_burst()
	_cancel_reload()
	_ammo[_mode.id].stow_left = Tune.data.stowed_reload_s
	_mode = mode
	_ammo[_mode.id].stow_left = 0.0
	_empty_swap_left = -1.0
	_switch_left = maxf(delay_s, 0.0)
	_update_visual(_switch_left)
	_announce()


## Ends a running reload without filling the magazine.
func _cancel_reload() -> void:
	_reload_left = 0.0
	if not _reload_active:
		return
	_reload_active = false
	Events.reload_cancelled.emit(_mode.id)


## After an empty press with no reserve, swaps to the next allowed mode that has ammo.
func _tick_empty_swap(delta: float) -> void:
	if _empty_swap_left < 0.0:
		return
	var ammo: Ammo = _ammo[_mode.id]
	if ammo.in_mag > 0 or ammo.reserve != 0:
		_empty_swap_left = -1.0
		return
	_empty_swap_left -= delta
	if _empty_swap_left > TIME_EPSILON:
		return
	_empty_swap_left = -1.0
	var start: int = modes.find(_mode)
	for i: int in range(1, modes.size()):
		var candidate: WeaponMode = modes[posmod(start + i, modes.size())]
		var candidate_ammo: Ammo = _ammo[candidate.id]
		if _mode_allowed(candidate) and (candidate_ammo.in_mag > 0 or candidate_ammo.reserve != 0):
			_equip(candidate, _switch_delay_s())
			return


func _finish_reload() -> void:
	var was_reloading: bool = _reload_active
	_reload_active = false
	_reload_left = 0.0
	_fill_magazine(_mode)
	_announce_ammo()
	if was_reloading:
		Events.reload_finished.emit(_mode.id)


## Wind Loader (D-005 A §3): stowed modes reload faster while flying off a grapple or blast.
func _stow_speed() -> float:
	var player: Player = null
	var up: Node = get_parent()
	while up != null and player == null:
		player = up as Player
		up = up.get_parent()
	if player == null or not Skills.owns(&"wind_loader"):
		return 1.0
	var cause: StringName = player.airborne_cause()
	if cause != &"grapple" and cause != &"blast":
		return 1.0
	return maxf(Tune.data.stowed_reload_s / maxf(Tune.data.skill_wind_loader_reload_s, 0.01), 1.0)


func _tick_mode(mode: WeaponMode, delta: float) -> void:
	var ammo: Ammo = _ammo[mode.id]
	if ammo.cooldown > TIME_EPSILON:
		ammo.cooldown -= delta
	if ammo.stow_left <= 0.0:
		return
	ammo.stow_left -= delta * _stow_speed()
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


func _shoot(allow_rage: bool = true) -> void:
	# adding to the leftover keeps the average rate right when it isn't a whole number of ticks
	_ammo[_mode.id].cooldown += 1.0 / _mode.fire_rate()
	# the Rage shot costs no ammo, ignores range falloff, staggers hits, and takes the mode's shape
	var is_rage_shot: bool = _rage_shot_ready and allow_rage
	_kick_viewmodel(is_rage_shot)
	if is_rage_shot:
		_rage_shot_ready = false
		Events.rage_shot_spent.emit()
		_rage_scale = 1.0
		if _bonus_loaded:
			_rage_scale = Tune.data.skill_second_round_damage / Tune.data.rage_shot_damage
			_bonus_loaded = false
		_shoot_rage()
		Events.rage_shot_fired.emit(modes.find(_mode))  # after weapon_fired so the boom replays that shot
		return
	_ammo[_mode.id].in_mag -= 1
	var aim: Node3D = get_parent() as Node3D
	var origin: Vector3 = aim.global_position
	var aim_basis: Basis = aim.global_basis.orthonormalized()
	var pellet_count: int = maxi(_mode.pellets(), 1)
	var spread: float = _mode.spread_deg()
	if _mode.id == &"rifle" and _hawk_airborne():
		spread = 0.0  # Hawk: dead-steady rifle in mid-air
	var directions: Array[Vector3] = []
	directions.resize(pellet_count)
	for i: int in pellet_count:
		directions[i] = _scatter(aim_basis, spread)

	var shot_dir: Vector3 = directions[0] if pellet_count == 1 else -aim_basis.z
	Events.weapon_fired.emit(_mode.id, origin, shot_dir)
	_announce_ammo()

	var base_amount: float = _mode.damage()
	var deadeye: bool = _mode.id == &"pistol" and pellet_count == 1 and Skills.owns(&"deadeye")
	if not deadeye:
		_deadeye_streak = 0
	elif _deadeye_streak >= Tune.data.skill_deadeye_streak_needed:
		_deadeye_streak = 0
		_shoot_deadeye_pierce(origin, directions[0], base_amount)
		return
	var weak_hit: bool = false
	for direction: Vector3 in directions:
		var hit: Dictionary = _cast(origin, direction)
		if hit.is_empty() or not is_instance_valid(hit["collider"]):
			continue
		var amount: float = _damage_at_distance(base_amount, origin.distance_to(hit["position"]), false)
		weak_hit = _is_weak_collider(hit["collider"])
		_damage(hit["collider"], hit["position"], hit["normal"], amount, false)
	if deadeye:
		_deadeye_streak = _deadeye_streak + 1 if weak_hit else 0
		if _deadeye_streak > 0:
			_spawn_skill_fx(DEADEYE_STREAK_SCENE, "show_streak", [_deadeye_streak], true)


## Deadeye's loaded pistol shot: one line through up to `skill_deadeye_pierce_count` enemies, each
## taking the normal pistol damage for its distance (weakpoints still multiply).
func _shoot_deadeye_pierce(origin: Vector3, direction: Vector3, base_amount: float) -> void:
	var hits: Array[Dictionary] = _cast_pierce(origin, direction, maxi(Tune.data.skill_deadeye_pierce_count, 1))
	var end: Vector3 = origin + direction * Tune.data.weapon_range_m
	for hit: Dictionary in hits:
		var collider: Node = hit["collider"]
		if not is_instance_valid(collider):
			continue
		end = hit["position"]
		var amount: float = _damage_at_distance(base_amount, origin.distance_to(hit["position"]), false)
		_damage(collider, hit["position"], hit["normal"], amount, false)
	_spawn_skill_fx(DEADEYE_PIERCE_SCENE, "play", [_muzzle.global_position, end], false)


static func _is_weak_collider(collider: Node) -> bool:
	var hurtbox := collider as HurtboxScript
	if hurtbox != null:
		return hurtbox.is_weakpoint
	return collider.get(&"is_weakpoint") == true


## Plays a skill effect scene if it exists (#526); `at_muzzle` puts it at the gun, facing the player.
func _spawn_skill_fx(path: String, method: StringName, args: Array, at_muzzle: bool) -> void:
	if not ResourceLoader.exists(path):
		return
	var fx: Node = (load(path) as PackedScene).instantiate()
	var tree := get_tree()
	var parent: Node = tree.current_scene if tree.current_scene != null else tree.root
	parent.add_child(fx)
	var fx_3d := fx as Node3D
	if at_muzzle and fx_3d != null:
		fx_3d.global_transform = Transform3D((get_parent() as Node3D).global_basis.orthonormalized(), _muzzle.global_position + Vector3(0.0, 0.06, 0.0))
	if fx.has_method(method):
		fx.callv(method, args)


func _shoot_rage() -> void:
	_announce_ammo()
	match _mode.id:
		&"pistol":
			_shoot_rage_pistol()
		&"rifle":
			_start_rage_rifle_burst()
		&"volley":
			_shoot_rage_volley()
		_:
			_shoot_rage_pistol()


## Pistol Rage shot: one straight line piercing up to `rage_pistol_pierce_count` distinct enemies,
## dealing `rage_shot_damage` to each (x `weakpoint_multiplier` on weakpoints) with no falloff.
func _shoot_rage_pistol() -> void:
	var aim: Node3D = get_parent() as Node3D
	var origin: Vector3 = aim.global_position
	var aim_basis: Basis = aim.global_basis.orthonormalized()
	var direction: Vector3 = -aim_basis.z
	Events.weapon_fired.emit(_mode.id, origin, direction)

	var max_enemies: int = maxi(Tune.data.rage_pistol_pierce_count, 1)
	var base_amount: float = Tune.data.rage_shot_damage
	var hits: Array[Dictionary] = _cast_pierce(origin, direction, max_enemies)
	var staggered: Array[Node] = []
	for hit: Dictionary in hits:
		var collider: Node = hit["collider"]
		if not is_instance_valid(collider):
			continue
		var amount: float = _damage_at_distance(base_amount, origin.distance_to(hit["position"]), true)
		_damage(collider, hit["position"], hit["normal"], amount, true, staggered)


## Assault rifle Rage shot: `rage_rifle_burst_rounds` tracking-friendly rounds of
## `rage_shot_damage / rounds` fired evenly over `rage_rifle_burst_duration_s`.
func _start_rage_rifle_burst() -> void:
	var total_rounds: int = maxi(Tune.data.rage_rifle_burst_rounds, 1)
	var duration_s: float = maxf(Tune.data.rage_rifle_burst_duration_s, 0.0)
	_rage_burst_round_damage = Tune.data.rage_shot_damage / float(total_rounds)
	_rage_burst_interval = duration_s / float(total_rounds - 1) if total_rounds > 1 else 0.0
	_rage_burst_left = total_rounds - 1
	_rage_burst_timer = _rage_burst_interval
	_fire_rage_rifle_round()
	if _rage_burst_left > 0 and _rage_burst_interval <= TIME_EPSILON:
		_step_rage_burst(0.0)


func _step_rage_burst(delta: float) -> void:
	_rage_burst_timer -= delta
	while _rage_burst_left > 0 and _rage_burst_timer <= TIME_EPSILON:
		_fire_rage_rifle_round()
		_rage_burst_left -= 1
		if _rage_burst_left > 0:
			_rage_burst_timer += _rage_burst_interval
	if _rage_burst_left <= 0:
		_rage_burst_timer = 0.0
		_ammo[_mode.id].cooldown = 1.0 / _mode.fire_rate()


func _fire_rage_rifle_round() -> void:
	var aim: Node3D = get_parent() as Node3D
	var origin: Vector3 = aim.global_position
	var aim_basis: Basis = aim.global_basis.orthonormalized()
	var direction: Vector3 = _scatter(aim_basis, Tune.data.rage_rifle_spread_deg)
	Events.weapon_fired.emit(_mode.id, origin, direction)
	var hit: Dictionary = _cast(origin, direction)
	if hit.is_empty() or not is_instance_valid(hit["collider"]):
		return
	var amount: float = _damage_at_distance(_rage_burst_round_damage, origin.distance_to(hit["position"]), true)
	_damage(hit["collider"], hit["position"], hit["normal"], amount, true)


func _cancel_rage_burst() -> void:
	_rage_burst_left = 0
	_rage_burst_timer = 0.0
	_rage_burst_interval = 0.0
	_rage_burst_round_damage = 0.0


## Volley Rage shot: `rage_volley_pellets` pellets of `rage_shot_damage / pellets` in a wider cone.
func _shoot_rage_volley() -> void:
	var aim: Node3D = get_parent() as Node3D
	var origin: Vector3 = aim.global_position
	var aim_basis: Basis = aim.global_basis.orthonormalized()
	var pellet_count: int = maxi(Tune.data.rage_volley_pellets, 1)
	var spread: float = Tune.data.rage_volley_spread_deg
	var directions: Array[Vector3] = _scatter_wide_cone(aim_basis, pellet_count, spread)

	Events.weapon_fired.emit(_mode.id, origin, -aim_basis.z)

	var per_pellet: float = Tune.data.rage_shot_damage / float(pellet_count)
	var staggered: Array[Node] = []
	for direction: Vector3 in directions:
		var hit: Dictionary = _cast(origin, direction)
		if hit.is_empty() or not is_instance_valid(hit["collider"]):
			continue
		var amount: float = _damage_at_distance(per_pellet, origin.distance_to(hit["position"]), true)
		_damage(hit["collider"], hit["position"], hit["normal"], amount, true, staggered)


## Normal shots apply `_mode.falloff(distance_m)`; Rage shots ignore range falloff (DESIGN.md -> Rage).
func _damage_at_distance(base_damage: float, distance_m: float, is_rage_shot: bool) -> float:
	if is_rage_shot:
		return base_damage
	if _mode.id == &"volley" and _hawk_airborne():
		# Hawk: full damage out to `skill_hawk_volley_range_m`, then the same falloff end and floor
		var t: float = clampf(inverse_lerp(Tune.data.skill_hawk_volley_range_m, Tune.data.volley_falloff_end_m, distance_m), 0.0, 1.0)
		return base_damage * lerpf(1.0, Tune.data.volley_falloff_min, t)
	return base_damage * _mode.falloff(distance_m)


## Hawk (D-005 A §3): owned, and the player is airborne from a grapple or blast right now.
func _hawk_airborne() -> bool:
	if _holder == null or not _holder.has_method(&"airborne_cause"):
		return false
	var cause: StringName = _holder.call(&"airborne_cause")
	return (cause == &"grapple" or cause == &"blast") and Skills.owns(&"hawk")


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


## Piercing line cast: collects up to `max_enemies` distinct damageable targets along the ray,
## passing through additional parts of an already-hit enemy and stopping on world geometry.
## Breakable props and secret padlocks are hit but use up no pierce.
func _cast_pierce(origin: Vector3, direction: Vector3, max_enemies: int) -> Array[Dictionary]:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * Tune.data.weapon_range_m)
	query.collide_with_areas = true
	var skipped: Array[RID] = []
	if _holder != null:
		skipped.append(_holder.get_rid())
	var hits: Array[Dictionary] = []
	var hit_targets: Array[Node] = []
	var counted: int = 0
	while counted < max_enemies:
		query.exclude = skipped
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		var collider: Node = hit["collider"]
		if not is_instance_valid(collider):
			break
		skipped.append(hit["rid"])
		if _passes_through(collider):
			continue
		var target: Node = _resolve_damage_target(collider)
		if target == null:
			hits.append(hit)
			break
		if hit_targets.has(target):
			continue
		hit_targets.append(target)
		hits.append(hit)
		if not (target is BreakableScript or target is PadlockScript):
			counted += 1
	return hits


func _passes_through(body: Node) -> bool:
	if body is HurtboxScript:
		return false
	var health: DamageableScript = DamageableScript.find_on(body)
	if health != null and health.has_hurtboxes:
		# an enemy is hit only through its Hurtboxes; a plain target keeps its own body hits
		return body.is_in_group(&"enemy") or not body.has_method(&"apply_damage")
	return body is Area3D and not body.has_method(&"apply_damage")


## Resolves the owning damageable entity for a hit collider, or `null` for solid world geometry.
func _resolve_damage_target(body: Node) -> Node:
	var hurtbox := body as HurtboxScript
	if hurtbox != null:
		return hurtbox.damageable.get_parent() if hurtbox.damageable != null else null
	if body.has_method(&"get_enemy"):
		var owner_enemy: Variant = body.call(&"get_enemy")
		if owner_enemy is Node:
			return owner_enemy as Node
	if body.get(&"is_weakpoint") != null:
		var parent: Node = body.get_parent()
		while parent != null:
			if parent.has_method(&"apply_damage") or DamageableScript.find_on(parent) != null:
				return parent
			parent = parent.get_parent()
	if body.has_method(&"apply_damage") or DamageableScript.find_on(body) != null:
		return body
	return null


## `hit_landed` is announced before the damage lands, so listeners still get a living target.
func _damage(
	body: Node,
	point: Vector3,
	normal: Vector3,
	amount: float,
	is_rage_shot: bool,
	staggered: Array[Node] = [],
) -> void:
	if is_rage_shot:
		amount *= _rage_scale
		_applying_rage_hit = true
		_damage_hit(body, point, normal, amount, is_rage_shot, staggered)
		_applying_rage_hit = false
		return
	_damage_hit(body, point, normal, amount, is_rage_shot, staggered)


## Hot Volley asks for this many times the remaining health; `damage_for` clamps it to the health left.
const HOT_VOLLEY_OVERKILL := 1000.0


func _damage_hit(
	body: Node,
	point: Vector3,
	normal: Vector3,
	amount: float,
	is_rage_shot: bool,
	staggered: Array[Node],
) -> void:
	var source: Node = _holder if _holder != null else self
	var hurtbox := body as HurtboxScript
	if hurtbox != null and hurtbox.damageable != null:
		var target: Node = hurtbox.damageable.get_parent()
		var instant: bool = _hot_volley_kills(target, is_rage_shot)
		if instant:
			amount = hurtbox.damageable.health * HOT_VOLLEY_OVERKILL
		var weak: bool = hurtbox.is_weakpoint
		var dealt: float = hurtbox.damageable.damage_for(amount, weak)
		Events.hit_landed.emit(target, point, normal, dealt, weak, is_rage_shot)
		hurtbox.damageable.instant_kill_hit = instant
		hurtbox.hit(amount, source)
		if is_instance_valid(hurtbox) and is_instance_valid(hurtbox.damageable):
			hurtbox.damageable.instant_kill_hit = false
			# Kites and Pouncers delay their death, so enemy_killed comes after this call
			if is_rage_shot and weak and dealt > 0.0 and hurtbox.damageable.health <= 0.0:
				_on_enemy_killed(target, true)
		if is_rage_shot:
			_apply_rage_stagger(target, staggered)
		return
	var health: DamageableScript = DamageableScript.find_on(body)
	if body.has_method(&"apply_damage"):
		var target: Node = _resolve_damage_target(body)
		if _hot_volley_kills(target, is_rage_shot) and &"health" in target:
			amount = float(target.get(&"health"))
		Events.hit_landed.emit(body, point, normal, amount, false, is_rage_shot)
		body.call(&"apply_damage", amount, source)
		if is_rage_shot:
			_apply_rage_stagger(target, staggered)
	elif health != null:
		Events.hit_landed.emit(body, point, normal, health.damage_for(amount), false, is_rage_shot)
		health.apply_damage(amount, source)
		if is_rage_shot:
			_apply_rage_stagger(body, staggered)
	else:
		Events.hit_landed.emit(body, point, normal, 0.0, false, is_rage_shot)


## Hot Volley (Mercy Bad Idea): a volley pellet kills a Jackal Claw or Pouncer.
func _hot_volley_kills(target: Node, is_rage_shot: bool) -> bool:
	if is_rage_shot or _mode.id != &"volley" or target == null:
		return false
	if not (target.is_in_group(&"jackal_claw") or target.is_in_group(&"jackal_pouncer")):
		return false
	var bad_ideas: Node = get_node_or_null(^"/root/BadIdeas")
	return bad_ideas != null and bool(bad_ideas.call(&"applies", &"hot_volley"))


func _apply_rage_stagger(target: Node, staggered: Array[Node]) -> void:
	if target == null or not is_instance_valid(target) or staggered.has(target):
		return
	var duration_s: float = Tune.data.rage_shot_stagger_s
	if duration_s <= 0.0 or not target.has_method(&"apply_stagger"):
		return
	staggered.append(target)
	target.call(&"apply_stagger", duration_s, RAGE_STAGGER_WP_MULT)


## A random direction at most `spread_deg` away from where `aim` looks.
func _scatter(aim: Basis, spread_deg: float) -> Vector3:
	var off: float = deg_to_rad(spread_deg) * sqrt(randf())
	var roll: float = randf() * TAU
	return aim * Vector3(sin(off) * cos(roll), sin(off) * sin(roll), -cos(off))


## Fills a wide cone of half-angle `spread_deg` with `count` evenly distributed, slightly jittered
## directions (Vogel spiral with random roll) so wide Volley Rage shots never clump inside normal spread.
func _scatter_wide_cone(aim: Basis, count: int, spread_deg: float) -> Array[Vector3]:
	var directions: Array[Vector3] = []
	directions.resize(count)
	var max_rad: float = deg_to_rad(maxf(spread_deg, 0.0))
	var base_roll: float = randf() * TAU
	for i: int in count:
		var r_norm: float = sqrt((float(i) + 0.5) / float(count))
		r_norm = clampf(r_norm + randf_range(-0.03, 0.03), 0.0, 1.0)
		var off: float = max_rad * r_norm
		var roll: float = base_roll + float(i) * GOLDEN_ANGLE_RAD + randf_range(-0.1, 0.1)
		directions[i] = aim * Vector3(sin(off) * cos(roll), sin(off) * sin(roll), -cos(off))
	return directions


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
		_recoil_applied_pos = Vector3.ZERO
		_recoil_applied_rot = Vector3.ZERO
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


## Every per-mode kick field, named in full so the unused-tuning test (and a text search) can find each one.
const KICK_FIELDS: Array[String] = [
	"viewmodel_recoil_pistol_back_m", "viewmodel_recoil_pistol_pitch_deg", "viewmodel_recoil_pistol_settle_s",
	"viewmodel_recoil_rifle_back_m", "viewmodel_recoil_rifle_pitch_deg", "viewmodel_recoil_rifle_settle_s",
	"viewmodel_recoil_volley_back_m", "viewmodel_recoil_volley_pitch_deg", "viewmodel_recoil_volley_settle_s",
	"viewmodel_recoil_rifle_yaw_deg", "viewmodel_recoil_volley_pump_deg",
]


## Starts the viewmodel kick of a shot (`viewmodel_recoil_<mode>_*`), scaled by the camera-shake option.
func _kick_viewmodel(is_rage_shot: bool) -> void:
	var data: Resource = Tune.data
	var id: String = String(_mode.id)
	var scale: float = clampf(Tune.data.impact_feel_intensity, 0.0, 2.0)
	if is_rage_shot:
		scale *= Tune.data.rage_shot_recoil_mult
	_kick_back_m = float(data.get("viewmodel_recoil_%s_back_m" % id)) * scale
	_kick_pitch_rad = deg_to_rad(float(data.get("viewmodel_recoil_%s_pitch_deg" % id))) * scale
	_kick_settle_s = maxf(float(data.get("viewmodel_recoil_%s_settle_s" % id)), 0.01)
	var yaw_deg: Variant = data.get("viewmodel_recoil_%s_yaw_deg" % id)
	_kick_yaw_rad = deg_to_rad(randf_range(-1.0, 1.0) * float(yaw_deg)) * scale if yaw_deg != null else 0.0
	var pump_deg: Variant = data.get("viewmodel_recoil_%s_pump_deg" % id)
	_kick_pump_rad = deg_to_rad(float(pump_deg)) * scale if pump_deg != null else 0.0
	_kick_pump_s = Tune.data.viewmodel_recoil_volley_pump_s
	_kick_age_s = 0.0
	_apply_viewmodel_recoil()


func _on_reload_started_feel(_mode_id: StringName, seconds: float) -> void:
	_reload_roll_total_s = maxf(seconds, 0.01)
	_reload_roll_age_s = 0.0


func _on_reload_stopped_feel(_mode_id: StringName) -> void:
	_reload_roll_total_s = 0.0


func _step_viewmodel_recoil(delta: float) -> void:
	_kick_age_s += delta
	var target_roll: float = 0.0
	if _reload_roll_total_s > 0.0:
		_reload_roll_age_s += delta
		var u: float = clampf(_reload_roll_age_s / _reload_roll_total_s, 0.0, 1.0)
		var down: float = Tune.data.viewmodel_reload_down_frac
		var up: float = Tune.data.viewmodel_reload_up_frac
		var amount: float = 1.0
		if u < down:
			amount = u / maxf(down, 0.001)
		elif u > 1.0 - up:
			amount = (1.0 - u) / maxf(up, 0.001)
		target_roll = deg_to_rad(Tune.data.viewmodel_reload_roll_deg) * amount \
				* clampf(Tune.data.impact_feel_intensity, 0.0, 2.0)
	# a cancelled reload eases back instead of snapping
	_reload_roll_now_rad = target_roll if _reload_roll_total_s > 0.0 \
			else move_toward(_reload_roll_now_rad, 0.0, deg_to_rad(Tune.data.viewmodel_reload_roll_deg) * delta / 0.1)
	_apply_viewmodel_recoil()


## Adds the recoil on top of whatever the pose is now (a mode-switch tween writes absolute values).
func _apply_viewmodel_recoil() -> void:
	var pos := Vector3.ZERO
	var rot := Vector3.ZERO
	if _kick_age_s < _kick_settle_s:
		var f: float = 1.0 - _kick_age_s / _kick_settle_s
		f *= f
		pos.z = _kick_back_m * f
		rot.x = _kick_pitch_rad * f
		rot.y = _kick_yaw_rad * f
	elif _kick_pump_rad != 0.0 and _kick_age_s < _kick_settle_s + _kick_pump_s:
		var p: float = (_kick_age_s - _kick_settle_s) / maxf(_kick_pump_s, 0.01)
		rot.x = -_kick_pump_rad * sin(p * PI)
	rot.z = _reload_roll_now_rad
	if pos == _recoil_applied_pos and rot == _recoil_applied_rot:
		return
	_viewmodel.position += pos - _recoil_applied_pos
	_viewmodel.rotation += rot - _recoil_applied_rot
	_recoil_applied_pos = pos
	_recoil_applied_rot = rot
	if pos == Vector3.ZERO and rot == Vector3.ZERO and (_transform_tween == null or not _transform_tween.is_valid()):
		_viewmodel.position = _viewmodel_rest
		_viewmodel.rotation = Vector3.ZERO


func _announce() -> void:
	Events.weapon_mode_changed.emit(_mode.id)
	_announce_ammo()


func _announce_ammo() -> void:
	var ammo: Ammo = _ammo[_mode.id]
	Events.ammo_changed.emit(_mode.id, ammo.in_mag, ammo.reserve)


func _on_rage_activated() -> void:
	_rage_shot_ready = true
	_bonus_loaded = false
	_bonus_used = false
	_rage_scale = 1.0


## Second Round: a weakpoint kill by the Rage shot loads a half-strength one, once per activation.
func _on_enemy_killed(_enemy: Node, by_weakpoint: bool) -> void:
	if not (_applying_rage_hit and by_weakpoint) or _bonus_used or _rage_shot_ready:
		return
	if not Skills.owns(&"second_round"):
		return
	_bonus_used = true
	_bonus_loaded = true
	_rage_shot_ready = true
	_play_second_round_glint()


func _play_second_round_glint() -> void:
	var path := "res://vfx/skills/second_round_glint.tscn"
	if not ResourceLoader.exists(path):
		return
	var fx: Node = (load(path) as PackedScene).instantiate()
	_muzzle.add_child(fx)
	if fx.has_method(&"play"):
		fx.call(&"play")


func _on_rage_ended() -> void:
	_rage_shot_ready = false
	_bonus_loaded = false


func _connect_parry() -> void:
	var parry: Node = _holder.get_node_or_null(^"Abilities/Parry") if _holder != null else null
	if parry != null and parry.has_signal(&"swing_started") and not parry.is_connected(&"swing_started", start_bash):
		parry.connect(&"swing_started", start_bash)


## Plays the parry bash on the viewmodel, in any mode. Drops any fire kick or transform pose first.
func start_bash() -> void:
	if _bash_tween != null and _bash_tween.is_valid():
		_bash_tween.kill()
	if _transform_tween != null and _transform_tween.is_valid():
		_transform_tween.kill()
		_update_visual(0.0)
	bashing = true
	_viewmodel.position = _viewmodel_rest
	_viewmodel.rotation = Vector3.ZERO
	var out_s: float = BASH_S * 0.35
	_run_bash(BASH_THRUST, out_s, BASH_S - out_s)


## Thrust out to `reach` over `out_s`, then snap back to rest over `back_s`, from wherever the gun is.
func _run_bash(reach: Vector3, out_s: float, back_s: float) -> void:
	if _bash_tween != null and _bash_tween.is_valid():
		_bash_tween.kill()
	_bash_tween = create_tween().set_ignore_time_scale(true)
	_bash_tween.set_parallel(true)
	_bash_tween.tween_property(_viewmodel, "position", _viewmodel_rest + reach, out_s) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bash_tween.tween_property(_viewmodel, "rotation:x", BASH_PITCH_RAD, out_s)
	_bash_tween.tween_property(_viewmodel, "position", _viewmodel_rest, back_s) \
			.set_delay(out_s).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bash_tween.tween_property(_viewmodel, "rotation:x", 0.0, back_s).set_delay(out_s)
	_bash_tween.chain().tween_callback(_end_bash)


func _end_bash() -> void:
	bashing = false
	_viewmodel.position = _viewmodel_rest
	_viewmodel.rotation = Vector3.ZERO


## A parry landed: a small extra snap forward during the hit-stop.
func _on_parry_succeeded(_attacker: Node) -> void:
	if not bashing:
		return
	# lands inside the hit-stop (real time, so the snap reads at once)
	_run_bash(BASH_THRUST + BASH_SNAP, BASH_S * 0.15, BASH_S * 0.65)
