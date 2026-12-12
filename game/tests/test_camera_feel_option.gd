extends RefCounted
## #650: the Options "Camera shake and hit-stop" slider (`impact_feel_intensity`) changes every
## hit-stop and every shake: 0 removes them, 50 halves them. Every level has the player, and the
## player's Camera carries the CameraFeel.

const PLAYER := preload("res://player/player.tscn")
const CameraFeelScene := preload("res://vfx/impact_feel/camera_feel.tscn")
const HURTBOX := "res://combat/hurtbox.gd"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout


func test_player_camera_carries_the_camera_feel() -> void:
	var player: Node = PLAYER.instantiate()
	var cam: Node = player.get_node_or_null("Camera")
	if cam == null or cam.get_node_or_null("CameraFeel") == null:
		fail("the player's Camera has no CameraFeel child, so levels get no shake")
	player.free()


func test_hit_stop_at_zero_changes_nothing_and_at_half_is_half() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original: float = Tune.data.impact_feel_intensity
	var hurtbox_script: GDScript = load(HURTBOX)
	await _real_seconds(0.3)  # let stops left running by earlier tests end, so the count is clean

	Tune.data.impact_feel_intensity = 0.0
	Engine.time_scale = 1.0
	hurtbox_script.call(&"hit_stop", tree, 0.2, 0.05)  # a weakpoint hit and a parry both call this
	if Engine.time_scale != 1.0:
		fail("hit-stop at 0 changed time_scale to %s" % Engine.time_scale)

	Tune.data.impact_feel_intensity = 1.0
	hurtbox_script.call(&"hit_stop", tree, 0.2, 0.05)
	if not is_equal_approx(Engine.time_scale, 0.05):
		fail("hit-stop at 100 did not slow the game: %s" % Engine.time_scale)
	await _real_seconds(0.15)
	if not is_equal_approx(Engine.time_scale, 0.05):
		fail("at 100 a 0.2 s stop should still run at 0.15 s: %s" % Engine.time_scale)
	await _real_seconds(0.15)
	if Engine.time_scale != 1.0:
		fail("at 100 the stop should be over: %s" % Engine.time_scale)

	Tune.data.impact_feel_intensity = 0.5
	hurtbox_script.call(&"hit_stop", tree, 0.2, 0.05)  # halved: 0.1 s
	await _real_seconds(0.15)
	if Engine.time_scale != 1.0:
		fail("at 50 a 0.2 s stop should last 0.1 s, still slowed at 0.15 s: %s" % Engine.time_scale)

	Tune.data.impact_feel_intensity = original
	Engine.time_scale = 1.0


func test_camera_feel_hit_stop_and_hurtbox_stop_share_one_restore() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 1.0
	Engine.time_scale = 1.0
	var cf: Node = CameraFeelScene.instantiate()
	tree.root.add_child(cf)
	cf.call(&"_request_hitstop", 0.03)
	var hurtbox_script: GDScript = load(HURTBOX)
	hurtbox_script.call(&"hit_stop", tree, 0.05, 0.05)
	cf.call(&"step", 0.002, 0.2)  # the CameraFeel stop ends first
	await _real_seconds(0.15)
	if Engine.time_scale != 1.0:
		fail("overlapping CameraFeel and Hurtbox stops left time_scale at %s" % Engine.time_scale)
	tree.root.remove_child(cf)
	cf.free()
	Tune.data.impact_feel_intensity = original
	Engine.time_scale = 1.0


func _peak_shake_offset(intensity: float) -> float:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	Tune.data.impact_feel_intensity = intensity
	var cam := Camera3D.new()
	var cf: Node = CameraFeelScene.instantiate()
	cam.add_child(cf)
	tree.root.add_child(cam)
	cf.call(&"add_trauma", 0.6)
	var peak: float = 0.0
	for _i: int in range(20):
		cf.call(&"step", 0.016, 0.016)
		peak = maxf(peak, (cf.get(&"shake_offset_m") as Vector3).length())
	tree.root.remove_child(cam)
	cam.free()
	return peak


func test_shake_at_zero_is_none_and_at_half_is_half() -> void:
	var original: float = Tune.data.impact_feel_intensity
	var full: float = _peak_shake_offset(1.0)
	var half: float = _peak_shake_offset(0.5)
	var none: float = _peak_shake_offset(0.0)
	Tune.data.impact_feel_intensity = original
	if full <= 0.0:
		fail("no shake at 100, the test proves nothing")
	if none != 0.0:
		fail("shake offset at 0 is %s, expected none" % none)
	if absf(half - full * 0.5) > full * 0.02:
		fail("shake at 50 is %s, expected half of %s" % [half, full])
