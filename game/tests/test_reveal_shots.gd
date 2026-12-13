extends RefCounted
## The reveal reel's shot list loads and names only things that exist, and the filmed player's mouse
## hand moves like a person's (task #2077).

const ShotList := preload("res://tools/reveal/shot_list.gd")
const Aim := preload("res://tools/reveal/reveal_aim.gd")
const CameraPath := preload("res://tools/reveal/reveal_path.gd")
const Director := preload("res://tools/reveal/reveal_director.gd")


func run(_tree: SceneTree) -> Array[String]:
	var failures: Array[String] = []
	var shots: Array = ShotList.load_shots()
	if shots.size() != 8:
		failures.append("reveal.json has %d shots, the reel is eight" % shots.size())
	for problem: String in ShotList.validate(shots):
		failures.append(problem)

	var levels: Dictionary = {}
	for shot: Variant in shots:
		levels[str((shot as Dictionary)["scene"]).get_base_dir()] = true
	if levels.size() < 4:
		failures.append("the shots come from only %d level folders: the skies should change" % levels.size())

	_check_validation_catches(failures)
	_check_aim(failures)
	_check_path(failures)
	if Director == null:
		failures.append("the director does not parse")
	return failures


func _check_validation_catches(failures: Array[String]) -> void:
	var bad: Array = [{
		"name": "bad", "scene": "res://levels/level1/l1_a2_windmill_basin.tscn", "arena": "no_such_arena",
		"seed": 1, "start_s": 0.0, "length_s": 12.0,
		"enemies": [{"id": "a", "type": "no_such_enemy"}],
		"player": [{"do": "engage", "who": ["b"]}],
	}]
	var found: String = "\n".join(ShotList.validate(bad))
	for wanted: String in ["no_such_arena", "no_such_enemy", "outside 4..8", "id 'b'"]:
		if not found.contains(wanted):
			failures.append("validate misses a bad list: no '%s' in %s" % [wanted, found])


func _check_aim(failures: Array[String]) -> void:
	var aim := Aim.new()
	aim.setup(7, Vector2.ZERO)
	var wanted := Vector2(60.0, 10.0)
	var fastest: float = 0.0
	var furthest_yaw: float = 0.0
	for i: int in range(90):
		var turn: Vector2 = aim.step(wanted, &"a", 1.0 / 60.0)
		fastest = maxf(fastest, turn.length())
		furthest_yaw = maxf(furthest_yaw, aim.angles.x)
	if fastest > Aim.MAX_SPEED_DEG_S / 60.0 + 0.5 or fastest > 20.0:
		failures.append("a flick jumps %.1f deg in one frame: it snaps" % fastest)
	if furthest_yaw <= 60.3 or furthest_yaw > 66.0:
		failures.append("a 60 deg flick should overshoot a little, peaked at %.1f" % furthest_yaw)
	if aim.error_deg() > 0.6:
		failures.append("the aim does not settle on its target: %.2f deg off" % aim.error_deg())


func _check_path(failures: Array[String]) -> void:
	var keys: Array = [
		{"t": 0.0, "pos": [0, 0, 0], "look": [0, 0, -1]},
		{"t": 2.0, "pos": [4, 2, 0], "look": [4, 0, -1]},
	]
	var mid: Dictionary = CameraPath.sample(keys, 1.0)
	var at_end: Dictionary = CameraPath.sample(keys, 9.0)
	if (mid["pos"] as Vector3).x <= 0.5 or (mid["pos"] as Vector3).x >= 3.5:
		failures.append("the camera curve is not between its keys: %s" % mid["pos"])
	if not (at_end["pos"] as Vector3).is_equal_approx(Vector3(4, 2, 0)):
		failures.append("the camera curve does not hold its last key: %s" % at_end["pos"])
