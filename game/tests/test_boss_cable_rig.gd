extends RefCounted
## Headless tests for the rigged Siphon Cable (#1015): `boss_siphon_cable_rigged_runtime.glb` idles,
## lashes (clip seeked from the game's tell and strike timing) and snaps when the anchor dies.

const CableScene := preload("res://enemies/boss/boss_cable.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _frame() -> void:
	await Engine.get_main_loop().physics_frame


func _make(root: Node3D) -> BossCable:
	var cable: BossCable = CableScene.instantiate()
	root.add_child(cable)
	cable.set_process(false)
	cable.set_core_point(Vector3(0.0, 3.0, 0.0))
	return cable


func _make_root() -> Node3D:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	return root


func _free(root: Node3D) -> void:
	root.get_parent().remove_child(root)
	root.free()


func _player(cable: BossCable) -> AnimationPlayer:
	return cable.get_node("Segments/Rig").find_child("AnimationPlayer", true, false) as AnimationPlayer


func _step(cable: BossCable, seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		cable.advance(0.02)
		t += 0.02


func _bone_y(cable: BossCable, bone: String) -> float:
	var sk := cable.get_node("Segments/Rig").find_child("Skeleton3D", true, false) as Skeleton3D
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone))).origin.y


func test_rig_is_drawn_and_idles() -> void:
	await _frame()
	var root := _make_root()
	var cable := _make(root)
	if cable.get_node_or_null("Segments/Rig") == null:
		fail("the cable has no rigged model under Segments/Rig")
		_free(root)
		return
	cable.advance(0.5)
	if _player(cable).assigned_animation != "idle":
		fail("an idle cable should play 'idle', plays '%s'" % _player(cable).assigned_animation)
	for seg: MeshInstance3D in cable.get_segment_meshes():
		if seg.layers != 0:
			fail("the procedural segments should not be drawn under the rig")
			break
	_free(root)


func test_lash_clip_follows_the_tell_then_the_strike() -> void:
	await _frame()
	var root := _make_root()
	var cable := _make(root)
	var player := Node3D.new()
	player.add_to_group(&"player")
	root.add_child(player)
	player.global_position = Vector3(0.0, 0.0, 6.0)
	cable.lash(player)
	var tell: float = Tune.data.boss_cable_lash_tell_s
	_step(cable, tell * 0.5)
	var anim := _player(cable)
	if anim.assigned_animation != "lash":
		fail("the lash tell should play the 'lash' clip, plays '%s'" % anim.assigned_animation)
	if absf(anim.current_animation_position - 0.25) > 0.02:
		fail("half way through the %.1f s tell the clip should be at 0.25 s, is at %.3f" % [tell, anim.current_animation_position])
	_step(cable, tell * 0.4) # D-008 (c): the cyan lights late in the wind-up, 0.55 s before contact
	var body := cable.get_node("Segments/Rig").find_child("boss_siphon_cable", true, false) as MeshInstance3D
	if body.material_overlay == null:
		fail("the rig should carry the cyan parry-tell overlay during the tell")
	_step(cable, tell * 0.1 + 0.02)
	if cable.state != BossCable.State.SWING:
		fail("the cable should be swinging after the tell, is in state %d" % cable.state)
	if anim.current_animation_position < 0.5:
		fail("the clip should be past the tell (0.5 s) once the swing starts, is at %.3f" % anim.current_animation_position)
	_step(cable, 5.0)
	if cable.state != BossCable.State.HANG:
		fail("the lash should finish back in HANG, is %d" % cable.state)
	_free(root)


func test_snap_clip_plays_and_the_cable_hangs_dead() -> void:
	await _frame()
	var root := _make_root()
	var cable := _make(root)
	var cuts: Array[int] = [0]
	cable.cut.connect(func() -> void: cuts[0] += 1)
	cable.kill_weakpoint()
	cable.advance(0.2)
	if _player(cable).assigned_animation != "snap":
		fail("a cut cable should play 'snap', plays '%s'" % _player(cable).assigned_animation)
	_step(cable, 4.0)
	if absf(_player(cable).current_animation_position - _player(cable).get_animation("snap").length) > 0.05:
		fail("the snap clip should end on its last frame")
	var rig := cable.get_node("Segments/Rig") as Node3D
	var down: Vector3 = (rig.global_transform.basis.y * -1.0).normalized()
	if down.dot(Vector3.DOWN) < 0.99:
		fail("the snapped cable should hang straight down, hangs along %s" % down)
	if _bone_y(cable, "clamp") > cable.global_position.y + Tune.data.boss_anchor_height_m - 5.0:
		fail("the snapped cable's tip should hang far below its anchor")
	if cuts[0] != 1:
		fail("cut should fire exactly once, fired %d" % cuts[0])
	_free(root)


func test_reset_returns_to_idle() -> void:
	await _frame()
	var root := _make_root()
	var cable := _make(root)
	cable.kill_weakpoint()
	_step(cable, 1.0)
	cable.reset()
	cable.advance(0.1)
	if _player(cable).assigned_animation != "idle":
		fail("a reset cable should idle again, plays '%s'" % _player(cable).assigned_animation)
	_free(root)
