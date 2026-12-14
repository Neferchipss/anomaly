extends Node
## First-time hitch probe (#2080). Run RENDERED, one arena per process so the caches start cold:
##   godot --path game --rendering-driver vulkan res://tools/perf/hitch_probe.tscn -- --arena=levels/level2/l2_a1_crusher_pit.tscn [--duration=40] [--out=C:/x.json]
## For a cold `user://` shader cache, point APPDATA at an empty folder for the run.
## Loads the arena, runs the level warm-up as `SceneLoader` does, lets the bot fight, and logs every
## frame over 33 ms with what appeared for the first time in it.

const BOT_RUNNER_SCENE := preload("res://tools/bot/bot_runner.tscn")
const PerfReportScript := preload("res://tools/perf/perf_report.gd")
const PIPELINE_MONITORS: Array[int] = [
	Performance.PIPELINE_COMPILATIONS_CANVAS,
	Performance.PIPELINE_COMPILATIONS_MESH,
	Performance.PIPELINE_COMPILATIONS_SURFACE,
	Performance.PIPELINE_COMPILATIONS_DRAW,
	Performance.PIPELINE_COMPILATIONS_SPECIALIZATION,
]

var _arena: String = ""
var _duration_s: float = 40.0
var _out: String = ""
var _seen: Dictionary = {}
var _new: Array[String] = []
var _mark_us: int = 0
## Time of this frame by phase: physics, process (scripts), render (CPU side) and the rest.
var _split: Dictionary = {}
## The bot runner is driven from here so its own cost shows as `bot` (a part of `physics`).
var _runner: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for raw: String in OS.get_cmdline_user_args():
		if raw.begins_with("--arena="):
			_arena = "res://" + raw.substr(8).trim_prefix("res://")
		elif raw.begins_with("--duration="):
			_duration_s = maxf(1.0, float(raw.substr(11)))
		elif raw.begins_with("--out="):
			_out = raw.substr(6)
	if DisplayServer.get_name() == "headless" or _arena.is_empty():
		push_error("[hitch] needs a window and --arena=")
		get_tree().quit(1)
		return
	_run.call_deferred()


