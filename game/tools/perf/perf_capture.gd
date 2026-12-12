extends Node
## Arena performance capture (Task #481). Run RENDERED (not --headless):
##   godot --path game --rendering-driver vulkan res://tools/perf/perf_capture.tscn -- [--arenas=a.tscn,b.tscn] [--duration=60]
## Loads each arena, lets the bot (#176) fight it for up to `duration` s or until cleared,
## samples frame time / draw calls / node count every rendered frame, then writes
## res://tools/perf/report.md and report.json (worst arena first).

const BOT_RUNNER_SCENE := preload("res://tools/bot/bot_runner.tscn")
const PerfReportScript := preload("res://tools/perf/perf_report.gd")
const OUT_DIR := "res://tools/perf"
const BOSS_SCENE := "res://levels/level5/l5_boss_heart.tscn"
const ARENA_PATTERN := "^l\\d+_a\\d+_.*\\.tscn$"

var _arenas: Array[String] = []
var _duration_s: float = 60.0
var _quit: bool = true
var _out_dir: String = OUT_DIR
var _rows: Array = []
var _events: Array = [] # {"t": seconds since the scene loaded, "name": String}
var _t0_us: int = 0
var _modes_seen: Dictionary = {}


func _ready() -> void:
	_parse_args()
	if _arenas.is_empty():
		_arenas = discover_arenas()
	if DisplayServer.get_name() == "headless":
		push_error("[perf] running headless: frame times are meaningless. Run without --headless.")
		if _quit:
			get_tree().quit(1)
		return
	_run_all()


static func discover_arenas() -> Array[String]:
	var found: Array[String] = []
	var rx := RegEx.create_from_string(ARENA_PATTERN)
	var levels: DirAccess = DirAccess.open("res://levels")
	if levels == null:
		return found
	var dirs: PackedStringArray = levels.get_directories()
	dirs.sort()
	for d: String in dirs:
		if not d.begins_with("level"):
			continue
		var dir: DirAccess = DirAccess.open("res://levels/%s" % d)
		if dir == null:
			continue
		var files: PackedStringArray = dir.get_files()
		files.sort()
		for f: String in files:
			if rx.search(f) != null and not f.contains("proof"): # proof scenes are not arenas
				found.append("res://levels/%s/%s" % [d, f])
	if ResourceLoader.exists(BOSS_SCENE):
		found.append(BOSS_SCENE)
	return found


func _parse_args() -> void:
	for raw: String in OS.get_cmdline_user_args():
		if raw.begins_with("--arenas="):
			for p: String in raw.substr(9).split(",", false):
				var path: String = p.strip_edges()
				if not path.begins_with("res://"):
					path = "res://" + path
				_arenas.append(path)
		elif raw.begins_with("--duration="):
			_duration_s = maxf(1.0, float(raw.substr(11)))
		elif raw.begins_with("--out-dir="):
			_out_dir = raw.substr(10)
		elif raw == "--auto-quit=false":
			_quit = false


func _run_all() -> void:
	for scene_path: String in _arenas:
		print("[perf] %s ..." % scene_path)
		var row: Dictionary = await _measure(scene_path)
		print("[perf]   avg=%.1fms low1=%.1fms worst=%.1fms draws=%.0f nodes=%d cleared=%s" % [
			row["avg_ms"], row["low1_ms"], row["worst_ms"], row["draw_calls_avg"], row["nodes_max"], str(row["cleared"])])
		_rows.append(row)
	_write_reports()
	if _quit:
		get_tree().quit(0)


