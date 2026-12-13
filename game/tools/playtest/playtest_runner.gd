extends Node
## Scripted playtest runner (Task #705). Plays the REAL game through the real InputMap and records what happened.
## Run RENDERED (not --headless; frames need a GPU):
##   godot --path game res://tools/playtest/playtest_runner.tscn -- --scenario res://tools/playtest/scenarios/<name>.json --out <abs dir>
##
## Scenario: {"start": "main_menu" | "<scene path>", "steps": [...], "diff_threshold": 0.015, "max_total_s": 300}
## Step kinds (all keys optional unless noted):
##   wait {s}                      sit still for s seconds
##   wait_event {name, timeout_s}  wait for the Events signal `name` (default timeout 10 s)
##   press {action, hold_s, repeat, interval_s, strength, nowait}
##                                 real InputMap action via Input.parse_input_event(InputEventAction).
##                                 `move` is an alias for move_forward (add `dir`: forward|back|left|right).
##                                 nowait=true schedules the release and returns at once (move while looking).
##   look {yaw_deg, pitch_deg, over_s}   RELATIVE turn as fake mouse motion; +yaw = right, +pitch = up
##   look_at {group | node_path, pick, nth, dist_min, dist_max, y_offset, child, over_s, track_s}
##                                 turn (mouse motion, closed loop) toward a node in a group.
##                                 child: aim at that node under the picked one instead (a path such as
##                                 "%TankHitbox", or a node name found anywhere below it, such as "LiftCore").
##                                 pick: nearest (default) | farthest | nearest_unused | nth (with nth).
##                                 dist_min/dist_max filter by distance from the camera.
##   teleport {pos | to_group+offset | to_group+local_offset}   setup only, logged. Moves the player body.
##                                 local_offset is in the group node's own axes (+z = behind it).
##   set_prop {node_path | group, prop, value, optional}   setup only, logged (e.g. fill the Rage meter: no debug hook exists).
##                                 optional=true skips quietly when the node isn't there.
##   call_method {node_path | group, all, method, args, optional}   setup only, logged: calls a method on the node
##                                 (all=true: on every node of the group). For a kill: apply_damage(9999) on enemies.
##   ui_press {button_path | button_text | row_label, optional}   real mouse click at the centre of the Control (`%UniqueName` or a path);
##                                 button_text: the first visible Button with exactly that text (code-built menus like Options have no names);
##                                 row_label: the Button next to the visible Label with that text (an Options toggle row);
##                                 optional=true skips quietly when it isn't on screen (e.g. the death screen's restart)
##   pad_button {button, hold_s, repeat, interval_s, nowait}
##                                 InputEventJoypadButton on device 0 (a b x y lb rb back start ls rs dpad_up/down/left/right).
##   pad_axis {axis, value, hold_s, nowait}   InputEventJoypadMotion (left_x left_y right_x right_y lt rt); value -1..1,
##                                 left_y/right_y: up = -1 (the pad's own convention).
##   pad_stick {stick: left|right, x, y, hold_s, nowait}   both axes of a stick at once.
##   pad_look_at {group | node_path, pick, nth, dist_min, dist_max, y_offset, over_s, track_s}
##                                 like look_at, but turns with the RIGHT STICK (closed loop on the camera error).
##   expect_scene {contains}       fails (and the run exits 1) unless the current scene's file path contains the text.
##   expect_event {name, why}      reports "ok" if Events.<name> fired at any time so far, else "timeout: <why>" (no failure).
##   mark {label}                  extra frame capture frames/mark_NN_<label>.png
##   loop {for_s, steps, until_event}   repeat the sub-steps for for_s seconds (or until Events.<until_event> has fired)
##   log_group {group}             observation only: write the group's node paths and positions to events.jsonl
## Outputs in --out: frames/NNNN.png (10 fps), events.jsonl, timings.json, errors.log, summary.md.

const FRAME_PERIOD_MS := 100
const SMALL_SIZE := Vector2i(80, 45)
const TRACK_WINDOW_MS := 2000
const DEFAULT_DIFF_THRESHOLD := 0.015
const MAIN_MENU_SCENE := "res://ui/menu/main_menu.tscn"
const DEFAULT_MAX_TOTAL_S := 300.0
## Hold alias for the generic `move` action.
const MOVE_ALIASES: Dictionary = {
	"forward": &"move_forward", "back": &"move_back", "left": &"move_left", "right": &"move_right",
}
## Pad names used by pad_button / pad_axis / pad_stick. The scenario test checks each one against the InputMap.
const PAD_BUTTONS: Dictionary = {
	"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y,
	"back": JOY_BUTTON_BACK, "start": JOY_BUTTON_START, "ls": JOY_BUTTON_LEFT_STICK, "rs": JOY_BUTTON_RIGHT_STICK,
	"lb": JOY_BUTTON_LEFT_SHOULDER, "rb": JOY_BUTTON_RIGHT_SHOULDER,
	"dpad_up": JOY_BUTTON_DPAD_UP, "dpad_down": JOY_BUTTON_DPAD_DOWN,
	"dpad_left": JOY_BUTTON_DPAD_LEFT, "dpad_right": JOY_BUTTON_DPAD_RIGHT,
}
const PAD_AXES: Dictionary = {
	"left_x": JOY_AXIS_LEFT_X, "left_y": JOY_AXIS_LEFT_Y, "right_x": JOY_AXIS_RIGHT_X, "right_y": JOY_AXIS_RIGHT_Y,
	"lt": JOY_AXIS_TRIGGER_LEFT, "rt": JOY_AXIS_TRIGGER_RIGHT,
}
const PAD_DEVICE := 0
const SKIP_SIGNALS: Array[String] = [
	"script_changed", "property_list_changed",
]


