extends Node
## Deterministic clip capture rig for Godot 4 (`node scripts/agent-tools.mjs clip`).
##
## Intended to run under Godot's `--write-movie` + `--fixed-fps` so every rendered
## frame advances simulation time deterministically regardless of GPU frame time:
##
##   godot --path game --rendering-driver vulkan --fixed-fps 30 \
##     --write-movie <abs.avi> --quit-after <frames> \
##     res://tools/clip_rig.tscn -- --spec=res://tools/shots/task-104.json --clip=0
##
## Supports:
## - Static or animated camera: `position` -> `end_position`, `look_at` -> `end_look_at`,
##   `rotation_deg` -> `end_rotation_deg`, `fov`, `ease` ("in_out" | "linear")
## - Orbit camera: `orbit: { target, radius, height, start_deg, end_deg }`
## - Follow target: `spawn_scene` (+ `spawn_position`, `spawn_rotation_deg`) or `focus_path`,
##   chased each frame with `focus_offset` / `focus_look_at_offset`
## - Declarative input driving: `input_hold: { action: seconds }` and
##   `timeline: [ { at, press|release|tap } ]`
## - `use_scene_camera: true` to keep the loaded scene's own active Camera3D
##
## Exits 1 if any instanced scene lost a script (it no longer compiles): Godot instantiates it
## anyway as a bare node with no visual or AI, which records as a valid-looking clip (#897).

const DEFAULT_SPEC_PATH := "res://tools/shots/clip.json"

var _cfg: Dictionary = {}
var _target_root: Node = null
var _focus_node: Node3D = null
var _camera: Camera3D = null
var _use_rig_camera: bool = true

var _capture_fps: int = 30
var _settle_frames: int = 10
var _record_frames: int = 60
var _frame: int = 0
var _started_recording: bool = false

var _held_actions: Dictionary = {} # action_name -> release_time_s
var _timeline: Array = []
var _timeline_idx: int = 0
var _tapped_to_release: Array[StringName] = []


func _ready() -> void:
	var spec_path: String = _read_user_arg("--spec=", DEFAULT_SPEC_PATH)
	var clip_idx: int = int(_read_user_arg("--clip=", "0"))

	if not FileAccess.file_exists(spec_path):
		push_error("[clip_rig] spec file not found: %s" % spec_path)
		get_tree().quit(1)
		return

	var text: String = FileAccess.get_file_as_string(spec_path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("[clip_rig] spec is not valid JSON object: %s" % spec_path)
		get_tree().quit(1)
		return

	var root_spec: Dictionary = parsed as Dictionary
	_cfg = resolve_clip_config(root_spec, clip_idx)
	if _cfg.is_empty():
		push_error("[clip_rig] clip index %d not found in %s" % [clip_idx, spec_path])
		get_tree().quit(1)
		return

	var render_w: int = int(_cfg.get("render_width", _cfg.get("width", 1280)))
	var render_h: int = int(_cfg.get("render_height", _cfg.get("height", 720)))
	if not OS.has_feature("movie") and render_w > 0 and render_h > 0:
		get_window().size = Vector2i(render_w, render_h)

	var out_fps: int = maxi(1, int(_cfg.get("fps", 15)))
	_capture_fps = maxi(out_fps, int(_cfg.get("capture_fps", 30)))
	var duration_s: float = maxf(0.1, float(_cfg.get("duration_s", 2.0)))
	_settle_frames = maxi(0, int(_cfg.get("settle_frames", 10)))
	_record_frames = maxi(1, int(round(duration_s * float(_capture_fps))))

	get_tree().node_added.connect(_check_scripts)
	var scene_path: String = str(_cfg.get("scene", ""))
	if scene_path != "":
		var packed: Resource = load(scene_path)
		if not (packed is PackedScene):
			push_error("[clip_rig] could not load scene: %s" % scene_path)
			get_tree().quit(1)
			return
		_target_root = (packed as PackedScene).instantiate()
		add_child(_target_root)
	else:
		_target_root = self

	_setup_focus()

	var has_cam_cfg: bool = (
		_cfg.has("orbit")
		or _cfg.has("position")
		or _cfg.has("rotation_deg")
		or _cfg.has("focus_offset")
		or _focus_node != null
	)
	_use_rig_camera = not bool(_cfg.get("use_scene_camera", false)) and has_cam_cfg

	if _use_rig_camera:
		_camera = Camera3D.new()
		add_child(_camera)
		_camera.fov = float(_cfg.get("fov", 70.0))
		_camera.current = true
		_update_camera(0.0)

	_prepare_timeline()
	print("[clip_rig] scene=%s settle=%d record=%d capture_fps=%d rig_cam=%s" % [
		scene_path, _settle_frames, _record_frames, _capture_fps, str(_use_rig_camera)])


## Node paths under `instance` that its scene file gives a script but that have none.
static func missing_scripts(instance: Node) -> PackedStringArray:
	var missing := PackedStringArray()
	if instance.scene_file_path == "":
		return missing
	var state: SceneState = (load(instance.scene_file_path) as PackedScene).get_state()
	for i: int in state.get_node_count():
		for p: int in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) != &"script" or state.get_node_property_value(i, p) == null:
				continue
			var node: Node = instance.get_node_or_null(state.get_node_path(i))
			if node != null and node.get_script() == null:
				missing.append(str(state.get_node_path(i)))
	return missing


