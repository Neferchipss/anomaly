extends RefCounted
## #2261: the gun's landing spring stays finite and settles on slow frames (0.2 s ticks, repeatedly).

const PLAYER := "res://player/player.tscn"
const SLOW_S := 0.2

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_landing_spring_settles_on_slow_frames() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var player := (load(PLAYER) as PackedScene).instantiate() as Node3D
	tree.root.add_child(player)
	await tree.physics_frame
	var anim: Node = player.get_node("Camera/MultiF/Anim")
	anim.call("_on_landed", &"fall", Vector3.ZERO, 1.2)
	for i: int in 200:
		var pose: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		anim.call("_pose_movement", pose, SLOW_S)
		var land: float = anim.get("_land")
		var vel: float = anim.get("_land_vel")
		if not is_finite(land) or not is_finite(vel) or not pose[0].is_finite() or not pose[1].is_finite():
			fail("landing spring blew up after %d slow frames" % (i + 1))
			break
	if not (absf(float(anim.get("_land"))) < 0.001 and absf(float(anim.get("_land_vel"))) < 0.01):
		fail("landing spring did not settle: _land %s, _land_vel %s" % [anim.get("_land"), anim.get("_land_vel")])
	tree.root.remove_child(player)
	player.free()