## Collects push_error / script errors from any thread.
class ErrorCatcher extends Logger:
	var mutex := Mutex.new()
	var lines: PackedStringArray = PackedStringArray()
	var pending: PackedStringArray = PackedStringArray()
	var started_ms: int = 0

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		var kind: String = ["ERROR", "WARNING", "SCRIPT", "SHADER"][clampi(error_type, 0, 3)]
		var text: String = "%s %s:%d @ %s: %s %s" % [kind, file, line, function, code, rationale]
		var stamped: String = "[%d ms] %s" % [Time.get_ticks_msec() - started_ms, text.strip_edges()]
		mutex.lock()
		lines.append(stamped)
		pending.append(stamped)
		mutex.unlock()


var scenario_path: String = ""
var out_dir: String = ""
var scenario: Dictionary = {}
var diff_threshold: float = DEFAULT_DIFF_THRESHOLD

var _t0_ms: int = 0
var _catcher: ErrorCatcher = ErrorCatcher.new()
var _events_file: FileAccess
var _errors_file: FileAccess
var _event_count: int = 0
var _frame_count: int = 0
var _next_frame_ms: int = 0
var _last_small: Image = null
var _save_tasks: Array[int] = []
var _held: Dictionary = {} # StringName action -> true
var _pad_buttons_held: Dictionary = {} # JoyButton -> true
var _pad_axes_held: Dictionary = {} # JoyAxis -> true
var _failed_steps: int = 0
var _seen_events: Dictionary = {} # signal name -> true
var _inputs: Array[Dictionary] = []
var _open_inputs: Array[Dictionary] = []
var _feedback_times: Array[int] = []
var _step_log: Array[Dictionary] = []
var _marks: Array[Dictionary] = []
var _used_targets: Dictionary = {} # instance id -> true (look_at nearest_unused)
var _play_start_ms: int = -1
var _play_end_ms: int = 0
var _finished: bool = false
var _warmup_done: bool = false
var _waiting_event: String = ""
var _waiting_event_hit: bool = false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("[playtest] running headless: there are no frames. Run rendered.")
		get_tree().quit(1)
		return
	# Keep sampling frames and running steps while the game is paused (pause menu, Options).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	if scenario_path == "" or out_dir == "":
		push_error("[playtest] usage: -- --scenario <res://...json> --out <abs dir>")
		get_tree().quit(2)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(scenario_path))
	if typeof(parsed) != TYPE_DICTIONARY or not (parsed as Dictionary).has("steps"):
		push_error("[playtest] bad scenario: %s" % scenario_path)
		get_tree().quit(2)
		return
	scenario = parsed
	diff_threshold = float(scenario.get("diff_threshold", DEFAULT_DIFF_THRESHOLD))
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("frames"))
	_events_file = FileAccess.open(out_dir.path_join("events.jsonl"), FileAccess.WRITE)
	_errors_file = FileAccess.open(out_dir.path_join("errors.log"), FileAccess.WRITE)
	_apply_window()
	_t0_ms = Time.get_ticks_msec()
	_catcher.started_ms = _t0_ms
	OS.add_logger(_catcher)
	_connect_events()
	_run.call_deferred()


func _parse_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		var a: String = args[i]
		if a == "--scenario" and i + 1 < args.size():
			scenario_path = args[i + 1]
			i += 1
		elif a.begins_with("--scenario="):
			scenario_path = a.substr(11)
		elif a == "--out" and i + 1 < args.size():
			out_dir = args[i + 1]
			i += 1
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
		i += 1


func _apply_window() -> void:
	Engine.max_fps = 60
	var win: Window = get_window()
	win.mode = Window.MODE_WINDOWED
	win.size = Vector2i(1280, 720)
	win.move_to_center()


func _now_ms() -> int:
	return Time.get_ticks_msec() - _t0_ms


# ---------------------------------------------------------------- Events capture

## Connects to every signal declared on the Events autoload, whatever its arguments.
func _connect_events() -> void:
	var own: Array[String] = []
	var script: Script = Events.get_script() as Script
	if script != null:
		for sig: Dictionary in script.get_script_signal_list():
			own.append(str(sig["name"]))
	for sig: Dictionary in Events.get_signal_list():
		var sig_name: String = sig["name"]
		if sig_name in SKIP_SIGNALS or (not own.is_empty() and not own.has(sig_name)):
			continue
		var argc: int = (sig["args"] as Array).size()
		Events.connect(sig_name, _make_event_callable(sig_name, argc))


func _make_event_callable(sig_name: String, argc: int) -> Callable:
	match argc:
		0: return func() -> void: _on_event(sig_name, [])
		1: return func(a: Variant) -> void: _on_event(sig_name, [a])
		2: return func(a: Variant, b: Variant) -> void: _on_event(sig_name, [a, b])
		3: return func(a: Variant, b: Variant, c: Variant) -> void: _on_event(sig_name, [a, b, c])
		4: return func(a: Variant, b: Variant, c: Variant, d: Variant) -> void: _on_event(sig_name, [a, b, c, d])
		5: return func(a: Variant, b: Variant, c: Variant, d: Variant, e: Variant) -> void: \
				_on_event(sig_name, [a, b, c, d, e])
		6: return func(a: Variant, b: Variant, c: Variant, d: Variant, e: Variant, f: Variant) -> void: \
				_on_event(sig_name, [a, b, c, d, e, f])
		7: return func(a: Variant, b: Variant, c: Variant, d: Variant, e: Variant, f: Variant, g: Variant) -> void: \
				_on_event(sig_name, [a, b, c, d, e, f, g])
		_: return func(a: Variant, b: Variant, c: Variant, d: Variant, e: Variant, f: Variant, g: Variant, h: Variant) -> void: \
				_on_event(sig_name, [a, b, c, d, e, f, g, h])


