extends RefCounted
## Headless tests for the boss feel layer (#564): slow motion restores the time scale after 1 s,
## the shake toggle (`impact_feel_intensity` = 0) disables the shake, and the hall reacts.

const FeelScript := preload("res://vfx/boss/boss_feel.gd")
const CameraFeelScene := preload("res://vfx/impact_feel/camera_feel.tscn")

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _spawn() -> Node:
	var feel: Node = FeelScript.new()
	feel.set("auto_step", false)
	_tree().root.add_child(feel)
	await _tree().process_frame # the first test runs before the tree's first frame
	return feel


func _drop(feel: Node) -> void:
	_tree().root.remove_child(feel)
	feel.free()
	Engine.time_scale = 1.0


func test_slow_motion_eases_in_and_restores_time_scale_after_one_second() -> void:
	var feel: Node = await _spawn()
	Events.boss_window.emit(4.0)
	feel.call(&"step", 0.05)
	_check(Engine.time_scale < 0.9, "slow motion did not start: %s" % Engine.time_scale)
	var lowest: float = Engine.time_scale
	for i: int in 50: # 0.5 s
		feel.call(&"step", 0.01)
		lowest = minf(lowest, Engine.time_scale)
	_check(absf(Engine.time_scale - 0.3) < 0.02, "mid slow motion should sit near 0.3, got %s" % Engine.time_scale)
	for i: int in 50: # up to 1.0 s
		feel.call(&"step", 0.01)
	feel.call(&"step", 0.02)
	_check(is_equal_approx(Engine.time_scale, 1.0), "time scale must be 1.0 after 1 s, got %s" % Engine.time_scale)
	_check(lowest >= 0.29, "slow motion dipped below 0.3: %s" % lowest)
	_drop(feel)


func test_crimson_rises_each_phase_and_dies_with_the_boss() -> void:
	var feel: Node = await _spawn()
	var light := OmniLight3D.new()
	light.light_color = Color.WHITE
	light.add_to_group(&"boss_hall_light")
	_tree().root.add_child(light)
	var last_red_gap: float = 2.0
	for n: int in [1, 2, 3]:
		Events.boss_phase_changed.emit(n)
		for i: int in 200:
			feel.call(&"step", 0.01)
		var gap: float = light.light_color.g # white -> crimson: green falls
		_check(gap < last_red_gap, "phase %d: crimson did not rise (g=%s)" % [n, gap])
		last_red_gap = gap
	Events.boss_defeated.emit()
	for i: int in 300:
		feel.call(&"step", 0.01)
	_check(light.light_color.is_equal_approx(Color.WHITE), "crimson did not die on defeat: %s" % light.light_color)
	_tree().root.remove_child(light)
	light.free()
	_drop(feel)


func test_shake_toggle_disables_shake_and_distance_scales_it() -> void:
	var feel: Node = await _spawn()
	var cf: Node = CameraFeelScene.instantiate()
	_tree().root.add_child(cf)
	var cam := Camera3D.new()
	_tree().root.add_child(cam)
	cam.global_position = Vector3.ZERO
	var near := Node3D.new()
	_tree().root.add_child(near)
	near.global_position = Vector3(0, 0, -5)
	var far := Node3D.new()
	_tree().root.add_child(far)
	far.global_position = Vector3(0, 0, -30)

	var prev: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 1.0
	feel.call(&"shake_from", near, 0.8)
	var near_amount: float = feel.get("last_trauma")
	feel.call(&"shake_from", far, 0.8)
	var far_amount: float = feel.get("last_trauma")
	_check(near_amount > far_amount and far_amount > 0.0, "distance should scale shake: near %s far %s" % [near_amount, far_amount])
	_check(float(cf.get("trauma")) > 0.0, "CameraFeel got no trauma")

	cf.call(&"reset_state")
	var sent: int = feel.get("trauma_sent_count")
	Tune.data.impact_feel_intensity = 0.0
	feel.call(&"shake_from", near, 0.8)
	_check(int(feel.get("trauma_sent_count")) == sent, "shake sent with the toggle off")
	_check(float(cf.get("trauma")) == 0.0, "CameraFeel shook with the toggle off")
	Tune.data.impact_feel_intensity = prev

	for n: Node in [cf, cam, near, far]:
		_tree().root.remove_child(n)
		n.free()
	_drop(feel)


func test_ribs_move_in_a_live_boss_and_collision_nodes_stay_put() -> void:
	var feel: Node = await _spawn()
	var rib := Node3D.new()
	rib.add_to_group(&"boss_rib")
	var body := StaticBody3D.new()
	body.add_to_group(&"boss_rib")
	_tree().root.add_child(rib)
	_tree().root.add_child(body)
	Events.boss_started.emit([4, 3, 4])
	Events.boss_phase_changed.emit(3)
	for i: int in 400:
		feel.call(&"step", 0.01)
	_check(rib.position.length() > 0.01, "rib did not shift")
	_check(body.position == Vector3.ZERO, "collision body must not move")
	_check(int(feel.get("dust_count")) >= 1, "no dust on the shift")
	for n: Node in [rib, body]:
		_tree().root.remove_child(n)
		n.free()
	_drop(feel)


