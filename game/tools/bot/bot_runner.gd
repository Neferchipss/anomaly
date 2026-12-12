class_name BotRunner
extends Node3D
## Headless arena bot runner for balance telemetry (`design/BALANCE.md`).
## Loads an arena scene, drives a simple bot player (moves between cover markers, aims at
## the nearest target with configurable accuracy/weakpoint share/reaction time, reloads,
## switches Multi-F modes), and writes telemetry JSON to `user://telemetry/<run>.json`.

const BotTelemetryScript := preload("res://tools/bot/bot_telemetry.gd")
const PlayerScript := preload("res://player/player.gd")
const PlayerScene := preload("res://player/player.tscn")

const DEFAULT_SCENE := "res://levels/test/arena_demo.tscn"
const SETTLE_TICKS := 4
const ARENA_ENTRY_FALLBACK_S := 4.0
const COVER_ARRIVE_RADIUS_M := 1.25
const STUCK_CHECK_INTERVAL_S := 0.75
const STUCK_MIN_MOVE_M := 0.35
const ENEMY_TOO_CLOSE_M := 4.5
const VOLLEY_RANGE_M := 8.0
const RIFLE_MAX_RANGE_M := 19.0
const SATCHEL_THROW_RANGE_M := 9.0
const SATCHEL_FUSE_S := 0.7
const BOT_ACTIONS: Array[StringName] = [
	&"move_forward",
	&"move_back",
	&"move_left",
	&"move_right",
	&"jump",
	&"fire",
	&"reload",
	&"mode_pistol",
	&"mode_rifle",
	&"mode_volley",
	&"rage",
]

signal run_finished(telemetry: Dictionary, output_path: String)

@export_group("Run")
@export var scene_path: String = DEFAULT_SCENE
@export_range(1.0, 600.0, 1.0) var max_duration_s: float = 120.0
@export var run_id: String = ""
@export var output_path: String = ""
@export var rng_seed: int = 0
@export_range(0.5, 8.0, 0.5) var time_scale: float = 1.0
@export var auto_start: bool = false
@export var quit_on_finish: bool = false

@export_group("Bot Behaviour")
@export_range(0.0, 1.0, 0.05) var aim_accuracy: float = 0.60
@export_range(0.0, 1.0, 0.05) var weakpoint_chance: float = 0.35
@export_range(0.0, 2.0, 0.05) var reaction_time_s: float = 0.25
@export_range(0.2, 10.0, 0.1) var cover_dwell_s: float = 1.6
@export_range(0.5, 10.0, 0.25) var mode_switch_cooldown_s: float = 2.0
@export_range(1.0, 20.0, 0.5) var mode_rotate_interval_s: float = 3.0

var _running: bool = false
var _finished: bool = false
var _settle_left: int = 0
var _elapsed_s: float = 0.0
var _previous_time_scale: float = 1.0
var _applied_time_scale: bool = false

var _world_root: Node = null
var _player: CharacterBody3D = null
var _camera: Camera3D = null
var _gun: Node = null
var _satchel: Node = null
var _satchel_fuse_s: float = 0.0
var _arena: Node3D = null
var _arena_trigger: Area3D = null
var _arena_checkpoint_spawn: Marker3D = null
var _enemies_container: Node = null

var _cover_points: Array[Vector3] = []
var _cover_index: int = -1
var _cover_dwell_left: float = 0.0
var _stuck_timer: float = 0.0
var _stuck_ref_pos: Vector3 = Vector3.ZERO
var _arena_entry_timer: float = 0.0

var _current_target: Node3D = null
var _reaction_left: float = 0.0
var _shot_will_hit: bool = true
var _shot_aim_wp: bool = false
var _shot_miss_side: float = 1.0
var _shot_miss_extra_deg: float = 4.0
var _mode_switch_cd: float = 0.0
var _mode_held_s: float = 0.0 # BossBot still advances this
var _rotation_mode: StringName = &"pistol" # the mode whose turn it is (#1540)
var _rotation_s: float = 0.0 # seconds of fighting spent on that turn
var _fire_held_last_tick: bool = false
var _ammo_state: Dictionary = {} # StringName -> Vector2i(in_mag, reserve)
var _current_mode: StringName = &"pistol"
var _was_reloading: bool = false
var _rage_value: float = 0.0
var _rage_active: bool = false

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _telemetry: BotTelemetryScript = null
var _last_telemetry: Dictionary = {}
var _last_output_path: String = ""
var _last_abs_path: String = ""
var _cli_invoked: bool = false


func _ready() -> void:
	# Run before Player and MultiF so fresh movement/aim/fire inputs take effect on the same tick.
	process_physics_priority = -10
	_cli_invoked = _parse_cli_args()
	var is_main_scene: bool = get_tree() != null and get_tree().current_scene == self
	if _cli_invoked or is_main_scene:
		if not ("--auto-quit=false" in OS.get_cmdline_user_args()):
			quit_on_finish = true
		auto_start = true
	if auto_start:
		start_run()


func _exit_tree() -> void:
	_release_all_actions()
	_disconnect_bot_events()
	if _telemetry != null:
		_telemetry.disconnect_events()
	_restore_time_scale()


