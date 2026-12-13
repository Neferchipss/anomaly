extends RefCounted
## #2023: the Brute's hero moment (`enemies/brute/hero_shot.tscn`) keeps the contract `EnemyIntro` plays it by
## (root `HeroShot`, `Camera3D` `Shot`, one animation `hero`, meta `plate_at`), lasts 5.0 s, stays within 8 m,
## ends with the Brute on the origin facing -Z and held, never puts a hoof through the floor or slides a planted
## one, and leaves nothing behind when freed.

const SCENE_PATH := "res://enemies/brute/hero_shot.tscn"
const LENGTH_S := 5.0
const LENGTH_SLACK_S := 0.3
const REACH_M := 8.0
const ANKLE_REST_Y := 0.2
const STEP_S := 1.0 / 30.0
const HOOVES: Array[String] = ["hoof_FL", "hoof_FR", "hoof_RL", "hoof_RR"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_contract_and_length() -> void:
	var shot: Node3D = await _open()
	if shot == null:
		return
	if shot.name != &"HeroShot":
		fail("root is %s, not HeroShot" % shot.name)
	if not shot.get_node_or_null(^"Shot") is Camera3D:
		fail("no Camera3D named Shot")
	var players: Array[Node] = shot.find_children("*", "AnimationPlayer", false, false)
	if players.size() != 1:
		fail("expected one AnimationPlayer child, found %d" % players.size())
		shot.free()
		return
	var anim := players[0] as AnimationPlayer
	if anim.get_animation_list() != PackedStringArray(["hero"]):
		fail("animations are %s, not just hero" % anim.get_animation_list())
	var length: float = anim.get_animation(&"hero").length
	if absf(length - LENGTH_S) > LENGTH_SLACK_S:
		fail("length %.2f s, target %.1f" % [length, LENGTH_S])
	var plate_at: float = float(shot.get_meta(&"plate_at", -1.0))
	if plate_at <= length * 0.5 or plate_at > length:
		fail("plate_at %.2f is not on the late, strongest pose" % plate_at)
	shot.free()


func test_body_is_animated_hooves_stay_on_the_floor_and_the_pose_holds() -> void:
	var shot: Node3D = await _open()
	if shot == null:
		return
	var anim := shot.get_node(^"AnimationPlayer") as AnimationPlayer
	var camera := shot.get_node(^"Shot") as Camera3D
	var brute := shot.get_node(^"Brute") as BruteVisual
	var skeleton: Skeleton3D = brute.get_skeleton()
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.play(&"hero")
	var spine: int = skeleton.find_bone("spine")
	var head: int = skeleton.find_bone("head_2")
	var rest_spine: Quaternion = skeleton.get_bone_rest(spine).basis.get_rotation_quaternion()
	var rest_head: Quaternion = skeleton.get_bone_rest(head).basis.get_rotation_quaternion()
	var spine_turn := 0.0
	var head_turn := 0.0
	var lowest := INF
	var slide := 0.0
	var heat := 0.0
	var farthest := 0.0
	var last_feet: Array[Vector3] = []
	var first_camera: Vector3 = Vector3.ZERO
	var t := 0.0
	var length: float = anim.current_animation_length
	while t <= length + 0.001:
		anim.seek(minf(t, length), true, true)
		spine_turn = maxf(spine_turn, rest_spine.angle_to(skeleton.get_bone_pose_rotation(spine)))
		head_turn = maxf(head_turn, rest_head.angle_to(skeleton.get_bone_pose_rotation(head)))
		var feet: Array[Vector3] = []
		for hoof: String in HOOVES:
			var at: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(hoof)).origin
			feet.append(at)
			lowest = minf(lowest, at.y)
		if not last_feet.is_empty():
			for i: int in feet.size():
				# A foot on the floor two frames running must not have moved along it.
				if feet[i].y < ANKLE_REST_Y + 0.005 and last_feet[i].y < ANKLE_REST_Y + 0.005:
					slide = maxf(slide, Vector2(feet[i].x - last_feet[i].x, feet[i].z - last_feet[i].z).length())
		last_feet = feet
		heat = maxf(heat, brute.get_heat())
		farthest = maxf(farthest, maxf(camera.global_position.length(), brute.global_position.length()))
		for piece: Node in shot.find_children("*", "MeshInstance3D", true, false):
			var mesh := piece as MeshInstance3D
			if mesh.is_visible_in_tree() and not brute.is_ancestor_of(mesh):
				farthest = maxf(farthest, mesh.global_position.length())
		if t == 0.0:
			first_camera = camera.global_position
		t += STEP_S
	if spine_turn < deg_to_rad(8.0):
		fail("the spine barely moves (%.1f deg)" % rad_to_deg(spine_turn))
	if head_turn < deg_to_rad(25.0):
		fail("the head does not turn (%.1f deg)" % rad_to_deg(head_turn))
	if lowest < ANKLE_REST_Y - 0.03:
		fail("a hoof goes through the floor (ankle y %.2f)" % lowest)
	if slide > 0.03:
		fail("a planted hoof slides %.1f cm in one frame" % (slide * 100.0))
	if heat < 0.99:
		fail("the gatling never reaches white-hot (%.2f)" % heat)
	if farthest > REACH_M:
		fail("something is %.1f m from the origin" % farthest)
	if camera.global_position.distance_to(first_camera) < 1.0:
		fail("the camera does not move")

	# The held last pose.
	anim.seek(length, true, true)
	if brute.global_position.length() > 0.02:
		fail("the Brute ends at %s, not the origin" % brute.global_position)
	if (-brute.global_basis.z).distance_to(Vector3.FORWARD) > 0.02:
		fail("the Brute ends facing %s, not -Z" % -brute.global_basis.z)
	var held: Vector3 = skeleton.get_bone_global_pose(head).origin
	var held_camera: Vector3 = camera.global_position
	anim.advance(1.0)
	if held.distance_to(skeleton.get_bone_global_pose(head).origin) > 0.001 \
			or held_camera.distance_to(camera.global_position) > 0.001:
		fail("the last pose does not hold")
	# It fills the frame: feet to drum top over at least half the picture, all of it inside.
	var bottom: Vector3 = Vector3(0.0, 0.0, -0.9)
	var top: Vector3 = brute.global_transform * brute.get_drum_center() + Vector3.UP * 0.3
	var view: Vector2 = camera.get_viewport().get_visible_rect().size
	var share: float = (camera.unproject_position(bottom).y - camera.unproject_position(top).y) / view.y
	if share < 0.5 or share > 1.0:
		fail("the Brute covers %.0f%% of the frame height" % (share * 100.0))
	shot.free()


