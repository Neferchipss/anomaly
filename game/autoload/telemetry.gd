extends Node
## Dev/playtest telemetry (`Telemetry`): one JSON line per gameplay event in
## `user://telemetry/<session>.jsonl`, read only from `Events` signals (design/BALANCE.md step 1).
## On in debug builds or with `--telemetry`; off in release exports and in headless runs unless
## `--telemetry` is given. Lines are buffered and flushed every FLUSH_SECONDS and on quit.

const FLUSH_SECONDS := 2.0
const RAGE_MERGE_SECONDS := 1.0
const AMMO_MODES: Array[StringName] = [&"pistol", &"rifle", &"volley"]

var enabled: bool = false
var path: String = ""
var current_arena: String = ""

var _buffer: PackedStringArray = PackedStringArray()
var _start_msec: int = 0
var _flush_left: float = FLUSH_SECONDS
var _rage_last: float = 0.0
var _rage_pending: float = 0.0
var _rage_first_msec: int = -1
var _ammo: Dictionary = {}
var _satchels: int = -1
var _empty_logged: Dictionary = {}
var _connected: bool = false


## The one on/off decision. Pure, so the release case is testable.
static func should_enable(debug_build: bool, headless: bool, flag: bool) -> bool:
	if flag:
		return true
	if headless:
		return false
	return debug_build


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var flag: bool = "--telemetry" in OS.get_cmdline_args() or "--telemetry" in OS.get_cmdline_user_args()
	var headless: bool = DisplayServer.get_name() == "headless"
	if should_enable(OS.is_debug_build(), headless, flag):
		start(_default_path())


func _default_path() -> String:
	var d := Time.get_datetime_dict_from_system()
	var session := "%04d%02d%02d-%02d%02d%02d" % [d.year, d.month, d.day, d.hour, d.minute, d.second]
	return "user://telemetry/%s.jsonl" % session


## Turns logging on, writing to `to_path`. Tests call this with a temp file.
func start(to_path: String) -> void:
	stop()
	path = to_path
	enabled = true
	_start_msec = Time.get_ticks_msec()
	_buffer = PackedStringArray()
	_flush_left = FLUSH_SECONDS
	_rage_last = 0.0
	_rage_pending = 0.0
	_rage_first_msec = -1
	_ammo = {}
	_satchels = -1
	_empty_logged = {}
	current_arena = ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		enabled = false
		return
	f.close()
	_connect_events()


## Flushes and turns logging off.
func stop() -> void:
	if enabled:
		_flush_rage()
		flush()
	enabled = false
	_disconnect_events()


func flush() -> void:
	if _buffer.is_empty() or path == "":
		return
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if f == null:
		return
	f.seek_end()
	for line: String in _buffer:
		f.store_line(line)
	f.close()
	_buffer = PackedStringArray()


func _process(delta: float) -> void:
	if not enabled:
		return
	if _rage_first_msec >= 0 and Time.get_ticks_msec() - _rage_first_msec >= int(RAGE_MERGE_SECONDS * 1000.0):
		_flush_rage()
	_flush_left -= delta
	if _flush_left <= 0.0:
		_flush_left = FLUSH_SECONDS
		flush()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if enabled:
			_flush_rage()
			flush()


func _exit_tree() -> void:
	if enabled:
		_flush_rage()
		flush()


## Real seconds since session start (OS clock, so hit-stop / time_scale never bend it).
func _now() -> float:
	return snappedf((Time.get_ticks_msec() - _start_msec) / 1000.0, 0.001)


func _level_id() -> String:
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	if scene != null:
		var id: Variant = scene.get(&"level_id")
		if id != null:
			return String(id)
	return ""


func log_event(ev: String, fields: Dictionary = {}) -> void:
	if not enabled:
		return
	var line: Dictionary = {"t": _now(), "ev": ev, "level": _level_id(), "arena": current_arena}
	for k: Variant in fields:
		line[k] = fields[k]
	_buffer.append(JSON.stringify(line))


func _connect_events() -> void:
	if _connected:
		return
	_connected = true
	Events.hit_landed.connect(_on_hit)
	Events.enemy_killed.connect(_on_kill)
	Events.player_damaged.connect(_on_damaged)
	Events.rage_changed.connect(_on_rage_changed)
	Events.rage_activated.connect(_on_rage_activated)
	Events.ammo_changed.connect(_on_ammo)
	Events.satchels_changed.connect(_on_satchels)
	Events.player_died.connect(_on_died)
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.wave_started.connect(_on_wave_started)
	Events.level_completed.connect(_on_level_completed)
	Events.weapon_mode_changed.connect(_on_mode_changed)