func test_wake_beat_shudders_ribs_snaps_crimson_and_pulses_camera() -> void:
	var feel: Node = await _spawn()
	var cf: Node = CameraFeelScene.instantiate()
	_tree().root.add_child(cf)
	var rib := Node3D.new()
	rib.add_to_group(&"boss_rib")
	_tree().root.add_child(rib)
	var light := OmniLight3D.new()
	light.light_color = Color.WHITE
	light.add_to_group(&"boss_hall_light")
	_tree().root.add_child(light)
	var prev: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 1.0
	Events.boss_started.emit([4, 3, 4])
	Events.boss_phase_changed.emit(1)
	_check(float(cf.get("trauma")) > 0.0, "no wake trauma pulse")
	var moved: bool = false
	for i: int in 50: # 0.5 s
		feel.call(&"step", 0.01)
		if rib.position.length() > 0.001:
			moved = true
	_check(moved, "rib did not shudder during the wake")
	_check(absf(float(feel.get("crimson")) - 0.3) < 0.001, "crimson not at phase 1 level by 0.5 s: %s" % feel.get("crimson"))
	for i: int in 100: # 1.5 s
		feel.call(&"step", 0.01)
	_check(absf(rib.position.z) < 0.0001 and absf(rib.position.x) <= 0.2001, "rib not back on its slow path by 1.5 s: %s" % rib.position)
	# trauma off
	cf.call(&"reset_state")
	var sent: int = feel.get("trauma_sent_count")
	Tune.data.impact_feel_intensity = 0.0
	Events.boss_started.emit([4, 3, 4])
	_check(int(feel.get("trauma_sent_count")) == sent, "wake trauma sent with the toggle off")
	_check(float(cf.get("trauma")) == 0.0, "camera shook at 0 %")
	Tune.data.impact_feel_intensity = prev
	for n: Node in [cf, rib, light]:
		_tree().root.remove_child(n)
		n.free()
	_drop(feel)


func test_phase_three_swings_the_lamps_and_defeat_puts_them_back() -> void:
	var feel: Node = await _spawn()
	var light := OmniLight3D.new()
	light.add_to_group(&"boss_hall_light")
	_tree().root.add_child(light)
	light.position = Vector3(2, 6, -3)
	var rest: Vector3 = light.position
	Events.boss_started.emit([4, 3, 4])
	Events.boss_phase_changed.emit(3)
	var far: float = 0.0
	for i: int in 100:
		feel.call(&"step", 0.01)
		far = maxf(far, light.position.distance_to(rest))
	_check(far > 0.1, "lamp did not swing: %s" % far)
	Events.boss_defeated.emit()
	_check(light.position.distance_to(rest) < 0.01, "lamp not back at rest after defeat")
	_tree().root.remove_child(light)
	light.free()
	_drop(feel)


func test_slow_motion_lands_on_the_window_not_on_the_next_phase() -> void:
	var feel: Node = await _spawn()
	Events.boss_started.emit([4, 3, 4])
	for n: int in [2, 3]: # a phase start: the window's end, or a checkpoint retry
		Events.boss_phase_changed.emit(n)
		feel.call(&"step", 0.2)
		_check(Engine.time_scale == 1.0, "phase %d start slowed time: %s" % [n, Engine.time_scale])
		_check(float(feel.get("slowmo_left_s")) == 0.0, "phase %d start queued slow motion" % n)
	var rib := Node3D.new()
	rib.add_to_group(&"boss_rib")
	_tree().root.add_child(rib)
	var dust: int = feel.get("dust_count")
	Events.boss_window.emit(4.0)
	_check(int(feel.get("dust_count")) > dust, "the hall's ribs did not react to the phase end")
	feel.call(&"step", 0.2)
	_check(absf(Engine.time_scale - 0.3) < 0.02, "no slow motion at the phase end: %s" % Engine.time_scale)
	for i: int in 81: # up to 1.0 s of real time
		feel.call(&"step", 0.01)
	_check(Engine.time_scale == 1.0, "time scale not 1.0 after 1 s: %s" % Engine.time_scale)
	for i: int in 300: # the window's last 3 s
		feel.call(&"step", 0.01)
	Events.boss_phase_changed.emit(2)
	feel.call(&"step", 0.2)
	_check(Engine.time_scale == 1.0, "a second slow motion 4 s later: %s" % Engine.time_scale)
	_tree().root.remove_child(rib)
	rib.free()
	_drop(feel)
