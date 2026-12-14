extends RefCounted
## #2198: the opening film's s01, s13 and s14 (D-014, FINAL-FILM.md): their lengths, the five heads of s13 and
## the frame s14 hands to Level 1.

const DIR := "res://levels/cinematics/film/"
const LENGTHS := {"s01": 4.5, "s13": 2.0, "s14": 5.5}
## Level 1's first frame: the player's eyes at the start, looking down the level.
const EYE := Vector3(0.0, 1.7, 0.0)

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _open(id: String) -> Node3D:
	var path: String = "%s%s.tscn" % [DIR, id]
	if not ResourceLoader.exists(path):
		fail("%s is missing" % path)
		return null
	var shot := (load(path) as PackedScene).instantiate() as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(shot)
	return shot


func test_each_shot_is_one_camera_and_an_animation_of_its_length() -> void:
	for id: String in LENGTHS:
		var shot: Node3D = _open(id)
		if shot == null:
			continue
		var player := shot.get_node_or_null(^"AnimationPlayer") as AnimationPlayer
		if shot.find_children("*", "Camera3D", true, false).size() != 1:
			fail("%s: expected one Camera3D" % id)
		if player == null or not player.has_animation(&"shot"):
			fail("%s: no animation 'shot'" % id)
		else:
			if not is_equal_approx(player.get_animation(&"shot").length, LENGTHS[id]):
				fail("%s: shot is %.2f s, not %.2f" % [id, player.get_animation(&"shot").length, LENGTHS[id]])
			if player.is_playing() or not is_zero_approx(float(shot.get(&"t"))):
				fail("%s plays before it is started" % id)
			player.play(&"shot")
			player.seek(LENGTHS[id] * 0.5, true)
			if not is_equal_approx(float(shot.get(&"t")), LENGTHS[id] * 0.5):
				fail("%s: the animation does not drive the shot" % id)
		shot.free()


func test_s13_five_heads_snap_one_after_another_within_a_quarter_second() -> void:
	var shot: Node3D = _open("s13")
	if shot == null:
		return
	var times: Array = shot.get(&"SNAP_AT_S").duplicate()
	times.sort()
	if times.size() != 5:
		fail("expected 5 heads, got %d" % times.size())
	else:
		if times[4] - times[0] > 0.25:
			fail("the snaps spread over %.2f s" % (times[4] - times[0]))
		for i: int in 4:
			if times[i + 1] - times[i] < 1.0 / 60.0:
				fail("two heads snap on the same frame")
	shot.free()


func test_s14_ends_on_level_1s_first_camera_and_gun_pose() -> void:
	var shot: Node3D = _open("s14")
	if shot == null:
		return
	shot.set(&"t", 5.5)
	var camera := shot.get_node(^"Camera3D") as Camera3D
	if not camera.global_transform.is_equal_approx(Transform3D(Basis.IDENTITY, EYE)):
		fail("end camera is %s" % camera.global_transform)
	if not is_equal_approx(camera.fov, Tune.data.player_fov_deg):
		fail("end fov is %.1f" % camera.fov)
	var gun := camera.get_node_or_null(^"MultiF") as Node3D
	if gun == null or not gun.visible or not gun.transform.is_equal_approx(Transform3D.IDENTITY):
		fail("the gun is not where the player holds it")
	shot.free()
