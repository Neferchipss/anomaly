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
	return feel


func _drop(feel: Node) -> void:
	_tree().root.remove_child(feel)
	feel.free()
	Engine.time_scale = 1.0


func test_slow_motion_eases_in_and_restores_time_scale_after_one_second() -> void:
	var feel: Node = _spawn()
	Events.boss_phase_changed.emit(2)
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
	var feel: Node = _spawn()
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
	var feel: Node = _spawn()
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
	var feel: Node = _spawn()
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
