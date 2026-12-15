class_name GrappleFx
extends CanvasLayer
## Comic-book grapple speed lines, FOV kick, and launch/flight/arrival SFX (`res://vfx/grapple/grapple_fx.tscn`).
## Reacts strictly to `Events.grapple_started` and `Events.grapple_ended` (contract `event-bus`, #5).
## Keeps center-screen aim strictly clear (`kb/art-bible.md`), clears completely within `<= 0.2 s`
## of `grapple_ended`, and scales all visual/camera intensity by `Tune.data.impact_feel_intensity`.

enum State {
	IDLE,
	GRAPPLING,
	FADING_OUT,
}

const MoveSfx := preload("res://audio/sfx/move_sfx.gd")

const _EPSILON: float = 0.0005
const _MAX_STEP_DT_S: float = 0.1
const _MAX_FADE_OUT_S: float = 0.2
const _MAX_FOV_KICK_DEG: float = 14.0
const _LOOP_SILENT_DB: float = -60.0
const _FOCUS_CLAMP_OFFSET: float = 0.08

## Optional explicit Camera3D target for additive FOV kick. When null, follows the active viewport Camera3D.
@export var target_camera: Camera3D = null

## Telemetry counters (read by headless tests and proof HUD).
var launch_sound_count: int = 0
var arrival_sound_count: int = 0

var _state: State = State.IDLE
var _is_grappling: bool = false
var _grapple_point: Node3D = null

var _active_amount: float = 0.0
var _burst_amount: float = 0.0
var _fov_offset_deg: float = 0.0
var _sim_time: float = 0.0
var _scroll_phase: float = 0.0
var _focus_uv: Vector2 = Vector2(0.5, 0.5)

var _fade_out_active_rate: float = 8.0
var _fade_out_burst_rate: float = 8.0
var _fade_out_fov_rate: float = 40.0
var _loop_fade_progress: float = 0.0

var _bound_camera: Camera3D = null
var _applied_fov_offset_deg: float = 0.0
var _last_written_camera_fov: float = -1.0
var _resolved_audio_bus: StringName = &"Master"

@onready var _root: Control = %Root
@onready var _effect_rect: ColorRect = %EffectRect
@onready var _launch_player: AudioStreamPlayer = %LaunchPlayer
@onready var _loop_player: AudioStreamPlayer = %FlightLoopPlayer
@onready var _arrival_player: AudioStreamPlayer = %ArrivalPlayer


func _ready() -> void:
	add_to_group(&"grapple_fx") # the player grapple skips its own FOV kick while this is mounted
	_ensure_mouse_ignore()
	_configure_audio()
	_sync_bound_camera()
	_sync_tuning_uniforms()
	_apply_shader_state()
	set_process(false)


## Not `_ready`: `CombatFx` parks this node and adds it back, and `_ready` does not run again (#1821).
func _enter_tree() -> void:
	_connect_events()
	_connect_scene_changed()


func _exit_tree() -> void:
	_disconnect_events()
	var tree: SceneTree = get_tree()
	if tree != null and tree.scene_changed.is_connected(stop_all):
		tree.scene_changed.disconnect(stop_all)
	_stop_all_audio()
	_restore_camera(_bound_camera if is_instance_valid(_bound_camera) else null)
	_bound_camera = null


func _process(delta: float) -> void:
	step(delta)