func _on_event(sig_name: String, args: Array) -> void:
	if _finished:
		return
	var t: int = _now_ms()
	_seen_events[sig_name] = true
	var ser: Array = []
	for a: Variant in args:
		ser.append(_ser(a))
	_write_event({"t_ms": t, "kind": "event", "name": sig_name, "args": ser})
	_feedback_times.append(t)
	for inp: Dictionary in _open_inputs:
		if inp["first_event"] == null and t >= int(inp["t_ms"]):
			inp["first_event"] = sig_name
			inp["first_event_ms"] = t - int(inp["t_ms"])
		var seen: Array = inp["events"]
		if seen.size() < 6 and t >= int(inp["t_ms"]) and t - int(inp["t_ms"]) < TRACK_WINDOW_MS:
			seen.append("%s@%d" % [sig_name, t - int(inp["t_ms"])])
	if _waiting_event != "" and sig_name == _waiting_event:
		_waiting_event_hit = true


func _ser(v: Variant) -> Variant:
	if v is Node:
		var n: Node = v
		return "node:%s" % (str(n.get_path()) if n.is_inside_tree() else str(n.name))
	if v is Vector3:
		var vv: Vector3 = v
		return [snappedf(vv.x, 0.01), snappedf(vv.y, 0.01), snappedf(vv.z, 0.01)]
	if v is Vector2:
		var v2: Vector2 = v
		return [snappedf(v2.x, 0.01), snappedf(v2.y, 0.01)]
	if v is float:
		return snappedf(v as float, 0.0001)
	if v == null or v is int or v is bool:
		return v
	return str(v)


func _write_event(d: Dictionary) -> void:
	d["frame"] = Engine.get_process_frames()
	_events_file.store_line(JSON.stringify(d))
	_event_count += 1


# ---------------------------------------------------------------- Frame sampling

func _process(_delta: float) -> void:
	if _finished:
		return
	_catcher.mutex.lock()
	var errs: PackedStringArray = _catcher.pending.duplicate()
	_catcher.pending.clear()
	_catcher.mutex.unlock()
	for line: String in errs:
		_errors_file.store_line(line)
	if _warmup_done:
		_sample_frame()


func _sample_frame() -> void:
	var t: int = _now_ms()
	var due: bool = t >= _next_frame_ms
	var tracking: bool = not _open_inputs.is_empty()
	if not due and not tracking:
		return
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	var small: Image = img.duplicate() as Image
	small.resize(SMALL_SIZE.x, SMALL_SIZE.y, Image.INTERPOLATE_BILINEAR)
	small.convert(Image.FORMAT_L8)
	if tracking:
		var still_open: Array[Dictionary] = []
		for inp: Dictionary in _open_inputs:
			if inp["first_visible"] == null:
				var d: float = _diff(small, inp["ref"] as Image)
				inp["max_diff"] = maxf(float(inp["max_diff"]), d)
				if d >= diff_threshold and t > int(inp["t_ms"]):
					inp["first_visible"] = t - int(inp["t_ms"])
			if t - int(inp["t_ms"]) < TRACK_WINDOW_MS and (inp["first_visible"] == null or inp["first_event"] == null):
				still_open.append(inp)
			else:
				inp.erase("ref")
		_open_inputs = still_open
	_last_small = small
	if due:
		_next_frame_ms = t + FRAME_PERIOD_MS
		_save_png(img, out_dir.path_join("frames/%04d.png" % _frame_count))
		_frame_count += 1


func _save_png(img: Image, path: String) -> void:
	_save_tasks.append(WorkerThreadPool.add_task(func() -> void: img.save_png(path)))


func _diff(a: Image, b: Image) -> float:
	var da: PackedByteArray = a.get_data()
	var db: PackedByteArray = b.get_data()
	var n: int = mini(da.size(), db.size())
	if n == 0:
		return 0.0
	var total: int = 0
	for i: int in n:
		total += absi(da[i] - db[i])
	return float(total) / float(n) / 255.0


func _record_input(step_index: int, kind: String, detail: String) -> void:
	var t: int = _now_ms()
	var entry: Dictionary = {
		"id": _inputs.size(), "step": step_index, "kind": kind, "input": detail,
		"t_ms": t, "first_event": null, "first_event_ms": null, "first_visible": null,
		"max_diff": 0.0, "ref": _last_small, "events": [],
	}
	_inputs.append(entry)
	if _last_small != null:
		_open_inputs.append(entry)
	_write_event({"t_ms": t, "kind": "input", "type": kind, "input": detail, "step": step_index})


func _log_note(kind: String, data: Dictionary) -> void:
	var d: Dictionary = data.duplicate()
	d["t_ms"] = _now_ms()
	d["kind"] = kind
	_write_event(d)


# ---------------------------------------------------------------- Running

