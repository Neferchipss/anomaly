class_name RageDashFx
extends CanvasLayer
## Rage dash look (#1151): an ink speed-line burst at the screen edges, a short FOV kick and a
## dust/ink trail on the ground where the dash began. Listens to `started(direction)` and `ended()`
## of `Player/Abilities/RageDash` only; no Events signal. The Rage overlay mounts it (`rage_overlay.gd`).
## Centre of the screen stays clear (`Tune.data.rage_overlay_safe_radius`, kb/art-bible.md).
## `reduce_flashing` (Options) drops the speed lines and halves the FOV kick.

const SettingsScript := preload("res://ui/options/settings.gd")
const LINE_SHADER := preload("res://shaders/comic/canvas_vfx_rage_dash.gdshader")
const TRAIL_SHADER := preload("res://shaders/vfx/spatial_vfx_rage_dash_trail.gdshader")

const FOV_KICK_DEG := 8.0
const FOV_IN_S := 0.04 ## the kick rises this fast
const TAIL_S := 0.2 ## everything is gone this long after `ended`
const TRAIL_FADE_S := 0.5
const TRAIL_LENGTH_M := 7.0
const TRAIL_WIDTH_M := 1.6
const TRAIL_LIFT_M := 0.03
const FOV_SNAP_DEG := 0.05
const SEARCH_EVERY_S := 0.25
const _EPSILON := 0.0005
const _MAX_STEP_DT_S := 0.1

var _dash: Node = null
var _dashing: bool = false
var _tail_left: float = 0.0
var _line_amount: float = 0.0
var _fov_offset_deg: float = 0.0
var _applied_fov_deg: float = 0.0
var _fov_peak_deg: float = FOV_KICK_DEG
var _tail_fov_from: float = 0.0
var _tail_line_from: float = 0.0
var _sim_time: float = 0.0
var _search_left: float = 0.0
var _screen_dir := Vector2(0.0, 1.0)
var _camera: Camera3D = null
var _trails: Array[Dictionary] = [] ## {node, mat, age, fading, fade_age}

var _late: Node = null
var _rect: ColorRect = null
var _mat: ShaderMaterial = null


func _ready() -> void:
	layer = 0
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_mat = ShaderMaterial.new()
	_mat.shader = LINE_SHADER
	_rect = ColorRect.new()
	_rect.name = "SpeedLines"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	_rect.visible = false
	root.add_child(_rect)
	# FOV is written around `grapple_fx.gd`'s: take our kick off first, put it back last, so its
	# "did somebody else write the FOV?" check never sees us (the two never fight).
	process_priority = -1000
	_late = _LateNode.new()
	_late.set(&"fx", self)
	_late.process_priority = 1000
	add_child(_late)
	bind_dash(_find_dash())
	set_process(true)


func _exit_tree() -> void:
	_unbind()
	begin_frame()
	for trail: Dictionary in _trails:
		var node: Variant = trail["node"]
		if is_instance_valid(node):
			node.queue_free()
	_trails.clear()


## Runs after everything else each frame and puts the FOV kick back.
class _LateNode:
	extends Node

	var fx: RageDashFx = null

	func _process(delta: float) -> void:
		if fx != null:
			fx.finish_frame(delta)


func _process(_delta: float) -> void:
	begin_frame()


## Advances everything by `delta` seconds (the tests drive this directly).
func step(delta: float) -> void:
	begin_frame()
	finish_frame(delta)


## First half of a frame: takes our FOV kick off the camera.
func begin_frame() -> void:
	var cam: Camera3D = _camera
	if is_instance_valid(cam) and not is_zero_approx(_applied_fov_deg):
		cam.fov -= _applied_fov_deg
	_applied_fov_deg = 0.0


