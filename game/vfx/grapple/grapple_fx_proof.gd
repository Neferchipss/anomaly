class_name GrappleFxProof
extends Node3D
## Standalone stub proof scene for `res://vfx/grapple/grapple_fx.tscn` (#243).
## Emits ONLY contract signals (`Events.grapple_target_changed`, `Events.grapple_started`,
## `Events.grapple_ended`) so `GrappleFx` is proven completely decoupled from the grapple ability (#146).
##
## Controls:
##   E (`grapple`)  -> trigger a stub grapple pull toward the arena anchor
##   R (`reload`)   -> reset camera to start
##   1 / 2 / 3      -> set `impact_feel_intensity` to 0.0 / 0.5 / 1.0
##
## CLI flags for deterministic GIF capture (`game/tools/shots/task-243.json`):
##   --autoplay            runs the scripted idle -> launch -> arc pull -> arrival -> clear sequence
##   --slowmo=0.25         scales simulation time after warmup (e.g. 25% slow-motion proof clip)
##   --warmup-frames=15    unscaled frames to pre-warm Vulkan shaders before starting timeline
##   --start-at=0.0        optional timeline start time (seconds) after warmup

const GrappleFxScript := preload("res://vfx/grapple/grapple_fx.gd")

const START_POS := Vector3(0.0, 2.0, 16.5)
const ANCHOR_FALLBACK_POS := Vector3(0.0, 4.5, 4.5)
const ARRIVAL_OFFSET := Vector3(0.0, 1.2, 2.0)
const GLIDE_END_OFFSET := Vector3(0.0, 0.35, -3.4)
const ARC_HEIGHT_M: float = 1.65

const PHASE_IDLE_S: float = 0.30
const PHASE_PULL_S: float = 0.58
const PHASE_GLIDE_S: float = 0.92

const COLOR_INK := Color("#141012")
const COLOR_GRAPPLE := Color("#9dff4a")
const COLOR_CHALK := Color("#f4efe2")

@onready var _camera: Camera3D = %PreviewCamera
@onready var _grapple_fx: GrappleFxScript = %GrappleFx
@onready var _arena: Node3D = %TestArena
@onready var _status_label: Label = %StatusLabel

var _target_point: Node3D = null
var _tether_root: Node3D = null
var _tether_core: MeshInstance3D = null
var _tether_ink: MeshInstance3D = null

var _autoplay: bool = false
var _slowmo: float = 1.0
var _warmup_frames_left: int = 0
var _start_at_s: float = 0.0
var _warmup_done: bool = false

var _sim_t: float = 0.0
var _running_sequence: bool = false
var _grapple_emitted: bool = false
var _end_emitted: bool = false
var _grapple_end_sim_t: float = -1.0
var _prev_pressed: Dictionary = {}
var _saved_time_scale: float = 1.0


func _ready() -> void:
	_saved_time_scale = Engine.time_scale
	_parse_cli_args()
	_resolve_target_point()
	_build_stub_tether()
	_setup_initial_pose()
	if _autoplay and _warmup_frames_left <= 0:
		_begin_autoplay_sequence()
	_update_status_badge()


func _exit_tree() -> void:
	if _grapple_emitted and not _end_emitted:
		Events.grapple_ended.emit()
	Events.grapple_target_changed.emit(null)
	Engine.time_scale = _saved_time_scale


func _physics_process(_delta: float) -> void:
	if _autoplay and not _warmup_done:
		return
	_poll_manual_input()


func _process(delta: float) -> void:
	if _autoplay and not _warmup_done:
		_warmup_frames_left -= 1
		if _warmup_frames_left <= 0:
			_begin_autoplay_sequence()
		_update_status_badge()
		return

	if _running_sequence:
		_step_sequence(delta)

	_update_status_badge()


## Triggers a stub grapple sequence immediately (also callable from tests).
func trigger_stub_grapple() -> void:
	_reset_pose()
	_running_sequence = true
	_sim_t = PHASE_IDLE_S
	_emit_grapple_start()


func _parse_cli_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--autoplay":
			_autoplay = true
		elif arg.begins_with("--slowmo="):
			_slowmo = clampf(float(arg.substr("--slowmo=".length())), 0.05, 1.0)
		elif arg.begins_with("--warmup-frames="):
			_warmup_frames_left = maxi(0, int(arg.substr("--warmup-frames=".length())))
		elif arg.begins_with("--start-at="):
			_start_at_s = maxf(0.0, float(arg.substr("--start-at=".length())))


