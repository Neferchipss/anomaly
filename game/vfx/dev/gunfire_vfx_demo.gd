extends Node3D
## Dev showcase & benchmark for comic gunfire VFX inside `test_arena.tscn`.
## Demonstrates pistol, full-auto rifle, and 8-pellet volley firing into both walls and TargetDummy,
## plus measures live FPS during full-auto rifle fire.
##
## Interactive controls: 1 Pistol, 2 Rifle, 3 Volley, LMB Fire, R Reload.
## Automated proof triggers (for `screenshot_rig.tscn` `input_hold`):
##   - `mode_pistol`: pre-stamps wall craters, aims at wall, fires pistol on capture beat
##   - `mode_rifle`: runs 3s full-auto rifle burst across wall + dummy while recording real GPU FPS
##   - `mode_volley`: fires an 8-pellet volley blast spanning wall + dummy
##   - `parry`: fires a wall burst + Damageable body burst + weakpoint-amber (`#ffb21f`) burst side-by-side
##   - `grapple`: first-person view volley blast straight off the gun's `Muzzle` marker
##   - `dash`: 20 m readability shot into the far dummy
##   - `-- --autoplay`: plays an 8 s scripted sequence through all three modes and quits.

const GunfireVfxScript := preload("res://vfx/gunfire/gunfire_vfx.gd")
const MODE_PISTOL := &"pistol"
const MODE_RIFLE := &"rifle"
const MODE_VOLLEY := &"volley"

var _autoplay: bool = "--autoplay" in OS.get_cmdline_user_args()
var _autoplay_t: float = 0.0
var _autoplay_step: int = 0
var _mode: StringName = MODE_PISTOL

var _rig_mode: StringName = &""
var _rig_ticks: int = 0
var _hero_fired: bool = false
var _ticks_this_render: int = 0
var _last_render_ticks: int = 1
var _idle_gpu_ms: PackedFloat32Array = PackedFloat32Array()
var _idle_cpu_ms: PackedFloat32Array = PackedFloat32Array()
var _rifle_gpu_ms: PackedFloat32Array = PackedFloat32Array()
var _rifle_cpu_ms: PackedFloat32Array = PackedFloat32Array()
var _rifle_accum: float = 0.0
var _fps_samples: PackedFloat32Array = PackedFloat32Array()
var _frame_ms_samples: PackedFloat32Array = PackedFloat32Array()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _player: CharacterBody3D = $Player
@onready var _camera: Camera3D = $Player/Camera
@onready var _gun: Node3D = $Player/Camera/MultiF
@onready var _muzzle: Marker3D = $Player/Camera/MultiF/Muzzle
@onready var _dummy: StaticBody3D = $TargetDummy
@onready var _vfx: GunfireVfxScript = $GunfireVfx
@onready var _hud_label: Label = %Readout


func _ready() -> void:
	_rng.seed = 0x73C01C
	_vfx.set_muzzle(_muzzle)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# Stop player from capturing mouse during automated screenshot/autoplay runs.
	if _autoplay or get_parent() != get_tree().root:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_hud("PISTOL (READY)")


func _unhandled_input(event: InputEvent) -> void:
	if _autoplay or get_parent() != get_tree().root:
		return
	if event.is_action_pressed(&"mode_pistol"):
		_mode = MODE_PISTOL
		_gun.call(&"set_mode", MODE_PISTOL)
	elif event.is_action_pressed(&"mode_rifle"):
		_mode = MODE_RIFLE
		_gun.call(&"set_mode", MODE_RIFLE)
	elif event.is_action_pressed(&"mode_volley"):
		_mode = MODE_VOLLEY
	elif event.is_action_pressed(&"fire") and _mode == MODE_VOLLEY:
		_fire_volley_from_camera()