func configure(opts: Dictionary) -> void:
	if opts.has("scene_path"):
		scene_path = String(opts["scene_path"])
	if opts.has("max_duration_s"):
		max_duration_s = float(opts["max_duration_s"])
	if opts.has("aim_accuracy"):
		aim_accuracy = clampf(float(opts["aim_accuracy"]), 0.0, 1.0)
	if opts.has("weakpoint_chance"):
		weakpoint_chance = clampf(float(opts["weakpoint_chance"]), 0.0, 1.0)
	if opts.has("reaction_time_s"):
		reaction_time_s = maxf(float(opts["reaction_time_s"]), 0.0)
	if opts.has("run_id"):
		run_id = String(opts["run_id"])
	if opts.has("output_path"):
		output_path = String(opts["output_path"])
	if opts.has("rng_seed"):
		rng_seed = int(opts["rng_seed"])
	if opts.has("time_scale"):
		time_scale = clampf(float(opts["time_scale"]), 0.5, 8.0)
	if opts.has("quit_on_finish"):
		quit_on_finish = bool(opts["quit_on_finish"])
	if opts.has("auto_start"):
		auto_start = bool(opts["auto_start"])


func start_run() -> void:
	if _running:
		stop_run(false)

	_finished = false
	_running = false
	_elapsed_s = 0.0
	_settle_left = SETTLE_TICKS
	_cover_points.clear()
	_cover_index = -1
	_cover_dwell_left = 0.0
	_stuck_timer = 0.0
	_arena_entry_timer = 0.0
	_current_target = null
	_reaction_left = reaction_time_s
	_mode_switch_cd = 0.0
	_rotation_mode = &"pistol"
	_rotation_s = 0.0
	_fire_held_last_tick = false
	_ammo_state.clear()
	_current_mode = &"pistol"
	_was_reloading = false
	_rage_value = 0.0
	_rage_active = false

	var actual_seed: int = rng_seed if rng_seed != 0 else int(Time.get_ticks_usec() & 0x7FFFFFFF)
	_rng.seed = actual_seed
	_reroll_shot_aim()

	if run_id.is_empty():
		var slug: String = scene_path.get_file().get_basename()
		run_id = "%s_%d_%d" % [slug, Time.get_unix_time_from_system(), actual_seed % 100000]

	_telemetry = BotTelemetryScript.new()
	_telemetry.run_id = run_id
	_telemetry.scene_path = scene_path
	_telemetry.config = {
		"duration_limit_s": max_duration_s,
		"aim_accuracy": aim_accuracy,
		"weakpoint_chance": weakpoint_chance,
		"reaction_time_s": reaction_time_s,
		"seed": actual_seed,
		"time_scale": time_scale,
	}
	_telemetry.connect_events()
	_connect_bot_events()

	var packed: Resource = load(scene_path)
	if not (packed is PackedScene):
		push_error("[bot_runner] failed to load arena scene: %s" % scene_path)
		_finish_run(false)
		return

	_world_root = (packed as PackedScene).instantiate()
	add_child(_world_root)

	_discover_scene_nodes()
	if _player == null:
		push_error("[bot_runner] failed to find or spawn Player in %s" % scene_path)
		_finish_run(false)
		return

	_stuck_ref_pos = _player.global_position
	_discover_cover_points()
	if not _cover_points.is_empty():
		_cover_index = 0

	if not is_equal_approx(time_scale, 1.0):
		_previous_time_scale = Engine.time_scale
		Engine.time_scale = time_scale
		_applied_time_scale = true

	_running = true
	set_physics_process(true)


func stop_run(write_output: bool = true) -> Dictionary:
	if not _running and _finished:
		return _last_telemetry
	if write_output:
		return _finish_run(true)
	_running = false
	_release_all_actions()
	_disconnect_bot_events()
	if _telemetry != null:
		_telemetry.disconnect_events()
	_restore_time_scale()
	_clear_world(true)
	return _last_telemetry


func is_running() -> bool:
	return _running


func is_finished() -> bool:
	return _finished


func get_elapsed_s() -> float:
	return _elapsed_s


func get_last_telemetry() -> Dictionary:
	return _last_telemetry


func get_last_output_path() -> String:
	return _last_output_path


func get_last_abs_path() -> String:
	return _last_abs_path


func get_player() -> Node3D:
	return _player


func get_arena() -> Node3D:
	return _arena


func get_cover_points() -> Array[Vector3]:
	return _cover_points.duplicate()


func _physics_process(delta: float) -> void:
	if not _running:
		return

	# A hit-stop ends by writing 1.0 (`Hurtbox`), which would leave the rest of the run unscaled.
	if _applied_time_scale and is_equal_approx(Engine.time_scale, 1.0):
		Engine.time_scale = time_scale

	if _settle_left > 0:
		_settle_left -= 1
		return

	_elapsed_s += delta
	_telemetry.set_elapsed(_elapsed_s)

	if _telemetry.is_arena_cleared():
		_finish_run(true)
		return

	if _elapsed_s >= max_duration_s:
		_finish_run(true)
		return

	if _player == null or not is_instance_valid(_player):
		_finish_run(false)
		return

	_release_transient_actions()

	if _player.get("input_enabled") == false:
		_release_movement_actions()
		Input.action_release(&"fire")
		_fire_held_last_tick = false
		return

	_mode_switch_cd = maxf(0.0, _mode_switch_cd - delta)

	_step_arena_entry(delta)
	var target_info: Dictionary = _acquire_target(delta)
	var target: Node3D = target_info.get("target", null) as Node3D
	var has_los: bool = bool(target_info.get("has_los", false))
	var dist: float = float(target_info.get("distance", INF))

	_step_movement(delta, target, has_los, dist)
	_step_combat(delta, target, has_los, dist)
	_step_satchel(delta, target, has_los, dist)


