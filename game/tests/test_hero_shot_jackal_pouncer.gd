extends RefCounted
## The Jackal Pouncer's entrance (#2021): the hero shot's contract, its 2 s, the held pose, clean freeing.

const PATH := "res://enemies/jackal_pouncer/hero_shot.tscn"
const TARGET_S := 2.0
const TOLERANCE_S := 0.3
const ARENA_REACH_M := 8.0

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _make() -> Node3D:
	if not ResourceLoader.exists(PATH):
		_check(false, "%s is missing" % PATH)
		return null
	var shot: Node3D = (load(PATH) as PackedScene).instantiate()
	_tree().root.add_child(shot)
	return shot


func _bone(shot: Node3D, bone: String) -> Vector3:
	var skeleton: Skeleton3D = shot.get_node("Enemy/Visual").get_skeleton()
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _at(player: AnimationPlayer, time_s: float) -> void:
	player.play(&"hero")
	player.seek(time_s, true)


func test_contract() -> void:
	var shot := _make()
	if shot == null:
		return
	_check(shot.name == &"HeroShot", "root is %s" % shot.name)
	_check(shot.get_node_or_null("Shot") is Camera3D, "no Camera3D named Shot")
	var player := shot.get_node_or_null("AnimationPlayer") as AnimationPlayer
	_check(player != null, "no AnimationPlayer")
	if player != null:
		_check(player.get_animation_list() == PackedStringArray(["hero"]), "animations: %s" % [player.get_animation_list()])
		var anim: Animation = player.get_animation(&"hero")
		_check(absf(anim.length - TARGET_S) <= TOLERANCE_S, "hero lasts %.2f s" % anim.length)
		_check(anim.loop_mode == Animation.LOOP_NONE, "hero loops, so it cannot hold the last pose")
		var plate: float = shot.get_meta(&"plate_at", -1.0)
		_check(plate > 1.0 and plate < anim.length, "plate_at %.2f" % plate)
		_check(player.current_animation == "hero" and player.is_playing(), "does not play on its own")
	shot.free()


func test_it_perches_leaps_at_the_lens_and_holds() -> void:
	var shot := _make()
	if shot == null:
		return
	var player: AnimationPlayer = shot.get_node("AnimationPlayer")
	var enemy: Node3D = shot.get_node("Enemy")
	var camera: Camera3D = shot.get_node("Shot")

	_at(player, 0.5)
	_check(enemy.position.y > 1.2, "not up on a ledge: %s" % enemy.position)
	for toe: String in ["toe_L", "toe_R"]:
		var y: float = _bone(shot, toe).y
		_check(y > 1.52 and y < 1.75, "%s at %.2f, the ledge's top is 1.55" % [toe, y])

	_at(player, TARGET_S)
	_check(enemy.position.length() < 0.01, "does not end at the origin: %s" % enemy.position)
	_check(_bone(shot, "head").z < _bone(shot, "hips").z - 0.1, "does not face -Z at the end")
	for toe: String in ["toe_L", "toe_R"]:
		var y: float = _bone(shot, toe).y
		_check(y > 0.0 and y < 0.2, "%s at %.2f: through the floor or floating" % [toe, y])
	var gap: float = camera.global_position.distance_to(_bone(shot, "head"))
	_check(gap < 1.1, "stops %.2f m from the lens" % gap)
	_check(camera.is_position_in_frustum(_bone(shot, "head")), "head out of frame")
	for point: Vector3 in [camera.global_position, shot.get_node("Props/LedgeBase").global_position]:
		_check(point.length() <= ARENA_REACH_M, "%s is more than 8 m out" % point)

	# Past the end the pose stays exactly where it was.
	var hand: Vector3 = _bone(shot, "hand_L")
	var lens: Vector3 = camera.position
	player.play(&"hero")
	player.advance(TARGET_S + 1.0)
	_check(_bone(shot, "hand_L").distance_to(hand) < 0.01 and camera.position.distance_to(lens) < 0.01,
		"the last pose is not held")
	shot.free()