## Advances visual speed lines, FOV kick, and flight-loop fade deterministically by `delta` seconds.
func step(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, _MAX_STEP_DT_S)
	var intensity: float = _get_intensity_scale()
	_sim_time += dt
	_scroll_phase = fmod(_scroll_phase + dt * _tune_float(&"grapple_fx_scroll_speed", 4.2), 100.0)

	_sync_bound_camera()

	if _is_grappling:
		if intensity <= _EPSILON:
			_active_amount = 0.0
			_burst_amount = 0.0
			_fov_offset_deg = 0.0
		else:
			var target_active: float = _tune_float(&"grapple_fx_speedline_intensity", 1.0) * intensity
			var fade_in_s: float = maxf(_tune_float(&"grapple_fx_fade_in_s", 0.05), 0.005)
			var active_rate: float = maxf(target_active, 0.1) / fade_in_s
			_active_amount = move_toward(_active_amount, target_active, active_rate * dt)

			var burst_peak: float = maxf(_tune_float(&"grapple_fx_launch_burst", 0.85) * intensity, 0.1)
			var burst_decay_s: float = maxf(_tune_float(&"grapple_fx_launch_burst_decay_s", 0.16), 0.01)
			_burst_amount = move_toward(_burst_amount, 0.0, (burst_peak / burst_decay_s) * dt)

			var target_fov: float = clampf(
				_tune_float(&"grapple_fx_fov_kick_deg", 6.0) * intensity,
				0.0,
				_MAX_FOV_KICK_DEG,
			)
			var fov_rate: float = maxf(target_fov, 1.0) / fade_in_s
			_fov_offset_deg = move_toward(_fov_offset_deg, target_fov, fov_rate * dt)

		_update_focus_uv(dt)
		_step_flight_loop_audio(dt, true)
	else:
		if intensity <= _EPSILON:
			_active_amount = 0.0
			_burst_amount = 0.0
			_fov_offset_deg = 0.0
		else:
			_active_amount = move_toward(_active_amount, 0.0, _fade_out_active_rate * dt)
			_burst_amount = move_toward(_burst_amount, 0.0, _fade_out_burst_rate * dt)
			_fov_offset_deg = move_toward(_fov_offset_deg, 0.0, _fade_out_fov_rate * dt)
		_focus_uv = _focus_uv.lerp(Vector2(0.5, 0.5), clampf(dt * 12.0, 0.0, 1.0))
		_step_flight_loop_audio(dt, false)

	_update_state()
	_sync_tuning_uniforms()
	_apply_shader_state()
	_apply_camera_fov()

	if _is_idle():
		set_process(false)


func get_state() -> State:
	return _state


## Ends every grapple look and sound at once, silently: no arrival sound, speed lines and
## FOV kick at 0, flight loop stopped (#1552). The FX lives in the `CombatFx` autoload, so it
## outlives the level; a freed grapple never sends `grapple_ended`.
func stop_all() -> void:
	_is_grappling = false
	_grapple_point = null
	_active_amount = 0.0
	_burst_amount = 0.0
	_fov_offset_deg = 0.0
	_loop_fade_progress = 0.0
	_focus_uv = Vector2(0.5, 0.5)
	_stop_all_audio()
	if _loop_player != null:
		_loop_player.volume_db = _LOOP_SILENT_DB
	_restore_camera(_bound_camera if is_instance_valid(_bound_camera) else null)
	_bound_camera = null
	_update_state()
	_apply_shader_state()
	set_process(false)


func is_grappling() -> bool:
	return _is_grappling


func get_active_amount() -> float:
	return _active_amount


func get_burst_amount() -> float:
	return _burst_amount


func get_fov_offset_deg() -> float:
	return _fov_offset_deg


func is_overlay_visible() -> bool:
	return _effect_rect != null and _effect_rect.visible


func is_flight_loop_playing() -> bool:
	return _loop_player != null and _loop_player.playing


func get_audio_bus() -> StringName:
	return _resolved_audio_bus


func get_launch_stream() -> AudioStream:
	return _launch_player.stream if _launch_player != null else null


func get_flight_loop_stream() -> AudioStream:
	return _loop_player.stream if _loop_player != null else null


func get_arrival_stream() -> AudioStream:
	return _arrival_player.stream if _arrival_player != null else null


func get_bound_camera() -> Camera3D:
	return _sync_bound_camera()


## Another effect (the perfect-parry punch, #2390) just moved `camera`'s FOV by `delta_deg`.
## Shifts the FOV this node last wrote by the same amount, so the next frame still treats the
## camera as its own and takes its kick back off, instead of stacking it on top. An Options
## overwrite still becomes the new base. Every FX in group `grapple_fx` gets the call; one bound
## to another camera, or with no kick applied, ignores it.
func shift_written_fov(delta_deg: float, camera: Camera3D = null) -> void:
	if camera != null and camera != _bound_camera:
		return
	if _last_written_camera_fov >= 0.0:
		_last_written_camera_fov += delta_deg


