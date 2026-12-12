extends RefCounted
## The Pouncer's rigged glb is driven by an AnimationTree (#1013): the crouch is seeked from the tell
## (0.7 s), the leap plays on, the parry stagger and death are their clips, the bottles ride the bone.

const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var pouncer: Node3D = PouncerScene.instantiate()
	pouncer.set("ai_enabled", false)
	tree.root.add_child(pouncer)
	await tree.process_frame
	return [pouncer, pouncer.get_node(^"VisualRoot") as JackalPouncerVisual]


func _player_position(visual: JackalPouncerVisual) -> float:
	var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	return player.current_animation_position


func test_crouch_is_seeked_from_the_tell_and_bottles_ride_the_bone() -> void:
	var parts: Array = await _spawn()
	var pouncer: Node3D = parts[0]
	var visual: JackalPouncerVisual = parts[1]
	if visual.get_animation_tree() == null:
		fail("no AnimationTree built")
		pouncer.queue_free()
		return
	var bottle := pouncer.find_child("BottleL", true, false) as Node3D
	visual.update_pose(1.0 / 60.0, 0.0)
	await (Engine.get_main_loop() as SceneTree).process_frame
	var rest_y: float = bottle.global_position.y
	var skeleton := visual.get_skeleton()
	var hips: int = skeleton.find_bone("hips")
	var rest_hips: float = skeleton.get_bone_pose_position(hips).y
	visual.set_crouch(true, 1.0)
	for i: int in 30:
		visual.update_pose(1.0 / 60.0, 0.0)
	await (Engine.get_main_loop() as SceneTree).process_frame
	if absf(visual.get_pounce_time() - 0.7) > 0.001:
		fail("full tell progress must show 0.7 s of the clip, got %s" % visual.get_pounce_time())
	if absf(skeleton.get_bone_pose_position(hips).y - rest_hips) < 0.02:
		fail("the hips did not drop in the crouch")
	if bottle.global_position.y >= rest_y - 0.02:
		fail("the bottle weakpoint did not follow the crouching spine (%s -> %s)" % [rest_y, bottle.global_position.y])
	visual.set_crouch(true, 0.5)
	visual.update_pose(1.0 / 60.0, 0.0)
	if absf(visual.get_pounce_time() - 0.35) > 0.001:
		fail("half progress must seek 0.35 s")
	pouncer.queue_free()


func test_leap_stagger_run_and_death() -> void:
	var parts: Array = await _spawn()
	var pouncer: Node3D = parts[0]
	var visual: JackalPouncerVisual = parts[1]
	visual.set_crouch(true, 1.0)
	visual.update_pose(1.0 / 60.0, 0.0)
	visual.set_crouch(false)
	visual.set_leaping(true)
	for i: int in 60: # 1 s in the air
		visual.update_pose(1.0 / 60.0, 1.0)
	if visual.get_pose() != JackalPouncerVisual.Pose.POUNCE or visual.get_pounce_time() < 1.2:
		fail("the leap must play the pounce clip on from the launch (t=%s)" % visual.get_pounce_time())
	visual.set_leaping(false)
	for i: int in 200: # landing and recovery run out, then back to locomotion
		visual.update_pose(1.0 / 60.0, 0.0)
	if visual.get_pose() != JackalPouncerVisual.Pose.LOCO:
		fail("the Pouncer must return to idle/run after landing")
	visual.set_staggered(true)
	visual.update_pose(1.0 / 60.0, 0.0)
	if visual.get_pose() != JackalPouncerVisual.Pose.STAGGER:
		fail("parry stagger must play the stagger clip")
	visual.set_staggered(false)
	visual.update_pose(1.0 / 60.0, 1.0)
	var tree := visual.get_animation_tree()
	if visual.get_pose() != JackalPouncerVisual.Pose.LOCO or float(tree.get(&"parameters/loco/blend_amount")) <= 0.0:
		fail("moving must blend run in")
	visual.play_death(false)
	visual.update_pose(1.0 / 60.0, 0.0)
	if visual.get_pose() != JackalPouncerVisual.Pose.DEATH:
		fail("death must play the death clip")
	pouncer.queue_free()
