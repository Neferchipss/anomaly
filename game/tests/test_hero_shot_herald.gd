extends RefCounted
## #2024: the Herald's entrance keeps the hero-shot contract the intro frame (#2019) plays:
## `HeroShot` root, camera `Shot`, one animation `hero` of 5.0 s, `plate_at`, the enemy at the origin
## facing -Z on a held pose, nothing under the floor, nothing left behind. It starts folded, rises,
## and opens its horns one at a time.

const PATH := "res://enemies/herald/hero_shot.tscn"
const TARGET_S := 5.0
const REACH_M := 8.0
## A stilt plate or cable may sink this far into the floor before it shows.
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
		var animation: Animation = player.get_animation(&"hero")
		if absf(animation.length - TARGET_S) > 0.3:
			fail("hero is %.2f s, target %.1f" % [animation.length, TARGET_S])
		if animation.loop_mode != Animation.LOOP_NONE:
			fail("hero loops, it must hold its last pose")
		var plate: Variant = shot.get_meta(&"plate_at", null)
		if typeof(plate) != TYPE_FLOAT or plate <= 0.0 or plate >= animation.length:
			fail("plate_at must be a float inside the shot, got %s" % str(plate))
		if player.current_animation != "hero":
			fail("the shot does not play by itself")
	_drop(shot)


func test_folds_rises_and_holds_at_the_origin() -> void:
	var shot: Node3D = await _spawn()
	if shot == null:
		return
	var player := shot.get_node("AnimationPlayer") as AnimationPlayer
	var herald := shot.get_node("Herald") as Node3D
	var skeleton := herald.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var rest_hips: float = skeleton.get_bone_global_rest(skeleton.find_bone("hips")).origin.y
	player.seek(0.0, true)
	var folded: float = _height(skeleton, "hips")
	if folded > rest_hips - 0.7:
		fail("starts with the hips at %.2f m, not folded (rest %.2f)" % [folded, rest_hips])
	player.seek(2.15, true)
	var tall: float = _height(skeleton, "hips")
	if tall < rest_hips + 0.1:
		fail("never rises past its walking height: hips %.2f m (rest %.2f)" % [tall, rest_hips])
	player.seek(TARGET_S, true)
	if herald.position.length() > 0.001 or herald.rotation.length() > 0.001:
		fail("the Herald ends at %s turned %s, not at the origin facing -Z" % [herald.position, herald.rotation])
	# the blast's pose: fists flung out past the elbows' rest width
	for side: String in ["L", "R"]:
		var hand: int = skeleton.find_bone("hand_" + side)
		var out: float = absf(skeleton.get_bone_global_pose(hand).origin.x)
		if out <= absf(skeleton.get_bone_global_rest(hand).origin.x):
			fail("hand_%s ends %.2f m out, not flung wider than at rest" % [side, out])
	var held: Array[Transform3D] = _bones(skeleton)
	player.advance(1.0)
	await (Engine.get_main_loop() as SceneTree).process_frame
	var after: Array[Transform3D] = _bones(skeleton)
	for i: int in held.size():
		if not held[i].is_equal_approx(after[i]):
			fail("bone %s moves after the last frame" % skeleton.get_bone_name(i))
			break
	_drop(shot)


func test_horns_open_one_by_one() -> void:
	var shot: Node3D = await _spawn()
	if shot == null:
		return
	var player := shot.get_node("AnimationPlayer") as AnimationPlayer
	var horns: Array[Node3D] = shot.call(&"get_horns")
	if horns.size() < 6:
		fail("the crown is in %d pieces, not separate horns" % horns.size())
	var opened_counts: Dictionary = {}
	var time: float = 0.0
	while time <= TARGET_S + 0.001:
		player.seek(time, true)
		var open: int = 0
		for horn: Node3D in horns:
			if horn.basis.get_scale().x > 0.95:
				open += 1
		opened_counts[open] = true
		if time < 2.8 and open != 0:
			fail("%d horns are open at %.2f s, before the crown opens" % [open, time])
			break
		time += 1.0 / 30.0
	if opened_counts.size() < 5:
		fail("the horns open in %d steps, not one by one" % opened_counts.size())
	player.seek(TARGET_S, true)
	for horn: Node3D in horns:
		if not horn.basis.is_equal_approx(Basis.IDENTITY * horn.get_meta(&"open").basis):
			fail("%s does not end fully open" % horn.name)
	_drop(shot)


func test_never_goes_through_the_floor() -> void:
	var shot: Node3D = await _spawn()
	if shot == null:
		return
	var player := shot.get_node("AnimationPlayer") as AnimationPlayer
	var herald := shot.get_node("Herald") as Node3D
	var time: float = 0.0
	while time <= TARGET_S + 0.001:
		player.seek(time, true)
		var low: float = _lowest(herald)
		if low < -FLOOR_SLACK_M:
			fail("at %.2f s the body reaches %.2f m under the floor" % [time, -low])
			break
		time += 0.1
	_drop(shot)


func test_stays_within_eight_metres_and_uses_herald_sounds() -> void:
	var shot: Node3D = await _spawn()
	if shot == null:
		return
	var player := shot.get_node("AnimationPlayer") as AnimationPlayer
	var animation: Animation = player.get_animation(&"hero")
	var time: float = 0.0
	while time <= animation.length:
		player.seek(time, true)
		var at: Vector3 = (shot.get_node("Shot") as Node3D).position
		if at.length() > REACH_M:
			fail("the camera is %.1f m out at %.2f s" % [at.length(), time])
		time += 0.1
	for mesh: Node in shot.get_node("Props").get_children():
		if (mesh as Node3D).position.length() > REACH_M:
			fail("a prop is past %.0f m" % REACH_M)
	var voiced: int = 0
	for track: int in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		var target: Node = shot.get_node_or_null(NodePath(animation.track_get_path(track).get_concatenated_names()))
		if target == null:
			fail("method track %s has no node" % animation.track_get_path(track))
		elif target is AudioStreamPlayer:
			voiced += 1
			var file: String = (target as AudioStreamPlayer).stream.resource_path.get_file()
			if not file.begins_with("sfx_enemy_herald_"):
				fail("%s is not one of the Herald's sounds" % file)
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


func _height(skeleton: Skeleton3D, bone: String) -> float:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin.y


func _bones(skeleton: Skeleton3D) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i: int in skeleton.get_bone_count():
		out.append(skeleton.get_bone_global_pose(i))
	return out


## Lowest skinned vertex of the body, stilts, cloth and cables.
func _lowest(herald: Node3D) -> float:
	var skeleton := herald.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mesh := herald.find_child("herald", true, false) as MeshInstance3D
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
	var low: float = INF
	for v: int in verts.size():
		var at := Vector3.ZERO
		for k: int in per:
			if weights[v * per + k] > 0.0:
				at += binds[bones[v * per + k]] * verts[v] * weights[v * per + k]
		low = minf(low, at.y)
	return low