func _connect_events() -> void:
	if Events == null:
		return
	if not Events.grapple_started.is_connected(_on_grapple_started):
		Events.grapple_started.connect(_on_grapple_started)
	if not Events.grapple_ended.is_connected(_on_grapple_ended):
		Events.grapple_ended.connect(_on_grapple_ended)


## Leaving a level (death restart, next level, title, Restart Level) swaps the current scene (#1552).
func _connect_scene_changed() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and not tree.scene_changed.is_connected(stop_all):
		tree.scene_changed.connect(stop_all)


func _disconnect_events() -> void:
	if Events == null:
		return
	if Events.grapple_started.is_connected(_on_grapple_started):
		Events.grapple_started.disconnect(_on_grapple_started)
	if Events.grapple_ended.is_connected(_on_grapple_ended):
		Events.grapple_ended.disconnect(_on_grapple_ended)


func _ensure_mouse_ignore() -> void:
	if _root != null:
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _effect_rect != null:
		_effect_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _configure_audio() -> void:
	_resolved_audio_bus = _resolve_sfx_bus()
	if _launch_player != null:
		_launch_player.stream = MoveSfx.next(&"sfx_grapple_launch")
		_launch_player.bus = _resolved_audio_bus
		_launch_player.volume_db = _tune_float(&"grapple_fx_launch_volume_db", -3.0)
	if _loop_player != null:
		_loop_player.stream = MoveSfx.next(&"sfx_grapple_flight_loop", true)
		_loop_player.bus = _resolved_audio_bus
		_loop_player.volume_db = _LOOP_SILENT_DB
	if _arrival_player != null:
		_arrival_player.stream = MoveSfx.next(&"sfx_grapple_arrival")
		_arrival_player.bus = _resolved_audio_bus
		_arrival_player.volume_db = _tune_float(&"grapple_fx_arrival_volume_db", -4.0)


func _resolve_sfx_bus() -> StringName:
	if AudioServer.get_bus_index(&"sfx") >= 0:
		return &"sfx"
	if AudioServer.get_bus_index(&"SFX") >= 0:
		return &"SFX"
	return &"Master"


func _stop_all_audio() -> void:
	if _launch_player != null and _launch_player.playing:
		_launch_player.stop()
	if _loop_player != null and _loop_player.playing:
		_loop_player.stop()
	if _arrival_player != null and _arrival_player.playing:
		_arrival_player.stop()


func _step_flight_loop_audio(dt: float, active: bool) -> void:
	if _loop_player == null:
		return
	var target_db: float = _tune_float(&"grapple_fx_loop_volume_db", -10.0)
	if active:
		if not _loop_player.playing:
			_loop_player.volume_db = _LOOP_SILENT_DB
			_loop_player.play()
		var fade_in_s: float = maxf(_tune_float(&"grapple_fx_fade_in_s", 0.05), 0.01)
		_loop_fade_progress = move_toward(_loop_fade_progress, 1.0, dt / fade_in_s)
		_loop_player.volume_db = lerpf(_LOOP_SILENT_DB, target_db, _loop_fade_progress)
	else:
		var fade_out_s: float = _get_clamped_fade_out_s()
		_loop_fade_progress = move_toward(_loop_fade_progress, 0.0, dt / fade_out_s)
		if _loop_fade_progress <= _EPSILON:
			_loop_fade_progress = 0.0
			if _loop_player.playing:
				_loop_player.stop()
			_loop_player.volume_db = _LOOP_SILENT_DB
		elif _loop_player.playing:
			_loop_player.volume_db = lerpf(_LOOP_SILENT_DB, target_db, _loop_fade_progress)