func _run() -> void:
	var tree: SceneTree = get_tree()
	var runner: Node3D = BOT_RUNNER_SCENE.instantiate() as Node3D
	runner.process_mode = Node.PROCESS_MODE_PAUSABLE
	runner.call("configure", {"scene_path": _arena, "max_duration_s": _duration_s,
			"rng_seed": 48100, "run_id": "hitch", "auto_start": false, "quit_on_finish": false})
	add_child(runner)
	tree.paused = true
	runner.call("start_run")
	var cover: Node = (load(ShaderWarmup.SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(cover)
	cover.call(&"set_active", true)
	await tree.process_frame
	var warm_from: int = Time.get_ticks_usec()
	await cover.call(&"warm_up", runner)
	var warmup_ms: float = (Time.get_ticks_usec() - warm_from) / 1000.0
	cover.queue_free()
	await tree.process_frame

	_mark(tree.root)
	_new.clear()
	tree.node_added.connect(_on_node_added)
	for info: Dictionary in Events.get_script().get_script_signal_list():
		Events.connect(info["name"], _on_event.bind(String(info["name"])).unbind((info["args"] as Array).size()))

	var frames := PackedFloat64Array()
	var slow: Array = []
	var compiled: int = _pipelines()
	var kinds: Array[int] = _pipeline_kinds()
	var started: int = Time.get_ticks_usec()
	var last: int = started
	_runner = runner
	runner.set_physics_process(false)
	tree.paused = false
	tree.physics_frame.connect(_phase.bind("idle"))
	tree.process_frame.connect(_phase.bind("physics"))
	RenderingServer.frame_pre_draw.connect(_phase.bind("process"))
	RenderingServer.frame_post_draw.connect(_phase.bind("render"))
	while not bool(runner.call("is_finished")) and Time.get_ticks_usec() - started < int((_duration_s + 20.0) * 1e6):
		await tree.process_frame
		tree.paused = false # a focus loss opens the pause card; the probe plays on
		var now: int = Time.get_ticks_usec()
		var ms: float = (now - last) / 1000.0
		last = now
		# The bot's own work (its navmesh bake, aiming rays) is not in the game a player runs.
		ms = maxf(0.0, ms - float(_split.get("bot", 0)))
		var total: int = _pipelines()
		frames.append(ms)
		if ms > PerfReportScript.SLOW_FRAME_MS:
			var after: Array[int] = _pipeline_kinds()
			var by_kind: Array = [] # canvas, mesh, surface, draw, specialization
			for i: int in after.size():
				by_kind.append(after[i] - kinds[i])
			slow.append({"at_s": snappedf((now - started) / 1e6, 0.01), "ms": snappedf(ms, 0.1),
					"pipelines": total - compiled, "kinds": by_kind,"split": _split.duplicate(), "first": _new.duplicate()})
		compiled = total
		kinds = _pipeline_kinds()
		_new.clear()
		_split.clear()

	# The frame `process_frame` reports ran the work of the step before it, so `first` can sit one
	# frame early: the list above is cleared after each frame, not before.
	var over50: int = 0
	var worst: float = 0.0
	for ms: float in frames:
		over50 += 1 if ms > 50.0 else 0
		worst = maxf(worst, ms)
	var row: Dictionary = {"arena": _arena.get_file().get_basename(), "frames": frames.size(),
			"worst_ms": snappedf(worst, 0.1), "over_33": slow.size(), "over_50": over50,
			"warmup_ms": roundf(warmup_ms), "slow": slow}
	print("[hitch] %s worst=%.1f over33=%d over50=%d frames=%d warmup=%.0fms" % [
			row["arena"], worst, slow.size(), over50, frames.size(), warmup_ms])
	for s: Dictionary in slow:
		print("[hitch]   t=%.2f %.1fms pipelines=%d%s %s first=%s" % [s["at_s"], s["ms"], s["pipelines"], s["kinds"], s["split"], s["first"]])
	if not _out.is_empty():
		var file: FileAccess = FileAccess.open(_out, FileAccess.WRITE)
		file.store_string(JSON.stringify(row, "  "))
		file.close()
	tree.quit(0)


func _physics_process(delta: float) -> void:
	if _runner == null or get_tree().paused:
		return
	var from: int = Time.get_ticks_usec()
	_runner.call(&"_physics_process", delta)
	_split["bot"] = roundi(float(_split.get("bot", 0)) + (Time.get_ticks_usec() - from) / 1000.0)
	_split["ticks"] = int(_split.get("ticks", 0)) + 1


func _phase(phase: String) -> void:
	var now: int = Time.get_ticks_usec()
	_split[phase] = roundi(float(_split.get(phase, 0)) + (now - _mark_us) / 1000.0)
	_mark_us = now


func _pipeline_kinds() -> Array[int]:
	var kinds: Array[int] = []
	for monitor: int in PIPELINE_MONITORS:
		kinds.append(int(Performance.get_monitor(monitor)))
	return kinds


func _pipelines() -> int:
	var total: int = 0
	for monitor: int in PIPELINE_MONITORS:
		total += int(Performance.get_monitor(monitor))
	return total


func _key(node: Node) -> String:
	if not node.scene_file_path.is_empty():
		return node.scene_file_path
	var script: Script = node.get_script() as Script
	return "" if script == null else script.resource_path


func _mark(node: Node) -> void:
	var key: String = _key(node)
	if not key.is_empty():
		_seen[key] = true
	for child: Node in node.get_children(true):
		_mark(child)


func _on_node_added(node: Node) -> void:
	var key: String = _key(node)
	if not key.is_empty() and not _seen.has(key):
		_seen[key] = true
		_new.append(key.trim_prefix("res://"))


func _on_event(event_name: String) -> void:
	if not _seen.has(event_name):
		_seen[event_name] = true
		_new.append("event " + event_name)
