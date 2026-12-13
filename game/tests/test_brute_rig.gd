extends RefCounted
## The rigged Brute in the game (#1798): every clip is reached through `BruteVisual`'s public functions, each attack
## clip is at its impact pose on the frame the game deals the damage (when it did before the rig), and the broken
## drum and tank stay broken.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const BruteVisualScript := preload("res://enemies/brute/brute_visual.gd")

const DT := 1.0 / 60.0

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D

	var hits: Array[float] = []

	func apply_damage(amount: float, _source: Node = null) -> void:
		hits.append(amount)


func fail(msg: String) -> void:
	_failed.append(msg)


func _visual() -> BruteVisual:
	var tree := Engine.get_main_loop() as SceneTree
	var visual: BruteVisual = BruteVisualScript.new()
	tree.root.add_child(visual)
	return visual


func _step(visual: BruteVisual, seconds: float, speed: float = 0.0) -> void:
	for i: int in roundi(seconds / DT):
		visual.update_pose(DT, speed)


func _bone(visual: BruteVisual, bone: String) -> Vector3:
	var skeleton: Skeleton3D = visual.get_skeleton()
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _expect(visual: BruteVisual, clip: StringName, time_s: float, why: String) -> void:
	if visual.get_clip() != clip:
		fail("%s: expected the %s clip, got %s" % [why, clip, visual.get_clip()])
	elif time_s >= 0.0 and absf(visual.get_clip_time() - time_s) > 0.03:
		fail("%s: %s at %.3f s, expected %.3f" % [why, clip, visual.get_clip_time(), time_s])


## Idle <-> walk by speed, then every other clip from the function the AI calls.
func test_every_clip_is_reached_through_the_public_functions() -> void:
	var visual := _visual()
	await (Engine.get_main_loop() as SceneTree).process_frame
	var tree: AnimationTree = visual.get_animation_tree()
	if tree == null:
		fail("no AnimationTree")
		visual.queue_free()
		return

	_step(visual, 1.0, 0.0)
	_expect(visual, &"loco", -1.0, "standing")
	if float(tree.get(&"parameters/loco/blend_amount")) > 0.01:
		fail("standing still should show idle")
	var hoof_still: Vector3 = _bone(visual, "hoof_FL")
	_step(visual, 0.6, 1.0)
	if float(tree.get(&"parameters/loco/blend_amount")) < 0.99:
		fail("full speed should show walk")
	if _bone(visual, "hoof_FL").distance_to(hoof_still) < 0.1:
		fail("walking should move the legs")

	visual.trigger_hit_flash(false)
	_step(visual, DT)
	if not bool(tree.get(&"parameters/hit/active")):
		fail("a hit should lay hit_react over walking")
	_step(visual, 0.4)

	visual.set_spinup(0.5)
	_step(visual, DT)
	_expect(visual, &"gatling_sweep", 0.5, "half spun up")
	visual.set_firing(true, 0.6, 0.0)
	_step(visual, 1.0)
	_expect(visual, &"gatling_sweep", 2.0, "half way through the 2 s sweep")
	visual.cool_down()
	_step(visual, DT)
	_expect(visual, &"gatling_sweep", 3.0, "sweep over, recovering")
	_step(visual, 0.6)
	_expect(visual, &"loco", -1.0, "after the recovery")

	visual.set_backhand_tell(0.5)
	_step(visual, DT)
	_expect(visual, &"backhand", 0.35, "half the backhand tell")
	visual.clear_attack_pose()
	visual.set_stomp_tell(0.5, 4.0)
	_step(visual, DT)
	_expect(visual, &"stomp", 0.5, "half the stomp tell")
	visual.clear_attack_pose()
	visual.set_charge_windup(0.5)
	_step(visual, DT)
	_expect(visual, &"charge_windup", 0.3, "half the wind-up")
	visual.set_charge_windup(0.0)
	visual.set_charging(true)
	_step(visual, 0.2)
	_expect(visual, &"charge", 0.2, "running")
	visual.set_charging(false)
	_expect(visual, &"loco", -1.0, "charge over")

	visual.play_wall_stun(2.0)
	_step(visual, 1.0)
	_expect(visual, &"wall_stun", 1.0, "half the wall stun")
	visual.clear_attack_pose()
	_expect(visual, &"wall_stun", -1.0, "a stun is not an attack pose")
	_step(visual, 1.1)
	_expect(visual, &"loco", -1.0, "wall stun over")

	visual.play_stagger(3.0)
	_step(visual, 1.5)
	_expect(visual, &"stagger", -1.0, "holding a 3 s stagger")
	if visual.get_clip_time() < 5.0 / 30.0 - 0.01 or visual.get_clip_time() > 22.0 / 30.0 + 0.01:
		fail("a long stagger should stay in the clip's hold, at %.2f" % visual.get_clip_time())
	visual.end_stagger()
	_expect(visual, &"loco", -1.0, "stagger ended")

	var back_before: float = _bone(visual, "spine").y
	visual.play_death(false, 1.4)
	_step(visual, 1.1)
	_expect(visual, &"death", 46.0 / 30.0, "dead")
	if _bone(visual, "spine").y > back_before - 0.4:
		fail("death should put the Brute on the ground, spine only dropped %.2f" % (back_before - _bone(visual, "spine").y))
	visual.queue_free()


