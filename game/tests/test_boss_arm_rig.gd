extends RefCounted
## Headless tests for the Piston Arm's clips (#1006): the arm seeks `piston_arm.glb`'s slam, sweep and
## jab from its own attack clock, the fist is where each blow lands at the moment it lands, and the
## weakpoint (`Joint`) and parry tell (`Fist`) ride the moving knuckle. The arm is stepped by hand.

const ArmScene := preload("res://enemies/boss/boss_arm.tscn")
const GLB := preload("res://art/enemies/boss/piston_arm.glb")
const STEP := 1.0 / 60.0

var _failed: Array[String] = []


class DummyParry:
	extends Node
	var parry_it: bool = false

	func receive_attack(attack: Node, target: Node, _from: Vector3) -> void:
		if parry_it:
			attack.parried.emit(target)
		else:
			attack.land(target, attack.damage, attack.attacker)


class DummyTarget:
	extends Node3D
	var arm: BossArm
	## The fist's place (world space) each time the target was hurt.
	var fist_at_hit: Array[Vector3] = []

	func _init() -> void:
		var abilities := Node.new()
		abilities.name = "Abilities"
		var parry := DummyParry.new()
		parry.name = "Parry"
		abilities.add_child(parry)
		add_child(abilities)

	func apply_damage(_amount: float, _source: Node = null) -> void:
		fist_at_hit.append(arm.fist_node.global_position)


func fail(msg: String) -> void:
	_failed.append(msg)


func _make(target_pos: Vector3, arm_pos := Vector3.ZERO) -> Array:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	tree.root.add_child(root)
	var arm: BossArm = ArmScene.instantiate()
	arm.set_physics_process(false)
	arm.position = arm_pos
	var boss := Node3D.new() # the arm skips its own boss's bodies when it looks for the floor
	root.add_child(boss)
	boss.add_child(arm)
	var target := DummyTarget.new()
	target.arm = arm
	target.position = target_pos
	root.add_child(target)
	arm.set_target(target)
	if not arm.is_inside_tree():
		await tree.process_frame
	arm.set_active(true)
	_step(arm, 3.0) # out of the wall
	# the floor the player stands on: the sweep and the slam circle are measured from it (#1570)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	root.add_child(floor_body)
	for _i: int in 2: # a ray finds a new body only after a physics step
		await tree.physics_frame
	return [root, arm, target]


func _step(arm: BossArm, seconds: float) -> void:
	for _i: int in int(round(seconds / STEP)):
		arm._physics_process(STEP)


## Times in each clip where the knuckle bone is highest, lowest, furthest left / right / forward.
func _clip_extremes(clip: StringName) -> Dictionary:
	var model: Node3D = GLB.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var skel: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var bone: int = skel.find_bone("knuckle")
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.play(clip)
	var length: float = anim.get_animation(clip).length
	var best := {"max_y": [-INF, 0.0], "min_y": [INF, 0.0], "min_x": [INF, 0.0], "max_x": [-INF, 0.0], "min_z": [INF, 0.0]}
	var t := 0.0
	while t <= length:
		anim.seek(t, true)
		var p: Vector3 = skel.get_bone_global_pose(bone).origin
		if p.y > best["max_y"][0]: best["max_y"] = [p.y, t]
		if p.y < best["min_y"][0]: best["min_y"] = [p.y, t]
		if p.x < best["min_x"][0]: best["min_x"] = [p.x, t]
		if p.x > best["max_x"][0]: best["max_x"] = [p.x, t]
		if p.z < best["min_z"][0]: best["min_z"] = [p.z, t]
		t += 0.01
	model.free()
	var times := {}
	for key: String in best:
		times[key] = best[key][1]
	return times


func _near(got: float, want: float, what: String) -> void:
	if absf(got - want) > 0.06:
		fail("%s is at %.2f s in the glb, the arm uses %.2f s" % [what, got, want])


func test_clip_marks_match_the_glb() -> void:
	var slam: Dictionary = _clip_extremes(&"slam")
	_near(slam["max_y"], BossArm.CLIP_TELL_END[&"slam"], "slam wind-up peak")
	_near(slam["min_y"], BossArm.CLIP_HIT[&"slam"], "slam impact")
	var sweep: Dictionary = _clip_extremes(&"sweep")
	_near(sweep["min_x"], BossArm.CLIP_TELL_END[&"sweep"], "sweep wind-up (far left)")
	_near(sweep["max_x"], BossArm.CLIP_HIT[&"sweep"], "sweep swing end (far right)")
	var jab: Dictionary = _clip_extremes(&"jab")
	_near(jab["max_y"], BossArm.CLIP_TELL_END[&"jab"], "jab cock-back")
	_near(jab["min_z"], BossArm.CLIP_HIT[&"jab"], "jab full reach")


func test_attacks_play_their_clips() -> void:
	for kind: StringName in [&"slam", &"sweep", &"jab"]:
		var parts: Array = await _make(Vector3(0.0, 0.0, -9.0))
		var arm: BossArm = parts[1]
		arm.attack(kind)
		_step(arm, arm.tell_seconds(kind) * 0.5)
		var anim: AnimationPlayer = arm.model.find_children("*", "AnimationPlayer", true, false)[0]
		if anim.assigned_animation != String(kind):
			fail("%s tell plays clip '%s'" % [kind, anim.assigned_animation])
		var mid: float = anim.current_animation_position
		if absf(mid - float(BossArm.CLIP_TELL_END[kind]) * 0.5) > 0.05:
			fail("%s tell halfway is at %.2f s of the clip, want %.2f" % [kind, mid, float(BossArm.CLIP_TELL_END[kind]) * 0.5])
		(parts[0] as Node).free()


