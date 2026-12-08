extends RefCounted
## Headless verification for #126 (`CameraFeel`: spring recoil, explosion trauma shake, hit-stop).

const CameraFeelScene := preload("res://vfx/impact_feel/camera_feel.tscn")
const CameraFeelScript := preload("res://vfx/impact_feel/camera_feel.gd")
const ProofScene := preload("res://vfx/impact_feel/impact_feel_proof.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn_rig(attach_as_child: bool = true) -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.7, 0.0)
	cam.rotation = Vector3.ZERO
	cam.current = true
	root.add_child(cam)

	var cf: CameraFeelScript = CameraFeelScene.instantiate() as CameraFeelScript
	if attach_as_child:
		cam.add_child(cf)
	else:
		root.add_child(cf)

	tree.root.add_child(root)
	return {"root": root, "camera": cam, "feel": cf, "tree": tree}


func _cleanup_rig(rig: Dictionary) -> void:
	var tree: SceneTree = rig["tree"] as SceneTree
	var root: Node3D = rig["root"] as Node3D
	if is_instance_valid(root):
		if root.get_parent() == tree.root:
			tree.root.remove_child(root)
		root.free()
	Engine.time_scale = 1.0


func test_camera_feel_binds_parent_and_viewport_camera() -> void:
	var rig_child: Dictionary = _spawn_rig(true)
	var cf_child: CameraFeelScript = rig_child["feel"] as CameraFeelScript
	var cam_child: Camera3D = rig_child["camera"] as Camera3D
	if cf_child.get_bound_camera() != cam_child:
		fail("CameraFeel attached as child of Camera3D did not bind parent camera")
	_cleanup_rig(rig_child)

	var rig_vp: Dictionary = _spawn_rig(false)
	var cf_vp: CameraFeelScript = rig_vp["feel"] as CameraFeelScript
	var cam_vp: Camera3D = rig_vp["camera"] as Camera3D
	if cf_vp.get_bound_camera() != cam_vp:
		fail("CameraFeel dropped in scene tree did not bind active viewport Camera3D")
	_cleanup_rig(rig_vp)


func test_recoil_kick_direction_ordering_and_decay_per_mode() -> void:
	var rig: Dictionary = _spawn_rig(true)
	var cf: CameraFeelScript = rig["feel"] as CameraFeelScript
	var cam: Camera3D = rig["camera"] as Camera3D
	var dt: float = 1.0 / 60.0

	var peaks: Dictionary = {}
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		cf.reset_state(true)
		var base_rot: Vector3 = cam.rotation
		Events.weapon_fired.emit(mode, cam.global_position, Vector3.FORWARD)

		var peak_pitch: float = 0.0
		var peak_abs_roll: float = 0.0
		var peak_cam_pitch_rad: float = 0.0

		for _i: int in range(60):
			cf.step(dt, dt)
			peak_pitch = maxf(peak_pitch, cf.recoil_pitch_deg)
			peak_abs_roll = maxf(peak_abs_roll, absf(cf.recoil_roll_deg))
			peak_cam_pitch_rad = maxf(peak_cam_pitch_rad, cam.rotation.x - base_rot.x)

		peaks[mode] = peak_pitch
		if peak_pitch <= 0.2:
			fail("mode '%s' did not kick upward (peak_pitch=%.3f deg)" % [str(mode), peak_pitch])
		if peak_abs_roll <= 0.05:
			fail("mode '%s' did not apply roll kick (peak_abs_roll=%.3f deg)" % [str(mode), peak_abs_roll])
		if peak_cam_pitch_rad <= 0.0:
			fail("mode '%s' did not rotate bound Camera3D pitch upward" % str(mode))

		if not is_zero_approx(cf.recoil_pitch_deg) or not is_zero_approx(cf.recoil_roll_deg):
			fail("mode '%s' recoil did not decay cleanly to zero after 1.0 s (pitch=%.4f, roll=%.4f)" % [
				str(mode), cf.recoil_pitch_deg, cf.recoil_roll_deg
			])
		if not cam.rotation.is_equal_approx(base_rot):
			fail("mode '%s' left residual camera rotation drift (%s vs %s)" % [
				str(mode), str(cam.rotation), str(base_rot)
			])

	var pistol_peak: float = float(peaks[&"pistol"])
	var rifle_peak: float = float(peaks[&"rifle"])
	var volley_peak: float = float(peaks[&"volley"])
	if not (volley_peak > pistol_peak and pistol_peak > rifle_peak):
		fail("expected volley > pistol > rifle peak recoil, got volley=%.2f pistol=%.2f rifle=%.2f" % [
			volley_peak, pistol_peak, rifle_peak
		])

	# Consecutive shots alternate roll sign, and sustained rifle climbs smoothly above a single shot.
	cf.reset_state(true)
	Events.weapon_fired.emit(&"pistol", cam.global_position, Vector3.FORWARD)
	cf.step(dt, dt)
	var first_roll_sign: float = signf(cf.recoil_roll_deg)
	for _i: int in range(30):
		cf.step(dt, dt)
	Events.weapon_fired.emit(&"pistol", cam.global_position, Vector3.FORWARD)
	cf.step(dt, dt)
	var second_roll_sign: float = signf(cf.recoil_roll_deg)
	if first_roll_sign == 0.0 or second_roll_sign == 0.0 or first_roll_sign == second_roll_sign:
		fail("expected consecutive shots to alternate roll sign, got %.1f then %.1f" % [first_roll_sign, second_roll_sign])

	cf.reset_state(true)
	var burst_peak: float = 0.0
	for shot_idx: int in range(5):
		Events.weapon_fired.emit(&"rifle", cam.global_position, Vector3.FORWARD)
		for _f: int in range(6):
			cf.step(dt, dt)
			burst_peak = maxf(burst_peak, cf.recoil_pitch_deg)
	if burst_peak <= rifle_peak * 1.1:
		fail("expected sustained rifle burst to climb above single shot (burst=%.2f vs single=%.2f)" % [
			burst_peak, rifle_peak
		])
	if burst_peak > Tune.data.recoil_max_pitch_deg + 0.01:
		fail("rifle burst exceeded recoil_max_pitch_deg (%.2f > %.2f)" % [burst_peak, Tune.data.recoil_max_pitch_deg])

	_cleanup_rig(rig)


func test_zero_damage_hits_do_not_trigger_weakpoint_hitstop() -> void:
	var rig: Dictionary = _spawn_rig(true)
	var cf: CameraFeelScript = rig["feel"] as CameraFeelScript
	var dummy := Node.new()

	Events.hit_landed.emit(dummy, Vector3.ZERO, Vector3.UP, 0.0, true, false)
	Events.hit_landed.emit(dummy, Vector3.ZERO, Vector3.UP, 0.0, true, true)
	Events.hit_landed.emit(dummy, Vector3.ZERO, Vector3.UP, -5.0, true, true)
	Events.enemy_killed.emit(dummy, false)

	if cf.is_hitstop_active:
		fail("zero-damage hit or non-weakpoint kill triggered hit-stop")
	if cf.hitstop_trigger_count != 0:
		fail("expected hitstop_trigger_count == 0, got %d" % cf.hitstop_trigger_count)
	if not is_equal_approx(Engine.time_scale, 1.0):
		fail("expected Engine.time_scale == 1.0 after zero-damage hits, got %.3f" % Engine.time_scale)
	if not is_zero_approx(cf.trauma):
		fail("expected zero trauma on zero-damage hits, got %.3f" % cf.trauma)

	dummy.free()
	_cleanup_rig(rig)


func test_weakpoint_kill_and_rage_shot_hitstop_timing_and_antistack() -> void:
	var rig: Dictionary = _spawn_rig(true)
	var cf: CameraFeelScript = rig["feel"] as CameraFeelScript
	var dummy := Node.new()

	# Weakpoint kill triggers brief hit-stop (~25-40 ms) and restores Engine.time_scale cleanly.
	Events.enemy_killed.emit(dummy, true)
	if not cf.is_hitstop_active:
		fail("weakpoint kill did not activate hit-stop")
	if not is_equal_approx(Engine.time_scale, Tune.data.hitstop_time_scale):
		fail("expected Engine.time_scale == %.2f during hit-stop, got %.3f" % [
			Tune.data.hitstop_time_scale, Engine.time_scale
		])
	if cf.hitstop_remaining_s < 0.025 or cf.hitstop_remaining_s > 0.045:
		fail("expected weakpoint kill hit-stop in 25-45 ms range, got %.1f ms" % (cf.hitstop_remaining_s * 1000.0))

	# Step unscaled real time past duration; time_scale must restore to 1.0.
	cf.step(0.002, Tune.data.hitstop_weakpoint_kill_s + 0.01)
	if cf.is_hitstop_active or not is_equal_approx(Engine.time_scale, 1.0):
		fail("hit-stop did not end cleanly after real-time duration elapsed (active=%s, scale=%.2f)" % [
			str(cf.is_hitstop_active), Engine.time_scale
		])

	# Advance past refractory cooldown, then fire 8 simultaneous Rage Volley pellets.
	cf.step(0.2, Tune.data.hitstop_cooldown_s + 0.05)
	var before_count: int = cf.hitstop_trigger_count
	for _p: int in range(8):
		Events.hit_landed.emit(dummy, Vector3.ZERO, Vector3.UP, 14.0, true, true)

	if not cf.is_hitstop_active:
		fail("damaging Rage weakpoint shot did not activate hit-stop")
	if cf.hitstop_trigger_count != before_count + 1:
		fail("8-pellet Rage Volley should trigger hit-stop once, got %d triggers" % (cf.hitstop_trigger_count - before_count))
	if cf.hitstop_remaining_s > Tune.data.hitstop_rage_weakpoint_s + 0.001:
		fail("multi-pellet Rage Volley stacked hit-stop duration to %.1f ms" % (cf.hitstop_remaining_s * 1000.0))

	cf.step(0.002, Tune.data.hitstop_rage_weakpoint_s + 0.01)
	if cf.is_hitstop_active or not is_equal_approx(Engine.time_scale, 1.0):
		fail("Rage shot hit-stop did not restore Engine.time_scale to 1.0")

	dummy.free()
	_cleanup_rig(rig)


func test_explosion_trauma_scales_with_distance_and_decays_to_zero() -> void:
	var rig: Dictionary = _spawn_rig(true)
	var cf: CameraFeelScript = rig["feel"] as CameraFeelScript
	var cam: Camera3D = rig["camera"] as Camera3D
	var base_pos: Vector3 = cam.position
	var base_rot: Vector3 = cam.rotation

	# Near explosion (2 m)
	cf.reset_state(true)
	Events.explosion.emit(cam.global_position + Vector3(0.0, 0.0, -2.0), 5.0, 20.0, null)
	var near_trauma: float = cf.trauma

	# Mid explosion (9 m)
	cf.reset_state(true)
	Events.explosion.emit(cam.global_position + Vector3(0.0, 0.0, -9.0), 5.0, 20.0, null)
	var mid_trauma: float = cf.trauma

	# Far explosion beyond effective range (5.0 * 3.5 = 17.5 m -> 25 m away)
	cf.reset_state(true)
	Events.explosion.emit(cam.global_position + Vector3(0.0, 0.0, -25.0), 5.0, 20.0, null)
	var far_trauma: float = cf.trauma

	if not (near_trauma > mid_trauma and mid_trauma > 0.0):
		fail("expected near_trauma > mid_trauma > 0, got near=%.3f mid=%.3f" % [near_trauma, mid_trauma])
	if not is_zero_approx(far_trauma):
		fail("expected 0 trauma outside effective explosion range, got %.3f" % far_trauma)

	# Trigger near explosion again, verify shake offsets activate, then decay cleanly to 0.
	cf.reset_state(true)
	Events.explosion.emit(cam.global_position + Vector3(0.0, 0.0, -2.0), 5.0, 20.0, null)
	cf.step(1.0 / 60.0, 1.0 / 60.0)
	var active_shake_mag: float = absf(cf.shake_pitch_deg) + absf(cf.shake_yaw_deg) + absf(cf.shake_roll_deg)
	if active_shake_mag <= 0.2:
		fail("close explosion produced negligible angular shake (sum=%.3f deg)" % active_shake_mag)

	# Full trauma 1.0 decays at 2.4/s (~0.42 s); step 0.6 s to guarantee exact zero.
	for _i: int in range(36):
		cf.step(1.0 / 60.0, 1.0 / 60.0)

	if not is_zero_approx(cf.trauma):
		fail("trauma did not decay cleanly to zero (left=%.4f)" % cf.trauma)
	if (
		not is_zero_approx(cf.shake_pitch_deg)
		or not is_zero_approx(cf.shake_yaw_deg)
		or not is_zero_approx(cf.shake_roll_deg)
		or not cf.shake_offset_m.is_zero_approx()
	):
		fail("shake offsets did not zero out after trauma decay")
	if not cam.position.is_equal_approx(base_pos) or not cam.rotation.is_equal_approx(base_rot):
		fail("camera did not return cleanly to base transform after explosion shake decayed")

	_cleanup_rig(rig)


func test_accessibility_intensity_zero_silences_all_effects() -> void:
	var rig: Dictionary = _spawn_rig(true)
	var cf: CameraFeelScript = rig["feel"] as CameraFeelScript
	var cam: Camera3D = rig["camera"] as Camera3D
	var base_pos: Vector3 = cam.position
	var base_rot: Vector3 = cam.rotation
	var original_intensity: float = Tune.data.impact_feel_intensity
	var dummy := Node.new()

	Tune.data.impact_feel_intensity = 0.0
	Events.weapon_fired.emit(&"volley", cam.global_position, Vector3.FORWARD)
	Events.explosion.emit(cam.global_position + Vector3(0.0, 0.0, -1.5), 5.0, 25.0, null)
	Events.hit_landed.emit(dummy, Vector3.ZERO, Vector3.UP, 60.0, true, true)
	Events.enemy_killed.emit(dummy, true)
	cf.step(1.0 / 60.0, 1.0 / 60.0)

	if not is_zero_approx(cf.recoil_pitch_deg) or not is_zero_approx(cf.recoil_roll_deg):
		fail("recoil fired while impact_feel_intensity == 0.0")
	if not is_zero_approx(cf.trauma):
		fail("trauma accumulated while impact_feel_intensity == 0.0")
	if cf.is_hitstop_active or not is_equal_approx(Engine.time_scale, 1.0):
		fail("hit-stop triggered while impact_feel_intensity == 0.0")
	if not cam.position.is_equal_approx(base_pos) or not cam.rotation.is_equal_approx(base_rot):
		fail("camera moved while impact_feel_intensity == 0.0")

	Tune.data.impact_feel_intensity = original_intensity
	dummy.free()
	_cleanup_rig(rig)


func test_proof_scene_loads_and_processes_frame() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var proof: Node = ProofScene.instantiate()
	tree.root.add_child(proof)
	await tree.process_frame

	Events.weapon_fired.emit(&"volley", Vector3(0.0, 1.7, 6.0), Vector3.FORWARD)
	await tree.process_frame

	var cf: CameraFeelScript = proof.get_node_or_null("%CameraFeel") as CameraFeelScript
	if cf == null:
		fail("impact_feel_proof.tscn is missing %CameraFeel")
	elif cf.last_event_label != "VOLLEY KICK":
		fail("proof scene CameraFeel did not react to Events.weapon_fired (label='%s')" % cf.last_event_label)

	tree.root.remove_child(proof)
	proof.free()
	Engine.time_scale = 1.0