## The impact pose arrives with `progress` = 1, which is when `Brute` deals the damage.
func test_attack_poses_land_with_the_blow() -> void:
	var visual := _visual()
	await (Engine.get_main_loop() as SceneTree).process_frame
	_step(visual, 0.1)
	var hoof_rest: float = _bone(visual, "hoof_FL").y
	visual.set_stomp_tell(0.8, 4.0)
	_step(visual, 0.2)
	if _bone(visual, "hoof_FL").y < hoof_rest + 0.3:
		fail("at 80%% of the stomp tell the front hoof should be reared up, %.2f" % (_bone(visual, "hoof_FL").y - hoof_rest))
	visual.set_stomp_tell(1.0, 4.0)
	_step(visual, DT)
	_expect(visual, &"stomp", 1.0, "stomp at full progress")
	if _bone(visual, "hoof_FL").y > hoof_rest + 0.05:
		fail("the hooves should be down on the damage frame, %.2f up" % (_bone(visual, "hoof_FL").y - hoof_rest))
	visual.clear_attack_pose()
	visual.set_backhand_tell(1.0)
	_step(visual, DT)
	_expect(visual, &"backhand", 0.7, "backhand at full progress")
	visual.queue_free()


## The whole fight, run by the AI: the damage lands on the same physics frame as the tuning says, with the clip
## at its impact mark.
func test_attacks_hit_at_the_same_time_as_before() -> void:
	await _check_attack(&"start_backhand_now", Tune.data.brute_backhand_tell_s, &"backhand", 0.7, Vector3(0, 0, -2.5))
	await _check_attack(&"start_stomp_now", Tune.data.brute_stomp_tell_s, &"stomp", 1.0, Vector3(0, 0, -2.5))


func _check_attack(start: StringName, tell_s: float, clip: StringName, impact_s: float, at: Vector3) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var target := DummyTarget.new()
	target.position = at
	world.add_child(target)
	tree.root.add_child(world)
	var brute: Brute = BruteScene.instantiate()
	brute.ai_enabled = false
	world.add_child(brute)
	brute.set_target(target)
	await tree.physics_frame
	await tree.physics_frame
	brute.ai_enabled = true
	if not bool(brute.call(start)):
		fail("%s did not start" % start)
	var visual: BruteVisual = brute.get_visual()
	var spent: float = 0.0
	while target.hits.is_empty() and spent < tell_s + 1.0:
		await tree.physics_frame
		spent += brute.get_physics_process_delta_time()
	if target.hits.is_empty():
		fail("%s never hit" % clip)
	elif absf(spent - tell_s) > 0.05:
		fail("%s hit after %.3f s, expected %.3f" % [clip, spent, tell_s])
	_expect(visual, clip, impact_s, "%s on the damage frame" % clip)
	world.queue_free()
	await tree.process_frame


## The other two attacks: the first tracer leaves on the frame the spin-up ends, the charge starts running on the
## frame the wind-up ends, each with its clip at that mark.
func test_gatling_and_charge_start_on_time() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var target := DummyTarget.new()
	target.position = Vector3(0, 0, -12.0)
	tree.root.add_child(target)
	for attack: Array in [[&"start_gatling_now", &"gatling_fired", Tune.data.brute_gatling_spinup_s, &"gatling_sweep", 1.0],
			[&"start_charge_now", &"charge_started", Tune.data.brute_charge_windup_s, &"charge", 0.0]]:
		var brute: Brute = BruteScene.instantiate()
		brute.apply_gravity = false
		tree.root.add_child(brute)
		brute.set_target(target)
		if attack[0] == &"start_charge_now":
			brute.call(&"_on_drum_hitbox_broken", &"feed_drum")
			brute.set(&"_charge_cooldown_left", 99.0)
		brute.set(&"_cooldown_left", 99.0)
		if not bool(brute.call(attack[0])):
			fail("%s did not start" % attack[0])
		var seen: Array[bool] = [false]
		brute.connect(attack[1], func(_a: Variant, _b: Variant = null) -> void: seen[0] = true)
		var spent: float = 0.0
		while not seen[0] and spent < float(attack[2]) + 1.0:
			await tree.physics_frame
			spent += brute.get_physics_process_delta_time()
		# The first tracer goes out on the sweep's first tick, one frame after the spin-up.
		if absf(spent - float(attack[2])) > 0.06:
			fail("%s after %.3f s, expected %.3f" % [attack[1], spent, attack[2]])
		var visual: BruteVisual = brute.get_visual()
		if visual.get_clip() != attack[3] or absf(visual.get_clip_time() - float(attack[4])) > 0.08:
			fail("%s: clip %s at %.3f" % [attack[1], visual.get_clip(), visual.get_clip_time()])
		brute.queue_free()
		await tree.process_frame
	target.queue_free()