func test_slam_fist_lands_on_the_circle() -> void:
	for spot: Vector3 in [Vector3(0.0, 0.0, -9.0), Vector3(6.0, 0.0, -14.0), Vector3(-4.0, 0.0, -4.0)]:
		var parts: Array = await _make(spot)
		var arm: BossArm = parts[1]
		var target: DummyTarget = parts[2]
		arm.attack(&"slam")
		_step(arm, 2.0)
		if target.fist_at_hit.size() != 1:
			fail("slam at %s hit %d times" % [spot, target.fist_at_hit.size()])
		else:
			var fist: Vector3 = target.fist_at_hit[0]
			var centre: Vector3 = arm.circle.global_position
			var off := Vector2(fist.x - centre.x, fist.z - centre.z).length()
			if off > 1.0 or fist.y < centre.y or fist.y > centre.y + 2.0:
				fail("slam at %s: fist landed at %s, circle at %s" % [spot, fist, centre])
		(parts[0] as Node).free()


func test_jab_fist_lands_on_the_target() -> void:
	for spot: Vector3 in [Vector3(0.0, 0.0, -9.0), Vector3(5.0, 0.0, -12.0), Vector3(-7.0, -3.0, -10.0)]:
		var parts: Array = await _make(spot)
		var arm: BossArm = parts[1]
		var target: DummyTarget = parts[2]
		arm.attack(&"jab")
		_step(arm, 1.0)
		if target.fist_at_hit.size() != 1:
			fail("jab at %s hit %d times" % [spot, target.fist_at_hit.size()])
		else:
			var aim: Vector3 = spot + Vector3(0.0, BossArm.JAB_AIM_UP_M, 0.0)
			if target.fist_at_hit[0].distance_to(aim) > 1.0:
				fail("jab at %s: fist landed at %s" % [spot, target.fist_at_hit[0]])
		(parts[0] as Node).free()


## The sweep hurts a grounded target as the swing crosses it: the fist must be passing it then, low
## enough that a jump clears it.
func test_sweep_fist_crosses_the_target_when_it_hits() -> void:
	# the last arm is mounted 3 m up, as on the boss: the fist still runs along the player's floor
	for case: Array in [[Vector3(0.0, 0.0, -9.0), Vector3.ZERO], [Vector3(7.0, 0.0, -8.0), Vector3.ZERO],
			[Vector3(-9.0, 0.0, -6.0), Vector3.ZERO], [Vector3(4.0, 0.0, -10.0), Vector3(0.0, 3.0, 0.0)]]:
		var spot: Vector3 = case[0]
		var parts: Array = await _make(spot, case[1])
		var arm: BossArm = parts[1]
		var target: DummyTarget = parts[2]
		arm.attack(&"sweep")
		_step(arm, 3.0)
		if target.fist_at_hit.size() != 1:
			fail("sweep at %s hit %d times" % [spot, target.fist_at_hit.size()])
		else:
			var fist: Vector3 = target.fist_at_hit[0]
			var mount: Vector3 = case[1]
			var fist_flat := Vector3(fist.x - mount.x, 0.0, fist.z - mount.z)
			var target_flat := Vector3(spot.x - mount.x, 0.0, spot.z - mount.z)
			var gap_deg: float = rad_to_deg(fist_flat.angle_to(target_flat))
			if gap_deg > 10.0:
				fail("sweep at %s: fist was %.0f deg off the target when it hit" % [spot, gap_deg])
			if fist.y < spot.y or fist.y > spot.y + Tune.data.boss_arm_sweep_height_m:
				fail("sweep fist ran %.2f m high, the hit is under %.2f m" % [fist.y, Tune.data.boss_arm_sweep_height_m])
		(parts[0] as Node).free()


func test_weakpoint_and_parry_tell_ride_the_hand() -> void:
	var parts: Array = await _make(Vector3(0.0, 0.0, -9.0))
	var arm: BossArm = parts[1]
	var rest_joint: Vector3 = arm.joint_node.position
	arm.attack(&"jab")
	_step(arm, arm.tell_seconds(&"jab") - STEP) # cocked back at the end of the tell
	var skel: Skeleton3D = arm.model.find_children("*", "Skeleton3D", true, false)[0]
	var knuckle: Vector3 = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("knuckle"))).origin
	if arm.joint_node.global_position.distance_to(knuckle) > 0.6:
		fail("the Joint is %.2f m from the knuckle bone" % arm.joint_node.global_position.distance_to(knuckle))
	if arm.joint_node.position.distance_to(rest_joint) < 2.0:
		fail("the Joint stayed put while the jab cocked back")
	if arm.parry_tell.global_position.distance_to(knuckle) > 1.5:
		fail("the parry tell is %.2f m from the knuckle" % arm.parry_tell.global_position.distance_to(knuckle))
	if arm.parry_tell.get_parent() != arm.fist_node:
		fail("the parry tell left the Fist")
	(parts[0] as Node).free()
