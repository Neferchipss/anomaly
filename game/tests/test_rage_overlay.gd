extends RefCounted
## Headless tests for `res://vfx/rage/rage_overlay.tscn` (#100).
## Verifies scene structure, `mouse_filter == IGNORE`, `Tune.data` synchronization,
## and state transitions across `Events.rage_changed`, `rage_activated`, and `rage_ended`.

const RAGE_OVERLAY_SCENE_PATH := "res://vfx/rage/rage_overlay.tscn"
const RAGE_PROOF_SCENE_PATH := "res://vfx/rage/rage_overlay_proof.tscn"
const RageOverlayScript := preload("res://vfx/rage/rage_overlay.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn_overlay() -> RageOverlayScript:
	var packed: Resource = load(RAGE_OVERLAY_SCENE_PATH)
	if not (packed is PackedScene):
		fail("failed to load %s as PackedScene" % RAGE_OVERLAY_SCENE_PATH)
		return null
	var inst: Node = (packed as PackedScene).instantiate()
	if not (inst is RageOverlayScript):
		fail("expected RageOverlay root, got %s" % inst.get_class())
		inst.free()
		return null
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(inst)
	return inst as RageOverlayScript


func _cleanup_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _step_overlay(overlay: RageOverlayScript, total_s: float, step_s: float = 1.0 / 60.0) -> void:
	var remaining: float = total_s
	while remaining > 0.0:
		var dt: float = minf(step_s, remaining)
		overlay.step(dt)
		remaining -= dt


func test_scene_structure_and_mouse_ignore() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var overlay: RageOverlayScript = _spawn_overlay()
	if overlay == null:
		return
	await tree.process_frame

	if not (overlay is CanvasLayer):
		fail("RageOverlay must extend CanvasLayer")

	var root_ctrl: Control = overlay.get_node_or_null("%Root") as Control
	var effect_rect: ColorRect = overlay.get_node_or_null("%EffectRect") as ColorRect
	if root_ctrl == null:
		fail("missing %Root Control node")
	elif root_ctrl.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		fail("Root mouse_filter must be IGNORE (%d), got %d" % [
			Control.MOUSE_FILTER_IGNORE,
			root_ctrl.mouse_filter,
		])

	if effect_rect == null:
		fail("missing %EffectRect ColorRect node")
	else:
		if effect_rect.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			fail("EffectRect mouse_filter must be IGNORE (%d), got %d" % [
				Control.MOUSE_FILTER_IGNORE,
				effect_rect.mouse_filter,
			])
		var mat: ShaderMaterial = effect_rect.material as ShaderMaterial
		if mat == null or mat.shader == null:
			fail("EffectRect must have a ShaderMaterial with a valid Shader")

	if overlay.get_state() != RageOverlayScript.State.OFF:
		fail("expected initial state OFF, got %d" % overlay.get_state())
	if overlay.is_overlay_visible():
		fail("expected overlay hidden when Rage is off")
	if overlay.is_processing():
		fail("expected overlay to disable _process when idle")

	_cleanup_node(overlay)


func test_tuning_fields_present_and_synced() -> void:
	if Tune == null or Tune.data == null:
		fail("Tune autoload or Tune.data is null")
		return

	var required_positive: Array[StringName] = [
		&"rage_overlay_full_value",
		&"rage_overlay_ready_threshold",
		&"rage_overlay_ready_intensity",
		&"rage_overlay_ready_pulse_hz",
		&"rage_overlay_active_intensity",
		&"rage_overlay_active_pulse_hz",
		&"rage_overlay_burst_intensity",
		&"rage_overlay_activate_fade_s",
		&"rage_overlay_burst_decay_s",
		&"rage_overlay_deactivate_fade_s",
		&"rage_overlay_ready_smooth_s",
		&"rage_overlay_safe_radius",
		&"rage_overlay_speedline_intensity",
		&"rage_overlay_speedline_cadence_hz",
		&"rage_overlay_ink_strength",
		&"rage_overlay_red_strength",
	]
	for field: StringName in required_positive:
		var val: Variant = Tune.data.get(field)
		if val == null or float(val) <= 0.0:
			fail("Tune.data.%s must exist and be > 0, got %s" % [String(field), str(val)])

	if float(Tune.data.rage_overlay_safe_radius) < 0.5:
		fail("rage_overlay_safe_radius must protect center aim (>= 0.5), got %s" % str(Tune.data.rage_overlay_safe_radius))

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var overlay: RageOverlayScript = _spawn_overlay()
	if overlay == null:
		return
	await tree.process_frame

	var effect_rect: ColorRect = overlay.get_node("%EffectRect") as ColorRect
	var mat: ShaderMaterial = effect_rect.material as ShaderMaterial
	var synced_safe_radius: float = float(mat.get_shader_parameter(&"safe_radius"))
	if not is_equal_approx(synced_safe_radius, float(Tune.data.rage_overlay_safe_radius)):
		fail("shader safe_radius (%s) did not sync from Tune.data (%s)" % [
			str(synced_safe_radius),
			str(Tune.data.rage_overlay_safe_radius),
		])

	_cleanup_node(overlay)


func test_rage_changed_ready_transitions() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var overlay: RageOverlayScript = _spawn_overlay()
	if overlay == null:
		return
	await tree.process_frame

	# Below threshold stays OFF and hidden.
	Events.rage_changed.emit(0.0)
	_step_overlay(overlay, 0.2)
	if overlay.get_state() != RageOverlayScript.State.OFF or overlay.is_overlay_visible():
		fail("expected OFF and hidden at 0 Rage")

	Events.rage_changed.emit(50.0)
	_step_overlay(overlay, 0.2)
	if overlay.get_state() != RageOverlayScript.State.OFF or overlay.get_ready_amount() > 0.001:
		fail("expected OFF below ready threshold (50 Rage), got state=%d ready=%s" % [
			overlay.get_state(),
			str(overlay.get_ready_amount()),
		])

	# 90% ready ramps subtle edge pulse without activating full surge.
	Events.rage_changed.emit(90.0)
	if overlay.get_state() != RageOverlayScript.State.READY:
		fail("expected READY at 90 Rage, got %d" % overlay.get_state())
	_step_overlay(overlay, 0.3)
	if overlay.get_ready_amount() <= 0.05:
		fail("expected positive ready_amount at 90 Rage, got %s" % str(overlay.get_ready_amount()))
	if not overlay.is_overlay_visible():
		fail("expected overlay visible at 90 Rage")
	if overlay.is_rage_active() or overlay.get_active_amount() > 0.001:
		fail("90 Rage ready should not trigger active surge")

	# 100% ready reaches configured ready intensity.
	Events.rage_changed.emit(100.0)
	_step_overlay(overlay, 0.3)
	var expected_ready: float = float(Tune.data.rage_overlay_ready_intensity)
	if not is_equal_approx(overlay.get_ready_amount(), expected_ready):
		fail("expected ready_amount=%s at 100 Rage, got %s" % [
			str(expected_ready),
			str(overlay.get_ready_amount()),
		])

	# Dropping below threshold fades cleanly back to OFF and idle.
	Events.rage_changed.emit(20.0)
	_step_overlay(overlay, 0.4)
	if overlay.get_state() != RageOverlayScript.State.OFF:
		fail("expected OFF after Rage drops below threshold, got %d" % overlay.get_state())
	if overlay.is_overlay_visible() or overlay.get_ready_amount() > 0.001:
		fail("expected ready_amount 0 and hidden after dropping below threshold")
	if overlay.is_processing():
		fail("expected _process disabled after returning to OFF")

	Events.rage_changed.emit(0.0)
	_cleanup_node(overlay)


func test_rage_activated_burst_and_sustained_active() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var overlay: RageOverlayScript = _spawn_overlay()
	if overlay == null:
		return
	await tree.process_frame

	Events.rage_changed.emit(100.0)
	_step_overlay(overlay, 0.25)
	Events.rage_activated.emit()

	if overlay.get_state() != RageOverlayScript.State.ACTIVE or not overlay.is_rage_active():
		fail("expected ACTIVE immediately on rage_activated")
	if not is_equal_approx(overlay.get_burst_amount(), float(Tune.data.rage_overlay_burst_intensity)):
		fail("expected initial burst_amount=%s, got %s" % [
			str(Tune.data.rage_overlay_burst_intensity),
			str(overlay.get_burst_amount()),
		])
	if not overlay.is_overlay_visible():
		fail("expected overlay visible immediately on rage_activated")

	# Snap-in completes within activate_fade_s.
	_step_overlay(overlay, float(Tune.data.rage_overlay_activate_fade_s) + 0.03)
	var expected_active: float = float(Tune.data.rage_overlay_active_intensity)
	if not is_equal_approx(overlay.get_active_amount(), expected_active):
		fail("expected active_amount=%s after snap-in, got %s" % [
			str(expected_active),
			str(overlay.get_active_amount()),
		])
	if overlay.get_burst_amount() >= float(Tune.data.rage_overlay_burst_intensity):
		fail("expected burst_amount to begin decaying after activation")

	# Burst settles to 0 while active loop remains sustained.
	_step_overlay(overlay, float(Tune.data.rage_overlay_burst_decay_s) + 0.15)
	if overlay.get_burst_amount() > 0.001:
		fail("expected burst_amount to decay to 0, got %s" % str(overlay.get_burst_amount()))
	if not is_equal_approx(overlay.get_active_amount(), expected_active):
		fail("expected sustained active_amount=%s, got %s" % [
			str(expected_active),
			str(overlay.get_active_amount()),
		])
	if overlay.get_ready_amount() > 0.001:
		fail("expected ready_amount to clear during active Rage, got %s" % str(overlay.get_ready_amount()))

	var effect_rect: ColorRect = overlay.get_node("%EffectRect") as ColorRect
	var mat: ShaderMaterial = effect_rect.material as ShaderMaterial
	if float(mat.get_shader_parameter(&"active_amount")) < expected_active - 0.01:
		fail("shader active_amount parameter did not update to active level")

	Events.rage_ended.emit()
	Events.rage_changed.emit(0.0)
	_cleanup_node(overlay)


func test_rage_ended_clean_drop_and_reactivation() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var overlay: RageOverlayScript = _spawn_overlay()
	if overlay == null:
		return
	await tree.process_frame

	Events.rage_changed.emit(100.0)
	Events.rage_activated.emit()
	_step_overlay(overlay, 0.35)

	Events.rage_changed.emit(0.0)
	Events.rage_ended.emit()

	if overlay.is_rage_active():
		fail("expected is_rage_active() false immediately on rage_ended")
	if overlay.get_state() != RageOverlayScript.State.DEACTIVATING:
		fail("expected DEACTIVATING right after rage_ended, got %d" % overlay.get_state())

	var half_fade: float = float(Tune.data.rage_overlay_deactivate_fade_s) * 0.5
	_step_overlay(overlay, half_fade)
	var mid_active: float = overlay.get_active_amount()
	if mid_active <= 0.05 or mid_active >= float(Tune.data.rage_overlay_active_intensity) - 0.05:
		fail("expected smooth mid-fade active_amount during deactivation, got %s" % str(mid_active))

	# Clean drop completes within deactivate_fade_s.
	_step_overlay(overlay, float(Tune.data.rage_overlay_deactivate_fade_s) + 0.1)
	if overlay.get_state() != RageOverlayScript.State.OFF:
		fail("expected OFF after deactivate fade, got %d" % overlay.get_state())
	if overlay.get_active_amount() > 0.001 or overlay.get_burst_amount() > 0.001 or overlay.get_ready_amount() > 0.001:
		fail("expected all overlay channels at 0 after rage_ended")
	if overlay.is_overlay_visible() or overlay.is_processing():
		fail("expected overlay hidden and idle after rage_ended")

	# Re-activating mid-deactivation cleanly resumes ACTIVE with a fresh burst.
	Events.rage_activated.emit()
	_step_overlay(overlay, 0.15)
	Events.rage_ended.emit()
	_step_overlay(overlay, 0.05)
	Events.rage_activated.emit()
	if overlay.get_state() != RageOverlayScript.State.ACTIVE or not overlay.is_rage_active():
		fail("expected clean return to ACTIVE when re-activated mid-fade")
	if not is_equal_approx(overlay.get_burst_amount(), float(Tune.data.rage_overlay_burst_intensity)):
		fail("expected fresh burst_amount on re-activation")

	Events.rage_ended.emit()
	Events.rage_changed.emit(0.0)
	_cleanup_node(overlay)


func test_exit_tree_disconnects_signals() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var overlay: RageOverlayScript = _spawn_overlay()
	if overlay == null:
		return
	await tree.process_frame
	_cleanup_node(overlay)

	# Emitting signals after overlay is freed must not error or leave dangling callables.
	Events.rage_changed.emit(95.0)
	Events.rage_activated.emit()
	Events.rage_ended.emit()
	Events.rage_changed.emit(0.0)
	await tree.process_frame


func test_proof_scene_loads_and_reacts() -> void:
	var packed: Resource = load(RAGE_PROOF_SCENE_PATH)
	if not (packed is PackedScene):
		fail("failed to load proof scene %s" % RAGE_PROOF_SCENE_PATH)
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var proof: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(proof)
	await tree.process_frame

	var overlay: RageOverlayScript = proof.get_node_or_null("RageOverlay") as RageOverlayScript
	if overlay == null:
		fail("proof scene missing RageOverlay child")
	else:
		if overlay.get_state() != RageOverlayScript.State.OFF:
			fail("proof scene should initialize in OFF state, got %d" % overlay.get_state())
		Events.rage_changed.emit(100.0)
		Events.rage_activated.emit()
		await tree.process_frame
		if overlay.get_state() != RageOverlayScript.State.ACTIVE:
			fail("proof scene RageOverlay did not enter ACTIVE on Events.rage_activated")
		Events.rage_ended.emit()
		Events.rage_changed.emit(0.0)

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


func test_scene_change_during_rage_clears_the_frame() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var overlay: RageOverlayScript = _spawn_overlay()
	if overlay == null:
		return
	await tree.process_frame
	Events.rage_changed.emit(100.0)
	Events.rage_activated.emit()
	_step_overlay(overlay, 0.3)
	if overlay.get_state() != RageOverlayScript.State.ACTIVE or not overlay.is_overlay_visible():
		fail("setup: Rage frame should be ACTIVE and drawn before the scene change")
	# the player is freed with the level: no rage_ended ever comes
	await _change_scene(tree)
	if overlay.get_state() != RageOverlayScript.State.OFF:
		fail("Rage frame still state %d after leaving the level (want OFF)" % overlay.get_state())
	if overlay.is_overlay_visible() or overlay.is_rage_active():
		fail("Rage frame still drawn after leaving the level")
	_step_overlay(overlay, 0.5)
	if overlay.get_state() != RageOverlayScript.State.OFF or overlay.is_overlay_visible():
		fail("Rage frame came back after the scene change")
	_cleanup_node(overlay)


func test_scene_change_with_full_meter_clears_the_ready_pulse() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var overlay: RageOverlayScript = _spawn_overlay()
	if overlay == null:
		return
	await tree.process_frame
	Events.rage_changed.emit(90.0)
	_step_overlay(overlay, 0.5)
	if overlay.get_state() != RageOverlayScript.State.READY or not overlay.is_overlay_visible():
		fail("setup: 90 Rage should show the ready pulse before the scene change")
	# a new level's meter starts at 0 and sends no rage_changed
	await _change_scene(tree)
	if overlay.get_state() != RageOverlayScript.State.OFF or overlay.is_overlay_visible():
		fail("ready pulse still on after leaving the level: state %d" % overlay.get_state())
	_step_overlay(overlay, 0.5)
	if overlay.get_ready_amount() > 0.0 or overlay.is_overlay_visible():
		fail("ready pulse came back after the scene change")
	_cleanup_node(overlay)
