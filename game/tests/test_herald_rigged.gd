extends RefCounted
## The Herald wears the rigged runtime GLB (#1003): walks at 3.5 m/s without sliding, idles, casts
## its cables and winds up its 0.7 s horn blast through an AnimationTree; the crown hitbox follows
## the crown bone.

const HERALD_SCENE := preload("res://enemies/herald/herald.tscn")
const CLAW_SCENE := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const STEP := 1.0 / 60.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var herald: Node3D = HERALD_SCENE.instantiate()
	herald.set("ai_enabled", false)
	herald.set("apply_gravity", false)
	tree.root.add_child(herald)
	await tree.process_frame
	herald.set_physics_process(false) # the test drives the pose itself
	return herald


func _bone_pos(skeleton: Skeleton3D, bone: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _run(visual: Node3D, seconds: float, moving: float = 0.0) -> void:
	for i: int in int(round(seconds / STEP)):
		visual.call(&"update_pose", STEP, moving)


func test_rigged_glb_and_tree() -> void:
	var herald := await _spawn()
	var visual: Node3D = herald.call(&"get_visual")
	var model: Node3D = visual.call(&"get_model")
	if model == null or model.find_children("*", "Skeleton3D", true, false).is_empty():
		fail("the Herald should wear the rigged GLB with a skeleton")
	if visual.find_children("*", "AnimationTree", true, false).is_empty():
		fail("the visual should drive an AnimationTree")
	herald.queue_free()


func test_walk_at_real_speed_does_not_slide() -> void:
	var herald := await _spawn()
	var visual: Node3D = herald.call(&"get_visual")
	var skeletons := visual.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		fail("no skeleton")
		herald.queue_free()
		return
	var skel := skeletons[0] as Skeleton3D
	var speed: float = Tune.data.herald_walk_speed # 3.5 m/s
	herald.set("velocity", -herald.global_basis.z * speed)
	_run(visual, 1.0, 1.0)
	var prev: Vector3 = _bone_pos(skel, "foot_L")
	var floor_y: float = INF
	var samples: Array = []
	for i: int in 90:
		visual.call(&"update_pose", STEP, 1.0)
		var p: Vector3 = _bone_pos(skel, "foot_L")
		floor_y = minf(floor_y, p.y)
		samples.append([p.y, (p.z - prev.z) / STEP])
		prev = p
	var total: float = 0.0
	var n: int = 0
	for s: Array in samples:
		if float(s[0]) < floor_y + 0.01 and float(s[1]) > 0.0:
			total += float(s[1])
			n += 1
	# Planted feet move back (+Z) under the body at exactly the travel speed.
	if n == 0 or absf(total / maxi(n, 1) - speed) > 0.4:
		fail("planted foot moves %.2f m/s under the body, the Herald walks at %.2f" % [total / maxi(n, 1), speed])
	herald.queue_free()


func test_blast_tell_and_cast_pose() -> void:
	var herald := await _spawn()
	var visual: Node3D = herald.call(&"get_visual")
	var skeletons := visual.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		fail("no skeleton")
		herald.queue_free()
		return
	var skel := skeletons[0] as Skeleton3D
	_run(visual, 0.5)
	var head0: Vector3 = _bone_pos(skel, "head")
	var hand0: Vector3 = _bone_pos(skel, "hand_L")
	var tell: float = Tune.data.herald_blast_tell_s # 0.7 s
	visual.call(&"set_blast_lean", true)
	var elapsed: float = 0.0
	while elapsed < tell:
		elapsed += STEP
		visual.call(&"set_blast_progress", elapsed / tell)
		visual.call(&"update_pose", STEP, 0.0)
	var head_up: Vector3 = _bone_pos(skel, "head")
	var hand_up: Vector3 = _bone_pos(skel, "hand_L")
	if head_up.z - head0.z < 0.2:
		fail("wind-up should rear the head back, moved %.2f m" % (head_up.z - head0.z))
	if absf(hand_up.x) - absf(hand0.x) < 0.3:
		fail("wind-up should spread the arms, moved %.2f m" % (absf(hand_up.x) - absf(hand0.x)))
	visual.call(&"set_blast_lean", false)
	visual.call(&"play_blast")
	_run(visual, 0.15)
	if _bone_pos(skel, "head").z - head0.z > -0.1:
		fail("the blast should throw the head forward, at %.2f" % (_bone_pos(skel, "head").z - head0.z))
	_run(visual, 1.5)
	if _bone_pos(skel, "head").distance_to(head0) > 0.15:
		fail("the pose should recover to idle after the blast")
	visual.call(&"play_cast")
	_run(visual, 0.25)
	if _bone_pos(skel, "hand_L").z - hand0.z > -0.25:
		fail("the cast should throw the hand forward, moved %.2f m" % (_bone_pos(skel, "hand_L").z - hand0.z))
	herald.queue_free()


func test_cable_attaches_casts_and_crown_hitbox_follows() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var herald := await _spawn()
	var claw: Node3D = CLAW_SCENE.instantiate()
	claw.position = Vector3(4.0, 0.0, 0.0)
	tree.root.add_child(claw)
	await tree.process_frame
	claw.set_physics_process(false)
	var visual: Node3D = herald.call(&"get_visual")
	herald.call(&"refresh_cables_now")
	if int(herald.call(&"get_cable_count")) != 1:
		fail("the cable should still attach to an ally")
	if not bool(visual.call(&"is_casting")):
		_run(visual, STEP)
		if not bool(visual.call(&"is_casting")):
			fail("attaching a cable should play the cast")
	var hitbox: Node3D = herald.call(&"get_crown_hitbox")
	visual.call(&"set_blast_lean", true)
	visual.call(&"set_blast_progress", 1.0)
	_run(visual, 0.3)
	var centre: Vector3 = visual.call(&"get_crown_world_position")
	if hitbox.global_position.distance_to(centre) > 0.05:
		fail("crown hitbox is not on the posed crown")
	if absf(centre.z - herald.global_position.z) < 0.15:
		fail("the crown should move back with the wind-up, z %.2f" % centre.z)
	herald.queue_free() # before the ally, so it can drop its cable
	claw.queue_free()
