extends RefCounted
## #2199: the opening film's s02, s10 and s11 (D-014): each has one camera and a `shot` animation exactly as
## long as the script says, nothing plays by itself, and s11 ends with the camera dead still on the heart.

## Shot -> seconds (FINAL-FILM.md).
const LENGTHS := {"s02": 5.5, "s10": 2.0, "s11": 9.5}

var _failed: Array = []


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed.append(what)


func _spawn(id: String) -> Node3D:
	var path: String = "res://levels/cinematics/film/%s.tscn" % id
	if not ResourceLoader.exists(path):
		_check(false, "no scene " + path)
		return null
	var shot := (load(path) as PackedScene).instantiate() as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(shot)
	return shot


func test_each_shot_is_the_scripted_length_and_waits() -> void:
	for id: String in LENGTHS:
		var shot := _spawn(id)
		if shot == null:
			continue
		var player := shot.get_node_or_null(^"AnimationPlayer") as AnimationPlayer
		_check(player != null and player.has_animation(&"shot"), id + " has no `shot` animation")
		_check(shot.find_children("*", "Camera3D", true, false).size() == 1, id + " does not have one camera")
		if player != null and player.has_animation(&"shot"):
			var length: float = player.get_animation(&"shot").length
			_check(is_equal_approx(length, LENGTHS[id]), "%s is %s s, wanted %s" % [id, length, LENGTHS[id]])
			_check(not player.is_playing() and player.autoplay.is_empty(), id + " plays by itself")
			player.play(&"shot")
			player.seek(LENGTHS[id], true)
			_check(is_equal_approx(float(shot.get(&"t")), LENGTHS[id]), id + " does not follow its animation")
		shot.free()


func test_the_flight_ends_dead_still_on_the_heart() -> void:
	var shot := _spawn("s11")
	if shot == null:
		return
	var camera := shot.get_node(^"Camera3D") as Camera3D
	shot.set(&"t", 1.0)
	var early: Vector3 = camera.global_position
	shot.set(&"t", 2.0)
	_check(early.distance_to(camera.global_position) > 30.0, "the camera is not flying fast")
	shot.set(&"t", 8.7)
	var arrived: Transform3D = camera.global_transform
	shot.set(&"t", 9.5)
	_check(arrived.is_equal_approx(camera.global_transform), "the camera still moves at the end")
	var to_heart: Vector3 = ((shot.get(&"_heart") as Vector3) - camera.global_position).normalized()
	_check(to_heart.angle_to(-camera.global_basis.z) < deg_to_rad(16.0), "the heart is not in the frame")
	shot.free()