func _disconnect_events() -> void:
	if not _connected:
		return
	_connected = false
	Events.hit_landed.disconnect(_on_hit)
	Events.enemy_killed.disconnect(_on_kill)
	Events.player_damaged.disconnect(_on_damaged)
	Events.rage_changed.disconnect(_on_rage_changed)
	Events.rage_activated.disconnect(_on_rage_activated)
	Events.ammo_changed.disconnect(_on_ammo)
	Events.satchels_changed.disconnect(_on_satchels)
	Events.player_died.disconnect(_on_died)
	Events.arena_started.disconnect(_on_arena_started)
	Events.arena_cleared.disconnect(_on_arena_cleared)
	Events.wave_started.disconnect(_on_wave_started)
	Events.level_completed.disconnect(_on_level_completed)
	Events.weapon_mode_changed.disconnect(_on_mode_changed)


var _mode: String = ""


func _on_mode_changed(mode: StringName) -> void:
	_mode = String(mode)


func _on_hit(_target: Node, _point: Vector3, _normal: Vector3, damage: float, is_weakpoint: bool, is_rage_shot: bool) -> void:
	log_event("hit", {"damage": snappedf(damage, 0.01), "weakpoint": is_weakpoint, "mode": _mode, "rage_shot": is_rage_shot})


func _on_kill(enemy: Node, by_weakpoint: bool) -> void:
	var cls := ""
	if is_instance_valid(enemy):
		var script: Script = enemy.get_script()
		cls = String(script.get_global_name()) if script != null else ""
		if cls == "":
			cls = String(enemy.name)
	log_event("kill", {"enemy": cls, "by_weakpoint": by_weakpoint})


func _on_damaged(amount: float, health_left: float, source: Node) -> void:
	var src := ""
	if is_instance_valid(source):
		src = String(source.name)
	log_event("damage_taken", {"amount": snappedf(amount, 0.01), "health_left": snappedf(health_left, 0.01), "source": src})


func _on_rage_changed(value: float) -> void:
	var delta := value - _rage_last
	_rage_last = value
	if delta <= 0.0:
		return
	if _rage_first_msec < 0:
		_rage_first_msec = Time.get_ticks_msec()
	_rage_pending += delta


func _flush_rage() -> void:
	if _rage_pending > 0.0:
		log_event("rage_gain", {"amount": snappedf(_rage_pending, 0.01), "rage": snappedf(_rage_last, 0.01)})
	_rage_pending = 0.0
	_rage_first_msec = -1


func _on_rage_activated() -> void:
	_flush_rage()
	log_event("rage_activated", {"rage": snappedf(_rage_last, 0.01)})


func _on_ammo(mode: StringName, in_mag: int, reserve: int) -> void:
	_ammo[mode] = {"mag": in_mag, "reserve": reserve}
	if in_mag == 0 and reserve == 0:
		if not _empty_logged.get(mode, false):
			_empty_logged[mode] = true
			_log_ammo("empty:%s" % mode)
	else:
		_empty_logged[mode] = false


func _log_ammo(reason: String) -> void:
	log_event("ammo", {"reason": reason, "modes": _ammo.duplicate(true)})


func _on_satchels(count: int) -> void:
	if _satchels >= 0 and count < _satchels:
		log_event("satchel_used", {"left": count})
	_satchels = count


func _on_died() -> void:
	_flush_rage()
	log_event("death")


func _on_arena_started(arena_id: StringName) -> void:
	current_arena = String(arena_id)
	log_event("arena_start", {"id": current_arena})
	_log_ammo("arena_started")


func _on_arena_cleared(arena_id: StringName) -> void:
	log_event("arena_clear", {"id": String(arena_id)})
	_log_ammo("arena_cleared")
	current_arena = ""


func _on_wave_started(arena_id: StringName, wave: int) -> void:
	log_event("wave_start", {"id": String(arena_id), "wave": wave})


func _on_level_completed(level_id: StringName, time_sec: float) -> void:
	_flush_rage()
	log_event("level_complete", {"id": String(level_id), "time_sec": snappedf(time_sec, 0.01)})