func _resolve_target_point() -> void:
	if _arena != null:
		_target_point = _arena.get_node_or_null("GrapplePoints/GrappleMidSwing") as Node3D
	if _target_point == null:
		var marker := Marker3D.new()
		marker.name = "StubGrappleAnchor"
		marker.position = ANCHOR_FALLBACK_POS
		add_child(marker)
		_target_point = marker


func _setup_initial_pose() -> void:
	Events.weapon_mode_changed.emit(&"pistol")
	Events.ammo_changed.emit(&"pistol", 12, -1)
	Events.player_health_changed.emit(100.0, 100.0)
	Events.rage_changed.emit(0.0)
	_reset_pose()


func _get_active_camera() -> Camera3D:
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			var cam: Camera3D = vp.get_camera_3d()
			if cam != null:
				return cam
	return _camera


func _reset_pose() -> void:
	if _grapple_emitted and not _end_emitted:
		Events.grapple_ended.emit()
	_running_sequence = false
	_grapple_emitted = false
	_end_emitted = false
	_grapple_end_sim_t = -1.0
	_sim_t = 0.0

	var cam: Camera3D = _get_active_camera()
	if cam != null:
		cam.fov = Tune.data.player_fov_deg if Tune.data != null else 68.0
		cam.global_position = START_POS
		cam.look_at(_get_anchor_pos(), Vector3.UP)

	if _target_point != null and _target_point.has_method(&"set_highlighted"):
		_target_point.call(&"set_highlighted", true)
	Events.grapple_target_changed.emit(_target_point)
	_set_tether_visible(false)


func _begin_autoplay_sequence() -> void:
	_warmup_done = true
	Engine.time_scale = _slowmo
	_running_sequence = true
	_sim_t = _start_at_s


func _poll_manual_input() -> void:
	if _just_triggered(&"grapple"):
		trigger_stub_grapple()
	elif _just_triggered(&"reload"):
		_reset_pose()
	elif _just_triggered(&"mode_pistol") and Tune.data != null:
		Tune.data.impact_feel_intensity = 0.0
	elif _just_triggered(&"mode_rifle") and Tune.data != null:
		Tune.data.impact_feel_intensity = 0.5
	elif _just_triggered(&"mode_volley") and Tune.data != null:
		Tune.data.impact_feel_intensity = 1.0


func _just_triggered(action: StringName) -> bool:
	if not InputMap.has_action(action):
		return false
	var pressed: bool = Input.is_action_pressed(action)
	var prev: bool = bool(_prev_pressed.get(action, false))
	_prev_pressed[action] = pressed
	return pressed and not prev


func _step_sequence(delta: float) -> void:
	_sim_t += delta
	var cam: Camera3D = _get_active_camera()
	var anchor_pos: Vector3 = _get_anchor_pos()
	var arrival_pos: Vector3 = anchor_pos + ARRIVAL_OFFSET
	var pull_end_t: float = PHASE_IDLE_S + PHASE_PULL_S
	var total_t: float = pull_end_t + PHASE_GLIDE_S

	if _sim_t < PHASE_IDLE_S:
		if cam != null:
			cam.global_position = START_POS
			cam.look_at(anchor_pos, Vector3.UP)
		_set_tether_visible(false)
		return

	if not _grapple_emitted:
		_emit_grapple_start()

	if _sim_t < pull_end_t:
		var u: float = clampf((_sim_t - PHASE_IDLE_S) / PHASE_PULL_S, 0.0, 1.0)
		var eased: float = u * u * (3.0 - 2.0 * u)
		var arc_y: float = sin(u * PI) * ARC_HEIGHT_M
		var pos: Vector3 = START_POS.lerp(arrival_pos, eased) + Vector3(0.0, arc_y, 0.0)
		if cam != null:
			cam.global_position = pos
			var look_target: Vector3 = anchor_pos.lerp(anchor_pos + Vector3(0.0, 0.4, -7.0), eased * 0.45)
			cam.look_at(look_target, Vector3.UP)
		_update_tether_transform(anchor_pos)
		return

	if not _end_emitted:
		_emit_grapple_end()

	var g: float = clampf((_sim_t - pull_end_t) / PHASE_GLIDE_S, 0.0, 1.0)
	var glide_ease: float = 1.0 - pow(1.0 - g, 2.0)
	var glide_pos: Vector3 = arrival_pos + GLIDE_END_OFFSET * glide_ease
	glide_pos.y += sin(g * PI) * 0.45
	if cam != null:
		cam.global_position = glide_pos
		cam.look_at(anchor_pos + Vector3(0.0, -0.4, -11.0), Vector3.UP)
	_set_tether_visible(false)

	if _sim_t >= total_t:
		_running_sequence = false