func _run() -> void:
	var start: String = str(scenario.get("start", "main_menu"))
	var start_path: String = MAIN_MENU_SCENE if start == "main_menu" else start
	var packed: PackedScene = load(start_path) as PackedScene
	if packed == null:
		push_error("[playtest] cannot load start scene %s" % start_path)
		_finish(1)
		return
	var inst: Node = packed.instantiate()
	# The runner keeps living under root; the game scene becomes the tree's current scene so
	# change_scene_to_file (menu Play) swaps it without killing the runner.
	get_tree().root.add_child(inst)
	get_tree().current_scene = inst
	_log_note("note", {"text": "start scene %s" % start_path})
	await _frames(20)
	_warmup_done = true
	_play_start_ms = _now_ms()
	var max_total_ms: int = int(float(scenario.get("max_total_s", DEFAULT_MAX_TOTAL_S)) * 1000.0)
	var steps: Array = scenario["steps"]
	for i: int in steps.size():
		var step: Dictionary = steps[i]
		if _now_ms() > max_total_ms:
			_log_note("note", {"text": "max_total_s reached, stopping"})
			break
		var s0: int = _now_ms()
		var result: String = await _do_step(i, step)
		_step_log.append({"i": i, "kind": step.get("kind", "?"), "detail": _step_detail(step),
			"t_start_ms": s0, "t_end_ms": _now_ms(), "result": result})
		if result.begins_with("fail") or result.begins_with("error"):
			_failed_steps += 1
	_play_end_ms = _now_ms()
	await _timeout(TRACK_WINDOW_MS / 1000.0)
	_finish(1 if _failed_steps > 0 else 0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _timeout(s: float) -> void:
	if s <= 0.0:
		await get_tree().process_frame
		return
	await get_tree().create_timer(s, true, false, false).timeout


func _step_detail(step: Dictionary) -> String:
	var parts: Array[String] = []
	for k: Variant in step.keys():
		if k != "kind":
			parts.append("%s=%s" % [k, str(step[k])])
	return " ".join(parts)


func _do_step(i: int, step: Dictionary) -> String:
	var kind: String = str(step.get("kind", ""))
	match kind:
		"wait":
			await _timeout(float(step.get("s", 1.0)))
			return "ok"
		"wait_event":
			return await _step_wait_event(step)
		"press":
			return await _step_press(i, step)
		"look":
			return await _step_look(i, step)
		"look_at":
			return await _step_look_at(i, step)
		"teleport":
			return _step_teleport(step)
		"set_prop":
			return _step_set_prop(step)
		"call_method":
			return _step_call_method(step)
		"ui_press":
			return await _step_ui_press(i, step)
		"pad_button":
			return await _step_pad_button(i, step)
		"pad_axis":
			return await _step_pad_axis(i, step)
		"pad_stick":
			return await _step_pad_stick(i, step)
		"pad_look_at":
			return await _step_look_at(i, step, true)
		"expect_scene":
			return _step_expect_scene(step)
		"expect_event":
			return _step_expect_event(step)
		"mark":
			return await _step_mark(step)
		"log_group":
			return _step_log_group(step)
		"loop":
			return await _step_loop(i, step)
		_:
			push_error("[playtest] unknown step kind '%s' (step %d)" % [kind, i])
			return "error: unknown kind"


## Runs `steps` over and over for `for_s` seconds (e.g. aim at the nearest enemy and fire, for a minute).
func _step_loop(i: int, step: Dictionary) -> String:
	var end_ms: int = _now_ms() + int(float(step.get("for_s", 10.0)) * 1000.0)
	var rounds: int = 0
	var until: String = str(step.get("until_event", ""))
	while _now_ms() < end_ms and (until == "" or not _seen_events.has(until)):
		for sub: Variant in (step.get("steps", []) as Array):
			if _now_ms() >= end_ms or (until != "" and _seen_events.has(until)):
				break
			await _do_step(i, sub as Dictionary)
		rounds += 1
		await get_tree().process_frame
	return "ok %d rounds" % rounds


func _step_wait_event(step: Dictionary) -> String:
	_waiting_event = str(step.get("name", ""))
	_waiting_event_hit = false
	var timeout: float = float(step.get("timeout_s", 10.0))
	var waited: float = 0.0
	while not _waiting_event_hit and waited < timeout:
		await get_tree().process_frame
		waited += get_process_delta_time()
	_waiting_event = ""
	if _waiting_event_hit:
		return "ok"
	var why: String = "timeout: Events.%s did not fire within %.0f s" % [str(step.get("name", "")), timeout]
	if step.has("why"):
		why += " (%s)" % str(step["why"])
	_log_note("note", {"text": why})
	return why


# ---------------------------------------------------------------- press

func _resolve_action(step: Dictionary) -> StringName:
	var action: String = str(step.get("action", ""))
	if action == "move":
		return MOVE_ALIASES.get(str(step.get("dir", "forward")), &"move_forward")
	return StringName(action)


func _send_action(action: StringName, pressed: bool, strength: float = 1.0) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = strength if pressed else 0.0
	Input.parse_input_event(ev)
	if pressed:
		_held[action] = true
	else:
		_held.erase(action)


func _step_press(i: int, step: Dictionary) -> String:
	var action: StringName = _resolve_action(step)
	if not InputMap.has_action(action):
		push_error("[playtest] press: unknown action '%s' (step %d)" % [action, i])
		return "error: unknown action"
	var hold: float = float(step.get("hold_s", 0.1))
	var repeat: int = maxi(1, int(step.get("repeat", 1)))
	var interval: float = float(step.get("interval_s", 0.15))
	var strength: float = float(step.get("strength", 1.0))
	if bool(step.get("nowait", false)):
		_record_input(i, "action", "%s down" % action)
		_send_action(action, true, strength)
		_release_later(action, hold)
		return "ok (nowait)"
	for r: int in repeat:
		_record_input(i, "action", "%s down" % action)
		_send_action(action, true, strength)
		await _timeout(hold)
		_send_action(action, false)
		_write_event({"t_ms": _now_ms(), "kind": "input", "type": "action", "input": "%s up" % action, "step": i})
		if r < repeat - 1:
			await _timeout(interval)
	return "ok"


func _release_later(action: StringName, after_s: float) -> void:
	await _timeout(after_s)
	if _held.has(action):
		_send_action(action, false)
		_write_event({"t_ms": _now_ms(), "kind": "input", "type": "action", "input": "%s up" % action, "step": -1})


# ---------------------------------------------------------------- look

func _sens() -> float:
	return maxf(float(Tune.data.player_mouse_sensitivity_deg), 0.001)


func _send_mouse_motion(right_deg: float, up_deg: float) -> void:
	var rel := Vector2(right_deg / _sens(), -up_deg / _sens())
	var ev := InputEventMouseMotion.new()
	ev.position = Vector2(get_window().size) * 0.5
	ev.global_position = ev.position
	ev.relative = rel
	ev.screen_relative = rel
	Input.parse_input_event(ev)


func _step_look(i: int, step: Dictionary) -> String:
	var yaw: float = float(step.get("yaw_deg", 0.0))
	var pitch: float = float(step.get("pitch_deg", 0.0))
	var over: float = maxf(float(step.get("over_s", 0.3)), 0.0)
	_record_input(i, "look", "yaw=%.1f pitch=%.1f over=%.2f" % [yaw, pitch, over])
	if over <= 0.0:
		_send_mouse_motion(yaw, pitch)
		await get_tree().process_frame
		return "ok"
	var elapsed: float = 0.0
	while elapsed < over:
		await get_tree().process_frame
		var dt: float = minf(get_process_delta_time(), over - elapsed)
		var f: float = dt / over
		_send_mouse_motion(yaw * f, pitch * f)
		elapsed += dt
	return "ok"


func _camera() -> Camera3D:
	return get_viewport().get_camera_3d()


func _player() -> CharacterBody3D:
	for n: Node in get_tree().get_nodes_in_group(&"player"):
		if n is CharacterBody3D:
			return n as CharacterBody3D
	# the Player scene has no group: it is the CharacterBody3D called Player in the level
	if get_tree().current_scene != null:
		return get_tree().current_scene.find_child("Player", true, false) as CharacterBody3D
	return null


func _find_node(path: String) -> Node:
	var n: Node = get_tree().root.get_node_or_null(NodePath(path))
	if n == null and get_tree().current_scene != null:
		n = get_tree().current_scene.get_node_or_null(NodePath(path))
	return n


func _gather_targets(step: Dictionary) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if step.has("node_path"):
		var n: Node = _find_node(str(step["node_path"]))
		if n is Node3D:
			found.append(n as Node3D)
		return found
	for n: Node in get_tree().get_nodes_in_group(StringName(str(step.get("group", "")))):
		if n is Node3D and (n as Node3D).is_inside_tree():
			found.append(n as Node3D)
	return found


func _pick_target(step: Dictionary, cam: Camera3D) -> Node3D:
	var cands: Array[Node3D] = _gather_targets(step)
	var dmin: float = float(step.get("dist_min", 0.0))
	var dmax: float = float(step.get("dist_max", 1.0e9))
	var pick: String = str(step.get("pick", "nearest"))
	var filtered: Array[Node3D] = []
	for n: Node3D in cands:
		var d: float = cam.global_position.distance_to(n.global_position)
		if d < dmin or d > dmax:
			continue
		if pick == "nearest_unused" and _used_targets.has(n.get_instance_id()):
			continue
		filtered.append(n)
	filtered.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return cam.global_position.distance_to(a.global_position) < cam.global_position.distance_to(b.global_position))
	if filtered.is_empty():
		return null
	match pick:
		"farthest":
			return filtered[filtered.size() - 1]
		"nth":
			return filtered[clampi(int(step.get("nth", 0)), 0, filtered.size() - 1)]
		_:
			return filtered[0]