func _step_arena_entry(delta: float) -> void:
	if _arena == null or not is_instance_valid(_arena):
		return
	if bool(_arena.call("is_active")) or bool(_arena.call("is_cleared")):
		return
	_arena_entry_timer += delta
	if _arena_entry_timer >= ARENA_ENTRY_FALLBACK_S:
		if _arena_checkpoint_spawn != null and is_instance_valid(_arena_checkpoint_spawn):
			_player.global_position = _arena_checkpoint_spawn.global_position + Vector3(0.0, 0.05, 0.0)
		_arena.call("start_arena", _player)


func _step_movement(delta: float, target: Node3D, has_los: bool, target_dist: float) -> void:
	var goal: Vector3 = _player.global_position
	var has_goal: bool = false

	# Before an idle arena starts, walk straight into its TriggerVolume / CheckpointSpawn.
	if _arena != null and is_instance_valid(_arena) \
			and not bool(_arena.call("is_active")) and not bool(_arena.call("is_cleared")):
		if _arena_trigger != null and is_instance_valid(_arena_trigger):
			goal = _arena_trigger.global_position
			has_goal = true
		elif _arena_checkpoint_spawn != null and is_instance_valid(_arena_checkpoint_spawn):
			goal = _arena_checkpoint_spawn.global_position
			has_goal = true
	elif not _cover_points.is_empty():
		if _cover_index < 0 or _cover_index >= _cover_points.size():
			_cover_index = 0
		goal = _cover_points[_cover_index]
		has_goal = true
		var flat_dist: float = _flat_distance(_player.global_position, goal)
		var enemy_pressuring: bool = target != null and target_dist < ENEMY_TOO_CLOSE_M
		if flat_dist <= COVER_ARRIVE_RADIUS_M:
			_cover_dwell_left -= delta
			if _cover_dwell_left <= 0.0 or enemy_pressuring or (target != null and not has_los):
				_advance_cover_point(target)
				goal = _cover_points[_cover_index]
		else:
			_stuck_timer += delta
			if _stuck_timer >= STUCK_CHECK_INTERVAL_S:
				var moved: float = _flat_distance(_player.global_position, _stuck_ref_pos)
				_stuck_ref_pos = _player.global_position
				_stuck_timer = 0.0
				if moved < STUCK_MIN_MOVE_M:
					Input.action_press(&"jump", 1.0)
					_advance_cover_point(target)
					goal = _cover_points[_cover_index]

	if not has_goal:
		_release_movement_actions()
		return

	var flat_to_goal := Vector3(goal.x - _player.global_position.x, 0.0, goal.z - _player.global_position.z)
	if flat_to_goal.length() <= 0.45:
		_release_movement_actions()
		return

	var world_dir: Vector3 = flat_to_goal.normalized()
	if target != null and is_instance_valid(target) and target_dist < ENEMY_TOO_CLOSE_M:
		var away := Vector3(_player.global_position.x - target.global_position.x, 0.0, _player.global_position.z - target.global_position.z)
		if away.length_squared() > 0.01:
			world_dir = (world_dir * 0.4 + away.normalized() * 0.6).normalized()
	var local_dir: Vector3 = Basis(Vector3.UP, -_player.rotation.y) * world_dir
	_apply_axis_actions(&"move_right", &"move_left", local_dir.x)
	_apply_axis_actions(&"move_back", &"move_forward", local_dir.z)


func _advance_cover_point(target: Node3D) -> void:
	if _cover_points.size() <= 1:
		_cover_dwell_left = cover_dwell_s
		return
	var best_idx: int = (_cover_index + 1) % _cover_points.size()
	if target != null and is_instance_valid(target):
		# Pick a different cover point with healthy spacing from the nearest threat.
		var best_score: float = -INF
		for i: int in range(_cover_points.size()):
			if i == _cover_index:
				continue
			var pt: Vector3 = _cover_points[i]
			var d_enemy: float = _flat_distance(pt, target.global_position)
			var d_self: float = _flat_distance(pt, _player.global_position)
			var score: float = minf(d_enemy, 14.0) - d_self * 0.25 + _rng.randf_range(0.0, 3.0)
			if score > best_score:
				best_score = score
				best_idx = i
	_cover_index = best_idx
	_cover_dwell_left = cover_dwell_s
	_stuck_timer = 0.0
	_stuck_ref_pos = _player.global_position


func _acquire_target(delta: float) -> Dictionary:
	var enemies: Array[Node3D] = _find_living_enemies()
	if enemies.is_empty():
		_current_target = null
		_reaction_left = reaction_time_s
		return {"target": null, "has_los": false, "distance": INF}

	var best_los: Node3D = null
	var best_los_dist: float = INF
	var best_any: Node3D = null
	var best_any_dist: float = INF
	var eye_pos: Vector3 = _camera.global_position if _camera != null else _player.global_position + Vector3(0.0, 1.7, 0.0)

	for enemy: Node3D in enemies:
		var d: float = eye_pos.distance_to(enemy.global_position)
		if d < best_any_dist:
			best_any_dist = d
			best_any = enemy
		var aim_pt: Vector3 = _get_target_aim_point(enemy, false)
		if _has_line_of_sight(eye_pos, aim_pt, enemy) and d < best_los_dist:
			best_los_dist = d
			best_los = enemy

	var chosen: Node3D = best_los if best_los != null else best_any
	var chosen_los: bool = best_los != null
	var chosen_dist: float = best_los_dist if chosen_los else best_any_dist

	if chosen != _current_target:
		_current_target = chosen
		_reaction_left = reaction_time_s
		_reroll_shot_aim()
	elif chosen_los:
		_reaction_left = maxf(0.0, _reaction_left - delta)

	return {"target": chosen, "has_los": chosen_los, "distance": chosen_dist}


