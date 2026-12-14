extends RefCounted
## The reveal reel's shot list loads and names only things that exist, and the filmed player's mouse
## hand moves like a person's (task #2077).

const ShotList := preload("res://tools/reveal/shot_list.gd")
const Aim := preload("res://tools/reveal/reveal_aim.gd")
const CameraPath := preload("res://tools/reveal/reveal_path.gd")
const DIRECTOR_SCENE := "res://tools/reveal/reveal_director.tscn"

var _failed: Array[String] = []


func test_the_reel_is_eight_shots_from_changing_levels() -> void:
	var shots: Array = ShotList.load_shots()
	if shots.size() != 8:
		_failed.append("reveal.json has %d shots, the reel is eight" % shots.size())
	var levels: Dictionary = {}
	for shot: Variant in shots:
		levels[str((shot as Dictionary)["scene"]).get_base_dir()] = true
	if levels.size() < 4:
		_failed.append("the shots come from only %d level folders: the skies should change" % levels.size())


func test_every_scene_arena_hook_and_enemy_named_exists() -> void:
	for problem: String in ShotList.validate(ShotList.load_shots()):
		_failed.append(problem)


func test_a_wrong_list_is_reported() -> void:
	var bad: Array = [{
		"name": "bad", "scene": "res://levels/level1/l1_a2_windmill_basin.tscn", "arena": "no_such_arena",
		"seed": 1, "start_s": 0.0, "length_s": 12.0,
		"enemies": [{"id": "a", "type": "no_such_enemy"}],
		"player": [{"do": "engage", "who": ["b"]}, {"do": "grapple", "hook": "NoSuchHook"}],
	}]
	var found: String = "\n".join(ShotList.validate(bad))
	for wanted: String in ["no_such_arena", "no_such_enemy", "outside 4..8", "id 'b'", "NoSuchHook"]:
		if not found.contains(wanted):
			_failed.append("validate misses a bad list: no '%s' in %s" % [wanted, found])


func test_the_aim_flicks_overshoots_a_little_and_never_snaps() -> void:
	var aim := Aim.new()
	aim.setup(7, Vector2.ZERO)
	var fastest: float = 0.0
	var furthest_yaw: float = 0.0
	for i: int in range(90):
		var turn: Vector2 = aim.step(Vector2(60.0, 10.0), &"a", 1.0 / 60.0)
		fastest = maxf(fastest, turn.length())
		furthest_yaw = maxf(furthest_yaw, aim.angles.x)
	if fastest > Aim.MAX_SPEED_DEG_S / 60.0 + 0.5:
		_failed.append("a flick turns %.1f deg in one frame: it snaps" % fastest)
	if furthest_yaw <= 60.3 or furthest_yaw > 66.0:
		_failed.append("a 60 deg flick should overshoot a little, peaked at %.1f" % furthest_yaw)
	if aim.error_deg() > 0.6:
		_failed.append("the aim does not settle on its target: %.2f deg off" % aim.error_deg())


func test_the_free_camera_follows_its_curve() -> void:
	var keys: Array = [
		{"t": 0.0, "pos": [0, 0, 0], "look": [0, 0, -1]},
		{"t": 2.0, "pos": [4, 2, 0], "look": [4, 0, -1]},
	]
	var mid: Vector3 = CameraPath.sample(keys, 1.0)["pos"]
	var at_end: Vector3 = CameraPath.sample(keys, 9.0)["pos"]
	if mid.x <= 0.5 or mid.x >= 3.5:
		_failed.append("the camera curve is not between its keys: %s" % mid)
	if not at_end.is_equal_approx(Vector3(4, 2, 0)):
		_failed.append("the camera curve does not hold its last key: %s" % at_end)


func test_the_director_scene_loads() -> void:
	var node: Node = (load(DIRECTOR_SCENE) as PackedScene).instantiate()
	if node.get_script() == null or not (node.get_script() as GDScript).can_instantiate():
		_failed.append("the director does not parse")
	node.free()