func _process(delta: float) -> void:
	var batch: int = maxi(_ticks_this_render, 0)
	if batch > 0:
		_last_render_ticks = batch
		_ticks_this_render = 0

	var vp_rid: RID = get_viewport().get_viewport_rid()
	var gpu_ms: float = RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
	var cpu_ms: float = RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)

	if _rig_mode == &"" and gpu_ms > 0.0:
		_idle_gpu_ms.append(gpu_ms)
		_idle_cpu_ms.append(cpu_ms)
	# Record real GPU/CPU render times only after the 40-tick warmup so PNG-save stalls never skew measurements.
	if _rig_mode == MODE_RIFLE and _rig_ticks >= 40 and delta > 0.0:
		_frame_ms_samples.append(delta * 1000.0)
		if gpu_ms > 0.0:
			_rifle_gpu_ms.append(gpu_ms)
			_rifle_cpu_ms.append(cpu_ms)
		var fps: float = float(Engine.get_frames_per_second())
		if fps > 0.0:
			_fps_samples.append(fps)

	# Fire single-shot hero VFX inside `_process` on the exact render frame before `screenshot_rig` captures.
	if get_parent() != get_tree().root and not _autoplay and not _hero_fired and _rig_mode != &"":
		_maybe_fire_hero_in_process()


func _physics_process(delta: float) -> void:
	_ticks_this_render += 1
	if _autoplay:
		_step_autoplay(delta)
		return

	# Check scripted capture triggers when hosted inside `screenshot_rig.tscn`.
	if get_parent() != get_tree().root:
		_step_rig_triggers(delta)


func _hero_fire_tick(settle_ticks: int) -> int:
	# Fire on the exact render frame whose following physics batch will reach `settle_ticks`.
	var lead: int = clampi(_last_render_ticks, 2, 8)
	return maxi(10, settle_ticks - lead)


func _maybe_fire_hero_in_process() -> void:
	match _rig_mode:
		MODE_PISTOL:
			if _rig_ticks >= _hero_fire_tick(40):
				_hero_fired = true
				_emit_scripted_shot(MODE_PISTOL, Vector3(-1.42, 1.72, 10.7), false, false)
				_update_hud("PISTOL — TIGHT STAR FLASH + WALL IMPACT")
		MODE_RIFLE:
			if _rig_ticks >= _hero_fire_tick(180):
				_hero_fired = true
				_aim_player_at(Vector3(1.45, 1.55, 10.7))
				_emit_scripted_shot(MODE_RIFLE, Vector3(1.45, 1.55, 10.7), false, false)
				_print_fps_report()
				_update_rifle_hud()
		MODE_VOLLEY:
			if _rig_ticks >= _hero_fire_tick(40):
				_hero_fired = true
				_fire_volley_spread(Vector3(0.05, 1.50, 10.7))
				_update_hud("VOLLEY — WIDE 8-SPIKE BLAST + 8 PELLETS")
		&"closeup":
			if _rig_ticks >= _hero_fire_tick(40):
				_hero_fired = true
				_emit_scripted_shot(MODE_PISTOL, Vector3(-1.25, 1.62, 10.7), false, false)
				_emit_scripted_shot(MODE_PISTOL, Vector3(1.42, 1.05, 10.7), false, false)
				_emit_scripted_shot(MODE_PISTOL, Vector3(1.48, 1.88, 10.7), true, false)
				_update_hud("IMPACTS — WALL CRATERS/SPARKS vs DAMAGEABLE + WEAKPOINT")
		&"first_person":
			if _rig_ticks >= _hero_fire_tick(40):
				_hero_fired = true
				_fire_volley_spread(Vector3(0.05, 1.50, 10.7))
				_update_hud("FIRST-PERSON — VOLLEY MUZZLE FLASH + TRACER FAN")
		&"long_range":
			if _rig_ticks >= _hero_fire_tick(40):
				_hero_fired = true
				_emit_scripted_shot(MODE_PISTOL, Vector3(0.0, 1.45, -4.0), true, false)
				_update_hud("20m READABILITY — TRACER + WEAKPOINT HIT BURST")