func _step_combat(delta: float, target: Node3D, has_los: bool, target_dist: float) -> void:
	if _gun == null or not is_instance_valid(_gun):
		return

	var mode: StringName = _gun.call(&"current_mode") as StringName if _gun.has_method(&"current_mode") else _current_mode
	_current_mode = mode
	var in_mag: int = int(_gun.call(&"in_mag", mode)) if _gun.has_method(&"in_mag") else _ammo_in_mag(mode)
	var res: int = int(_gun.call(&"reserve", mode)) if _gun.has_method(&"reserve") else _ammo_reserve(mode)
	var reloading: bool = bool(_gun.call(&"is_reloading")) if _gun.has_method(&"is_reloading") else false
	var switching: bool = bool(_gun.call(&"is_switching")) if _gun.has_method(&"is_switching") else false
	if reloading and not _was_reloading:
		_telemetry.record_reload()
	_was_reloading = reloading

	# Activate Rage once full (M2+ readiness).
	var rage_max_val: Variant = Tune.data.get("rage_max") if Tune.data != null else null
	var rage_cap: float = float(rage_max_val) if rage_max_val != null else 100.0
	if not _rage_active and _rage_value >= rage_cap - 0.01 and target != null:
		Input.action_press(&"rage", 1.0)

	# 1. Reload if magazine is empty and reserve exists.
	if in_mag <= 0 and res != 0 and not reloading and not switching:
		_trigger_reload()
		Input.action_release(&"fire")
		_fire_held_last_tick = false
		return

	# 2. Switch mode when completely dry, by periodic rotation, or by target distance when under attack.
	if target != null and has_los:
		_rotation_s += delta
	var desired_mode: StringName = _choose_weapon_mode(mode, in_mag, res, target_dist)
	if desired_mode != mode and not switching:
		_trigger_mode_switch(desired_mode)
		_mode_switch_cd = mode_switch_cooldown_s
		Input.action_release(&"fire")
		_fire_held_last_tick = false
		return

	# 3. Opportunistic reload when out of LOS and low on ammo.
	if not has_los and not reloading and not switching and res != 0:
		var mag_max: int = _mag_size_for(mode)
		if mag_max > 0 and in_mag > 0 and in_mag <= maxi(1, int(mag_max * 0.25)):
			_trigger_reload()
			Input.action_release(&"fire")
			_fire_held_last_tick = false
			return

	if target == null or not is_instance_valid(target):
		# Look toward our movement goal when no target is visible.
		if _arena != null and not bool(_arena.call("is_active")) and _arena_trigger != null:
			_aim_at_point(_arena_trigger.global_position, delta, true, 0.0)
		elif not _cover_points.is_empty() and _cover_index >= 0:
			_aim_at_point(_cover_points[_cover_index] + Vector3(0.0, 1.5, 0.0), delta, true, 0.0)
		Input.action_release(&"fire")
		_fire_held_last_tick = false
		return

	if not has_los or _reaction_left > 0.0 or reloading or switching:
		var track_pt: Vector3 = _get_target_aim_point(target, false)
		_aim_at_point(track_pt, delta, true, 0.0)
		Input.action_release(&"fire")
		_fire_held_last_tick = false
		return

	# Ready to fire! Use the rolled accuracy and weakpoint target selection for this shot.
	var automatic: bool = mode == &"rifle"
	var aim_pt: Vector3 = _get_target_aim_point(target, _shot_aim_wp)
	var miss_rad: float = 0.0
	if not _shot_will_hit:
		miss_rad = _shot_miss_side * (atan2(0.85, maxf(target_dist, 1.5)) + deg_to_rad(_shot_miss_extra_deg))
	_aim_at_point(aim_pt, delta, false, miss_rad)

	var will_fire_now: bool = automatic or not _fire_held_last_tick
	if will_fire_now:
		Input.action_press(&"fire", 1.0)
		_fire_held_last_tick = true
	else:
		Input.action_release(&"fire")
		_fire_held_last_tick = false


## Throws a satchel at a target in blast range, then detonates it once it is armed (#1321).
## Only when a Satchel ability exists and is unlocked; the bot never used one before.
func _step_satchel(delta: float, target: Node3D, has_los: bool, target_dist: float) -> void:
	if _satchel == null or not is_instance_valid(_satchel):
		return
	if bool(_satchel.call(&"has_live_charge")):
		_satchel_fuse_s += delta
		if _satchel_fuse_s >= SATCHEL_FUSE_S:
			_satchel.call(&"press")
		return
	_satchel_fuse_s = 0.0
	if target == null or not has_los or target_dist > SATCHEL_THROW_RANGE_M or target_dist < 2.5:
		return
	if int(_satchel.call(&"get_satchel_count")) <= 0:
		return
	_satchel.call(&"press")


func _trigger_reload() -> void:
	if _gun != null and _gun.has_method(&"reload"):
		_gun.call(&"reload")
		var now_reloading: bool = _gun.has_method(&"is_reloading") and bool(_gun.call(&"is_reloading"))
		if now_reloading and not _was_reloading:
			_telemetry.record_reload()
		_was_reloading = now_reloading
	elif InputMap.has_action(&"reload"):
		Input.action_press(&"reload", 1.0)


