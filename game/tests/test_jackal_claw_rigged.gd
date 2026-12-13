extends RefCounted
## The Jackal Claw in game is the rigged, animated glb (#955): an AnimationTree driven by the old
## visual hooks, tells on the claw bones and one spring-bone chain per mane lock.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.set("apply_gravity", false)
	tree.root.add_child(claw)
	await tree.process_frame
	claw.set_physics_process(false)
	return claw


func _free(claw: Node3D) -> void:
	claw.get_parent().remove_child(claw)
	claw.free()


func _step(visual: Node, speed_ratio: float, seconds: float) -> void:
	for _i: int in roundi(seconds * 60.0):
		visual.call(&"update_pose", 1.0 / 60.0, speed_ratio)


func test_rigged_model_bones_and_mane() -> void:
	var claw: Node3D = await _spawn()
	var visual: Node = claw.get_node(^"VisualRoot")
	var tree := visual.find_child("AnimationTree", true, false) as AnimationTree
	var skeleton := visual.find_child("Skeleton3D", true, false) as Skeleton3D
	if tree == null or skeleton == null:
		fail("the visual should drive an AnimationTree over the rigged skeleton")
		_free(claw)
		return
	for pair: Array in [["get_right_claw_tell_anchor", "hand_R"], ["get_left_claw_tell_anchor", "hand_L"]]:
		var anchor: Node3D = visual.call(pair[0]) as Node3D
		var bone := anchor.get_parent() as BoneAttachment3D
		if bone == null or bone.bone_name != pair[1]:
			fail("%s should ride a BoneAttachment3D on %s" % [pair[0], pair[1]])
	var hair := skeleton.find_child("Mane", false, false) as SpringBoneSimulator3D
	if hair == null or hair.setting_count != 17:
		fail("the mane needs one SpringBoneSimulator3D setting per lock (17)")
	else:
		for i: int in 17:
			if hair.get_root_bone_name(i) != "hair_%02d_1" % i or hair.get_end_bone_name(i) != "hair_%02d_3" % i:
				fail("lock %d chain is %s..%s" % [i, hair.get_root_bone_name(i), hair.get_end_bone_name(i)])
	_free(claw)


func test_hooks_drive_the_animation() -> void:
	var claw: Node3D = await _spawn()
	var visual: Node = claw.get_node(^"VisualRoot")
	if not visual.has_method(&"get_animation_state"):
		fail("the visual has no animation state")
		_free(claw)
		return
	var tree := visual.call(&"get_animation_tree") as AnimationTree
	var run_speed: float = Tune.data.jackal_claw_run_speed

	_step(visual, 1.0, 0.5)
	var scale: float = tree.get(&"parameters/run_speed/scale")
	if absf(scale - run_speed / 2.475) > 0.01:
		fail("run time scale should be speed / travel_mps = %.2f, got %.2f" % [run_speed / 2.475, scale])
	if float(tree.get(&"parameters/loco/blend_amount")) < 0.95:
		fail("full speed should blend to the run clip")
	_step(visual, 0.0, 1.0)
	if float(tree.get(&"parameters/loco/blend_amount")) > 0.05:
		fail("standing still should blend to idle")

	# The clip's own frames (30 fps): swipe 1 tell 4-19, strike from 19; swipe 2 tell 31-46, strike from 46.
	for swipe: Array in [[1, 4.0, 19.0], [2, 31.0, 46.0]]:
		visual.call(&"set_swipe_tell", true, swipe[0], 0.5)
		visual.call(&"update_pose", 1.0 / 60.0, 0.0)
		var tell_t: float = visual.call(&"get_attack_time")
		if visual.call(&"get_animation_state") != &"attack" or absf(tell_t - (swipe[1] + 7.5) / 30.0) > 0.001:
			fail("swipe %d half tell should seek claw_combo to %.3f, got %.3f" % [swipe[0], (swipe[1] + 7.5) / 30.0, tell_t])
		if not visual.call(&"is_tell_visible"):
			fail("swipe %d tell should be cyan" % swipe[0])
		visual.call(&"set_swipe_strike", true, swipe[0], 0.0)
		visual.call(&"update_pose", 1.0 / 60.0, 0.0)
		var strike_t: float = visual.call(&"get_attack_time")
		if absf(strike_t - swipe[2] / 30.0) > 0.001:
			fail("swipe %d strike should start at %.3f, got %.3f" % [swipe[0], swipe[2] / 30.0, strike_t])
		visual.call(&"set_swipe_strike", false, swipe[0], 0.0)
	# The recovery plays out, then locomotion returns.
	_step(visual, 0.0, 0.1)
	if visual.call(&"get_animation_state") != &"attack":
		fail("the follow-through should play after the second strike")
	_step(visual, 0.0, 1.0)
	if visual.call(&"get_animation_state") != &"loco":
		fail("locomotion should return after the combo, got %s" % visual.call(&"get_animation_state"))

	visual.call(&"set_staggered", true)
	_step(visual, 0.0, 0.1)
	if visual.call(&"get_animation_state") != &"stagger":
		fail("a parry should play the stagger clip")
	visual.call(&"set_staggered", false)
	_step(visual, 0.0, 0.1)
	visual.call(&"trigger_hit_flash", false)
	visual.call(&"update_pose", 1.0 / 60.0, 0.0)
	if not tree.get(&"parameters/hit/active"):
		fail("a hit in locomotion should fire the hit_react one-shot")
	_free(claw)


func test_both_deaths() -> void:
	for by_weakpoint: bool in [false, true]:
		var claw: Node3D = await _spawn()
		var visual: Node = claw.get_node(^"VisualRoot")
		if not visual.has_method(&"get_animation_state"):
			fail("the visual has no animation state")
			_free(claw)
			return
		var skeleton := visual.find_child("Skeleton3D", true, false) as Skeleton3D
		var head: int = skeleton.find_bone("head")
		var height: float = skeleton.get_bone_global_pose(head).origin.y
		visual.call(&"play_death", by_weakpoint)
		_step(visual, 0.0, Tune.data.enemy_death_cleanup_delay_s - 0.1)
		var want: StringName = &"death_weakpoint" if by_weakpoint else &"death"
		if visual.call(&"get_animation_state") != want:
			fail("expected %s, got %s" % [want, visual.call(&"get_animation_state")])
		var fallen: float = skeleton.get_bone_global_pose(head).origin.y
		if fallen > height * 0.5:
			fail("%s should put the head near the floor before the body is freed (%.2f -> %.2f)" % [want, height, fallen])
		_free(claw)