## Returns the turn needed, in degrees: x = to the right, y = up.
func _aim_error(cam: Camera3D, target_pos: Vector3) -> Vector2:
	var f: Vector3 = -cam.global_transform.basis.z
	var d: Vector3 = (target_pos - cam.global_position).normalized()
	var yaw_f: float = atan2(-f.x, -f.z)
	var yaw_d: float = atan2(-d.x, -d.z)
	var left: float = wrapf(yaw_d - yaw_f, -PI, PI)
	var up: float = asin(clampf(d.y, -1.0, 1.0)) - asin(clampf(f.y, -1.0, 1.0))
	return Vector2(-rad_to_deg(left), rad_to_deg(up))


func _step_look_at(i: int, step: Dictionary, with_stick: bool = false) -> String:
	var cam: Camera3D = _camera()
	if cam == null:
		push_error("[playtest] look_at: no active camera (step %d)" % i)
		return "error: no camera"
	var target: Node3D = _pick_target(step, cam)
	if target != null and step.has("child"):
		var child_name: String = str(step["child"])
		var child: Node = target.get_node_or_null(NodePath(child_name))
		if child == null:
			child = target.find_child(child_name, true, false)
		target = child as Node3D
	if target == null:
		_log_note("note", {"text": "look_at: no target for %s" % _step_detail(step), "step": i})
		return "no target"
	var group: String = str(step.get("group", ""))
	var default_y: float = 1.0 if group in ["enemy", "enemies"] else 0.0
	var y_off: float = float(step.get("y_offset", default_y))
	_used_targets[target.get_instance_id()] = true
	var dist: float = cam.global_position.distance_to(target.global_position)
	_record_input(i, "pad_look_at" if with_stick else "look_at", "%s dist=%.1f" % [target.name, dist])
	_log_note("note", {"text": "look_at target", "target": str(target.get_path()), "dist_m": snappedf(dist, 0.01), "step": i})
	var over: float = maxf(float(step.get("over_s", 0.4)), 0.02)
	var track: float = maxf(float(step.get("track_s", 0.0)), 0.0)
	var elapsed: float = 0.0
	while elapsed < over + track:
		await get_tree().process_frame
		if not is_instance_valid(target) or not target.is_inside_tree():
			return "target gone"
		cam = _camera()
		var dt: float = get_process_delta_time()
		var err: Vector2 = _aim_error(cam, target.global_position + Vector3(0.0, y_off, 0.0))
		var f: float = 1.0 if elapsed >= over else clampf(dt / maxf(over - elapsed, dt), 0.0, 1.0)
		if with_stick:
			_aim_with_stick(err)
		else:
			_send_mouse_motion(err.x * f, err.y * f)
		elapsed += dt
	if with_stick:
		_pad_motion(JOY_AXIS_RIGHT_X, 0.0)
		_pad_motion(JOY_AXIS_RIGHT_Y, 0.0)
	await get_tree().process_frame
	if not is_instance_valid(target):
		return "target gone"
	cam = _camera()
	var res: Vector2 = _aim_error(cam, target.global_position + Vector3(0.0, y_off, 0.0))
	_log_note("note", {"text": "look_at residual deg", "yaw": snappedf(res.x, 0.01), "pitch": snappedf(res.y, 0.01), "step": i})
	return "ok target=%s residual=%.2f deg" % [target.name, res.length()]


