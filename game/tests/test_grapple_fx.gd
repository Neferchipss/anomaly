extends RefCounted
## Headless tests for `res://vfx/grapple/grapple_fx.tscn` (#243).
## Verifies scene structure, `Tune.data.grapple_fx_*` + `impact_feel_intensity` scaling,
## center-aim safe zone, synthesized launch/loop/arrival AudioStreamWAVs,
## `Events.grapple_started` / `grapple_ended` lifecycle, and <= 0.2 s clearance.

const GRAPPLE_FX_SCENE_PATH := "res://vfx/grapple/grapple_fx.tscn"
const GRAPPLE_PROOF_SCENE_PATH := "res://vfx/grapple/grapple_fx_proof.tscn"
const GrappleFxScript := preload("res://vfx/grapple/grapple_fx.gd")
const GrappleSfxSynthScript := preload("res://audio/grapple/grapple_sfx_synth.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn_fx() -> GrappleFxScript:
	var packed: Resource = load(GRAPPLE_FX_SCENE_PATH)
	if not (packed is PackedScene):
		fail("failed to load %s as PackedScene" % GRAPPLE_FX_SCENE_PATH)
		return null
	var inst: Node = (packed as PackedScene).instantiate()
	if not (inst is GrappleFxScript):
		fail("expected GrappleFx root, got %s" % inst.get_class())
		inst.free()
		return null
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(inst)
	return inst as GrappleFxScript


func _cleanup_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _step_fx(fx: GrappleFxScript, total_s: float, step_s: float = 1.0 / 60.0) -> void:
	var remaining: float = total_s
	while remaining > 0.0:
		var dt: float = minf(step_s, remaining)
		fx.step(dt)
		remaining -= dt


func test_scene_structure_and_mouse_ignore() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var fx: GrappleFxScript = _spawn_fx()
	if fx == null:
		return
	await tree.process_frame

	if not (fx is CanvasLayer):
		fail("GrappleFx must extend CanvasLayer")

	var root_ctrl: Control = fx.get_node_or_null("%Root") as Control
	var effect_rect: ColorRect = fx.get_node_or_null("%EffectRect") as ColorRect
	if root_ctrl == null:
		fail("missing %Root Control node")
	elif root_ctrl.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		fail("Root mouse_filter must be IGNORE, got %d" % root_ctrl.mouse_filter)

	if effect_rect == null:
		fail("missing %EffectRect ColorRect node")
	else:
		if effect_rect.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			fail("EffectRect mouse_filter must be IGNORE, got %d" % effect_rect.mouse_filter)
		var mat: ShaderMaterial = effect_rect.material as ShaderMaterial
		if mat == null or mat.shader == null:
			fail("EffectRect must have a ShaderMaterial with a valid Shader")

	if fx.get_state() != GrappleFxScript.State.IDLE:
		fail("expected initial state IDLE, got %d" % fx.get_state())
	if fx.is_overlay_visible():
		fail("expected speed lines hidden when idle")
	if fx.is_processing():
		fail("expected _process disabled when idle")
	if AudioServer.get_bus_index(fx.get_audio_bus()) < 0:
		fail("resolved audio bus '%s' does not exist in AudioServer" % String(fx.get_audio_bus()))

	_cleanup_node(fx)


func test_tuning_fields_and_shader_contract() -> void:
	if Tune == null or Tune.data == null:
		fail("Tune autoload or Tune.data is null")
		return

	var positive_fields: Array[StringName] = [
		&"grapple_fx_speedline_intensity",
		&"grapple_fx_launch_burst",
		&"grapple_fx_safe_radius",
		&"grapple_fx_cadence_hz",
		&"grapple_fx_scroll_speed",
		&"grapple_fx_ink_strength",
		&"grapple_fx_accent_strength",
		&"grapple_fx_fade_in_s",
		&"grapple_fx_launch_burst_decay_s",
		&"grapple_fx_fade_out_s",
		&"grapple_fx_fov_kick_deg",
	]
	for field: StringName in positive_fields:
		var val: Variant = Tune.data.get(field)
		if val == null or float(val) <= 0.0:
			fail("Tune.data.%s must exist and be > 0, got %s" % [String(field), str(val)])

	for vol_field: StringName in [
		&"grapple_fx_launch_volume_db",
		&"grapple_fx_loop_volume_db",
		&"grapple_fx_arrival_volume_db",
	]:
		if Tune.data.get(vol_field) == null:
			fail("Tune.data.%s is missing" % String(vol_field))

	if float(Tune.data.grapple_fx_fade_out_s) > 0.2:
		fail("grapple_fx_fade_out_s must be <= 0.2 s, got %s" % str(Tune.data.grapple_fx_fade_out_s))
	if float(Tune.data.grapple_fx_safe_radius) < 0.5:
		fail("grapple_fx_safe_radius must protect center aim (>= 0.5), got %s" % str(Tune.data.grapple_fx_safe_radius))

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var fx: GrappleFxScript = _spawn_fx()
	if fx == null:
		return
	await tree.process_frame

	var effect_rect: ColorRect = fx.get_node("%EffectRect") as ColorRect
	var mat: ShaderMaterial = effect_rect.material as ShaderMaterial
	var synced_safe: float = float(mat.get_shader_parameter(&"safe_radius"))
	if not is_equal_approx(synced_safe, float(Tune.data.grapple_fx_safe_radius)):
		fail("shader safe_radius (%s) did not sync from Tune.data (%s)" % [
			str(synced_safe),
			str(Tune.data.grapple_fx_safe_radius),
		])

	var code: String = mat.shader.code
	for expected_token: String in ["uniform float safe_radius", "uniform float active_amount", "uniform float burst_amount", "center_clear"]:
		if not code.contains(expected_token):
			fail("shader code missing expected declaration '%s'" % expected_token)

	_cleanup_node(fx)


func test_synthesized_audio_streams_valid_and_distinct() -> void:
	var launch: AudioStreamWAV = GrappleSfxSynthScript.get_launch_stream()
	var loop_s: AudioStreamWAV = GrappleSfxSynthScript.get_flight_loop_stream()
	var arrival: AudioStreamWAV = GrappleSfxSynthScript.get_arrival_stream()

	for pair: Array in [["launch", launch, 0.25], ["loop", loop_s, 0.25], ["arrival", arrival, 0.20]]:
		var label: String = pair[0]
		var stream: AudioStreamWAV = pair[1]
		var min_dur: float = pair[2]
		if stream == null:
			fail("%s stream is null" % label)
			continue
		var stats: Dictionary = GrappleSfxSynthScript.measure_stream(stream)
		if float(stats["duration_s"]) < min_dur:
			fail("%s duration too short: %s s" % [label, str(stats["duration_s"])])
		if float(stats["rms"]) < 0.02:
			fail("%s stream appears silent (rms=%s)" % [label, str(stats["rms"])])
		if float(stats["peak"]) > 0.99:
			fail("%s stream clips (peak=%s)" % [label, str(stats["peak"])])

	if loop_s != null and loop_s.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		fail("flight loop stream must use LOOP_FORWARD")
	if launch != null and arrival != null and launch.data == arrival.data:
		fail("launch and arrival streams must be distinct waveforms")


func test_grapple_start_and_end_within_0_2_s() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cam := Camera3D.new()
	cam.fov = 68.0
	tree.root.add_child(cam)
	var anchor := Node3D.new()
	anchor.position = Vector3(0.0, 4.0, -10.0)
	tree.root.add_child(anchor)

	var fx: GrappleFxScript = _spawn_fx()
	if fx == null:
		_cleanup_node(anchor)
		_cleanup_node(cam)
		return
	fx.target_camera = cam
	await tree.process_frame

	var prev_intensity: float = float(Tune.data.impact_feel_intensity)
	Tune.data.impact_feel_intensity = 1.0

	Events.grapple_started.emit(anchor)
	if fx.get_state() != GrappleFxScript.State.GRAPPLING or not fx.is_grappling():
		fail("expected GRAPPLING state immediately on Events.grapple_started")
	if not fx.is_overlay_visible():
		fail("expected speed lines visible immediately on Events.grapple_started")
	if fx.launch_sound_count != 1:
		fail("expected launch_sound_count == 1 on grapple_started, got %d" % fx.launch_sound_count)
	if fx.arrival_sound_count != 0:
		fail("arrival sound must not play on grapple_started")

	# Step past fade-in so speed lines and FOV kick reach full target.
	_step_fx(fx, float(Tune.data.grapple_fx_fade_in_s) + 0.08)
	var expected_active: float = float(Tune.data.grapple_fx_speedline_intensity)
	if not is_equal_approx(fx.get_active_amount(), expected_active):
		fail("expected active_amount=%s during grapple, got %s" % [str(expected_active), str(fx.get_active_amount())])
	var expected_fov: float = 68.0 + float(Tune.data.grapple_fx_fov_kick_deg)
	if absf(cam.fov - expected_fov) > 0.05:
		fail("expected camera FOV ~%s during grapple, got %s" % [str(expected_fov), str(cam.fov)])

	# End grapple: arrival sound plays and EVERYTHING clears within 0.2 s.
	Events.grapple_ended.emit()
	if fx.is_grappling():
		fail("expected is_grappling() false immediately on grapple_ended")
	if fx.arrival_sound_count != 1:
		fail("expected arrival_sound_count == 1 on grapple_ended, got %d" % fx.arrival_sound_count)
	if fx.get_state() != GrappleFxScript.State.FADING_OUT:
		fail("expected FADING_OUT right after grapple_ended, got %d" % fx.get_state())

	_step_fx(fx, 0.20)
	if fx.get_state() != GrappleFxScript.State.IDLE:
		fail("expected IDLE within 0.20 s of grapple_ended, got state=%d active=%s burst=%s fov=%s" % [
			fx.get_state(),
			str(fx.get_active_amount()),
			str(fx.get_burst_amount()),
			str(fx.get_fov_offset_deg()),
		])
	if fx.is_overlay_visible():
		fail("expected speed lines hidden within 0.20 s of grapple_ended")
	if fx.get_active_amount() > 0.001 or fx.get_burst_amount() > 0.001:
		fail("expected speed-line channels at 0 within 0.20 s of grapple_ended")
	if absf(cam.fov - 68.0) > 0.01:
		fail("expected camera FOV restored to 68.0 within 0.20 s, got %s" % str(cam.fov))
	if fx.is_flight_loop_playing():
		fail("expected flight loop audio stopped within 0.20 s of grapple_ended")
	if fx.is_processing():
		fail("expected _process disabled after returning to IDLE")

	Tune.data.impact_feel_intensity = prev_intensity
	_cleanup_node(fx)
	_cleanup_node(anchor)
	_cleanup_node(cam)


func test_early_cancel_also_clears_within_0_2_s() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var fx: GrappleFxScript = _spawn_fx()
	if fx == null:
		return
	await tree.process_frame

	var prev_intensity: float = float(Tune.data.impact_feel_intensity)
	Tune.data.impact_feel_intensity = 1.5

	Events.grapple_started.emit(null)
	_step_fx(fx, 0.02)
	Events.grapple_ended.emit()
	_step_fx(fx, 0.20)

	if fx.is_overlay_visible() or fx.get_active_amount() > 0.001 or fx.get_burst_amount() > 0.001:
		fail("early cancel at high intensity did not clear within 0.20 s (active=%s burst=%s)" % [
			str(fx.get_active_amount()),
			str(fx.get_burst_amount()),
		])

	Tune.data.impact_feel_intensity = prev_intensity
	_cleanup_node(fx)


func test_idle_grapple_ended_is_ignored() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var fx: GrappleFxScript = _spawn_fx()
	if fx == null:
		return
	await tree.process_frame

	Events.grapple_ended.emit()
	if fx.arrival_sound_count != 0:
		fail("grapple_ended while idle must not trigger arrival sound")
	if fx.is_overlay_visible() or fx.get_state() != GrappleFxScript.State.IDLE:
		fail("grapple_ended while idle must remain IDLE and hidden")

	_cleanup_node(fx)


func test_impact_feel_intensity_scaling() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cam := Camera3D.new()
	cam.fov = 68.0
	tree.root.add_child(cam)

	var fx: GrappleFxScript = _spawn_fx()
	if fx == null:
		_cleanup_node(cam)
		return
	fx.target_camera = cam
	await tree.process_frame

	var prev_intensity: float = float(Tune.data.impact_feel_intensity)

	# Half intensity scales speed lines, burst, and FOV kick by 0.5x.
	Tune.data.impact_feel_intensity = 0.5
	Events.grapple_started.emit(null)
	var expected_half_burst: float = float(Tune.data.grapple_fx_launch_burst) * 0.5
	if not is_equal_approx(fx.get_burst_amount(), expected_half_burst):
		fail("expected half burst=%s at impact_feel_intensity=0.5, got %s" % [
			str(expected_half_burst),
			str(fx.get_burst_amount()),
		])
	_step_fx(fx, float(Tune.data.grapple_fx_fade_in_s) + 0.08)
	var expected_half_active: float = float(Tune.data.grapple_fx_speedline_intensity) * 0.5
	if not is_equal_approx(fx.get_active_amount(), expected_half_active):
		fail("expected half active_amount=%s at impact_feel_intensity=0.5, got %s" % [
			str(expected_half_active),
			str(fx.get_active_amount()),
		])
	var expected_half_fov: float = 68.0 + float(Tune.data.grapple_fx_fov_kick_deg) * 0.5
	if absf(cam.fov - expected_half_fov) > 0.05:
		fail("expected camera FOV ~%s at impact_feel_intensity=0.5, got %s" % [str(expected_half_fov), str(cam.fov)])
	Events.grapple_ended.emit()
	_step_fx(fx, 0.20)

	# Zero intensity disables visual speed lines and FOV kick while still triggering SFX cues.
	Tune.data.impact_feel_intensity = 0.0
	var launches_before: int = fx.launch_sound_count
	var arrivals_before: int = fx.arrival_sound_count
	Events.grapple_started.emit(null)
	_step_fx(fx, 0.10)
	if fx.is_overlay_visible() or fx.get_active_amount() > 0.001 or fx.get_burst_amount() > 0.001:
		fail("impact_feel_intensity=0 must suppress visual speed lines")
	if absf(cam.fov - 68.0) > 0.01:
		fail("impact_feel_intensity=0 must suppress FOV kick, got %s" % str(cam.fov))
	if fx.launch_sound_count != launches_before + 1:
		fail("launch sound should still fire when impact_feel_intensity=0")
	Events.grapple_ended.emit()
	_step_fx(fx, 0.20)
	if fx.arrival_sound_count != arrivals_before + 1:
		fail("arrival sound should still fire when impact_feel_intensity=0")

	Tune.data.impact_feel_intensity = prev_intensity
	_cleanup_node(fx)
	_cleanup_node(cam)


func test_chain_retrigger_and_exit_tree_cleanup() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cam := Camera3D.new()
	cam.fov = 68.0
	tree.root.add_child(cam)

	var fx: GrappleFxScript = _spawn_fx()
	if fx == null:
		_cleanup_node(cam)
		return
	fx.target_camera = cam
	await tree.process_frame

	Events.grapple_started.emit(null)
	_step_fx(fx, 0.10)
	Events.grapple_ended.emit()
	_step_fx(fx, 0.05)
	# Chain grapple mid-fade resumes cleanly.
	Events.grapple_started.emit(null)
	if fx.get_state() != GrappleFxScript.State.GRAPPLING or fx.launch_sound_count != 2:
		fail("re-triggering grapple_started mid-fade failed to re-enter GRAPPLING cleanly")
	_step_fx(fx, 0.10)

	# Freeing mid-grapple must restore camera FOV and disconnect signals cleanly.
	_cleanup_node(fx)
	if absf(cam.fov - 68.0) > 0.01:
		fail("exit_tree mid-grapple did not restore camera FOV (got %s)" % str(cam.fov))

	Events.grapple_started.emit(null)
	Events.grapple_ended.emit()
	await tree.process_frame
	_cleanup_node(cam)


func test_external_camera_fov_overwrite_does_not_drift() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cam := Camera3D.new()
	cam.fov = 68.0
	tree.root.add_child(cam)

	var fx: GrappleFxScript = _spawn_fx()
	if fx == null:
		_cleanup_node(cam)
		return
	fx.target_camera = cam
	await tree.process_frame

	Events.grapple_started.emit(null)
	_step_fx(fx, float(Tune.data.grapple_fx_fade_in_s) + 0.05)

	# Simulate Pause Menu / external rig resetting camera FOV mid-grapple.
	cam.fov = 75.0
	Events.grapple_ended.emit()
	_step_fx(fx, 0.20)

	if absf(cam.fov - 75.0) > 0.01:
		fail("external camera FOV overwrite drifted after grapple_ended (expected 75.0, got %s)" % str(cam.fov))

	_cleanup_node(fx)
	_cleanup_node(cam)


func test_proof_scene_loads_and_drives_via_events() -> void:
	var packed: Resource = load(GRAPPLE_PROOF_SCENE_PATH)
	if not (packed is PackedScene):
		fail("failed to load proof scene %s" % GRAPPLE_PROOF_SCENE_PATH)
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var proof: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(proof)
	await tree.process_frame

	var fx: GrappleFxScript = proof.get_node_or_null("%GrappleFx") as GrappleFxScript
	if fx == null:
		fail("proof scene missing %GrappleFx child")
	else:
		if fx.get_state() != GrappleFxScript.State.IDLE:
			fail("proof scene GrappleFx should initialize IDLE, got %d" % fx.get_state())
		proof.call(&"trigger_stub_grapple")
		if fx.get_state() != GrappleFxScript.State.GRAPPLING:
			fail("proof scene stub failed to drive GrappleFx into GRAPPLING via Events")
		Events.grapple_ended.emit()
		_step_fx(fx, 0.20)
		if fx.get_state() != GrappleFxScript.State.IDLE or fx.is_overlay_visible():
			fail("proof scene GrappleFx did not clear within 0.20 s of grapple_ended")

	_cleanup_node(proof)


## Swaps the current scene the way a level exit does, so `SceneTree.scene_changed` fires (#1552).
## The runner's own current scene (if any) is set aside first so the swap can't free it.
func _change_scene(tree: SceneTree) -> void:
	var previous: Node = tree.current_scene
	tree.current_scene = null
	var next_level := Node3D.new()
	next_level.name = "NextLevelStub"
	tree.change_scene_to_node(next_level)
	await tree.scene_changed
	await tree.process_frame
	tree.current_scene = previous
	if is_instance_valid(next_level):
		next_level.get_parent().remove_child(next_level)
		next_level.free()


func test_scene_change_mid_pull_stops_wind_and_speed_lines_silently() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cam := Camera3D.new()
	cam.fov = 68.0
	tree.root.add_child(cam)
	var anchor := Node3D.new()
	anchor.position = Vector3(0.0, 4.0, -10.0)
	tree.root.add_child(anchor)
	var fx: GrappleFxScript = _spawn_fx()
	if fx == null:
		_cleanup_node(anchor)
		_cleanup_node(cam)
		return
	fx.target_camera = cam
	await tree.process_frame
	var prev_intensity: float = float(Tune.data.impact_feel_intensity)
	Tune.data.impact_feel_intensity = 1.0

	Events.grapple_started.emit(anchor)
	_step_fx(fx, float(Tune.data.grapple_fx_fade_in_s) + 0.08)
	if not fx.is_grappling() or not fx.is_flight_loop_playing() or not fx.is_overlay_visible():
		fail("setup: grapple should be pulling with the wind loop and speed lines on")
	var arrivals_before: int = fx.arrival_sound_count

	# the grapple is freed with the level: no grapple_ended ever comes
	await _change_scene(tree)
	if fx.is_grappling():
		fail("still grappling after leaving the level")
	if fx.is_flight_loop_playing():
		fail("grapple wind loop still playing after leaving the level")
	if fx.is_overlay_visible() or fx.get_active_amount() > 0.0 or fx.get_burst_amount() > 0.0:
		fail("speed lines still drawn after leaving the level")
	if fx.get_fov_offset_deg() != 0.0 or absf(cam.fov - 68.0) > 0.01:
		fail("FOV kick left on after leaving the level: offset %s, fov %s" % [str(fx.get_fov_offset_deg()), str(cam.fov)])
	if fx.arrival_sound_count != arrivals_before:
		fail("leaving the level played the arrival sound")
	if fx.get_state() != GrappleFxScript.State.IDLE:
		fail("grapple FX state %d after leaving the level (want IDLE)" % fx.get_state())
	_step_fx(fx, 0.5)
	if fx.is_flight_loop_playing() or fx.is_overlay_visible():
		fail("grapple wind or speed lines came back after the scene change")

	Tune.data.impact_feel_intensity = prev_intensity
	_cleanup_node(fx)
	_cleanup_node(anchor)
	_cleanup_node(cam)
