extends RefCounted
## #2020: the Jackal Claw's entrance keeps the hero-shot contract the intro frame (#2019) plays:
## `HeroShot` root, camera `Shot`, one animation `hero` of 2.2 s, `plate_at`, the enemy ending at the
## origin facing -Z on a held pose, nothing under the floor, nothing left behind.

const PATH := "res://enemies/jackal_claw/hero_shot.tscn"
const CLAWS: Array[String] = ["Claw", "HowlerL", "HowlerR"]
const TARGET_S := 2.2
const REACH_M := 8.0
## A claw blade or sole may sink this far into the floor before it shows.
const FLOOR_SLACK_M := 0.05

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_contract_names_length_and_plate() -> void:
	var shot: Node3D = await _spawn()
	if shot == null:
		return
	if shot.name != &"HeroShot":
		fail("root is %s, not HeroShot" % shot.name)
	if not shot.get_node_or_null("Shot") is Camera3D:
		fail("no Camera3D named Shot")
	var player := shot.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if player == null or Array(player.get_animation_list()) != ["hero"]:
		fail("AnimationPlayer must hold exactly the animation `hero`")
	else:
		var length: float = player.get_animation(&"hero").length
		if absf(length - TARGET_S) > 0.3:
			fail("hero is %.2f s, target %.1f" % [length, TARGET_S])
		var plate: Variant = shot.get_meta(&"plate_at", null)
		if typeof(plate) != TYPE_FLOAT or plate <= 0.0 or plate >= length:
			fail("plate_at must be a float inside the shot, got %s" % str(plate))
		if player.current_animation != "hero":
			fail("the shot does not play by itself")
	_drop(shot)


func test_ends_at_origin_facing_forward_and_holds() -> void:
	var shot: Node3D = await _spawn()
	if shot == null:
		return
	var player := shot.get_node("AnimationPlayer") as AnimationPlayer
	player.seek(player.get_animation(&"hero").length, true)
	var claw := shot.get_node("Claw") as Node3D
	if claw.position.length() > 0.001 or claw.rotation.length() > 0.001:
		fail("the Claw ends at %s turned %s, not at the origin facing -Z" % [claw.position, claw.rotation])
	var skeleton: Skeleton3D = claw.call(&"get_skeleton")
	var held: Array[Transform3D] = _bones(skeleton)
	player.advance(1.0)
	await (Engine.get_main_loop() as SceneTree).process_frame
	var after: Array[Transform3D] = _bones(skeleton)
	for i: int in held.size():
		if not skeleton.get_bone_name(i).begins_with("hair") and not held[i].is_equal_approx(after[i]):
			fail("bone %s moves after the last frame" % skeleton.get_bone_name(i))
			break
	# A new pose, not the rest or a gameplay clip held: both hands end above the shoulders.
	for side: String in ["L", "R"]:
		var hand: float = skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + side)).origin.y
		var shoulder: float = skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_" + side)).origin.y
		if hand <= shoulder:
			fail("hand_%s ends at %.2f m, not raised over the shoulder (%.2f m)" % [side, hand, shoulder])
	_drop(shot)


func test_lands_on_all_fours_without_going_through_the_floor() -> void:
	var shot: Node3D = await _spawn()
	if shot == null:
		return
	var player := shot.get_node("AnimationPlayer") as AnimationPlayer
	var claw := shot.get_node("Claw") as Node3D
	var time: float = 0.5
	while time <= TARGET_S + 0.001:
		player.seek(time, true)
		var low: float = _lowest(claw)
		if low < -FLOOR_SLACK_M:
			fail("at %.2f s the body reaches %.2f m under the floor" % [time, -low])
			break
		time += 0.1
	player.seek(0.65, true)
	var skeleton: Skeleton3D = claw.call(&"get_skeleton")
	for bone: String in ["hand_L", "hand_R"]:
		var y: float = skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin.y
		if y > 0.35:
			fail("%s is %.2f m up after the landing, not down on all fours" % [bone, y])
	_drop(shot)


func test_stays_within_eight_metres_and_uses_claw_sounds() -> void:
	var shot: Node3D = await _spawn()
	if shot == null:
		return
	var player := shot.get_node("AnimationPlayer") as AnimationPlayer
	var animation: Animation = player.get_animation(&"hero")
	var time: float = 0.0
	while time <= animation.length:
		player.seek(time, true)
		for node_name: String in CLAWS + (["Shot"] as Array[String]):
			var at: Vector3 = (shot.get_node(node_name) as Node3D).position
			if at.length() > REACH_M:
				fail("%s is %.1f m out at %.2f s" % [node_name, at.length(), time])
		time += 0.1
	for mesh: Node in shot.get_node("Props").get_children():
		if (mesh as Node3D).position.length() > REACH_M:
			fail("a prop is past %.0f m" % REACH_M)
	var voiced: int = 0
	for track: int in animation.get_track_count():
		var target: Node = shot.get_node_or_null(NodePath(animation.track_get_path(track).get_concatenated_names()))
		if animation.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		if target == null:
			fail("method track %s has no node" % animation.track_get_path(track))
		elif target is AudioStreamPlayer:
			voiced += 1
			var file: String = (target as AudioStreamPlayer).stream.resource_path.get_file()
			if not file.begins_with("sfx_enemy_claw_"):
				fail("%s is not one of the Claw's sounds" % file)
	if voiced < 4:
		fail("only %d sounds on method tracks" % voiced)
	_drop(shot)


func test_leaves_nothing_behind() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var nodes: int = tree.get_node_count()
	var shot: Node3D = await _spawn()
	if shot == null:
		return
	for i: int in 10:
		await tree.process_frame
	shot.queue_free()
	await tree.process_frame
	await tree.process_frame
	if tree.get_node_count() != nodes:
		fail("%d nodes left in the tree after freeing the shot" % (tree.get_node_count() - nodes))


func _spawn() -> Node3D:
	if not ResourceLoader.exists(PATH):
		fail("%s does not exist" % PATH)
		return null
	var tree := Engine.get_main_loop() as SceneTree
	var shot: Node3D = (load(PATH) as PackedScene).instantiate()
	tree.root.add_child(shot)
	await tree.process_frame
	await tree.process_frame
	return shot


func _drop(shot: Node) -> void:
	shot.get_parent().remove_child(shot)
	shot.free()


func _bones(skeleton: Skeleton3D) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i: int in skeleton.get_bone_count():
		out.append(skeleton.get_bone_global_pose(i))
	return out


## Lowest skinned vertex of the body and claws (not the mane), in the shot's space.
func _lowest(claw: Node3D) -> float:
	var skeleton: Skeleton3D = claw.call(&"get_skeleton")
	var low: float = INF
	for part: String in ["body", "claw_l", "claw_r", "head"]:
		var mesh := claw.find_child(part, true, false) as MeshInstance3D
		var binds: Array[Transform3D] = []
		for i: int in mesh.skin.get_bind_count():
			var bone: int = mesh.skin.get_bind_bone(i)
			if not String(mesh.skin.get_bind_name(i)).is_empty():
				bone = skeleton.find_bone(mesh.skin.get_bind_name(i))
			binds.append(skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(i))
		var arrays: Array = mesh.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per: int = bones.size() / verts.size()
		for v: int in verts.size():
			var at := Vector3.ZERO
			for k: int in per:
				if weights[v * per + k] > 0.0:
					at += binds[bones[v * per + k]] * verts[v] * weights[v * per + k]
			low = minf(low, claw.position.y + at.y)
	return low
