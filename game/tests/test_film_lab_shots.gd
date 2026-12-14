extends RefCounted
## The opening film's lab shots (#2201): each is a scene with one camera and a `shot` animation of the script's
## length, nothing plays by itself, s07 needs no body to be seen, and s08a climbs amber, stops, then turns red.

const DIR := "res://levels/cinematics/film/"
const LENGTHS := {"s04": 5.0, "s07": 3.5, "s08a": 4.0}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn(id: String) -> Node3D:
	var packed := load(DIR + id + ".tscn") as PackedScene
	if packed == null:
		fail("missing shot " + id)
		return null
	var node := packed.instantiate() as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	return node


func _drop(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _seek(shot: Node3D, at: float) -> void:
	var player := shot.get_node("AnimationPlayer") as AnimationPlayer
	player.play(&"shot")
	player.pause()
	player.seek(at, true)


func test_each_shot_is_its_length_and_waits_to_be_started() -> void:
	for id: String in LENGTHS:
		var shot := _spawn(id)
		if shot == null:
			continue
		await (Engine.get_main_loop() as SceneTree).process_frame
		if shot.find_children("*", "Camera3D", true, false).size() != 1:
			fail("%s needs exactly one camera" % id)
		var player := shot.get_node("AnimationPlayer") as AnimationPlayer
		if player.is_playing():
			fail("%s plays by itself" % id)
		if not player.has_animation(&"shot"):
			fail("%s has no animation 'shot'" % id)
		elif not is_equal_approx(player.get_animation(&"shot").length, LENGTHS[id]):
			fail("%s is %s s, script says %s" % [id, player.get_animation(&"shot").length, LENGTHS[id]])
		else:
			var camera := shot.get_node("Camera") as Camera3D
			_seek(shot, 0.0)
			var from: Transform3D = camera.global_transform
			_seek(shot, LENGTHS[id])
			if camera.global_transform.is_equal_approx(from):
				fail("%s camera never moves" % id)
		_drop(shot)


func test_s08a_climbs_amber_stops_half_a_second_and_turns_red() -> void:
	var shot := _spawn("s08a")
	if shot == null:
		return
	await (Engine.get_main_loop() as SceneTree).process_frame
	var veins: ShaderMaterial = shot.get("_veins")
	var front: Array[float] = []
	var red: Array[float] = []
	for at: float in [0.0, 1.2, 2.1, 2.6, 4.0]:
		_seek(shot, at)
		front.append(veins.get_shader_parameter("front"))
		red.append(veins.get_shader_parameter("red_front"))
	if not (front[0] == 0.0 and front[1] > 0.0 and front[2] > front[1]):
		fail("amber does not climb: %s" % str(front))
	if not (is_equal_approx(front[2], front[3]) and red[2] == 0.0 and red[3] == 0.0):
		fail("no half second stop before the red: front %s red %s" % [front, red])
	if red[4] < front[4]:
		fail("the red does not cover the amber at the end: %s < %s" % [red[4], front[4]])
	_drop(shot)
