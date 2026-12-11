extends RefCounted
## Headless tests for the rigged Piston Arm (Task #1006): the glb's clips follow the arm's own states
## (idle, slam, sweep, jab, retract, die), the joint weakpoint follows its bone, and the materials are
## the comic shader. The arm is stepped by hand so the timings are exact.

const ArmScene := preload("res://enemies/boss/boss_arm.tscn")
const STEP := 1.0 / 60.0

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D

	func apply_damage(_amount: float, _source: Node = null) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


func _make() -> Array:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame # the tree is not ready for children in the first frames of a lone run
	var root := Node3D.new()
	tree.root.add_child(root)
	var arm: BossArm = ArmScene.instantiate()
	arm.set_physics_process(false)
	root.add_child(arm)
	var target := DummyTarget.new()
	target.position = Vector3(0.0, 0.0, -9.0)
	root.add_child(target)
	arm.set_target(target)
	arm.set_active(true)
	return [root, arm]


func _step(arm: BossArm, seconds: float) -> void:
	for _i: int in int(round(seconds / STEP)):
		arm._physics_process(STEP)


func _clip(arm: BossArm) -> String:
	return arm._anim.assigned_animation


func test_glb_is_loaded_with_its_six_clips() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	if arm.skeleton == null or arm._anim == null or arm.joint_mesh == null or arm.fist_mesh == null:
		fail("the rigged glb did not load under Rig/Model")
	else:
		for clip: StringName in [&"idle", &"slam", &"sweep", &"jab", &"retract", &"die"]:
			if not arm._anim.has_animation(clip):
				fail("missing clip %s" % clip)
	(parts[0] as Node).free()


func test_each_attack_plays_its_own_clip_from_the_arms_timing() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	_step(arm, 0.1)
	if _clip(arm) != "idle":
		fail("idle arm plays %s, want idle" % _clip(arm))
	for kind: StringName in [&"slam", &"sweep", &"jab"]:
		arm.attack(kind)
		_step(arm, arm.tell_seconds(kind) * 0.5)
		if _clip(arm) != String(kind):
			fail("%s tell plays clip %s" % [kind, _clip(arm)])
		var half: float = arm._anim.current_animation_position
		var want: float = float(BossArm.CLIP_TELL_END[kind]) * 0.5
		if absf(half - want) > 0.05:
			fail("%s halfway through the tell is at clip %.2f s, want %.2f" % [kind, half, want])
		while arm.is_busy():
			_step(arm, 0.1)
	arm.retract()
	_step(arm, 0.5)
	if _clip(arm) != "retract":
		fail("retracting arm plays %s" % _clip(arm))
	(parts[0] as Node).free()


func test_tell_length_follows_the_game_not_the_clip() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	arm.attack(&"slam")
	var tell: float = arm.tell_seconds(&"slam")
	_step(arm, tell - 0.05)
	var pos: float = arm._anim.current_animation_position
	if pos > float(BossArm.CLIP_TELL_END[&"slam"]) or pos < float(BossArm.CLIP_TELL_END[&"slam"]) * 0.9:
		fail("slam just before the strike is at clip %.2f s" % pos)
	(parts[0] as Node).free()


func test_joint_weakpoint_follows_its_bone() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	var bone: int = arm.skeleton.find_bone(&"joint")
	if bone < 0:
		fail("no joint bone")
		(parts[0] as Node).free()
		return
	var attach: Node = arm.joint_hurtbox.get_parent().get_parent()
	if not attach is BoneAttachment3D or (attach as BoneAttachment3D).bone_name != &"joint":
		fail("the Joint is not on a BoneAttachment3D for the joint bone")
	arm.attack(&"slam")
	_step(arm, 1.1)
	await (Engine.get_main_loop() as SceneTree).process_frame # attachments follow on the skeleton's update
	var bone_world: Vector3 = arm.skeleton.to_global(arm.skeleton.get_bone_global_pose(bone).origin)
	if arm.joint_hurtbox.global_position.distance_to(bone_world) > 0.5:
		fail("joint hurtbox is %.2f m from its bone" % arm.joint_hurtbox.global_position.distance_to(bone_world))
	(parts[0] as Node).free()


func test_death_plays_die_and_the_joint_glow_goes_out() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	arm.kill_weakpoint()
	_step(arm, Tune.data.boss_arm_tear_fall_s + 0.2)
	if _clip(arm) != "die":
		fail("a torn arm plays %s, want die" % _clip(arm))
	var end: float = arm._anim.get_animation(&"die").length
	if absf(arm._anim.current_animation_position - end) > 0.05:
		fail("die ended at %.2f s of %.2f" % [arm._anim.current_animation_position, end])
	if float(arm._joint_mat.get_shader_parameter(&"emissive_energy")) > 0.01:
		fail("the torn joint still glows")
	(parts[0] as Node).free()


func test_materials_use_the_comic_shader_and_only_the_joint_is_amber() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	var amber := 0
	for mesh_node: MeshInstance3D in [arm.fist_mesh, arm.joint_mesh]:
		for i: int in mesh_node.mesh.get_surface_count():
			var mat := mesh_node.get_surface_override_material(i) as ShaderMaterial
			if mat == null or mat.shader != BossArm.COMIC_SHADER:
				fail("%s surface %d is not on the comic shader" % [mesh_node.name, i])
			elif mat.get_shader_parameter(&"emissive_enabled") == true:
				amber += 1
				if mesh_node != arm.joint_mesh:
					fail("amber glow on %s" % mesh_node.name)
	if amber != 1:
		fail("%d amber surfaces, want 1" % amber)
	(parts[0] as Node).free()
