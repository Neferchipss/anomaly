extends RefCounted
## #1846: the slam and whip-crack sounds play only for a hit that really lands, and on time.

const AudioScript := preload("res://audio/boss_audio.gd")
const CableScene := preload("res://enemies/boss/boss_cable.tscn")

## `boss_cable_lash_tell_s` 0.5 + `_swing_s` 0.3 + half of `_whip_s` 0.35.
const CRACK_AT_S := 0.975
const FRAME_S := 1.0 / 60.0

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_an_arm_destroyed_mid_slam_never_booms() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	var arm: Node3D = rig["arm"]
	arm.emit_signal(&"attack_started", &"slam")
	audio.step(0.5)
	arm.emit_signal(&"destroyed")
	audio.step(3.0)
	_check(audio.played == [&"slam_windup", &"arm_tear"], "torn arm still slammed: %s" % str(audio.played))
	_cleanup(rig)


func test_another_arms_slam_still_booms() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	var positions: Array[Vector3] = []
	audio.sound_played.connect(func(c: StringName, at: Vector3) -> void:
		if c == &"slam_impact":
			positions.append(at))
	(rig["arm"] as Node3D).emit_signal(&"attack_started", &"slam")
	(rig["arm2"] as Node3D).emit_signal(&"attack_started", &"slam")
	(rig["arm"] as Node3D).emit_signal(&"destroyed")
	audio.step(3.0)
	_check(positions.size() == 1, "expected one boom, got %d" % positions.size())
	_check(positions.size() == 1 and positions[0].distance_to((rig["arm2"] as Node3D).global_position) < 0.01,
		"the boom is not the surviving arm's: %s" % str(positions))
	_cleanup(rig)


func test_the_crack_waits_for_the_whip() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	(rig["cable"] as Node3D).emit_signal(&"lashed")
	audio.step(CRACK_AT_S - 0.02)
	_check(not (&"lash_crack" in audio.played), "crack came before the whip: %s" % str(audio.played))
	audio.step(0.04)
	_check(audio.played == [&"lash_chime", &"lash_crack"], "no crack mid-whip: %s" % str(audio.played))
	_cleanup(rig)


func test_the_crack_plays_while_the_real_cable_is_whipping() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	var cable: Node3D = CableScene.instantiate()
	(rig["controller"] as Node3D).add_child(cable)
	cable.set_process(false)
	audio.attach_part(cable)
	var states: Array[int] = []
	audio.sound_played.connect(func(c: StringName, _at: Vector3) -> void:
		if c == &"lash_crack":
			states.append(cable.get(&"state")))
	cable.call(&"lash", rig["arm"])
	for i: int in 120:
		cable.call(&"advance", FRAME_S)
		audio.step(FRAME_S)
	var whip: int = (cable.get_script() as Script).get_script_constant_map()["State"]["WHIP"]
	_check(states == [whip], "crack should play once, during the whip (%d): %s" % [whip, str(states)])
	_cleanup(rig)


func test_a_cable_cut_during_the_tell_never_cracks() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	var cable: Node3D = rig["cable"]
	cable.emit_signal(&"lashed")
	audio.step(0.2)
	cable.emit_signal(&"cut")
	audio.step(3.0)
	_check(audio.played == [&"lash_chime", &"cable_cut"], "cut cable still cracked: %s" % str(audio.played))
	_cleanup(rig)


func test_a_parried_lash_never_cracks() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	var cable: Node3D = rig["cable"]
	cable.emit_signal(&"lashed")
	audio.step(0.6)
	cable.emit_signal(&"lash_parried")
	audio.step(3.0)
	_check(audio.played == [&"lash_chime"], "parried lash still cracked: %s" % str(audio.played))
	_cleanup(rig)


func test_cutting_one_cable_keeps_the_others_crack() -> void:
	var rig := await _rig()
	var audio: AudioScript = rig["audio"]
	(rig["cable"] as Node3D).emit_signal(&"lashed")
	(rig["cable2"] as Node3D).emit_signal(&"lashed")
	(rig["cable"] as Node3D).emit_signal(&"cut")
	audio.step(3.0)
	_check(audio.played.count(&"lash_crack") == 1, "expected one crack: %s" % str(audio.played))
	_cleanup(rig)


# ---------------------------------------------------------------- scaffolding

func _rig() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	root.name = "BossController"
	var audio: AudioScript = AudioScript.new()
	var rig := {"controller": root, "audio": audio}
	for entry: Array in [["arm", Vector3(12, 4, 0)], ["arm2", Vector3(-12, 4, 0)]]:
		var arm := _stub(entry[1], [&"destroyed"])
		arm.add_user_signal("attack_started", [{"name": "kind", "type": TYPE_STRING_NAME}])
		rig[entry[0]] = arm
		root.add_child(arm)
	for entry: Array in [["cable", Vector3(-8, 18, 0)], ["cable2", Vector3(8, 18, 0)]]:
		var cable := _stub(entry[1], [&"cut", &"lashed", &"lash_parried"])
		rig[entry[0]] = cable
		root.add_child(cable)
	root.add_child(audio)
	tree.root.add_child(root)
	await tree.process_frame
	audio.set_process(false) # only `step()` moves the clock
	return rig


func _stub(at: Vector3, signals: Array) -> Node3D:
	var n := Node3D.new()
	n.position = at
	for signal_name: StringName in signals:
		n.add_user_signal(signal_name)
	return n


func _cleanup(rig: Dictionary) -> void:
	var root: Node = rig["controller"]
	root.get_parent().remove_child(root)
	root.free()
