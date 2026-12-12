class_name BotTelemetry
extends RefCounted
## Records headless bot-run combat telemetry strictly from the `Events` autoload
## and writes the summary report to `user://telemetry/<run>.json`.

const SCHEMA_VERSION := 1
const TELEMETRY_DIR := "user://telemetry"
const DEFAULT_MODES: Array[String] = ["pistol", "rifle", "volley"]

var run_id: String = ""
var scene_path: String = ""
var arena_id: String = ""
var config: Dictionary = {}

var _connected: bool = false
var _elapsed_s: float = 0.0
var _arena_start_s: float = -1.0
var _arena_clear_s: float = -1.0
var _arena_cleared: bool = false
var _current_wave: int = 0
var _wave_start_s: Dictionary = {} # wave (int) -> start time (float)
var _wave_clear_times_s: Dictionary = {} # str(wave) -> duration (float)
var _wave_clear_times_list_s: Array[float] = []
var _waves_started: int = 0

var _damage_dealt: float = 0.0
var _damage_taken: float = 0.0
var _life_damage: float = 0.0 # damage since the last respawn (#1540)
var _lives_damage: Array[float] = [] # one entry per life that ended in a death
var _alive: bool = true
var _shots_fired: int = 0
var _pellets_fired: int = 0
var _hits_landed: int = 0
var _damage_hits_landed: int = 0
var _weakpoint_hits: int = 0
var _enemies_killed: int = 0
var _weakpoint_kills: int = 0
var _deaths: int = 0
var _reloads: int = 0
var _mode_switches: int = 0

var _current_mode: StringName = &"pistol"
var _has_mode_announced: bool = false
var _ammo_used_per_mode: Dictionary = {}
var _shots_fired_per_mode: Dictionary = {}
var _kills_per_mode: Dictionary = {}
var _ammo_low_modes: Dictionary = {} # mode -> true once its ammo fell to the "low" line (#1321)
var _ammo_empty_modes: Dictionary = {} # mode -> true while it has nothing left
var _all_modes_empty: bool = false
var _satchels_used: int = 0
var _last_satchels: int = -1

# Final boss (BossController signals): when each phase began, when each damage window opened.
var _boss_started_s: float = -1.0
var _boss_phase_start_s: Dictionary = {} # phase (int) -> time (float)
var _boss_window_start_s: Dictionary = {} # phase just finished (int) -> time (float)
var _boss_defeated_s: float = -1.0

var _last_rage: float = 0.0
var _has_rage_sample: bool = false
var _rage_gained: float = 0.0
var _rage_peak: float = 0.0
var _rage_activations: int = 0
var _rage_active: bool = false
var _rage_activation_waves: Array[int] = []

var _damage_taken_per_wave: Dictionary = {} # str(wave) -> HP
var _ammo_total: Dictionary = {} # mode -> in_mag + reserve
var _ammo_max: Dictionary = {} # mode -> highest total seen
var _ammo_min_ratio: Dictionary = {} # mode -> lowest total / max seen
var _all_empty_since_s: float = -1.0
var _all_empty_s: float = 0.0
var _satchels: int = -1
var _satchels_thrown: int = 0
var _parries: int = 0
var _pickups: Dictionary = {} # kind -> count
var _last_blast_frame: int = -100


func _init() -> void:
	reset()