func _update_rifle_hud() -> void:
	var gpu_ms: float = _avg_array(_rifle_gpu_ms)
	var cpu_ms: float = _avg_array(_rifle_cpu_ms)
	var total_render_ms: float = maxf(gpu_ms, cpu_ms)
	var hw_fps: float = 1000.0 / maxf(total_render_ms, 0.001)
	_update_hud("RIFLE FULL-AUTO (10/s) | %.0f FPS GPU (%.2f ms GPU, %.2f ms CPU)" % [
		hw_fps, gpu_ms, cpu_ms
	])


func _step_rig_triggers(delta: float) -> void:
	if Input.is_action_pressed(&"mode_pistol"):
		if _rig_mode != MODE_PISTOL:
			_rig_mode = MODE_PISTOL
			_rig_ticks = 0
			_hero_fired = false
			_vfx.clear_all()
			_aim_player_at(Vector3(-1.45, 1.72, 10.7))
			# Pre-stamp 3 crisp comic bullet holes on the wall so the capture shows both craters + live shot.
			_emit_scripted_shot(MODE_PISTOL, Vector3(-1.85, 1.95, 10.7), false, false)
			_emit_scripted_shot(MODE_PISTOL, Vector3(-1.10, 1.32, 10.7), false, false)
			_emit_scripted_shot(MODE_PISTOL, Vector3(-1.62, 1.42, 10.7), false, false)
			_update_hud("PISTOL — TIGHT STAR FLASH + WALL IMPACT")
		_rig_ticks += 1
		return

	if Input.is_action_pressed(&"mode_rifle"):
		if _rig_mode != MODE_RIFLE:
			_rig_mode = MODE_RIFLE
			_rig_ticks = 0
			_hero_fired = false
			_rifle_accum = 0.0
			_fps_samples.clear()
			_frame_ms_samples.clear()
			_rifle_gpu_ms.clear()
			_rifle_cpu_ms.clear()
			_vfx.clear_all()
			_gun.call(&"set_mode", MODE_RIFLE)
		_rig_ticks += 1
		# Sweep full-auto rifle (10 shots/s) from wall across TargetDummy over 3s to stress pools & measure GPU FPS.
		var sweep_t: float = clampf(float(_rig_ticks) / 168.0, 0.0, 1.0)
		var target_x: float = lerpf(-1.85, 1.48, sweep_t)
		var target_y: float = 1.45 + sin(float(_rig_ticks) * 0.14) * 0.28
		var aim_pt := Vector3(target_x, target_y, 10.7)
		_aim_player_at(aim_pt)
		_rifle_accum += delta
		var period: float = 1.0 / Tune.data.rifle_fire_rate
		while _rifle_accum >= period:
			_rifle_accum -= period
			_emit_scripted_shot(MODE_RIFLE, aim_pt, false, false)
		_update_rifle_hud()
		return

	if Input.is_action_pressed(&"mode_volley"):
		if _rig_mode != MODE_VOLLEY:
			_rig_mode = MODE_VOLLEY
			_rig_ticks = 0
			_hero_fired = false
			_vfx.clear_all()
			_aim_player_at(Vector3(0.05, 1.50, 10.7))
			_update_hud("VOLLEY — WIDE 8-SPIKE BLAST + 8 PELLETS")
		_rig_ticks += 1
		return

	if Input.is_action_pressed(&"parry"):
		if _rig_mode != &"closeup":
			_rig_mode = &"closeup"
			_rig_ticks = 0
			_hero_fired = false
			_vfx.clear_all()
			_aim_player_at(Vector3(0.0, 1.55, 10.7))
			# Stamp a tight cluster of comic bullet holes on the wall.
			_emit_scripted_shot(MODE_PISTOL, Vector3(-1.35, 1.92, 10.7), false, false)
			_emit_scripted_shot(MODE_PISTOL, Vector3(-1.05, 1.48, 10.7), false, false)
			_emit_scripted_shot(MODE_PISTOL, Vector3(-1.58, 1.32, 10.7), false, false)
			_emit_scripted_shot(MODE_PISTOL, Vector3(-0.92, 1.82, 10.7), false, false)
			_update_hud("IMPACTS — WALL CRATERS/SPARKS vs DAMAGEABLE + WEAKPOINT")
		_rig_ticks += 1
		return

	if Input.is_action_pressed(&"grapple"):
		if _rig_mode != &"first_person":
			_rig_mode = &"first_person"
			_rig_ticks = 0
			_hero_fired = false
			_vfx.clear_all()
			_aim_player_at(Vector3(0.05, 1.50, 10.7))
			_update_hud("FIRST-PERSON — VOLLEY MUZZLE FLASH + TRACER FAN")
		_rig_ticks += 1
		return

	if Input.is_action_pressed(&"dash"):
		if _rig_mode != &"long_range":
			_rig_mode = &"long_range"
			_rig_ticks = 0
			_hero_fired = false
			_vfx.clear_all()
			_aim_player_at(Vector3(0.0, 1.45, -4.0))
			_update_hud("20m READABILITY — TRACER + WEAKPOINT HIT BURST")
		_rig_ticks += 1
		return

	_rig_mode = &""


