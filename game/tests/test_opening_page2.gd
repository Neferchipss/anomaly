extends RefCounted
## #2036: opening comic page 2 (panels 5-7). Each panel scene plays alone at the script's length.

const PANELS := {
	"res://ui/cinematic/opening/p05.tscn": 3.0,
	"res://ui/cinematic/opening/p06.tscn": 6.0,
	"res://ui/cinematic/opening/p07.tscn": 4.0,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_page2_panels_have_shot_and_panel_animation_of_script_length() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in PANELS:
		if not ResourceLoader.exists(path):
			fail("missing scene %s" % path)
			continue
		var panel := (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(panel)
		await tree.process_frame
		if panel.name != &"OpeningPanel":
			fail("%s root is %s" % [path, panel.name])
		var shot := panel.get_node_or_null(^"Shot") as Camera3D
		var player := panel.get_node_or_null(^"AnimationPlayer") as AnimationPlayer
		if shot == null:
			fail("%s has no Camera3D Shot" % path)
		if player == null or not player.has_animation(&"panel"):
			fail("%s has no animation 'panel'" % path)
		elif not is_equal_approx(player.get_animation(&"panel").length, PANELS[path]):
			fail("%s length %f" % [path, player.get_animation(&"panel").length])
		elif shot != null:
			player.play(&"panel")
			player.seek(0.0, true)
			var start := shot.global_transform
			player.seek(PANELS[path] * 0.6, true)
			if shot.global_transform.is_equal_approx(start):
				fail("%s camera does not move" % path)
		panel.queue_free()
		await tree.process_frame


## The black (eyes shut) and white (page turn) washes must fill the frame, or they never show.
func test_page2_washes_cover_the_frame() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in ["res://ui/cinematic/opening/p06.tscn", "res://ui/cinematic/opening/p07.tscn"]:
		# As the comic player holds it: in a SubViewport that is sized after the scene is added.
		var frame := SubViewport.new()
		tree.root.add_child(frame)
		var panel := (load(path) as PackedScene).instantiate() as Node3D
		frame.add_child(panel)
		frame.size = Vector2i(1920, 1080)
		await tree.process_frame
		var washes := panel.find_children("*", "ColorRect", true, false)
		if washes.size() != 1:
			fail("%s has %d washes" % [path, washes.size()])
		for wash: ColorRect in washes:
			if not wash.size.is_equal_approx(Vector2(1920, 1080)):
				fail("%s wash is %s in a 1920x1080 frame" % [path, wash.size])
		frame.queue_free()
		await tree.process_frame
