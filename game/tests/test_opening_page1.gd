extends RefCounted
## #2035: the opening comic's page 1 (panels 1 to 4) keeps the script's lengths and beats.

const LENGTHS: Array[float] = [5.0, 5.0, 4.5, 5.5]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _open(index: int) -> Node3D:
	var path := "res://ui/cinematic/opening/p%02d.tscn" % index
	if not ResourceLoader.exists(path):
		fail("%s is missing" % path)
		return null
	var panel := (load(path) as PackedScene).instantiate() as Node3D
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(panel)
	await tree.process_frame
	return panel


## Poses the panel at `time` through its own `panel` animation, as the comic player would.
func _seek(panel: Node3D, time: float) -> void:
	var player := panel.get_node(^"AnimationPlayer") as AnimationPlayer
	player.play(&"panel")
	player.seek(time, true)
	player.pause()


func test_every_panel_has_the_agreed_nodes_and_the_scripts_length() -> void:
	for index: int in range(1, 5):
		var panel: Node3D = await _open(index)
		if panel == null:
			return
		if panel.name != &"OpeningPanel":
			fail("p0%d root is %s, not OpeningPanel" % [index, panel.name])
		if not panel.get_node_or_null(^"Shot") is Camera3D:
			fail("p0%d has no Camera3D named Shot" % index)
		var player := panel.get_node_or_null(^"AnimationPlayer") as AnimationPlayer
		if player == null:
			fail("p0%d has no AnimationPlayer" % index)
		else:
			if player.get_animation_list() != PackedStringArray(["panel"]):
				fail("p0%d animations: %s" % [index, player.get_animation_list()])
			elif not is_equal_approx(player.get_animation(&"panel").length, LENGTHS[index - 1]):
				fail("p0%d lasts %.2f s, script says %.2f" % [index, player.get_animation(&"panel").length, LENGTHS[index - 1]])
			var before := (panel.get_node(^"Shot") as Camera3D).transform
			_seek(panel, LENGTHS[index - 1] * 0.5)
			if (panel.get_node(^"Shot") as Camera3D).transform.is_equal_approx(before):
				fail("p0%d camera does not move" % index)
		panel.free()


func test_the_hand_snaps_shut_after_the_drop_lands() -> void:
	var panel: Node3D = await _open(3)
	if panel == null:
		return
	var drop := panel.get_node(^"Drop") as Node3D
	var tip := panel.find_child("BreakOut", true, false) as Node3D
	if tip == null:
		fail("p03 has no BreakOut node")
		panel.free()
		return
	if not tip.is_in_group(&"comic_break"):
		fail("the hand is not marked to break the panel border (group comic_break)")
	_seek(panel, 1.0)
	var joint: Node3D = panel.get("_joints")[1][1]
	var open_angle := rad_to_deg(joint.rotation.z)
	if not drop.visible:
		fail("the drop should still be in the air at 1.0 s")
	_seek(panel, 4.0)
	var closed_angle := rad_to_deg(joint.rotation.z)
	if drop.visible:
		fail("the drop should have landed by 4.0 s")
	if open_angle > 20.0 or closed_angle < 60.0:
		fail("hand did not snap shut: %.0f deg then %.0f deg" % [open_angle, closed_angle])
	panel.free()


func test_the_bottles_light_from_the_far_table_to_the_near_one() -> void:
	var panel: Node3D = await _open(4)
	if panel == null:
		return
	var lamps: Array = panel.get("_lamps")
	_seek(panel, 0.0)
	for lamp: OmniLight3D in lamps:
		if lamp.light_energy > 0.0:
			fail("a table is already lit at 0 s")
	# Halfway, the far end is lit and the nearest table is still dark.
	_seek(panel, 2.75)
	if (lamps[lamps.size() - 1] as OmniLight3D).light_energy <= 0.0:
		fail("the far table is dark halfway")
	if (lamps[0] as OmniLight3D).light_energy > 0.0:
		fail("the near table is lit halfway")
	_seek(panel, 5.4)
	for i: int in lamps.size():
		if (lamps[i] as OmniLight3D).light_energy <= 0.0:
			fail("table %d never lights" % i)
	panel.free()