func _step_autoplay(delta: float) -> void:
	_autoplay_t += delta
	# Phase 1 (0.4-2.2s): Pistol into wall then dummy
	if _autoplay_t < 2.4:
		var wall_phase: bool = _autoplay_t < 1.3
		var aim_pt := Vector3(-1.4, 1.6, 10.7) if wall_phase else Vector3(1.5, 1.5, 10.7)
		_aim_player_at(aim_pt)
		if _autoplay_t >= 0.4 + float(_autoplay_step) * 0.38:
			_autoplay_step += 1
			_emit_scripted_shot(MODE_PISTOL, aim_pt + Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.2, 0.2), 0.0), false, false)
			_update_hud("PISTOL")
	# Phase 2 (2.4-5.2s): Rifle full auto sweeping wall -> dummy
	elif _autoplay_t < 5.2:
		var u: float = clampf((_autoplay_t - 2.4) / 2.6, 0.0, 1.0)
		var aim_pt := Vector3(lerpf(-1.8, 1.6, u), 1.45 + sin(u * PI * 3.0) * 0.25, 10.7)
		_aim_player_at(aim_pt)
		_rifle_accum += delta
		var period: float = 1.0 / Tune.data.rifle_fire_rate
		while _rifle_accum >= period:
			_rifle_accum -= period
			_emit_scripted_shot(MODE_RIFLE, aim_pt, false, false)
			_update_hud("RIFLE FULL-AUTO | %d FPS" % Engine.get_frames_per_second())
	# Phase 3 (5.4-7.4s): Volley bursts spanning wall + dummy
	elif _autoplay_t < 7.4:
		var aim_pt := Vector3(0.05, 1.5, 10.7)
		_aim_player_at(aim_pt)
		if _autoplay_t >= 5.5 and _autoplay_step < 100:
			_autoplay_step = 100
			_fire_volley_spread(aim_pt)
			_update_hud("VOLLEY (8 PELLETS)")
		elif _autoplay_t >= 6.4 and _autoplay_step < 101:
			_autoplay_step = 101
			_fire_volley_spread(Vector3(1.3, 1.5, 10.7))
			_update_hud("VOLLEY (8 PELLETS)")
	else:
		get_tree().quit()


func _aim_player_at(world_point: Vector3) -> void:
	var eye: Vector3 = _camera.global_position
	var to_target: Vector3 = world_point - eye
	var flat := Vector2(to_target.x, to_target.z)
	if flat.length() > 0.001:
		_player.rotation.y = atan2(-to_target.x, -to_target.z)
		_camera.rotation.x = atan2(to_target.y, flat.length())


func _emit_scripted_shot(mode: StringName, aim_point: Vector3, is_weakpoint: bool, is_rage: bool) -> void:
	var origin: Vector3 = _camera.global_position
	var dir: Vector3 = (aim_point - origin).normalized()
	Events.weapon_fired.emit(mode, origin, dir)
	_raycast_and_emit_hit(mode, origin, dir, is_weakpoint, is_rage)