func _trigger_mode_switch(desired_mode: StringName) -> void:
	if _gun != null and _gun.has_method(&"switch_mode"):
		_gun.call(&"switch_mode", desired_mode)
		_was_reloading = _gun.has_method(&"is_reloading") and bool(_gun.call(&"is_reloading"))
	else:
		var action_name: StringName = StringName("mode_%s" % String(desired_mode))
		if InputMap.has_action(action_name):
			Input.action_press(action_name, 1.0)


func _choose_weapon_mode(current: StringName, in_mag: int, res: int, target_dist: float) -> StringName:
	# Always leave a completely dry mode immediately.
	if in_mag <= 0 and res == 0:
		for candidate: StringName in [&"rifle", &"volley", &"pistol"]:
			if candidate != current and _mode_has_ammo(candidate):
				return candidate
		return &"pistol"

	if _mode_switch_cd > 0.0:
		return current

	# Rotation: after the interval the turn passes to the next mode with ammo, so every mode gets used.
	if _rotation_s >= mode_rotate_interval_s or not _mode_has_ammo(_rotation_mode):
		var order: Array[StringName] = [&"pistol", &"rifle", &"volley"]
		var idx: int = order.find(_rotation_mode)
		for step: int in range(1, order.size()):
			var next_mode: StringName = order[(idx + step) % order.size()]
			if _mode_has_ammo(next_mode):
				_rotation_mode = next_mode
				break
		_rotation_s = 0.0

	# Under attack (an enemy on top of the bot) the distance rules pick the mode.
	if target_dist < ENEMY_TOO_CLOSE_M:
		if _mode_has_ammo(&"volley"):
			return &"volley"
		if _mode_has_ammo(&"rifle"):
			return &"rifle"
		return &"pistol"

	return _rotation_mode if _mode_has_ammo(_rotation_mode) else current


func _mode_has_ammo(mode: StringName) -> bool:
	if _gun != null and _gun.has_method(&"in_mag") and _gun.has_method(&"reserve"):
		var m: int = int(_gun.call(&"in_mag", mode))
		var r: int = int(_gun.call(&"reserve", mode))
		return m > 0 or r != 0
	return _ammo_in_mag(mode) > 0 or _ammo_reserve(mode) != 0


func _ammo_in_mag(mode: StringName) -> int:
	if _ammo_state.has(mode):
		return (_ammo_state[mode] as Vector2i).x
	return _mag_size_for(mode)


func _ammo_reserve(mode: StringName) -> int:
	if _ammo_state.has(mode):
		return (_ammo_state[mode] as Vector2i).y
	if Tune.data != null:
		var v: Variant = Tune.data.get("%s_reserve_max" % String(mode))
		if v != null:
			return int(v)
	return -1


func _mag_size_for(mode: StringName) -> int:
	if Tune.data != null:
		var v: Variant = Tune.data.get("%s_mag_size" % String(mode))
		if v != null:
			return int(v)
	return 12


func _aim_at_point(point: Vector3, delta: float, smooth: bool, yaw_offset_rad: float) -> void:
	if _player == null or _camera == null:
		return
	var eye_pos: Vector3 = _camera.global_position
	var to_pt: Vector3 = point - eye_pos
	if to_pt.length_squared() < 0.0001:
		return
	var dir: Vector3 = to_pt.normalized()
	var target_yaw: float = wrapf(atan2(-dir.x, -dir.z) + yaw_offset_rad, -PI, PI)
	var horiz: float = Vector2(dir.x, dir.z).length()
	var target_pitch: float = atan2(dir.y, maxf(horiz, 0.0001))

	var dyaw: float = wrapf(target_yaw - _player.rotation.y, -PI, PI)
	var dpitch: float = target_pitch - _camera.rotation.x
	if smooth:
		var max_step: float = deg_to_rad(540.0) * delta
		dyaw = clampf(dyaw, -max_step, max_step)
		dpitch = clampf(dpitch, -max_step, max_step)

	var look_deg := Vector2(-rad_to_deg(dyaw), rad_to_deg(dpitch))
	if _player.has_method(&"look"):
		_player.call(&"look", look_deg)
	else:
		_player.rotation.y = wrapf(_player.rotation.y + dyaw, -PI, PI)
		_camera.rotation.x = clampf(_camera.rotation.x + dpitch, -deg_to_rad(89.0), deg_to_rad(89.0))


func _has_line_of_sight(from_pos: Vector3, to_pos: Vector3, target: Node3D) -> bool:
	var world: World3D = get_world_3d()
	if world == null:
		return false
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	if _player != null:
		query.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider: Node = hit["collider"] as Node
	return collider == target or target.is_ancestor_of(collider)


func _get_target_aim_point(target: Node3D, prefer_weakpoint: bool) -> Vector3:
	var weakpoint_node: Node3D = null
	var body_hurtbox: Node3D = null
	var stack: Array[Node] = [target]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D and cur != target:
			var is_wp: Variant = cur.get("is_weakpoint")
			if is_wp is bool:
				if bool(is_wp) and weakpoint_node == null:
					weakpoint_node = cur as Node3D
				elif not bool(is_wp) and body_hurtbox == null:
					body_hurtbox = cur as Node3D
			elif weakpoint_node == null and (cur.name.containsn("Weakpoint") or cur.name == "VisorMesh"):
				weakpoint_node = cur as Node3D
		for child: Node in cur.get_children():
			stack.append(child)

	if prefer_weakpoint and weakpoint_node != null:
		return weakpoint_node.global_position
	if not prefer_weakpoint and body_hurtbox != null:
		return body_hurtbox.global_position
	var col: Node = target.get_node_or_null("CollisionShape3D")
	if col is Node3D:
		return (col as Node3D).global_position + (Vector3(0.0, 0.45, 0.0) if prefer_weakpoint else Vector3.ZERO)
	return target.global_position + Vector3(0.0, 1.35 if prefer_weakpoint else 0.9, 0.0)


