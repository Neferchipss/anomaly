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
	panel.set("clock", 3.6)
	var at_cup: Vector3 = hand.position
	panel.set("clock", 5.3)
	var at_gun: Vector3 = hand.position
	if at_gun.x >= at_cup.x:
		fail("the hand did not go past the cup to the gun")
	panel.free()
