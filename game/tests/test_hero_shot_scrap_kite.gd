extends RefCounted
## #2022: the Scrap Kite's hero shot keeps the hero-moment contract.

const SCENE_PATH := "res://enemies/scrap_kite/hero_shot.tscn"
const TARGET_S := 3.0

var _failed: Array[String] = []


func fail(message: String) -> void:
	_failed.append(message)


func _spawn() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	if not ResourceLoader.exists(SCENE_PATH):
		fail("no %s" % SCENE_PATH)
		return null
	var shot := (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(shot)
	return shot


## Lowest and farthest corner of everything visible under `node`.
func _bounds(node: Node) -> AABB:
	var out := AABB()
	var first: bool = true
	for found: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := found as MeshInstance3D
		if mesh.mesh == null or mesh.skin != null or not mesh.is_visible_in_tree():
			continue
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func test_contract() -> void:
	var shot := _spawn()
	if shot == null:
		return
	if shot.name != &"HeroShot":
		fail("root must be HeroShot, is %s" % shot.name)
	if not shot.get_node_or_null(^"Shot") is Camera3D:
		fail("needs a Camera3D named Shot")
	var player := shot.get_node_or_null(^"AnimationPlayer") as AnimationPlayer
	if player == null or not player.has_animation(&"hero"):
		fail("needs an AnimationPlayer with `hero`")
		shot.queue_free()
		return
	var anim: Animation = player.get_animation(&"hero")
	if absf(anim.length - TARGET_S) > 0.3:
		fail("hero is %.2f s, target %.1f" % [anim.length, TARGET_S])
	if anim.loop_mode != Animation.LOOP_NONE:
		fail("hero must not loop: it holds its last pose")
	var plate: float = float(shot.get_meta(&"plate_at", -1.0))
	if plate <= 0.0 or plate >= anim.length:
		fail("plate_at %.2f is not inside the shot" % plate)
	for track: int in anim.get_track_count():
		var node_path := NodePath(String(anim.track_get_path(track)).get_slice(":", 0))
		if shot.get_node_or_null(node_path) == null:
			fail("track %s resolves to nothing" % anim.track_get_path(track))
		if anim.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		for key: int in anim.track_get_key_count(track):
			if not shot.has_method(anim.method_track_get_name(track, key)):
				fail("method track calls a missing method")
	if not player.is_playing() or player.current_animation != "hero":
		fail("alone, the scene must play itself")
	shot.queue_free()


func test_rig_moves_stays_close_and_holds_the_last_pose() -> void:
	var shot := _spawn()
	if shot == null:
		return
	var tree := Engine.get_main_loop() as SceneTree
	var player := shot.get_node(^"AnimationPlayer") as AnimationPlayer
	var kite := shot.get_node(^"Kite") as Node3D
	var skeleton := kite.find_child("Skeleton3D", true, false) as Skeleton3D
	var wing: int = skeleton.find_bone("wing_R_shoulder")
	player.pause()
	var folded := Quaternion.IDENTITY
	var open := Quaternion.IDENTITY
	for i: int in 31:
		player.seek(i * 0.1, true)
		await tree.process_frame
		if i == 8:
			folded = skeleton.get_bone_pose_rotation(wing)
		if i == 30:
			open = skeleton.get_bone_pose_rotation(wing)
		if not kite.visible:
			continue
		var box: AABB = _bounds(kite)
		if box.position.y < 0.0:
			fail("the Kite goes through the floor at %.1f s (%.2f)" % [i * 0.1, box.position.y])
		if i >= 10:
			for corner: int in 8:
				if box.get_endpoint(corner).length() > 8.0:
					fail("the Kite is more than 8 m out at %.1f s" % (i * 0.1))
					break
	if rad_to_deg(folded.angle_to(open)) < 40.0:
		fail("the wing must unfold: only %.0f degrees of movement" % rad_to_deg(folded.angle_to(open)))
	if Vector2(kite.position.x, kite.position.z).length() > 0.2:
		fail("the Kite must end over the origin, is at %s" % kite.position)
	if (-kite.global_transform.basis.z).dot(Vector3.FORWARD) < 0.9:
		fail("the Kite must end facing -Z")
	# play it to the end: the pose stays
	player.play(&"hero")
	player.advance(TARGET_S + 1.0)
	await tree.process_frame
	if skeleton.get_bone_pose_rotation(wing).angle_to(open) > 0.02:
		fail("after the end the last pose must be held")
	for area: Node in kite.find_children("*", "Area3D", true, false):
		if (area as Area3D).collision_layer != 0:
			fail("the actor's hitbox %s can still be shot" % area.name)
	shot.queue_free()


func test_leaves_nothing_behind() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var before: int = tree.root.get_child_count()
	var shot := _spawn()
	if shot == null:
		return
	var player := shot.get_node(^"AnimationPlayer") as AnimationPlayer
	player.advance(1.5) # past the sounds and the dust
	await tree.process_frame
	shot.queue_free()
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(shot):
		fail("the shot did not free")
	if tree.root.get_child_count() != before:
		fail("%d nodes left behind under root" % (tree.root.get_child_count() - before))
