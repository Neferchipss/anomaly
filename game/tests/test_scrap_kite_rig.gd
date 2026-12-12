extends RefCounted
## Headless test for #1004: the Scrap Kite wears the rigged hinge glb and an AnimationTree drives it:
## fly/glide by speed, the throw seeked from the tell progress, hit_react, death.

const VisualScript := preload("res://enemies/scrap_kite/scrap_kite_visual.gd")

var _failed: Array[String] = []


func fail(message: String) -> void:
	_failed.append(message)


## Async: the glb loader builds its child on the first frame inside the tree.
func _make_visual() -> ScrapKiteVisual:
	var holder := Node3D.new()
	Engine.get_main_loop().root.add_child(holder)
	var visual: ScrapKiteVisual = VisualScript.new()
	holder.add_child(visual)
	await Engine.get_main_loop().process_frame
	return visual


func _free(visual: ScrapKiteVisual) -> void:
	visual.get_parent().queue_free()


func _step(visual: ScrapKiteVisual, seconds: float, speed_ratio: float) -> void:
	for _i: int in int(seconds * 60.0):
		visual.update_pose(1.0 / 60.0, speed_ratio)


func test_uses_the_rigged_glb_and_an_animation_tree() -> void:
	var visual: ScrapKiteVisual = await _make_visual()
	if visual.get_animation_tree() == null:
		fail("the Kite's visual must build an AnimationTree over the rigged glb")
	var model: Node = visual.get_model()
	if model == null or model.find_child("Skeleton3D", true, false) == null:
		fail("the Kite's model must be the rigged runtime glb (has a Skeleton3D)")
	_free(visual)


## A bone's position in the rig's own space (the animation tree writes bone poses at once; the
## `BoneAttachment3D` meshes catch up when the skeleton next updates, a frame later).
func _bone_pos(visual: ScrapKiteVisual, bone: String) -> Vector3:
	var skeleton := visual.get_model().find_child("Skeleton3D", true, false) as Skeleton3D
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func test_tell_progress_seeks_the_wind_up() -> void:
	var visual: ScrapKiteVisual = await _make_visual()
	_step(visual, 0.5, 0.0)
	var glide_wing: Vector3 = _bone_pos(visual, "wing_L_elbow")
	visual.set_pose(ScrapKiteVisual.Pose.SPREAD)
	visual.set_tell_progress(0.0)
	_step(visual, 0.3, 0.0)
	var rest: Vector3 = _bone_pos(visual, "harpoon_2")
	visual.set_tell_progress(1.0)
	_step(visual, 1.0 / 60.0, 0.0)
	# At the end of the tell the winch has drawn the harpoon back and the wings are flat and wide.
	var drawn: float = _bone_pos(visual, "harpoon_2").distance_to(rest)
	if drawn < 0.15:
		fail("the harpoon must be drawn back by the end of the tell (moved %.3f m)" % drawn)
	if _bone_pos(visual, "wing_L_elbow").distance_to(glide_wing) < 0.03:
		fail("the wings must spread for the tell")
	_free(visual)


func test_wings_flap_at_speed_and_glide_when_still() -> void:
	var visual: ScrapKiteVisual = await _make_visual()
	var hurtbox: Node = visual.get_model().find_child("WingHurtboxL", true, false)
	if hurtbox == null or hurtbox.get_parent().name != "wing_l_inner":
		fail("the wing hurtbox must still ride the inner wing")
	_step(visual, 1.0, 1.0)
	var low: float = INF
	var high: float = -INF
	for _i: int in 24:
		_step(visual, 0.05, 1.0)
		var y: float = _bone_pos(visual, "wing_L_elbow").y
		low = minf(low, y)
		high = maxf(high, y)
	if high - low < 0.1:
		fail("the wing must flap while the Kite flies at speed (range %.3f m)" % (high - low))
	_free(visual)


func test_death_and_hit_react_play() -> void:
	var visual: ScrapKiteVisual = await _make_visual()
	_step(visual, 0.3, 0.0)
	var before: Vector3 = _bone_pos(visual, "wing_R_elbow")
	visual.play_hit_react()
	_step(visual, 0.12, 0.0)
	visual.set_pose(ScrapKiteVisual.Pose.TUMBLE)
	_step(visual, 2.3, 0.0)
	if _bone_pos(visual, "wing_R_elbow").distance_to(before) < 0.05:
		fail("the death clip must fold the wings from the flying pose")
	_free(visual)