func _find_living_enemies() -> Array[Node3D]:
	var found: Array[Node3D] = []
	var seen: Dictionary = {}

	if _enemies_container != null and is_instance_valid(_enemies_container):
		for child: Node in _enemies_container.get_children():
			_try_add_enemy(child, found, seen)

	var tree: SceneTree = get_tree()
	if tree != null:
		for grp: StringName in [&"enemy", &"enemies"]:
			for node: Node in tree.get_nodes_in_group(grp):
				if _world_root != null and _world_root.is_ancestor_of(node):
					_try_add_enemy(node, found, seen)

	if found.is_empty() and _world_root != null and is_instance_valid(_world_root):
		_scan_for_enemies(_world_root, found, seen)

	return found


func _scan_for_enemies(node: Node, out: Array[Node3D], seen: Dictionary) -> void:
	if node == _player or (node is Node3D and _player != null and _player.is_ancestor_of(node)):
		return
	if node is Node3D and node != _world_root:
		var has_dmg_child: bool = node.get_node_or_null("Damageable") != null
		var is_standin: bool = node.has_method(&"apply_damage") and not (node is PlayerScript) \
				and node.get_node_or_null("Health") == null
		if has_dmg_child or is_standin:
			_try_add_enemy(node, out, seen)
			return
	for child: Node in node.get_children():
		_scan_for_enemies(child, out, seen)


func _try_add_enemy(node: Node, out: Array[Node3D], seen: Dictionary) -> void:
	if node == null or not is_instance_valid(node) or node.is_queued_for_deletion():
		return
	if not (node is Node3D) or node == _player:
		return
	var id: int = node.get_instance_id()
	if seen.has(id):
		return
	if node.has_method(&"is_dead") and bool(node.call(&"is_dead")):
		return
	var dmg: Node = node.get_node_or_null("Damageable")
	if dmg != null:
		var hp_val: Variant = dmg.get("health")
		if hp_val != null and float(hp_val) <= 0.0:
			return
	seen[id] = true
	out.append(node as Node3D)