## Second half of a frame: advances the effect by `delta` seconds and puts the kick back.
func finish_frame(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, _MAX_STEP_DT_S)
	_sim_time += dt
	if _dash == null or not is_instance_valid(_dash):
		_search_left -= dt
		if _search_left <= 0.0:
			_search_left = SEARCH_EVERY_S
			var found: Node = _find_dash()
			if found != null:
				bind_dash(found)
	if _dashing:
		_line_amount = move_toward(_line_amount, 1.0, dt / FOV_IN_S)
		_fov_offset_deg = move_toward(_fov_offset_deg, _fov_peak_deg, _fov_peak_deg / FOV_IN_S * dt)
	elif _tail_left > 0.0:
		_tail_left = maxf(_tail_left - dt, 0.0)
		var k: float = _tail_left / TAIL_S
		_line_amount = _tail_line_from * k
		_fov_offset_deg = _tail_fov_from * k
	_step_trails(dt)
	_apply_fov()
	_apply_lines()
	if _is_idle() and _dash != null and is_instance_valid(_dash):
		set_process(false)
		_late.set_process(false)


## Looks for the player's `Abilities/RageDash`: the `player` group, else the current scene's Player.
func _find_dash() -> Node:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var player: Node = tree.get_first_node_in_group(&"player")
	if player == null and tree.current_scene != null:
		var found: Array[Node] = tree.current_scene.find_children("*", "Player", true, false)
		if not found.is_empty():
			player = found[0]
	if player == null:
		return null
	return player.get_node_or_null(^"Abilities/RageDash")


func bind_dash(dash: Node) -> void:
	if dash == _dash:
		return
	_unbind()
	if dash == null or not dash.has_signal(&"started"):
		return
	_dash = dash
	dash.connect(&"started", _on_started)
	dash.connect(&"ended", _on_ended)
	dash.tree_exited.connect(_on_dash_gone, CONNECT_ONE_SHOT)


func is_active() -> bool:
	return _dashing or _tail_left > 0.0 or _line_amount > _EPSILON or absf(_fov_offset_deg) > _EPSILON


func is_dashing() -> bool:
	return _dashing


func get_line_amount() -> float:
	return _line_amount


func get_fov_offset_deg() -> float:
	return _fov_offset_deg


func are_lines_visible() -> bool:
	return _rect != null and _rect.visible


func get_trail_count() -> int:
	return _trails.size()


func get_trail_fade(index: int) -> float:
	var mat: ShaderMaterial = _trails[index]["mat"]
	return float(mat.get_shader_parameter(&"fade"))


func get_safe_radius() -> float:
	return float(_mat.get_shader_parameter(&"safe_radius"))


func _unbind() -> void:
	if _dash != null and is_instance_valid(_dash):
		if _dash.is_connected(&"started", _on_started):
			_dash.disconnect(&"started", _on_started)
		if _dash.is_connected(&"ended", _on_ended):
			_dash.disconnect(&"ended", _on_ended)
		if _dash.tree_exited.is_connected(_on_dash_gone):
			_dash.tree_exited.disconnect(_on_dash_gone)
	_dash = null


func _on_dash_gone() -> void:
	_dash = null
	if _dashing:
		_dashing = false
		_begin_tail()
	_wake()


func _wake() -> void:
	set_process(true)
	if _late != null:
		_late.set_process(true)


func _on_started(direction: Vector3) -> void:
	_camera = _resolve_camera()
	_dashing = true
	_tail_left = 0.0
	_fov_peak_deg = FOV_KICK_DEG * (0.5 if _reduce_flashing() else 1.0)
	_screen_dir = _to_screen(direction)
	_line_amount = 0.0
	_spawn_trail(direction)
	_wake()


func _on_ended() -> void:
	if not _dashing:
		return
	_dashing = false
	_begin_tail()
	for trail: Dictionary in _trails:
		trail["fading"] = true
	_wake()


func _begin_tail() -> void:
	_tail_left = TAIL_S
	_tail_fov_from = _fov_offset_deg
	_tail_line_from = _line_amount


func _reduce_flashing() -> bool:
	return SettingsScript.shared().get_value(&"reduce_flashing") == true


func _resolve_camera() -> Camera3D:
	var vp: Viewport = get_viewport()
	return vp.get_camera_3d() if vp != null else null