func _fire_volley_from_camera() -> void:
	var aim_point: Vector3 = _camera.global_position + (-_camera.global_basis.z) * 6.0
	_fire_volley_spread(aim_point)


func _fire_volley_spread(center_target: Vector3) -> void:
	var origin: Vector3 = _camera.global_position
	var base_dir: Vector3 = (center_target - origin).normalized()
	Events.weapon_fired.emit(MODE_VOLLEY, origin, base_dir)

	var pellets: int = Tune.data.volley_pellets
	# Deterministic fan spanning both the left wall and right TargetDummy so all 8 pellets read clearly.
	var offsets: Array[Vector2] = [
		Vector2(-1.6, 0.35),
		Vector2(-1.2, -0.25),
		Vector2(-0.85, 0.12),
		Vector2(-1.45, -0.05),
		Vector2(1.25, 0.32),
		Vector2(1.48, -0.18),
		Vector2(1.35, 0.05),
		Vector2(1.62, 0.42),
	]
	for i: int in range(pellets):
		var off: Vector2 = offsets[i % offsets.size()]
		var pt := Vector3(center_target.x + off.x, center_target.y + off.y, center_target.z)
		var dir: Vector3 = (pt - origin).normalized()
		_raycast_and_emit_hit(MODE_VOLLEY, origin, dir, false, false)


func _raycast_and_emit_hit(
	mode: StringName,
	origin: Vector3,
	dir: Vector3,
	is_weakpoint: bool,
	is_rage: bool,
) -> void:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * Tune.data.weapon_range_m)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var target: Node = hit["collider"]
	var damageable: bool = target.has_method(&"apply_damage")
	var base_dmg: float = Tune.data.pistol_damage
	if mode == MODE_RIFLE:
		base_dmg = Tune.data.rifle_damage
	elif mode == MODE_VOLLEY:
		base_dmg = Tune.data.volley_damage
	var damage: float = (base_dmg * (Tune.data.weakpoint_multiplier if is_weakpoint else 1.0)) if damageable else 0.0
	Events.hit_landed.emit(target, hit["position"], hit["normal"], damage, is_weakpoint, is_rage)
	if damageable:
		target.call(&"apply_damage", damage, _player)


func _avg_array(arr: PackedFloat32Array) -> float:
	if arr.is_empty():
		return 0.0
	var s: float = 0.0
	for v: float in arr:
		s += v
	return s / float(arr.size())


func _avg_frame_ms() -> float:
	if _frame_ms_samples.is_empty():
		var fps: float = maxf(float(Engine.get_frames_per_second()), 1.0)
		return 1000.0 / fps
	return _avg_array(_frame_ms_samples)


func _avg_fps() -> float:
	return 1000.0 / maxf(_avg_frame_ms(), 0.001)


func _print_fps_report() -> void:
	if _frame_ms_samples.is_empty():
		return
	var sum_ms: float = 0.0
	var max_ms: float = 0.0
	for ms: float in _frame_ms_samples:
		sum_ms += ms
		if ms > max_ms:
			max_ms = ms
	var avg_ms: float = sum_ms / float(_frame_ms_samples.size())
	var avg_fps: float = 1000.0 / maxf(avg_ms, 0.001)
	var min_fps: float = 1000.0 / maxf(max_ms, 0.001)
	print("[gunfire_vfx_demo] FULL-AUTO RIFLE IN TEST_ARENA: samples=%d avg_ms=%.2f max_ms=%.2f avg_fps=%.1f min_fps=%.1f active_decals=%d active_world=%d active_dmg=%d" % [
		_frame_ms_samples.size(), avg_ms, max_ms, avg_fps, min_fps,
		_vfx.get_active_decal_count(), _vfx.get_active_world_particle_count(), _vfx.get_active_damageable_burst_count()
	])


func _update_hud(title: String) -> void:
	if _hud_label != null:
		_hud_label.text = "%s\nDECALS:%d  TRACERS:%d" % [
			title, _vfx.get_active_decal_count(), _vfx.get_active_tracer_count()
		]