# ---------------------------------------------------------------- pad

func _pad_motion(axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = PAD_DEVICE
	ev.axis = axis
	ev.axis_value = clampf(value, -1.0, 1.0)
	Input.parse_input_event(ev)
	if absf(ev.axis_value) > 0.0:
		_pad_axes_held[axis] = true
	else:
		_pad_axes_held.erase(axis)


func _pad_press(button: JoyButton, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = PAD_DEVICE
	ev.button_index = button
	ev.pressed = pressed
	ev.pressure = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)
	if pressed:
		_pad_buttons_held[button] = true
	else:
		_pad_buttons_held.erase(button)


## Right-stick closed loop: deflection proportional to the angle error (full tilt from 10 degrees out).
func _aim_with_stick(err: Vector2) -> void:
	var x: float = clampf(err.x / 10.0, -1.0, 1.0)
	var y: float = clampf(-err.y / 10.0, -1.0, 1.0) # stick up is -1
	# stay clear of the inner dead zone so a small error still turns the camera
	if absf(x) > 0.01:
		x = signf(x) * maxf(absf(x), 0.35)
	if absf(y) > 0.01:
		y = signf(y) * maxf(absf(y), 0.35)
	_pad_motion(JOY_AXIS_RIGHT_X, x)
	_pad_motion(JOY_AXIS_RIGHT_Y, y)


func _step_pad_button(i: int, step: Dictionary) -> String:
	var name: String = str(step.get("button", ""))
	if not PAD_BUTTONS.has(name):
		push_error("[playtest] pad_button: unknown button '%s' (step %d)" % [name, i])
		return "error: unknown pad button"
	var button: JoyButton = PAD_BUTTONS[name]
	var hold: float = float(step.get("hold_s", 0.1))
	var repeat: int = maxi(1, int(step.get("repeat", 1)))
	var interval: float = float(step.get("interval_s", 0.15))
	if bool(step.get("nowait", false)):
		_record_input(i, "pad_button", "%s down" % name)
		_pad_press(button, true)
		_pad_release_later(button, [], hold)
		return "ok (nowait)"
	for r: int in repeat:
		_record_input(i, "pad_button", "%s down" % name)
		_pad_press(button, true)
		await _timeout(hold)
		_pad_press(button, false)
		if r < repeat - 1:
			await _timeout(interval)
	return "ok"


func _step_pad_axis(i: int, step: Dictionary) -> String:
	var name: String = str(step.get("axis", ""))
	if not PAD_AXES.has(name):
		push_error("[playtest] pad_axis: unknown axis '%s' (step %d)" % [name, i])
		return "error: unknown pad axis"
	var value: float = float(step.get("value", 1.0))
	return await _hold_axes(i, [PAD_AXES[name]], [value], step, "%s=%.2f" % [name, value])


func _step_pad_stick(i: int, step: Dictionary) -> String:
	var stick: String = str(step.get("stick", "left"))
	if stick != "left" and stick != "right":
		push_error("[playtest] pad_stick: stick must be left or right (step %d)" % i)
		return "error: unknown stick"
	var ax: JoyAxis = JOY_AXIS_LEFT_X if stick == "left" else JOY_AXIS_RIGHT_X
	var ay: JoyAxis = JOY_AXIS_LEFT_Y if stick == "left" else JOY_AXIS_RIGHT_Y
	var x: float = float(step.get("x", 0.0))
	var y: float = float(step.get("y", 0.0))
	return await _hold_axes(i, [ax, ay], [x, y], step, "%s x=%.2f y=%.2f" % [stick, x, y])


func _hold_axes(i: int, axes: Array, values: Array, step: Dictionary, label: String) -> String:
	var hold: float = float(step.get("hold_s", 0.1))
	_record_input(i, "pad_axis", "%s down" % label)
	for k: int in axes.size():
		_pad_motion(axes[k] as JoyAxis, float(values[k]))
	if bool(step.get("nowait", false)):
		_pad_release_later(-1, axes, hold)
		return "ok (nowait)"
	await _timeout(hold)
	for a: Variant in axes:
		_pad_motion(a as JoyAxis, 0.0)
	return "ok"


func _pad_release_later(button: int, axes: Array, after_s: float) -> void:
	await _timeout(after_s)
	if button >= 0 and _pad_buttons_held.has(button):
		_pad_press(button as JoyButton, false)
	for a: Variant in axes:
		if _pad_axes_held.has(a):
			_pad_motion(a as JoyAxis, 0.0)


func _step_expect_event(step: Dictionary) -> String:
	var ev_name: String = str(step.get("name", ""))
	if _seen_events.has(ev_name):
		return "ok Events.%s fired" % ev_name
	var why: String = "timeout: Events.%s never fired (%s)" % [ev_name, str(step.get("why", "no reason given"))]
	_log_note("note", {"text": why})
	return why


func _step_expect_scene(step: Dictionary) -> String:
	var want: String = str(step.get("contains", ""))
	var cs: Node = get_tree().current_scene
	var have: String = cs.scene_file_path if cs != null else "<none>"
	if want != "" and have.contains(want):
		return "ok scene %s" % have
	_log_note("note", {"text": "expect_scene failed: wanted '%s', current scene is '%s'" % [want, have]})
	return "fail: current scene is '%s', wanted '%s'" % [have, want]


# ---------------------------------------------------------------- setup steps

func _step_teleport(step: Dictionary) -> String:
	var p: CharacterBody3D = _player()
	if p == null:
		push_error("[playtest] teleport: no player found")
		return "error: no player"
	var dest: Vector3 = p.global_position
	if step.has("pos"):
		var a: Array = step["pos"]
		dest = Vector3(float(a[0]), float(a[1]), float(a[2]))
	elif step.has("to_group"):
		var nodes: Array[Node] = get_tree().get_nodes_in_group(StringName(str(step["to_group"])))
		if nodes.is_empty() or not (nodes[0] is Node3D):
			return "error: empty group"
		var anchor: Node3D = nodes[0] as Node3D
		var off: Array = step.get("offset", [0, 0, 0])
		dest = anchor.global_position + Vector3(float(off[0]), float(off[1]), float(off[2]))
		if step.has("local_offset"):
			var lo: Array = step["local_offset"]
			dest += anchor.global_transform.basis.orthonormalized() * Vector3(float(lo[0]), float(lo[1]), float(lo[2]))
	p.global_position = dest
	p.velocity = Vector3.ZERO
	_log_note("setup", {"text": "teleport (setup only)", "pos": _ser(dest)})
	return "ok (setup)"


func _step_set_prop(step: Dictionary) -> String:
	var node: Node = null
	if step.has("node_path"):
		node = _find_node(str(step["node_path"]))
	elif step.has("group"):
		var nodes: Array[Node] = get_tree().get_nodes_in_group(StringName(str(step["group"])))
		if not nodes.is_empty():
			node = nodes[0]
	if node == null:
		if bool(step.get("optional", false)):
			return "skipped (node not found)"
		push_error("[playtest] set_prop: node not found %s" % _step_detail(step))
		return "error: node not found"
	var prop: String = str(step.get("prop", ""))
	node.set(prop, step.get("value"))
	_log_note("setup", {"text": "set_prop (setup only)", "node": str(node.get_path()), "prop": prop, "value": _ser(step.get("value"))})
	return "ok (setup)"


func _step_call_method(step: Dictionary) -> String:
	var nodes: Array[Node] = []
	if step.has("node_path"):
		var n: Node = _find_node(str(step["node_path"]))
		if n != null:
			nodes.append(n)
	elif step.has("group"):
		for g: Node in get_tree().get_nodes_in_group(StringName(str(step["group"]))):
			nodes.append(g)
			if not bool(step.get("all", false)):
				break
	var method: StringName = StringName(str(step.get("method", "")))
	var args: Array = step.get("args", []) as Array
	var called: int = 0
	for n: Node in nodes:
		if n.has_method(method):
			n.callv(method, args)
			called += 1
			_log_note("setup", {"text": "call_method (setup only)", "node": str(n.get_path()), "method": str(method)})
	if called == 0:
		if bool(step.get("optional", false)):
			return "skipped (nothing to call)"
		push_error("[playtest] call_method: no node with %s %s" % [str(method), _step_detail(step)])
		return "error: nothing to call"
	return "ok (setup) %d nodes" % called


## Observation only: writes path, position and distance to the camera of every node in a group to events.jsonl.
## Handy while authoring a scenario (where are the grapple points from here?).
func _step_log_group(step: Dictionary) -> String:
	var cam: Camera3D = _camera()
	var count: int = 0
	for n: Node in get_tree().get_nodes_in_group(StringName(str(step.get("group", "")))):
		if n is Node3D:
			var pos: Vector3 = (n as Node3D).global_position
			_log_note("group", {"group": step.get("group", ""), "node": str(n.get_path()), "pos": _ser(pos),
				"dist_m": snappedf(cam.global_position.distance_to(pos), 0.01) if cam != null else -1.0})
			count += 1
	return "ok %d nodes" % count


# ---------------------------------------------------------------- ui + marks

## `button_text`: first visible Button with that text. `row_label`: the Button after the visible Label with that
## text, in the same parent (an Options row). Searches the whole tree.
func _find_ui_by_text(step: Dictionary) -> Control:
	var want_button: String = str(step.get("button_text", ""))
	var want_label: String = str(step.get("row_label", ""))
	var stack: Array[Node] = [get_tree().root]
	var found: Control = null
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		if not (n is Control) or not (n as Control).is_visible_in_tree():
			continue
		if want_button != "" and n is Button and (n as Button).text == want_button:
			if found == null or n.get_path().get_name_count() < found.get_path().get_name_count():
				found = n as Control
		elif want_label != "" and n is Label and (n as Label).text == want_label:
			var parent: Node = n.get_parent()
			for sib: Node in parent.get_children():
				if sib is Button and sib.get_index() > n.get_index() and (sib as Control).is_visible_in_tree():
					return sib as Control
	return found


func _step_ui_press(i: int, step: Dictionary) -> String:
	var path: String = str(step.get("button_path", ""))
	var ctrl: Control = null
	if path == "":
		path = str(step.get("button_text", step.get("row_label", "")))
		ctrl = _find_ui_by_text(step)
	elif path.begins_with("%") and get_tree().current_scene != null:
		# unique names also inside instanced sub-scenes (HUD, death screen)
		ctrl = get_tree().current_scene.find_child(path.substr(1), true, false) as Control
	else:
		ctrl = _find_node(path) as Control
	var optional: bool = bool(step.get("optional", false))
	if ctrl == null or (optional and not ctrl.is_visible_in_tree()):
		if optional:
			return "skipped (not shown)"
		push_error("[playtest] ui_press: no Control at '%s' (step %d)" % [path, i])
		return "error: no control"
	# through the canvas transform, so a scaled or animated card is still hit in its middle
	var pos: Vector2 = ctrl.get_global_transform_with_canvas() * (ctrl.size * 0.5)
	_record_input(i, "ui_click", path)
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	Input.parse_input_event(mv)
	await get_tree().process_frame
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(down)
	await get_tree().create_timer(0.06).timeout
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	Input.parse_input_event(up)
	await get_tree().process_frame
	# make sure the click can't stay latched as a held `fire` once the level takes the mouse
	var up2 := InputEventMouseButton.new()
	up2.button_index = MOUSE_BUTTON_LEFT
	up2.pressed = false
	up2.position = pos
	up2.global_position = pos
	Input.parse_input_event(up2)
	Input.flush_buffered_events()
	return "ok clicked %s" % path


func _step_mark(step: Dictionary) -> String:
	var label: String = str(step.get("label", "mark")).validate_filename()
	await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	var file: String = "frames/mark_%02d_%s.png" % [_marks.size(), label]
	_save_png(img, out_dir.path_join(file))
	_marks.append({"label": str(step.get("label", "mark")), "t_ms": _now_ms(), "file": file})
	_log_note("mark", {"label": str(step.get("label", "mark")), "file": file})
	return "ok " + file


# ---------------------------------------------------------------- Finish + reports

func _finish(code: int) -> void:
	_finished = true
	for action: StringName in _held.keys():
		_send_action(action, false)
	for b: Variant in _pad_buttons_held.keys():
		_pad_press(b as JoyButton, false)
	for a: Variant in _pad_axes_held.keys():
		_pad_motion(a as JoyAxis, 0.0)
	for id: int in _save_tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_catcher.mutex.lock()
	for line: String in _catcher.pending:
		_errors_file.store_line(line)
	var err_count: int = _catcher.lines.size()
	_catcher.mutex.unlock()
	var timings: Dictionary = _build_timings()
	var f := FileAccess.open(out_dir.path_join("timings.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(timings, "  "))
	f.close()
	var s := FileAccess.open(out_dir.path_join("summary.md"), FileAccess.WRITE)
	s.store_string(_build_summary(timings, err_count))
	s.close()
	_events_file.close()
	_errors_file.close()
	OS.remove_logger(_catcher)
	print("[playtest] done: %d steps, %d frames, %d events, %d errors -> %s" % [
		_step_log.size(), _frame_count, _event_count, err_count, out_dir])
	get_tree().quit(code)


func _build_timings() -> Dictionary:
	var rows: Array = []
	for inp: Dictionary in _inputs:
		rows.append({
			"id": inp["id"], "step": inp["step"], "kind": inp["kind"], "input": inp["input"], "t_ms": inp["t_ms"],
			"ms_to_first_event": inp["first_event_ms"], "first_event": inp["first_event"],
			"events_in_window": inp["events"],
			"ms_to_first_visible_change": inp["first_visible"], "max_frame_diff": snappedf(float(inp["max_diff"]), 0.0001),
		})
	return {
		"diff_threshold": diff_threshold, "track_window_ms": TRACK_WINDOW_MS,
		"inputs": rows, "longest_no_feedback_gap": _longest_gap(),
		"note": "null = nothing within the window. Visible change = mean luminance diff vs the frame at input time >= threshold (ambient motion counts).",
	}


func _longest_gap() -> Dictionary:
	var times: Array[int] = [maxi(_play_start_ms, 0)]
	for t: int in _feedback_times:
		if t >= _play_start_ms and t <= _play_end_ms:
			times.append(t)
	times.append(_play_end_ms)
	times.sort()
	var best: int = 0
	var best_from: int = 0
	for k: int in range(1, times.size()):
		var g: int = times[k] - times[k - 1]
		if g > best:
			best = g
			best_from = times[k - 1]
	return {"ms": best, "from_ms": best_from, "to_ms": best_from + best}


func _build_summary(timings: Dictionary, err_count: int) -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("# Playtest summary: %s" % scenario_path.get_file().get_basename())
	lines.append("")
	lines.append("- scenario: `%s`, start: `%s`" % [scenario_path, str(scenario.get("start", "main_menu"))])
	lines.append("- play time: %.1f s, steps: %d, marks: %d, events: %d, inputs: %d" % [
		(_play_end_ms - maxi(_play_start_ms, 0)) / 1000.0, _step_log.size(), _marks.size(), _event_count, _inputs.size()])
	lines.append("- errors: **%d** (see `errors.log`)" % err_count)
	var gap: Dictionary = timings["longest_no_feedback_gap"]
	lines.append("- longest stretch with no feedback event: %d ms (t=%d..%d ms)" % [gap["ms"], gap["from_ms"], gap["to_ms"]])
	lines.append("")
	lines.append("## Steps")
	lines.append("| # | kind | detail | t start..end ms | result |")
	lines.append("|---|---|---|---|---|")
	for s: Dictionary in _step_log:
		lines.append("| %d | %s | %s | %d..%d | %s |" % [s["i"], s["kind"], str(s["detail"]).replace("|", "/"), s["t_start_ms"], s["t_end_ms"], s["result"]])
	lines.append("")
	lines.append("## Input reaction timings")
	lines.append("| input | t ms | to first event | to first visible change | first events (name@ms) |")
	lines.append("|---|---|---|---|---|")
	for r: Dictionary in timings["inputs"]:
		var ev: String = "-" if r["ms_to_first_event"] == null else "%d ms (%s)" % [r["ms_to_first_event"], r["first_event"]]
		var vis: String = "-" if r["ms_to_first_visible_change"] == null else "%d ms" % r["ms_to_first_visible_change"]
		lines.append("| %s | %d | %s | %s | %s |" % [str(r["input"]).replace("|", "/"), r["t_ms"], ev, vis,
			", ".join(PackedStringArray(r["events_in_window"]))])
	lines.append("")
	lines.append("## Marks")
	if _marks.is_empty():
		lines.append("none")
	for m: Dictionary in _marks:
		lines.append("- %s @ %d ms: `%s`" % [m["label"], m["t_ms"], m["file"]])
	lines.append("")
	lines.append("## Frames")
	if _frame_count == 0:
		lines.append("none captured")
	else:
		lines.append("%d frames at 10 fps: `frames/0000.png` .. `frames/%04d.png`" % [_frame_count, _frame_count - 1])
	return "\n".join(lines) + "\n"