func test_new_body_animation_bottles_and_sounds() -> void:
	var shot := _make()
	if shot == null:
		return
	var player: AnimationPlayer = shot.get_node("AnimationPlayer")
	var anim: Animation = player.get_animation(&"hero")
	var bone_tracks := 0
	var cues: Array[StringName] = []
	for t: int in anim.get_track_count():
		if anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			bone_tracks += 1
		elif anim.track_get_type(t) == Animation.TYPE_METHOD:
			for k: int in anim.track_get_key_count(t):
				cues.append(anim.method_track_get_params(t, k)[0])
	_check(bone_tracks >= 20, "only %d bones keyed" % bone_tracks)
	_check(cues == [&"hiss", &"whistle", &"whoosh", &"landing"], "sound cues %s" % [cues])
	for cue: StringName in cues:
		shot.call(&"play_sound", cue)
		var voice := shot.get_node("Enemy/Voice_%s" % cue) as AudioStreamPlayer3D
		_check(voice.stream != null, "%s has no recorded take" % cue)

	var paint: ShaderMaterial = (shot.get_node("Enemy/Visual").find_child("bottle_l", true, false) as MeshInstance3D) \
		.get_surface_override_material(0)
	_at(player, 0.0)
	var dim: float = paint.get_shader_parameter(&"emissive_energy")
	_at(player, 0.95)
	var lit: float = paint.get_shader_parameter(&"emissive_energy")
	_check(dim < 0.5 and lit >= 0.95, "bottles go %.2f -> %.2f" % [dim, lit])
	for bottle: String in ["bottle_l", "bottle_r"]:
		var mat: ShaderMaterial = (shot.get_node("Enemy/Visual").find_child(bottle, true, false) as MeshInstance3D) \
			.get_surface_override_material(0)
		var shown: Color = (mat.get_shader_parameter(&"emissive_color") as Color) * float(mat.get_shader_parameter(&"emissive_energy"))
		_check(shown.is_equal_approx(Color("#ffb21f")) and mat.get_shader_parameter(&"albedo_color") == Color.BLACK,
			"%s is not the reserved amber when full: %s" % [bottle, shown])
	shot.free()


## The review's poses: asymmetric claws in flight, the back blades and the open jaw on the held pose.
func test_the_spear_and_the_held_face() -> void:
	var shot := _make()
	if shot == null:
		return
	var player: AnimationPlayer = shot.get_node("AnimationPlayer")
	_at(player, 1.2)
	await _tree().process_frame
	await _tree().process_frame
	_at(player, 1.2)
	var reach: float = _bone(shot, "hand_R").z - _bone(shot, "hand_L").z
	_check(reach < -0.25, "in flight one claw should lead the other: %.2f m" % reach)
	var head: Vector3 = _bone(shot, "head")
	var hips: Vector3 = _bone(shot, "hips")
	_check(head.y < hips.y - 0.1, "the head is not below the hips in flight: %.2f vs %.2f" % [head.y, hips.y])
	_check(head.z < hips.z - 0.2, "the head does not lead in flight: z %.2f vs %.2f" % [head.z, hips.z])
	# And it reads so through the lens: head under the hips on screen.
	var lens: Camera3D = shot.get_node("Shot")
	# The head bone sits at the back of the skull; what the player reads as the head's tip is the jaw.
	var jaw := shot.find_child("Jaw", true, false) as MeshInstance3D
	var chin: Vector3 = jaw.global_transform * jaw.mesh.get_aabb().get_center()
	_check(lens.unproject_position(chin).y > lens.unproject_position(hips).y, "the jaw is above the hips in the picture")
	_at(player, TARGET_S)
	await _tree().process_frame
	await _tree().process_frame
	for side: String in ["L", "R"]:
		var blade: MeshInstance3D = shot.find_child("Blade_%s" % side, true, false)
		_check(blade != null, "no back claw %s" % side)
		if blade != null:
			var centre: Vector3 = blade.global_transform * blade.mesh.get_aabb().get_center()
			var reach_v: Vector3 = centre - (blade.get_parent() as Node3D).global_position
			_check(-reach_v.z > absf(reach_v.y) and -reach_v.z > absf(reach_v.x) * 0.9 and centre.y > 0.9,
				"back claw %s does not point forward: %s" % [side, reach_v])
	_check(float(shot.get(&"jaw_open")) > 0.9 and shot.find_child("Tooth*", true, false) != null, "mouth is not open with teeth")
	shot.free()


func test_nothing_left_behind() -> void:
	var before: int = _tree().root.get_child_count()
	var scale: float = Engine.time_scale
	var shot := _make()
	if shot == null:
		return
	await _tree().process_frame
	var ids: Array[int] = [shot.get_instance_id()]
	for node: Node in shot.find_children("*", "", true, false):
		ids.append(node.get_instance_id())
	shot.queue_free()
	await _tree().process_frame
	await _tree().process_frame
	_check(_tree().root.get_child_count() == before, "left %d nodes on the root" % (_tree().root.get_child_count() - before))
	for id: int in ids:
		_check(not is_instance_id_valid(id), "a node of the shot outlived it")
	_check(Engine.time_scale == scale, "time scale changed")