func _measure(scene_path: String) -> Dictionary:
	_events.clear()
	_modes_seen.clear()
	_t0_us = Time.get_ticks_usec()
	_note_event("level start")
	_connect_events()
	var runner: Node3D = BOT_RUNNER_SCENE.instantiate() as Node3D
	runner.call("configure", {
		"scene_path": scene_path,
		"max_duration_s": _duration_s,
		"rng_seed": 48100,
		"run_id": "perf_" + scene_path.get_file().get_basename(),
		"auto_start": false,
		"quit_on_finish": false,
	})
	add_child(runner)
	runner.call("start_run")

	var frame_ms := PackedFloat64Array()
	var frame_at_s := PackedFloat64Array()
	var draws: float = 0.0
	var draws_max: int = 0
	var nodes_max: int = 0
	var process_ms: float = 0.0
	var last_us: int = Time.get_ticks_usec()
	var skip: int = 20 # let first-frame shader/load hitches pass
	while not bool(runner.call("is_finished")):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = (now - last_us) / 1000.0
		last_us = now
		if not bool(runner.call("is_running")):
			continue
		if skip > 0:
			skip -= 1
			continue
		frame_ms.append(ms)
		frame_at_s.append((now - _t0_us) / 1000000.0)
		var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		draws += dc
		draws_max = maxi(draws_max, dc)
		nodes_max = maxi(nodes_max, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		process_ms += float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0

	_disconnect_events()
	var cleared: bool = bool((runner.call("get_last_telemetry") as Dictionary).get("arena_cleared", false))
	remove_child(runner)
	runner.free()
	await get_tree().process_frame

	var stats: Dictionary = PerfReportScript.frame_stats(frame_ms, frame_at_s)
	var n: int = maxi(1, frame_ms.size())
	var row: Dictionary = stats.duplicate()
	row["hitches"] = PerfReportScript.find_hitches(frame_ms, frame_at_s, _events)
	if frame_ms.is_empty():
		row["note"] = "NO FRAMES: the bot run never started"
	row["arena"] = scene_path.get_file().get_basename()
	row["scene"] = scene_path
	row["cleared"] = cleared
	row["draw_calls_avg"] = draws / n
	row["draw_calls_max"] = draws_max
	row["nodes_max"] = nodes_max
	row["process_ms_avg"] = process_ms / n
	return row


func _note_event(event_name: String) -> void:
	_events.append({"t": (Time.get_ticks_usec() - _t0_us) / 1000000.0, "name": event_name})


func _connect_events() -> void:
	Events.arena_started.connect(_on_arena_started)
	Events.wave_started.connect(_on_wave_started)
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.explosion.connect(_on_explosion)
	Events.boss_started.connect(_on_boss_started)
	Events.boss_phase_changed.connect(_on_boss_phase)


func _disconnect_events() -> void:
	Events.arena_started.disconnect(_on_arena_started)
	Events.wave_started.disconnect(_on_wave_started)
	Events.weapon_fired.disconnect(_on_weapon_fired)
	Events.explosion.disconnect(_on_explosion)
	Events.boss_started.disconnect(_on_boss_started)
	Events.boss_phase_changed.disconnect(_on_boss_phase)


func _on_arena_started(_id: StringName) -> void:
	_note_event("arena start")


func _on_wave_started(_id: StringName, wave: int) -> void:
	_note_event("wave %d spawn" % wave)


func _on_weapon_fired(mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	if not _modes_seen.has(mode):
		_modes_seen[mode] = true
		_note_event("first %s shot" % String(mode))


func _on_explosion(_origin: Vector3, _radius: float, _force: float, _source: Node) -> void:
	_note_event("explosion")


func _on_boss_started(_weakpoints: Array[int]) -> void:
	_note_event("boss start")


func _on_boss_phase(phase: int) -> void:
	_note_event("boss phase %d" % phase)


func _write_reports() -> void:
	var meta: Dictionary = {
		"gpu": RenderingServer.get_video_adapter_name(),
		"renderer": "%s (%s)" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()],
		"godot": Engine.get_version_info().get("string", ""),
		"window": "%dx%d" % [get_window().size.x, get_window().size.y],
		"date": Time.get_date_string_from_system(),
		"max_duration_s": _duration_s,
	}
	_write(_out_dir.path_join("report.md"), PerfReportScript.to_markdown(_rows, meta))
	_write(_out_dir.path_join("report.json"), PerfReportScript.to_json(_rows, meta))


func _write(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("[perf] cannot write %s" % path)
		return
	f.store_string(text)
	f.close()
	print("[perf] wrote %s" % ProjectSettings.globalize_path(path))