func _discover_scene_nodes() -> void:
	_player = null
	_camera = null
	_gun = null
	_arena = null
	_arena_trigger = null
	_arena_checkpoint_spawn = null
	_enemies_container = null

	if _world_root == null:
		return

	var stack: Array[Node] = [_world_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if _player == null and (cur is PlayerScript or (cur is CharacterBody3D and cur.name == "Player")):
			_player = cur as CharacterBody3D
		if _arena == null and cur is Node3D and cur.has_method(&"start_arena") and cur.has_method(&"is_active"):
			_arena = cur as Node3D
		for child: Node in cur.get_children():
			stack.append(child)

	if _player == null:
		var spawn_marker: Node3D = _find_node_by_name(_world_root, "PlayerSpawn") as Node3D
		var spawned_player: CharacterBody3D = PlayerScene.instantiate() as CharacterBody3D
		_world_root.add_child(spawned_player)
		if spawn_marker != null:
			spawned_player.global_transform = spawn_marker.global_transform
		_player = spawned_player

	_camera = _player.get_node_or_null("Camera") as Camera3D
	if _camera == null:
		_camera = _find_first_camera(_player)
	if _camera != null:
		_gun = _camera.get_node_or_null("MultiF")
	if _gun == null:
		_gun = _find_gun(_player)
	_satchel = _find_satchel(_player)
	_satchel_fuse_s = 0.0

	if _arena != null:
		if _arena.has_method(&"resolved_arena_id"):
			_telemetry.arena_id = String(_arena.call(&"resolved_arena_id"))
		var trig_path: Variant = _arena.get("trigger_volume_path")
		if trig_path is NodePath:
			_arena_trigger = _arena.get_node_or_null(trig_path as NodePath) as Area3D
		if _arena_trigger == null:
			_arena_trigger = _arena.get_node_or_null("TriggerVolume") as Area3D
		var cp_path: Variant = _arena.get("checkpoint_spawn_path")
		if cp_path is NodePath:
			_arena_checkpoint_spawn = _arena.get_node_or_null(cp_path as NodePath) as Marker3D
		if _arena_checkpoint_spawn == null:
			_arena_checkpoint_spawn = _arena.get_node_or_null("CheckpointSpawn") as Marker3D
		var enemies_path: Variant = _arena.get("enemy_parent_path")
		if enemies_path is NodePath:
			_enemies_container = _arena.get_node_or_null(enemies_path as NodePath)
		if _enemies_container == null:
			_enemies_container = _arena.get_node_or_null("Enemies")


func _discover_cover_points() -> void:
	_cover_points.clear()
	if _world_root == null:
		return

	var floor_y: float = _player.global_position.y if _player != null else 0.0

	# Priority 1: Explicit cover markers in groups.
	var tree: SceneTree = get_tree()
	if tree != null:
		for grp: StringName in [&"cover_marker", &"cover_point"]:
			for node: Node in tree.get_nodes_in_group(grp):
				if node is Node3D and _world_root.is_ancestor_of(node):
					_append_unique_point((node as Node3D).global_position)

	# Priority 2: Marker3D children under CoverMarkers / CoverPoints containers.
	if _cover_points.is_empty():
		for container_name: String in ["CoverMarkers", "CoverPoints"]:
			var container: Node = _find_node_by_name(_world_root, container_name)
			if container != null:
				for child: Node in container.get_children():
					if child is Node3D:
						_append_unique_point((child as Node3D).global_position)

	# Priority 3: Derive standable points next to geometry children under a `Cover` node.
	if _cover_points.is_empty():
		var cover_node: Node = _find_node_by_name(_world_root, "Cover")
		if cover_node != null:
			for child: Node in cover_node.get_children():
				if not (child is Node3D):
					continue
				var c3d: Node3D = child as Node3D
				if absf(c3d.global_position.y - floor_y) > 2.5:
					continue
				var offset_z: float = 1.6
				var size_val: Variant = c3d.get("size")
				if size_val is Vector3:
					offset_z = (size_val as Vector3).z * 0.5 + 1.15
				var pt := Vector3(c3d.global_position.x, floor_y, c3d.global_position.z + offset_z)
				_append_unique_point(pt)

	# Priority 4: Fallback to TargetSpots / CheckpointSpawn / ring around player.
	if _cover_points.is_empty():
		var targets_node: Node = _find_node_by_name(_world_root, "TargetSpots")
		if targets_node != null:
			for child: Node in targets_node.get_children():
				if child is Node3D and absf((child as Node3D).global_position.y - floor_y) <= 1.0:
					_append_unique_point((child as Node3D).global_position)

	if _cover_points.is_empty():
		var base: Vector3 = _arena_checkpoint_spawn.global_position if _arena_checkpoint_spawn != null \
				else (_player.global_position if _player != null else Vector3.ZERO)
		for offset: Vector3 in [
			Vector3(-4.0, 0.0, -3.0),
			Vector3(4.0, 0.0, -3.0),
			Vector3(4.0, 0.0, 3.0),
			Vector3(-4.0, 0.0, 3.0),
		]:
			_append_unique_point(base + offset)


func _append_unique_point(pt: Vector3) -> void:
	for existing: Vector3 in _cover_points:
		if existing.distance_squared_to(pt) < 0.25:
			return
	_cover_points.append(pt)


func _find_node_by_name(root: Node, target_name: String) -> Node:
	if root.name == target_name:
		return root
	for child: Node in root.get_children():
		var found: Node = _find_node_by_name(child, target_name)
		if found != null:
			return found
	return null


func _find_first_camera(root: Node) -> Camera3D:
	if root is Camera3D:
		return root as Camera3D
	for child: Node in root.get_children():
		var cam: Camera3D = _find_first_camera(child)
		if cam != null:
			return cam
	return null


func _find_satchel(root: Node) -> Node:
	if root.has_method(&"has_live_charge") and root.has_method(&"get_satchel_count"):
		return root
	for child: Node in root.get_children():
		var s: Node = _find_satchel(child)
		if s != null:
			return s
	return null


func _find_gun(root: Node) -> Node:
	if root.has_method(&"current_mode") and root.has_method(&"reload"):
		return root
	for child: Node in root.get_children():
		var g: Node = _find_gun(child)
		if g != null:
			return g
	return null


func _apply_axis_actions(pos_action: StringName, neg_action: StringName, value: float) -> void:
	const DEADZONE := 0.15
	if value > DEADZONE:
		Input.action_press(pos_action, clampf(value, 0.0, 1.0))
		Input.action_release(neg_action)
	elif value < -DEADZONE:
		Input.action_press(neg_action, clampf(-value, 0.0, 1.0))
		Input.action_release(pos_action)
	else:
		Input.action_release(pos_action)
		Input.action_release(neg_action)


func _release_transient_actions() -> void:
	for act: StringName in [&"jump", &"reload", &"mode_pistol", &"mode_rifle", &"mode_volley", &"rage"]:
		if InputMap.has_action(act):
			Input.action_release(act)


func _release_movement_actions() -> void:
	for act: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		if InputMap.has_action(act):
			Input.action_release(act)


func _release_all_actions() -> void:
	for act: StringName in BOT_ACTIONS:
		if InputMap.has_action(act):
			Input.action_release(act)


func _restore_time_scale() -> void:
	if _applied_time_scale:
		Engine.time_scale = _previous_time_scale
		_applied_time_scale = false


func _clear_world(immediate: bool = false) -> void:
	if _world_root != null and is_instance_valid(_world_root):
		if _world_root.get_parent() == self:
			remove_child(_world_root)
		if immediate:
			_world_root.free()
		else:
			_world_root.queue_free()
	_world_root = null
	_player = null
	_camera = null
	_gun = null
	_satchel = null
	_arena = null
	_arena_trigger = null
	_arena_checkpoint_spawn = null
	_enemies_container = null


func _finish_run(completed: bool) -> Dictionary:
	_running = false
	_finished = true
	set_physics_process(false)
	_release_all_actions()
	_disconnect_bot_events()
	_restore_time_scale()

	var result: Dictionary = {}
	if _telemetry != null:
		_telemetry.set_elapsed(_elapsed_s)
		_telemetry.disconnect_events()
		result = _telemetry.write_json(output_path, completed)
		_last_telemetry = result.get("data", {}) as Dictionary
		_last_output_path = String(result.get("user_path", ""))
		_last_abs_path = String(result.get("abs_path", ""))
		if bool(result.get("ok", false)):
			print("[bot_runner] RESULT_JSON_PATH=%s" % _last_abs_path)
			print("[bot_runner] summary run=%s cleared=%s duration=%.2fs dmg=%.0f/%.0f acc=%.1f%% wp=%.1f%% kills=%d deaths=%d rage=%.1f" % [
				run_id,
				str(_last_telemetry.get("arena_cleared", false)),
				float(_last_telemetry.get("duration_s", 0.0)),
				float(_last_telemetry.get("damage_dealt", 0.0)),
				float(_last_telemetry.get("damage_taken", 0.0)),
				float(_last_telemetry.get("accuracy", 0.0)) * 100.0,
				float(_last_telemetry.get("weakpoint_hit_rate", 0.0)) * 100.0,
				int(_last_telemetry.get("enemies_killed", 0)),
				int(_last_telemetry.get("deaths", 0)),
				float(_last_telemetry.get("rage_gained", 0.0)),
			])

	run_finished.emit(_last_telemetry, _last_output_path)

	if quit_on_finish and is_inside_tree():
		_clear_world(false)
		get_tree().quit(0 if bool(result.get("ok", false)) else 1)

	return _last_telemetry


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _parse_cli_args() -> bool:
	var saw_bot_arg: bool = false
	for raw_arg: String in OS.get_cmdline_user_args():
		if raw_arg.begins_with("--scene="):
			scene_path = raw_arg.substr("--scene=".length())
			saw_bot_arg = true
		elif raw_arg.begins_with("--duration="):
			max_duration_s = maxf(1.0, float(raw_arg.substr("--duration=".length())))
			saw_bot_arg = true
		elif raw_arg.begins_with("--accuracy="):
			aim_accuracy = clampf(float(raw_arg.substr("--accuracy=".length())), 0.0, 1.0)
			saw_bot_arg = true
		elif raw_arg.begins_with("--weakpoint="):
			weakpoint_chance = clampf(float(raw_arg.substr("--weakpoint=".length())), 0.0, 1.0)
			saw_bot_arg = true
		elif raw_arg.begins_with("--reaction="):
			reaction_time_s = maxf(0.0, float(raw_arg.substr("--reaction=".length())))
			saw_bot_arg = true
		elif raw_arg.begins_with("--run-id="):
			run_id = raw_arg.substr("--run-id=".length())
			saw_bot_arg = true
		elif raw_arg.begins_with("--out="):
			output_path = raw_arg.substr("--out=".length())
			saw_bot_arg = true
		elif raw_arg.begins_with("--seed="):
			rng_seed = int(raw_arg.substr("--seed=".length()))
			saw_bot_arg = true
		elif raw_arg.begins_with("--time-scale="):
			time_scale = clampf(float(raw_arg.substr("--time-scale=".length())), 0.5, 8.0)
			saw_bot_arg = true
		elif raw_arg == "--auto-quit=false":
			quit_on_finish = false
		elif raw_arg == "--auto-quit=true":
			quit_on_finish = true
			saw_bot_arg = true
	return saw_bot_arg


func _reroll_shot_aim() -> void:
	_shot_will_hit = _rng.randf() < aim_accuracy
	_shot_aim_wp = _shot_will_hit and (_rng.randf() < weakpoint_chance)
	_shot_miss_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_shot_miss_extra_deg = _rng.randf_range(2.5, 6.0)


func _connect_bot_events() -> void:
	if not Events.ammo_changed.is_connected(_on_ammo_changed):
		Events.ammo_changed.connect(_on_ammo_changed)
	if not Events.weapon_mode_changed.is_connected(_on_weapon_mode_changed):
		Events.weapon_mode_changed.connect(_on_weapon_mode_changed)
	if not Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.connect(_on_weapon_fired)
	if not Events.rage_changed.is_connected(_on_rage_changed):
		Events.rage_changed.connect(_on_rage_changed)
	if not Events.rage_activated.is_connected(_on_rage_activated):
		Events.rage_activated.connect(_on_rage_activated)
	if not Events.rage_ended.is_connected(_on_rage_ended):
		Events.rage_ended.connect(_on_rage_ended)


func _disconnect_bot_events() -> void:
	if Events.ammo_changed.is_connected(_on_ammo_changed):
		Events.ammo_changed.disconnect(_on_ammo_changed)
	if Events.weapon_mode_changed.is_connected(_on_weapon_mode_changed):
		Events.weapon_mode_changed.disconnect(_on_weapon_mode_changed)
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if Events.rage_changed.is_connected(_on_rage_changed):
		Events.rage_changed.disconnect(_on_rage_changed)
	if Events.rage_activated.is_connected(_on_rage_activated):
		Events.rage_activated.disconnect(_on_rage_activated)
	if Events.rage_ended.is_connected(_on_rage_ended):
		Events.rage_ended.disconnect(_on_rage_ended)


func _on_weapon_fired(_mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	_reroll_shot_aim()


func _on_ammo_changed(mode: StringName, in_mag: int, res: int) -> void:
	_ammo_state[mode] = Vector2i(in_mag, res)


func _on_weapon_mode_changed(mode: StringName) -> void:
	_current_mode = mode


func _on_rage_changed(value: float) -> void:
	_rage_value = value


func _on_rage_activated() -> void:
	_rage_active = true


func _on_rage_ended() -> void:
	_rage_active = false