func _resolve_camera() -> Camera3D:
	if is_instance_valid(target_camera):
		return target_camera
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			return vp.get_camera_3d()
	return null


func _sync_bound_camera() -> Camera3D:
	var resolved: Camera3D = _resolve_camera()
	if resolved != _bound_camera:
		# The bound camera may belong to a level that was just freed (this node can outlive levels).
		_restore_camera(_bound_camera if is_instance_valid(_bound_camera) else null)
		_bound_camera = resolved
		_applied_fov_offset_deg = 0.0
		_last_written_camera_fov = -1.0
	return _bound_camera


func _restore_camera(cam: Camera3D) -> void:
	if is_instance_valid(cam) and not is_zero_approx(_applied_fov_offset_deg):
		if _last_written_camera_fov < 0.0 or absf(cam.fov - _last_written_camera_fov) <= 0.01:
			cam.fov -= _applied_fov_offset_deg
	_applied_fov_offset_deg = 0.0
	_last_written_camera_fov = -1.0


func _apply_camera_fov() -> void:
	if not is_instance_valid(_bound_camera):
		_applied_fov_offset_deg = 0.0
		_last_written_camera_fov = -1.0
		return
	var base_fov: float = _bound_camera.fov
	if not is_zero_approx(_applied_fov_offset_deg):
		# Only subtract our previous offset if no external caller (e.g., options slider) overwrote cam.fov.
		if _last_written_camera_fov < 0.0 or absf(base_fov - _last_written_camera_fov) <= 0.01:
			base_fov -= _applied_fov_offset_deg
	_applied_fov_offset_deg = _fov_offset_deg
	var next_fov: float = base_fov + _applied_fov_offset_deg
	if not is_equal_approx(_bound_camera.fov, next_fov):
		_bound_camera.fov = next_fov
	_last_written_camera_fov = _bound_camera.fov if not is_zero_approx(_applied_fov_offset_deg) else -1.0


func _update_focus_uv(dt: float) -> void:
	var target_uv: Vector2 = Vector2(0.5, 0.5)
	if is_instance_valid(_grapple_point) and is_instance_valid(_bound_camera):
		var vp: Viewport = get_viewport()
		if vp != null and not _bound_camera.is_position_behind(_grapple_point.global_position):
			var vp_size: Vector2 = vp.get_visible_rect().size
			if vp_size.x > 1.0 and vp_size.y > 1.0:
				var screen_pos: Vector2 = _bound_camera.unproject_position(_grapple_point.global_position)
				var raw_uv: Vector2 = Vector2(screen_pos.x / vp_size.x, screen_pos.y / vp_size.y)
				target_uv = Vector2(
					clampf(raw_uv.x, 0.5 - _FOCUS_CLAMP_OFFSET, 0.5 + _FOCUS_CLAMP_OFFSET),
					clampf(raw_uv.y, 0.5 - _FOCUS_CLAMP_OFFSET, 0.5 + _FOCUS_CLAMP_OFFSET),
				)
	_focus_uv = _focus_uv.lerp(target_uv, clampf(dt * 14.0, 0.0, 1.0))


func _update_state() -> void:
	if _is_grappling:
		_state = State.GRAPPLING
	elif (
		_active_amount > _EPSILON
		or _burst_amount > _EPSILON
		or absf(_fov_offset_deg) > _EPSILON
		or _loop_fade_progress > _EPSILON
	):
		_state = State.FADING_OUT
	else:
		_state = State.IDLE


func _is_idle() -> bool:
	return (
		not _is_grappling
		and _active_amount <= _EPSILON
		and _burst_amount <= _EPSILON
		and absf(_fov_offset_deg) <= _EPSILON
		and _loop_fade_progress <= _EPSILON
		and not is_flight_loop_playing()
	)