## The AI's stuns reach the clips: a stagger, and a charge into a wall.
func test_brute_stuns_play_their_clips() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var brute: Brute = BruteScene.instantiate()
	brute.ai_enabled = false
	tree.root.add_child(brute)
	await tree.process_frame
	var visual: BruteVisual = brute.get_visual()
	brute.apply_stagger(1.0)
	_expect(visual, &"stagger", -1.0, "apply_stagger")
	brute.end_stagger()
	_expect(visual, &"loco", -1.0, "end_stagger")
	brute.call(&"_end_charge", true)
	_expect(visual, &"wall_stun", -1.0, "a charge into a wall")
	brute.queue_free()


## Broken stays broken, whatever plays afterwards.
func test_drum_and_tank_stay_broken_through_the_clips() -> void:
	var visual := _visual()
	await (Engine.get_main_loop() as SceneTree).process_frame
	var drum := visual.find_child("feed_drum", true, false) as MeshInstance3D
	var tank := visual.find_child("rear_tank", true, false) as MeshInstance3D
	visual.break_drum()
	visual.detonate_tank()
	var stump: Mesh = drum.mesh
	var burst: Mesh = tank.mesh
	visual.play_stagger(1.0)
	_step(visual, 1.2)
	if drum.mesh != stump or tank.mesh != burst:
		fail("the broken parts came back")
	visual.queue_free()


## No clip may push any part of the Brute through the floor (the belly cloth once did, by a metre, in `charge` and
## `death`): every skinned vertex, posed as the engine skins it, 15 times a second through all eleven clips.
func test_no_clip_puts_the_mesh_through_the_floor() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var model: Node3D = BruteVisualScript.GLB_LOADER.new()
	model.set(&"glb_path", BruteVisualScript.GLB_PATH)
	tree.root.add_child(model)
	var player := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var clips: PackedStringArray = player.get_animation_list()
	if clips.size() < 11:
		fail("expected the eleven clips, got %s" % [clips])
	for clip: String in clips:
		var lowest: float = 0.0
		var where: String = ""
		player.play(clip)
		var length: float = player.get_animation(clip).length
		for step: int in ceili(length * 15.0) + 1:
			var time_s: float = minf(step / 15.0, length)
			player.seek(time_s, true)
			for node: Node in model.find_children("*", "MeshInstance3D", true, false):
				var mesh_at: float = _lowest_skinned_y(node as MeshInstance3D, skeleton)
				if mesh_at < lowest:
					lowest = mesh_at
					where = "%s at %.2f s" % [node.name, time_s]
		if lowest < -0.06:
			fail("%s: %.2f m through the floor (%s)" % [clip, -lowest, where])
	model.queue_free()
	await tree.process_frame


## Lowest point of a skinned mesh in the current pose (0 for a rigid one).
func _lowest_skinned_y(instance: MeshInstance3D, skeleton: Skeleton3D) -> float:
	var skin: Skin = instance.skin
	if skin == null:
		return 0.0
	var binds: Array[Transform3D] = []
	for i: int in skin.get_bind_count():
		var bone: int = skin.get_bind_bone(i)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(i))
		binds.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(i))
	var lowest: float = 0.0
	for surface: int in instance.mesh.get_surface_count():
		var arrays: Array = instance.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per_vertex: int = bones.size() / verts.size()
		for v: int in verts.size():
			var height: float = 0.0
			for k: int in per_vertex:
				var weight: float = weights[v * per_vertex + k]
				if weight > 0.0:
					height += weight * (binds[bones[v * per_vertex + k]] * verts[v]).y
			lowest = minf(lowest, height)
	return lowest