func _check_scripts(node: Node) -> void:
	for path: String in missing_scripts(node):
		push_error("[clip_rig] %s: node '%s' lost its script; fix the compile error above, the clip would be invalid" % [
			node.scene_file_path, path])
		get_tree().quit(1)


static func resolve_clip_config(root_spec: Dictionary, clip_idx: int) -> Dictionary:
	var clip_entry: Dictionary = {}
	if root_spec.has("clips") and typeof(root_spec["clips"]) == TYPE_ARRAY:
		var arr: Array = root_spec["clips"] as Array
		if clip_idx < 0 or clip_idx >= arr.size() or typeof(arr[clip_idx]) != TYPE_DICTIONARY:
			return {}
		clip_entry = arr[clip_idx] as Dictionary
	elif root_spec.has("clip") and typeof(root_spec["clip"]) == TYPE_DICTIONARY:
		if clip_idx != 0:
			return {}
		clip_entry = root_spec["clip"] as Dictionary
	else:
		if clip_idx != 0:
			return {}
		clip_entry = root_spec

	var merged: Dictionary = {}
	for key: Variant in root_spec.keys():
		if key != "shots" and key != "clips" and key != "clip":
			merged[key] = root_spec[key]
	for key: Variant in clip_entry.keys():
		merged[key] = clip_entry[key]
	return merged


func _process(_delta: float) -> void:
	# Release single-frame taps from the previous frame.
	if not _tapped_to_release.is_empty():
		for action_name: StringName in _tapped_to_release:
			if InputMap.has_action(action_name):
				Input.action_release(action_name)
		_tapped_to_release.clear()

	if _frame < _settle_frames:
		if _use_rig_camera:
			_update_camera(0.0)
		_frame += 1
		return

	var rec_frame: int = _frame - _settle_frames
	if not _started_recording:
		_started_recording = true
		_start_input_holds()

	var elapsed_s: float = float(rec_frame) / float(_capture_fps)
	_step_inputs(elapsed_s)

	var t: float = clampf(float(rec_frame) / float(maxi(1, _record_frames - 1)), 0.0, 1.0)
	if _use_rig_camera:
		_update_camera(t)

	_frame += 1
	if rec_frame >= _record_frames:
		_release_all_inputs()
		print("[clip_rig] DONE frames=%d (settle=%d record=%d)" % [_frame, _settle_frames, _record_frames])
		get_tree().quit(0)


func _read_user_arg(prefix: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.substr(prefix.length())
	return fallback


func _setup_focus() -> void:
	if _cfg.has("spawn_scene"):
		var packed: Resource = load(str(_cfg["spawn_scene"]))
		if packed is PackedScene:
			var inst: Node = (packed as PackedScene).instantiate()
			_target_root.add_child(inst)
			if inst is Node3D:
				var n3d: Node3D = inst as Node3D
				n3d.global_position = _vec3(_cfg.get("spawn_position", [0.0, 1.0, 0.0]))
				n3d.rotation_degrees = _vec3(_cfg.get("spawn_rotation_deg", [0.0, 0.0, 0.0]))
				_focus_node = n3d
	elif _cfg.has("focus_path"):
		var node: Node = _target_root.get_node_or_null(NodePath(str(_cfg["focus_path"])))
		if node is Node3D:
			_focus_node = node as Node3D


func _prepare_timeline() -> void:
	_timeline.clear()
	_timeline_idx = 0
	var raw: Variant = _cfg.get("timeline", [])
	if typeof(raw) != TYPE_ARRAY:
		return
	for item: Variant in (raw as Array):
		if typeof(item) == TYPE_DICTIONARY:
			_timeline.append(item)
	_timeline.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("at", 0.0)) < float(b.get("at", 0.0))
	)


func _start_input_holds() -> void:
	var hold: Variant = _cfg.get("input_hold", {})
	if typeof(hold) != TYPE_DICTIONARY:
		return
	var hold_dict: Dictionary = hold as Dictionary
	for raw_name: Variant in hold_dict.keys():
		var action: StringName = StringName(str(raw_name))
		if InputMap.has_action(action):
			Input.action_press(action, 1.0)
			_held_actions[action] = float(hold_dict[raw_name])