func test_sounds_are_the_brutes_own_takes_on_method_tracks() -> void:
	var shot: Node3D = await _open()
	if shot == null:
		return
	var animation: Animation = (shot.get_node(^"AnimationPlayer") as AnimationPlayer).get_animation(&"hero")
	var cues: Array[StringName] = []
	for track: int in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		for key: int in animation.track_get_key_count(track):
			var cue: StringName = animation.method_track_get_params(track, key)[0]
			cues.append(cue)
			shot.call(animation.method_track_get_name(track, key), cue)
			var player := shot.get_node_or_null(NodePath("Sound_%s" % cue)) as AudioStreamPlayer3D
			if player == null or player.stream == null:
				fail("cue %s plays nothing" % cue)
			elif not player.stream.resource_path.get_file().begins_with("sfx_enemy_brute_"):
				fail("cue %s plays %s, not a Brute take" % [cue, player.stream.resource_path])
	for wanted: StringName in [&"wall_hit", &"stomp_land", &"footstep", &"whine"]:
		if not wanted in cues:
			fail("no %s cue on the method track" % wanted)
	shot.free()


func test_freeing_leaves_nothing_behind() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var nodes_before: int = tree.root.find_children("*", "", true, false).size()
	var shot: Node3D = await _open()
	if shot == null:
		return
	var anim := shot.get_node(^"AnimationPlayer") as AnimationPlayer
	anim.play(&"hero")
	anim.advance(2.0)
	anim.advance(4.0)
	await tree.process_frame
	shot.queue_free()
	await tree.process_frame
	await tree.process_frame
	var nodes_after: int = tree.root.find_children("*", "", true, false).size()
	if nodes_after != nodes_before:
		fail("%d nodes left behind" % (nodes_after - nodes_before))


func _open() -> Node3D:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if not ResourceLoader.exists(SCENE_PATH):
		fail("%s does not exist" % SCENE_PATH)
		return null
	var shot := (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(shot)
	await tree.process_frame
	return shot