func reset() -> void:
	_elapsed_s = 0.0
	_arena_start_s = -1.0
	_arena_clear_s = -1.0
	_arena_cleared = false
	_current_wave = 0
	_wave_start_s.clear()
	_wave_clear_times_s.clear()
	_wave_clear_times_list_s.clear()
	_waves_started = 0

	_damage_dealt = 0.0
	_damage_taken = 0.0
	_life_damage = 0.0
	_lives_damage.clear()
	_alive = true
	_shots_fired = 0
	_pellets_fired = 0
	_hits_landed = 0
	_damage_hits_landed = 0
	_weakpoint_hits = 0
	_enemies_killed = 0
	_weakpoint_kills = 0
	_deaths = 0
	_reloads = 0
	_mode_switches = 0

	_current_mode = &"pistol"
	_has_mode_announced = false
	_ammo_used_per_mode = _empty_mode_counts()
	_shots_fired_per_mode = _empty_mode_counts()
	_kills_per_mode = _empty_mode_counts()
	_kills_per_mode["other"] = 0

	_rage_active = false
	_rage_activation_waves.clear()
	_damage_taken_per_wave.clear()
	_ammo_total.clear()
	_ammo_max.clear()
	_ammo_min_ratio.clear()
	_all_empty_since_s = -1.0
	_all_empty_s = 0.0
	_satchels = -1
	_satchels_thrown = 0
	_parries = 0
	_pickups.clear()
	_last_blast_frame = -100
	_ammo_low_modes.clear()
	_ammo_empty_modes.clear()
	_all_modes_empty = false
	_satchels_used = 0
	_last_satchels = -1

	_boss_started_s = -1.0
	_boss_phase_start_s.clear()
	_boss_window_start_s.clear()
	_boss_defeated_s = -1.0

	_last_rage = 0.0
	_has_rage_sample = false
	_rage_gained = 0.0
	_rage_peak = 0.0
	_rage_activations = 0


func connect_events() -> void:
	if _connected:
		return
	_connected = true
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.wave_started.connect(_on_wave_started)
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.weapon_mode_changed.connect(_on_weapon_mode_changed)
	Events.hit_landed.connect(_on_hit_landed)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.player_damaged.connect(_on_player_damaged)
	Events.player_died.connect(_on_player_died)
	Events.player_respawned.connect(_on_player_respawned)
	Events.rage_changed.connect(_on_rage_changed)
	Events.rage_activated.connect(_on_rage_activated)
	Events.boss_started.connect(_on_boss_started)
	Events.boss_phase_changed.connect(_on_boss_phase_changed)
	Events.boss_window.connect(_on_boss_window)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.rage_ended.connect(_on_rage_ended)
	Events.ammo_changed.connect(_on_ammo_changed)
	Events.satchels_changed.connect(_on_satchels_changed)
	Events.parry_succeeded.connect(_on_parry_succeeded)
	Events.pickup_collected.connect(_on_pickup_collected)
	Events.explosion.connect(_on_explosion)
	Events.rage_burst.connect(_on_rage_burst)


func disconnect_events() -> void:
	if not _connected:
		return
	_connected = false
	if Events.arena_started.is_connected(_on_arena_started):
		Events.arena_started.disconnect(_on_arena_started)
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if Events.weapon_mode_changed.is_connected(_on_weapon_mode_changed):
		Events.weapon_mode_changed.disconnect(_on_weapon_mode_changed)
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)
	if Events.player_damaged.is_connected(_on_player_damaged):
		Events.player_damaged.disconnect(_on_player_damaged)
	if Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)
	if Events.player_respawned.is_connected(_on_player_respawned):
		Events.player_respawned.disconnect(_on_player_respawned)
	if Events.rage_changed.is_connected(_on_rage_changed):
		Events.rage_changed.disconnect(_on_rage_changed)
	if Events.rage_activated.is_connected(_on_rage_activated):
		Events.rage_activated.disconnect(_on_rage_activated)
	if Events.boss_started.is_connected(_on_boss_started):
		Events.boss_started.disconnect(_on_boss_started)
	if Events.boss_phase_changed.is_connected(_on_boss_phase_changed):
		Events.boss_phase_changed.disconnect(_on_boss_phase_changed)
	if Events.boss_window.is_connected(_on_boss_window):
		Events.boss_window.disconnect(_on_boss_window)
	if Events.boss_defeated.is_connected(_on_boss_defeated):
		Events.boss_defeated.disconnect(_on_boss_defeated)
	if Events.rage_ended.is_connected(_on_rage_ended):
		Events.rage_ended.disconnect(_on_rage_ended)
	if Events.ammo_changed.is_connected(_on_ammo_changed):
		Events.ammo_changed.disconnect(_on_ammo_changed)
	if Events.satchels_changed.is_connected(_on_satchels_changed):
		Events.satchels_changed.disconnect(_on_satchels_changed)
	if Events.parry_succeeded.is_connected(_on_parry_succeeded):
		Events.parry_succeeded.disconnect(_on_parry_succeeded)
	if Events.pickup_collected.is_connected(_on_pickup_collected):
		Events.pickup_collected.disconnect(_on_pickup_collected)
	if Events.explosion.is_connected(_on_explosion):
		Events.explosion.disconnect(_on_explosion)
	if Events.rage_burst.is_connected(_on_rage_burst):
		Events.rage_burst.disconnect(_on_rage_burst)