## World dash direction to the screen: x = toward the right edge, y = toward straight ahead.
func _to_screen(direction: Vector3) -> Vector2:
	var cam: Camera3D = _camera
	if not is_instance_valid(cam):
		return Vector2(0.0, 1.0)
	var flat_fwd := Vector3(-cam.global_basis.z.x, 0.0, -cam.global_basis.z.z).normalized()
	var flat_right := Vector3(cam.global_basis.x.x, 0.0, cam.global_basis.x.z).normalized()
	return Vector2(direction.dot(flat_right), direction.dot(flat_fwd))


func _apply_lines() -> void:
	if _rect == null:
		return
	var amount: float = 0.0 if _reduce_flashing() else _line_amount
	_rect.visible = amount > _EPSILON
	_mat.set_shader_parameter(&"amount", amount)
	_mat.set_shader_parameter(&"sim_time", _sim_time)
	_mat.set_shader_parameter(&"dash_dir", _screen_dir)
	var safe: float = 0.62
	if Tune != null and Tune.data != null:
		safe = maxf(float(Tune.data.rage_overlay_safe_radius), 0.5)
	_mat.set_shader_parameter(&"safe_radius", safe)


## Additive, like `grapple_fx.gd` (`begin_frame` took last frame's kick off already).
func _apply_fov() -> void:
	var cam: Camera3D = _camera if is_instance_valid(_camera) else _resolve_camera()
	_camera = cam
	if cam == null:
		_applied_fov_deg = 0.0
		return
	cam.fov += _fov_offset_deg - _applied_fov_deg
	_applied_fov_deg = _fov_offset_deg
	if not _dashing and _tail_left <= 0.0 and absf(_fov_offset_deg) <= _EPSILON:
		_fov_offset_deg = 0.0
		_restore_fov()


func _restore_fov() -> void:
	var cam: Camera3D = _camera
	if is_instance_valid(cam):
		cam.fov -= _applied_fov_deg
		# float dust: land exactly on the Options base value
		var base: float = Tune.data.player_fov_deg if Tune != null and Tune.data != null else cam.fov
		if absf(cam.fov - base) <= FOV_SNAP_DEG:
			cam.fov = base
	_applied_fov_deg = 0.0


func _is_idle() -> bool:
	return not is_active() and _trails.is_empty()


func _spawn_trail(direction: Vector3) -> void:
	var body: CharacterBody3D = null
	if _dash != null and _dash.get_parent() != null:
		body = _dash.get_parent().get_parent() as CharacterBody3D
	if body == null or not body.is_on_floor():
		return # in the air: nothing to lay on
	var tree: SceneTree = get_tree()
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	var mesh := MeshInstance3D.new()
	mesh.name = "RageDashTrail"
	var quad := PlaneMesh.new()
	quad.size = Vector2(TRAIL_WIDTH_M, TRAIL_LENGTH_M)
	mesh.mesh = quad
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = TRAIL_SHADER
	mat.set_shader_parameter(&"fade", 1.0)
	mesh.material_override = mat
	host.add_child(mesh)
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	var origin: Vector3 = body.global_position + Vector3(0.0, TRAIL_LIFT_M, 0.0)
	# the plane's local Z runs along the dash; UV.y = 0 at the start of the dash
	var look := Basis.looking_at(-flat, Vector3.UP)
	mesh.global_transform = Transform3D(look, origin + flat * TRAIL_LENGTH_M * 0.5)
	_trails.append({"node": mesh, "mat": mat, "age": 0.0, "fading": false, "fade_age": 0.0})


func _step_trails(dt: float) -> void:
	var i: int = _trails.size() - 1
	while i >= 0:
		var trail: Dictionary = _trails[i]
		trail["age"] = float(trail["age"]) + dt
		if bool(trail["fading"]):
			trail["fade_age"] = float(trail["fade_age"]) + dt
		var fade: float = 1.0 - float(trail["fade_age"]) / TRAIL_FADE_S
		var mat: ShaderMaterial = trail["mat"]
		mat.set_shader_parameter(&"fade", clampf(fade, 0.0, 1.0))
		if fade <= 0.0 or float(trail["age"]) > TRAIL_FADE_S + 1.0:
			var node: Variant = trail["node"]
			if is_instance_valid(node):
				node.queue_free()
			_trails.remove_at(i)
		i -= 1