func _sync_tuning_uniforms() -> void:
	var mat: ShaderMaterial = _get_shader_material()
	if mat == null:
		return
	mat.set_shader_parameter(&"safe_radius", _tune_float(&"grapple_fx_safe_radius", 0.62))
	mat.set_shader_parameter(&"cadence_hz", _tune_float(&"grapple_fx_cadence_hz", 18.0))
	mat.set_shader_parameter(&"ink_strength", _tune_float(&"grapple_fx_ink_strength", 0.90))
	mat.set_shader_parameter(&"accent_strength", _tune_float(&"grapple_fx_accent_strength", 0.88))


func _apply_shader_state() -> void:
	if _effect_rect == null:
		return
	var has_visual: bool = _active_amount > _EPSILON or _burst_amount > _EPSILON
	_effect_rect.visible = has_visual
	var mat: ShaderMaterial = _get_shader_material()
	if mat == null:
		return
	mat.set_shader_parameter(&"active_amount", _active_amount)
	mat.set_shader_parameter(&"burst_amount", _burst_amount)
	mat.set_shader_parameter(&"sim_time", _sim_time)
	mat.set_shader_parameter(&"scroll_phase", _scroll_phase)
	mat.set_shader_parameter(&"focus_uv", _focus_uv)


func _get_shader_material() -> ShaderMaterial:
	if _effect_rect == null:
		return null
	return _effect_rect.material as ShaderMaterial


func _get_intensity_scale() -> float:
	return maxf(_tune_float(&"impact_feel_intensity", 1.0), 0.0)


func _get_clamped_fade_out_s() -> float:
	return clampf(_tune_float(&"grapple_fx_fade_out_s", 0.16), 0.01, _MAX_FADE_OUT_S)


func _tune_float(field: StringName, fallback: float) -> float:
	if Tune != null and Tune.data != null:
		var val: Variant = Tune.data.get(field)
		if val != null:
			return float(val)
	return fallback


func _on_grapple_started(point: Node3D) -> void:
	_is_grappling = true
	_grapple_point = point
	var intensity: float = _get_intensity_scale()
	if intensity > _EPSILON:
		_burst_amount = _tune_float(&"grapple_fx_launch_burst", 0.85) * intensity
		# Kick active_amount slightly on frame 0 so frame 1 renders crisp speed lines immediately.
		var target_active: float = _tune_float(&"grapple_fx_speedline_intensity", 1.0) * intensity
		_active_amount = maxf(_active_amount, target_active * 0.35)
	else:
		_active_amount = 0.0
		_burst_amount = 0.0
		_fov_offset_deg = 0.0

	if _launch_player != null:
		_launch_player.volume_db = _tune_float(&"grapple_fx_launch_volume_db", -3.0)
		MoveSfx.play(_launch_player, &"sfx_grapple_launch")
		launch_sound_count += 1

	if _loop_player != null:
		_loop_fade_progress = maxf(_loop_fade_progress, 0.25)
		_loop_player.volume_db = lerpf(
			_LOOP_SILENT_DB,
			_tune_float(&"grapple_fx_loop_volume_db", -10.0),
			_loop_fade_progress,
		)
		if not _loop_player.playing:
			_loop_player.play()

	_update_state()
	_sync_bound_camera()
	_sync_tuning_uniforms()
	_apply_shader_state()
	_apply_camera_fov()
	set_process(true)


func _on_grapple_ended() -> void:
	if not _is_grappling:
		return
	_is_grappling = false
	_grapple_point = null

	# Lock linear decay rates so ALL channels (speed lines, burst, FOV) reach 0 strictly within <= 0.2 s.
	var fade_out_s: float = _get_clamped_fade_out_s()
	_fade_out_active_rate = maxf(_active_amount, 0.1) / fade_out_s
	_fade_out_burst_rate = maxf(_burst_amount, 0.1) / fade_out_s
	_fade_out_fov_rate = maxf(absf(_fov_offset_deg), 0.1) / fade_out_s

	if _arrival_player != null:
		_arrival_player.volume_db = _tune_float(&"grapple_fx_arrival_volume_db", -4.0)
		MoveSfx.play(_arrival_player, &"sfx_grapple_arrival")
		arrival_sound_count += 1

	_update_state()
	_apply_shader_state()
	if not _is_idle():
		set_process(true)
