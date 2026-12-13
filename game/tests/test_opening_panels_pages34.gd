extends RefCounted
## Panels 8 to 11 of the opening comic (#2037): each plays alone at the script's length, and 10 and 11
## share one camera.

const LENGTHS := {8: 5.5, 9: 4.5, 10: 6.0, 11: 6.0}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _open(n: int) -> Node3D:
	var path: String = "res://ui/cinematic/opening/p%02d.tscn" % n
	if not ResourceLoader.exists(path):
		fail("%s is missing" % path)
		return null
	var panel: Node3D = (load(path) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(panel)
	return panel


func test_each_panel_has_its_camera_and_length() -> void:
	for n: int in LENGTHS:
		var panel: Node3D = _open(n)
		if panel == null:
			continue
		if panel.name != "OpeningPanel" or not panel.get_node_or_null("Shot") is Camera3D:
			fail("p%02d needs root OpeningPanel with a Camera3D named Shot" % n)
		var player := panel.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if player == null or not player.has_animation("panel"):
			fail("p%02d has no 'panel' animation" % n)
		elif not is_equal_approx(player.get_animation("panel").length, LENGTHS[n]):
			fail("p%02d is %s s, wants %s" % [n, player.get_animation("panel").length, LENGTHS[n]])
		else:
			player.play("panel")
			player.seek(LENGTHS[n] - 0.01, true)
			if not is_equal_approx(panel.get("clock"), LENGTHS[n] - 0.01):
				fail("p%02d does not follow its animation" % n)
		panel.free()


func test_chair_panels_share_the_camera_and_only_the_man_differs() -> void:
	var with_man: Node3D = _open(10)
	var empty: Node3D = _open(11)
	if with_man == null or empty == null:
		return
	var a := with_man.get_node("Shot") as Camera3D
	var b := empty.get_node("Shot") as Camera3D
	if not a.transform.is_equal_approx(b.transform) or not is_equal_approx(a.fov, b.fov):
		fail("panels 10 and 11 do not use the same camera")
	if not with_man.get("man_present") or empty.get("man_present"):
		fail("the man sits in panel 10 and is gone in panel 11")
	with_man.free()
	empty.free()


func test_the_hand_waits_two_seconds_then_ends_on_the_gun() -> void:
	var panel: Node3D = _open(11)
	if panel == null:
		return
	var hand: Node3D = panel.get("_hand")
	panel.set("clock", 0.0)
	var start: Vector3 = hand.position
	panel.set("clock", 2.0)
	if not hand.position.is_equal_approx(start):
		fail("the hand moved in the first 2 s")
	panel.set("clock", 3.0)
	var at_cup: Vector3 = hand.position
	panel.set("clock", 4.3)
	var at_gun: Vector3 = hand.position
	if at_gun.x >= at_cup.x:
		fail("the hand did not go past the cup to the gun")
	panel.free()


## The sound tracks' moments (game/audio/cinematic/README.md), in seconds into each panel.
func test_the_hand_closes_on_the_gun_at_4_3() -> void:
	var panel: Node3D = _open(11)
	if panel == null:
		return
	var hand: Node3D = panel.get("_hand")
	panel.set("clock", 4.2)
	if hand.get("_grip") > 0.99:
		fail("the hand is already closed before 4.3 s")
	panel.set("clock", 4.3)
	if hand.get("_grip") < 0.99:
		fail("the hand is not closed on the gun at 4.3 s")
	if absf(hand.position.x - 0.235) > 0.005 or absf(hand.position.z - 0.2) > 0.005:
		fail("the hand is not at the gun at 4.3 s: %s" % hand.position)
	panel.free()


func test_the_cable_beat_passes_the_ear_at_0_8_and_3_0() -> void:
	var panel: Node3D = _open(9)
	if panel == null:
		return
	var shot := panel.get_node("Shot") as Camera3D
	panel.set("clock", 0.0)
	var rest: float = shot.position.y
	for ear: float in [0.8, 3.0]:
		panel.set("clock", ear - 0.02)
		if absf(shot.position.y - rest) > 0.001:
			fail("the ground jumps before the %s s beat" % ear)
		panel.set("clock", ear + 0.04)
		if absf(shot.position.y - rest) < 0.01:
			fail("the ground does not jump at %s s" % ear)
	panel.free()


func test_the_far_beats_show_in_panels_8_and_10() -> void:
	for data: Array in [[8, 1.2], [8, 3.9], [10, 2.6]]:
		var panel: Node3D = _open(data[0])
		if panel == null:
			continue
		var shot := panel.get_node("Shot") as Camera3D
		panel.set("clock", data[1] - 0.02)
		var before: float = shot.fov
		panel.set("clock", data[1] + 0.02)
		if before - shot.fov < 0.5:
			fail("p%02d shows nothing on the %s s beat" % [data[0], data[1]])
		panel.free()
