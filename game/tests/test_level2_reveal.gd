extends RefCounted
## #2155: what a viewer must not see on the Level 2 walk: stand-in caption and sign text, a blank white slab for
## an exit gate, lamps that hang in mid-air, a white release pad.

const LEVEL := "res://levels/level2/level_2.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _open_level() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var level := (load(LEVEL) as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	tree.current_scene = level
	for i: int in 4:
		await tree.physics_frame
	await tree.process_frame
	return level


func _close(level: Node3D) -> void:
	(Engine.get_main_loop() as SceneTree).paused = false
	level.get_parent().remove_child(level)
	(Engine.get_main_loop() as SceneTree).current_scene = null
	level.free()


func test_the_hud_shows_no_stand_in_story_caption() -> void:
	var level: Node3D = await _open_level()
	var captions := level.get_node("HUD/StoryCaptions") as StoryCaptions
	var marker := level.get_node("StoryBeat_ScorchedBusHull") as Node3D
	var camera := Camera3D.new()
	level.add_child(camera)
	camera.global_position = marker.global_position
	camera.make_current()
	captions.check_proximity()
	# A written line may show; only the bracketed placeholder must not.
	if captions.is_showing() and captions.current_text().begins_with("["):
		fail("the HUD shows the stand-in caption '%s'" % captions.current_text())
	_close(level)


func test_no_sign_shows_stand_in_text() -> void:
	var level: Node3D = await _open_level()
	for label: Label3D in level.find_children("*", "Label3D", true, false):
		if label.text.begins_with("SIGN TEXT") and label.visible:
			fail("%s shows '%s'" % [level.get_path_to(label), label.text])
	_close(level)


func test_the_exit_gate_is_a_door_in_a_lit_frame() -> void:
	var level: Node3D = await _open_level()
	var frame := level.get_node("ExitCorridor/GateFrame") as CSGBox3D
	var door := level.get_node_or_null("ExitCorridor/GateDoor") as CSGBox3D
	if door == null:
		fail("the exit gate is a blank white slab")
	else:
		# The player comes from +z: the door stands in front of the lit slab and leaves a rim of it.
		if door.position.z <= frame.position.z:
			fail("the door is behind the lit frame")
		if door.size.x >= frame.size.x:
			fail("the door hides the whole lit frame")
		if door.material == null:
			fail("the door has no material")
	_close(level)


func test_every_breadcrumb_lamp_stands_on_a_post() -> void:
	var level: Node3D = await _open_level()
	var groups: int = 0
	for lamps: Node in level.find_children("BreadcrumbLamps", "BreadcrumbLamps", true, false):
		groups += 1
		var posts := lamps.get_node_or_null("Posts") as MultiMeshInstance3D
		var want: int = (lamps as BreadcrumbLamps).lamp_points().size()
		if posts == null or posts.multimesh.instance_count != want:
			fail("%s: %d lamps without a post each" % [level.get_path_to(lamps), want])
	if groups == 0:
		fail("found no BreadcrumbLamps: the check would pass without checking anything")
	_close(level)


func test_the_release_pad_is_dimmer_than_the_exit_gate() -> void:
	var level: Node3D = await _open_level()
	var pad := (level.get_node("Loopback/ReleasePad/PadGlow") as CSGBox3D).material as StandardMaterial3D
	var gate := (level.get_node("ExitCorridor/GateFrame") as CSGBox3D).material as StandardMaterial3D
	if pad.emission_energy_multiplier >= gate.emission_energy_multiplier:
		fail("the release pad burns as bright as the exit gate: a blank white slab on the floor")
	_close(level)