func set_elapsed(seconds: float) -> void:
	_elapsed_s = maxf(seconds, _elapsed_s)


func record_reload() -> void:
	_reloads += 1


func is_arena_cleared() -> bool:
	return _arena_cleared


func is_boss_defeated() -> bool:
	return _boss_defeated_s >= 0.0


## Phase `n` (1 to 3) as the design counts it: from the phase starting to the next damage window
## opening (Phase 3: to the boss falling). -1.0 while that has not happened yet.
func boss_phase_seconds(n: int) -> float:
	if not _boss_phase_start_s.has(n):
		return -1.0
	var end_s: float = _boss_defeated_s if n == 3 else float(_boss_window_start_s.get(n, -1.0))
	if end_s < 0.0:
		return -1.0
	return maxf(0.0, end_s - float(_boss_phase_start_s[n]))


## Damage taken in each life (since the last respawn). A life that is still running counts, even
## with no damage; after a death with no respawn there is no extra life.
func damage_taken_per_life() -> Array[float]:
	var lives: Array[float] = []
	for hp: float in _lives_damage:
		lives.append(_round3(hp))
	if _alive:
		lives.append(_round3(_life_damage))
	return lives


static func median(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	var mid: int = sorted.size() / 2
	if sorted.size() % 2 == 1:
		return sorted[mid]
	return (sorted[mid - 1] + sorted[mid]) * 0.5


func boss_report() -> Dictionary:
	var total: float = -1.0
	if _boss_started_s >= 0.0 and _boss_defeated_s >= 0.0:
		total = _round3(_boss_defeated_s - _boss_started_s)
	var phases: Array[float] = []
	for n: int in [1, 2, 3]:
		phases.append(_round3(boss_phase_seconds(n)))
	var reached: int = 0
	for k: int in _boss_phase_start_s.keys():
		reached = maxi(reached, k)
	return {
		"defeated": _boss_defeated_s >= 0.0,
		"phase_reached": reached,
		"phase_seconds": phases,
		"total_s": total,
		"damage_taken": _round3(_damage_taken),
		"satchels_used": _satchels_used,
		"deaths": _deaths,
	}


func to_dictionary(completed: bool = true) -> Dictionary:
	var accuracy: float = 0.0
	if _pellets_fired > 0:
		accuracy = clampf(float(_damage_hits_landed) / float(_pellets_fired), 0.0, 1.0)
	var weakpoint_rate: float = 0.0
	if _damage_hits_landed > 0:
		weakpoint_rate = clampf(float(_weakpoint_hits) / float(_damage_hits_landed), 0.0, 1.0)

	var arena_duration: float = 0.0
	if _arena_start_s >= 0.0:
		var end_s: float = _arena_clear_s if _arena_clear_s >= 0.0 else _elapsed_s
		arena_duration = maxf(0.0, end_s - _arena_start_s)

	var all_empty_s: float = _all_empty_s
	if _all_empty_since_s >= 0.0:
		all_empty_s += maxf(0.0, _elapsed_s - _all_empty_since_s)
	var min_ratio: Dictionary = {}
	for mode_name: String in DEFAULT_MODES:
		min_ratio[mode_name] = _round4(float(_ammo_min_ratio.get(mode_name, 1.0)))
	var dmg_per_wave: Dictionary = {}
	for wave_key: String in _damage_taken_per_wave:
		dmg_per_wave[wave_key] = _round3(float(_damage_taken_per_wave[wave_key]))

	return {
		"build": GameVersion.get_version(),
		"schema_version": SCHEMA_VERSION,
		"run_id": run_id,
		"timestamp_utc": Time.get_datetime_string_from_system(true) + "Z",
		"scene": scene_path,
		"arena_id": arena_id,
		"config": config.duplicate(true),
		"completed": completed,
		"arena_cleared": _arena_cleared,
		"duration_s": _round3(_elapsed_s),
		"arena_duration_s": _round3(arena_duration),
		"waves_started": _waves_started,
		"waves_cleared": _wave_clear_times_list_s.size(),
		"wave_clear_times_s": _wave_clear_times_s.duplicate(true),
		"wave_clear_times_list_s": _wave_clear_times_list_s.duplicate(),
		"damage_dealt": _round3(_damage_dealt),
		"damage_taken": _round3(_damage_taken),
		"damage_taken_per_life": damage_taken_per_life(),
		"damage_taken_median_life": _round3(median(damage_taken_per_life())),
		"shots_fired": _shots_fired,
		"shots_fired_per_mode": _shots_fired_per_mode.duplicate(true),
		"pellets_fired": _pellets_fired,
		"hits_landed": _hits_landed,
		"damage_hits_landed": _damage_hits_landed,
		"weakpoint_hits": _weakpoint_hits,
		"accuracy": _round4(accuracy),
		"weakpoint_hit_rate": _round4(weakpoint_rate),
		"enemies_killed": _enemies_killed,
		"weakpoint_kills": _weakpoint_kills,
		"kills_per_mode": _kills_per_mode.duplicate(true),
		"deaths": _deaths,
		"ammo_used_per_mode": _ammo_used_per_mode.duplicate(true),
		"reloads": _reloads,
		"mode_switches": _mode_switches,
		"rage_gained": _round3(_rage_gained),
		"rage_peak": _round3(_rage_peak),
		"rage_activations": _rage_activations,
		"boss": boss_report() if _boss_started_s >= 0.0 else {},
		"rage_activation_waves": _rage_activation_waves.duplicate(),
		"min_ammo_ratio_per_mode": min_ratio,
		"all_modes_empty_s": _round3(all_empty_s),
		"satchels_thrown": _satchels_thrown,
		"parries": _parries,
		"damage_taken_per_wave": dmg_per_wave,
		"pickups_collected": _pickups.duplicate(),
		"ammo_low_modes": _ammo_low_modes.keys(),
		"all_modes_empty": _all_modes_empty,
		"satchels_used": _satchels_used,
	}


func write_json(output_path: String = "", completed: bool = true) -> Dictionary:
	var resolved_path: String = output_path
	if resolved_path.is_empty():
		var safe_id: String = run_id if not run_id.is_empty() else "run_%d" % Time.get_unix_time_from_system()
		resolved_path = TELEMETRY_DIR.path_join("%s.json" % safe_id)

	var abs_path: String = ProjectSettings.globalize_path(resolved_path)
	var dir_err: Error = DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	if dir_err != OK:
		push_error("[bot_telemetry] failed to create directory %s (err=%d)" % [abs_path.get_base_dir(), dir_err])
		return {"ok": false, "error": dir_err, "user_path": resolved_path, "abs_path": abs_path, "data": {}}

	var payload: Dictionary = to_dictionary(completed)
	var file: FileAccess = FileAccess.open(resolved_path, FileAccess.WRITE)
	if file == null:
		var open_err: Error = FileAccess.get_open_error()
		push_error("[bot_telemetry] failed to open %s (err=%d)" % [resolved_path, open_err])
		return {"ok": false, "error": open_err, "user_path": resolved_path, "abs_path": abs_path, "data": payload}

	file.store_string(JSON.stringify(payload, "\t") + "\n")
	file.close()
	return {"ok": true, "error": OK, "user_path": resolved_path, "abs_path": abs_path, "data": payload}


func _empty_mode_counts() -> Dictionary:
	var d: Dictionary = {}
	for mode_name: String in DEFAULT_MODES:
		d[mode_name] = 0
	return d


func _pellets_for_mode(mode: StringName) -> int:
	if Tune.data != null:
		var count: Variant = Tune.data.get("%s_pellets" % String(mode))
		if count != null:
			return maxi(int(count), 1)
	return 1


func _close_active_wave() -> void:
	if _current_wave <= 0:
		return
	var key: String = str(_current_wave)
	if _wave_clear_times_s.has(key):
		return
	var start_s: float = float(_wave_start_s.get(_current_wave, _elapsed_s))
	var dt: float = _round3(maxf(0.0, _elapsed_s - start_s))
	_wave_clear_times_s[key] = dt
	_wave_clear_times_list_s.append(dt)


func _round3(v: float) -> float:
	return snappedf(v, 0.001)


func _round4(v: float) -> float:
	return snappedf(v, 0.0001)


func _on_arena_started(id: StringName) -> void:
	if arena_id.is_empty():
		arena_id = String(id)
	if _arena_start_s < 0.0:
		_arena_start_s = _elapsed_s


func _on_arena_cleared(id: StringName) -> void:
	if arena_id.is_empty():
		arena_id = String(id)
	_close_active_wave()
	_arena_cleared = true
	_arena_clear_s = _elapsed_s


func _on_wave_started(id: StringName, wave: int) -> void:
	if arena_id.is_empty():
		arena_id = String(id)
	if _arena_start_s < 0.0:
		_arena_start_s = _elapsed_s
	if _current_wave > 0 and wave != _current_wave:
		_close_active_wave()
	_current_wave = wave
	_wave_start_s[wave] = _elapsed_s
	_waves_started = maxi(_waves_started, wave)


func _on_weapon_fired(mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	var key: String = String(mode)
	_current_mode = mode
	_shots_fired += 1
	_pellets_fired += _pellets_for_mode(mode)
	_shots_fired_per_mode[key] = int(_shots_fired_per_mode.get(key, 0)) + 1
	if _rage_active:
		return # Rage shots emit weapon_fired but cost no ammo
	_ammo_used_per_mode[key] = int(_ammo_used_per_mode.get(key, 0)) + 1


func _on_weapon_mode_changed(mode: StringName) -> void:
	if _has_mode_announced and mode != _current_mode:
		_mode_switches += 1
	_has_mode_announced = true
	_current_mode = mode


func _on_hit_landed(
	_target: Node,
	_point: Vector3,
	_normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	_is_rage_shot: bool,
) -> void:
	_hits_landed += 1
	if damage > 0.0:
		_damage_hits_landed += 1
		_damage_dealt += damage
		if is_weakpoint:
			_weakpoint_hits += 1


func _on_enemy_killed(_enemy: Node, by_weakpoint: bool) -> void:
	_enemies_killed += 1
	if by_weakpoint:
		_weakpoint_kills += 1
	var key: String = String(_current_mode)
	if Engine.get_physics_frames() - _last_blast_frame <= 2:
		key = "other" # satchel / Rage Burst blast, not the held gun
	_kills_per_mode[key] = int(_kills_per_mode.get(key, 0)) + 1


func _on_player_damaged(amount: float, _health_left: float, _source: Node) -> void:
	if amount > 0.0:
		_damage_taken += amount
		_life_damage += amount
		var wkey: String = str(_current_wave)
		_damage_taken_per_wave[wkey] = float(_damage_taken_per_wave.get(wkey, 0.0)) + amount


func _on_player_died() -> void:
	_deaths += 1
	if _alive:
		_lives_damage.append(_life_damage)
	_life_damage = 0.0
	_alive = false


func _on_player_respawned() -> void:
	_life_damage = 0.0
	_alive = true


func _on_rage_changed(value: float) -> void:
	if _has_rage_sample and value > _last_rage:
		_rage_gained += (value - _last_rage)
	elif not _has_rage_sample and value > 0.0:
		_rage_gained += value
	_has_rage_sample = true
	_last_rage = value
	if value > _rage_peak:
		_rage_peak = value


func _on_rage_ended() -> void:
	_rage_active = false


func _on_ammo_changed(mode: StringName, in_mag: int, reserve: int) -> void:
	_note_low_ammo(mode, in_mag, reserve)
	var key: String = String(mode)
	var total: int = maxi(in_mag, 0) + maxi(reserve, 0)
	_ammo_total[key] = total
	var top: int = maxi(int(_ammo_max.get(key, 0)), total)
	_ammo_max[key] = top
	if top > 0:
		var ratio: float = float(total) / float(top)
		_ammo_min_ratio[key] = minf(float(_ammo_min_ratio.get(key, 1.0)), ratio)
	var all_empty: bool = true
	for mode_name: String in DEFAULT_MODES:
		if int(_ammo_total.get(mode_name, 1)) > 0:
			all_empty = false
	if all_empty and _all_empty_since_s < 0.0:
		_all_empty_since_s = _elapsed_s
	elif not all_empty and _all_empty_since_s >= 0.0:
		_all_empty_s += maxf(0.0, _elapsed_s - _all_empty_since_s)
		_all_empty_since_s = -1.0


func _on_satchels_changed(count: int) -> void:
	if _satchels >= 0 and count < _satchels:
		_satchels_thrown += _satchels - count
		_satchels_used += _satchels - count
	_satchels = count


func _on_parry_succeeded(_attacker: Node) -> void:
	_parries += 1


func _on_pickup_collected(kind: StringName, _amount: float) -> void:
	var key: String = String(kind)
	_pickups[key] = int(_pickups.get(key, 0)) + 1


func _on_explosion(_origin: Vector3, _radius: float, _force: float, _source: Node) -> void:
	_last_blast_frame = Engine.get_physics_frames()


func _on_rage_burst(_position: Vector3, _radius: float) -> void:
	_last_blast_frame = Engine.get_physics_frames()


func _on_rage_activated() -> void:
	_rage_active = true
	_rage_activation_waves.append(_current_wave)
	_rage_activations += 1


func _on_boss_started(_weakpoints: Array[int]) -> void:
	_boss_started_s = _elapsed_s


func _on_boss_phase_changed(phase: int) -> void:
	if not _boss_phase_start_s.has(phase):
		_boss_phase_start_s[phase] = _elapsed_s


func _on_boss_window(_seconds: float) -> void:
	# a window ends the latest phase that has started
	var finished: int = 0
	for k: int in _boss_phase_start_s.keys():
		finished = maxi(finished, k)
	if finished > 0 and not _boss_window_start_s.has(finished):
		_boss_window_start_s[finished] = _elapsed_s


func _on_boss_defeated() -> void:
	_boss_defeated_s = _elapsed_s

## A mode is "low" at <= 25% of its full load (mag + reserve). A mode with an unlimited reserve
## (pistol, `*_reserve_max = -1`) is low when its magazine is at <= 25%, and is never empty.
const LOW_AMMO_FRACTION := 0.25


func _note_low_ammo(mode: StringName, in_mag: int, reserve: int) -> void:
	var key: String = String(mode)
	var mag_size: int = 1
	var reserve_max: int = -1
	if Tune.data != null:
		mag_size = maxi(int(Tune.data.get("%s_mag_size" % key)), 1)
		reserve_max = int(Tune.data.get("%s_reserve_max" % key))
	var unlimited: bool = reserve_max < 0 or reserve < 0
	var have: int = in_mag if unlimited else in_mag + reserve
	var full: int = mag_size if unlimited else mag_size + reserve_max
	if float(have) <= float(full) * LOW_AMMO_FRACTION:
		_ammo_low_modes[key] = true
	if not unlimited and have <= 0:
		_ammo_empty_modes[key] = true
	else:
		_ammo_empty_modes.erase(key)
	if _ammo_empty_modes.size() >= DEFAULT_MODES.size():
		_all_modes_empty = true