func _emit_grapple_start() -> void:
	_grapple_emitted = true
	_end_emitted = false
	Events.grapple_target_changed.emit(null)
	Events.grapple_started.emit(_target_point)
	_set_tether_visible(true)


func _emit_grapple_end() -> void:
	_end_emitted = true
	_grapple_end_sim_t = _sim_t
	Events.grapple_ended.emit()
	_set_tether_visible(false)


func _get_anchor_pos() -> Vector3:
	return _target_point.global_position if is_instance_valid(_target_point) else ANCHOR_FALLBACK_POS


func _build_stub_tether() -> void:
	# Stub visual tether cable purely to make the grapple motion readable in the silent GIF proof.
	_tether_root = Node3D.new()
	_tether_root.name = "StubTether"
	add_child(_tether_root)

	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = COLOR_GRAPPLE
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.019
	core_mesh.bottom_radius = 0.019
	core_mesh.height = 1.0
	core_mesh.radial_segments = 8
	_tether_core = MeshInstance3D.new()
	_tether_core.mesh = core_mesh
	_tether_core.material_override = core_mat
	_tether_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tether_root.add_child(_tether_core)

	var ink_mat := StandardMaterial3D.new()
	ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	ink_mat.albedo_color = COLOR_INK
	var ink_mesh := CylinderMesh.new()
	ink_mesh.top_radius = 0.034
	ink_mesh.bottom_radius = 0.034
	ink_mesh.height = 1.0
	ink_mesh.radial_segments = 8
	_tether_ink = MeshInstance3D.new()
	_tether_ink.mesh = ink_mesh
	_tether_ink.material_override = ink_mat
	_tether_ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tether_root.add_child(_tether_ink)
	_set_tether_visible(false)


func _set_tether_visible(show: bool) -> void:
	if _tether_root != null:
		_tether_root.visible = show


func _update_tether_transform(anchor_pos: Vector3) -> void:
	var cam: Camera3D = _get_active_camera()
	if _tether_root == null or cam == null:
		return
	# Anchor the near end just below-right of the camera lens so it reads like a first-person winch cable.
	var near_pos: Vector3 = (
		cam.global_position
		+ cam.global_basis.x * 0.38
		- cam.global_basis.y * 0.34
		- cam.global_basis.z * 0.55
	)
	var vec: Vector3 = anchor_pos - near_pos
	var dist: float = vec.length()
	if dist < 0.15:
		_tether_root.visible = false
		return
	var dir: Vector3 = vec / dist
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	var x_axis: Vector3 = up_ref.cross(dir).normalized()
	var z_axis: Vector3 = dir.cross(x_axis).normalized()
	_tether_root.global_transform = Transform3D(Basis(x_axis, dir, z_axis), near_pos + vec * 0.5)
	_tether_core.scale = Vector3(1.0, dist, 1.0)
	_tether_ink.scale = Vector3(1.0, dist, 1.0)


func _update_status_badge() -> void:
	if _status_label == null or _grapple_fx == null:
		return
	var state_text: String = "IDLE"
	match _grapple_fx.get_state():
		GrappleFxScript.State.GRAPPLING:
			state_text = "GRAPPLING  (LAUNCH SFX + LOOP)"
		GrappleFxScript.State.FADING_OUT:
			var dt_end: float = maxf(_sim_t - _grapple_end_sim_t, 0.0) if _grapple_end_sim_t >= 0.0 else 0.0
			state_text = "ARRIVED -> CLEARING (%.2fs / <=0.20s)" % dt_end
		_:
			if _end_emitted:
				state_text = "CLEAR  (ARRIVAL SFX DONE)"
	var speed_tag: String = "1.0x" if is_equal_approx(_slowmo, 1.0) else "%.2fx SLOW-MO" % _slowmo
	var cam: Camera3D = _get_active_camera()
	var fov_val: float = cam.fov if cam != null else 68.0
	_status_label.text = "GRAPPLE FX [%s]  |  %s\nLINES: %.2f   FOV: %.1f deg   SFX: launch=%d arrival=%d" % [
		speed_tag,
		state_text,
		_grapple_fx.get_active_amount(),
		fov_val,
		_grapple_fx.launch_sound_count,
		_grapple_fx.arrival_sound_count,
	]