func _step_inputs(elapsed_s: float) -> void:
	var to_release: Array[StringName] = []
	for action: StringName in _held_actions.keys():
		if elapsed_s >= float(_held_actions[action]):
			if InputMap.has_action(action):
				Input.action_release(action)
			to_release.append(action)
	for action: StringName in to_release:
		_held_actions.erase(action)

	while _timeline_idx < _timeline.size():
		var ev: Dictionary = _timeline[_timeline_idx] as Dictionary
		if elapsed_s < float(ev.get("at", 0.0)):
			break
		_timeline_idx += 1
		if ev.has("press"):
			var a: StringName = StringName(str(ev["press"]))
			if InputMap.has_action(a):
				Input.action_press(a, 1.0)
				_held_actions[a] = 1e9
		if ev.has("release"):
			var a: StringName = StringName(str(ev["release"]))
			if InputMap.has_action(a):
				Input.action_release(a)
			_held_actions.erase(a)
		if ev.has("tap"):
			var a: StringName = StringName(str(ev["tap"]))
			if InputMap.has_action(a):
				Input.action_press(a, 1.0)
				_tapped_to_release.append(a)


func _release_all_inputs() -> void:
	for action: StringName in _held_actions.keys():
		if InputMap.has_action(action):
			Input.action_release(action)
	_held_actions.clear()
	for action: StringName in _tapped_to_release:
		if InputMap.has_action(action):
			Input.action_release(action)
	_tapped_to_release.clear()


func _ease_t(t: float) -> float:
	var mode: String = str(_cfg.get("ease", "in_out"))
	if mode == "linear":
		return t
	return t * t * (3.0 - 2.0 * t)


func _update_camera(t: float) -> void:
	if _camera == null:
		return
	var u: float = _ease_t(t)

	if _cfg.has("orbit") and typeof(_cfg["orbit"]) == TYPE_DICTIONARY:
		var orb: Dictionary = _cfg["orbit"] as Dictionary
		var target: Vector3 = _vec3(orb.get("target", [0.0, 1.5, 0.0]))
		var radius: float = float(orb.get("radius", 18.0))
		var height: float = float(orb.get("height", 8.0))
		var start_deg: float = float(orb.get("start_deg", -25.0))
		var end_deg: float = float(orb.get("end_deg", 25.0))
		var angle: float = deg_to_rad(lerpf(start_deg, end_deg, u))
		var pos: Vector3 = Vector3(
			target.x + sin(angle) * radius,
			target.y + height,
			target.z + cos(angle) * radius
		)
		_camera.global_position = pos
		_safe_look_at(_camera, target)
		return

	if _focus_node != null and is_instance_valid(_focus_node):
		var offset: Vector3 = _vec3(_cfg.get("focus_offset", [0.0, 3.0, -6.0]))
		var look_offset: Vector3 = _vec3(_cfg.get("focus_look_at_offset", [0.0, 1.0, 2.0]))
		var yaw: Basis = Basis(Vector3.UP, _focus_node.global_transform.basis.get_euler().y)
		_camera.global_position = _focus_node.global_position + yaw * offset
		_safe_look_at(_camera, _focus_node.global_position + yaw * look_offset)
		return

	var start_pos: Vector3 = _vec3(_cfg.get("position", [0.0, 5.0, 10.0]))
	var end_pos: Vector3 = _vec3(_cfg.get("end_position", _cfg.get("position", [0.0, 5.0, 10.0])))
	_camera.global_position = start_pos.lerp(end_pos, u)

	if _cfg.has("look_at"):
		var start_la: Vector3 = _vec3(_cfg["look_at"])
		var end_la: Vector3 = _vec3(_cfg.get("end_look_at", _cfg["look_at"]))
		_safe_look_at(_camera, start_la.lerp(end_la, u))
	elif _cfg.has("rotation_deg"):
		var start_rot: Vector3 = _vec3(_cfg["rotation_deg"])
		var end_rot: Vector3 = _vec3(_cfg.get("end_rotation_deg", _cfg["rotation_deg"]))
		_camera.rotation_degrees = start_rot.lerp(end_rot, u)


static func _safe_look_at(cam: Camera3D, target: Vector3) -> void:
	if cam.global_position.is_equal_approx(target):
		return
	var dir: Vector3 = (target - cam.global_position).normalized()
	var up: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.999 else Vector3.UP
	cam.look_at(target, up)


static func _vec3(raw: Variant) -> Vector3:
	if typeof(raw) == TYPE_ARRAY:
		var a: Array = raw as Array
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO
