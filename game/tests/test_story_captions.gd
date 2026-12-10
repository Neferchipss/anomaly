extends RefCounted
## Story captions: proximity trigger, once per run, text fallback, queueing, option.

const CAPTIONS_SCENE := preload("res://ui/story/story_captions.tscn")
const SettingsScript := preload("res://ui/options/settings.gd")
const TEST_PATH := "user://settings_story_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Returns { caps, cam, world }. The camera is the active one, so proximity reads it.
func _spawn() -> Dictionary:
	Settings.shared().set_value(&"story_captions", true)
	var world := Node3D.new()
	_tree().root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	cam.global_position = Vector3(100.0, 0.0, 0.0)
	var caps: StoryCaptions = CAPTIONS_SCENE.instantiate()
	_tree().root.add_child(caps)
	await _tree().process_frame
	return {"caps": caps, "cam": cam, "world": world}


func _marker(ctx: Dictionary, marker_name: String, pos: Vector3, text: String) -> Node3D:
	var m := Marker3D.new()
	m.name = marker_name
	m.set_meta(&"story_beat", text)
	ctx["world"].add_child(m)
	m.global_position = pos
	return m


func _despawn(ctx: Dictionary) -> void:
	ctx["caps"].queue_free()
	ctx["world"].queue_free()
	Settings.shared().set_value(&"story_captions", true)


func test_shows_once_within_range_and_not_again() -> void:
	var ctx: Dictionary = await _spawn()
	var caps: StoryCaptions = ctx["caps"]
	var cam: Camera3D = ctx["cam"]
	_marker(ctx, "StoryBeat_FakeA", Vector3.ZERO, "[STORY BEAT: fake a]")
	caps._scan()
	caps.check_proximity()
	if caps.is_showing():
		fail("a marker 100 m away must not show")
	cam.global_position = Vector3(6.5, 0.0, 0.0)
	caps.check_proximity()
	if not caps.is_showing() or caps.current_text() != "[STORY BEAT: fake a]":
		fail("within 7 m the marker's own text must show, got '%s'" % caps.current_text())
	caps._on_caption_done()
	cam.global_position = Vector3(100.0, 0.0, 0.0)
	caps.check_proximity()
	cam.global_position = Vector3(2.0, 0.0, 0.0)
	caps.check_proximity()
	if caps.is_showing() or caps.queued_count() != 0:
		fail("leaving and returning must not repeat the caption")
	_despawn(ctx)


func test_text_comes_from_lines_file_by_id() -> void:
	var ctx: Dictionary = await _spawn()
	var caps: StoryCaptions = ctx["caps"]
	caps.lines = StoryLines.new()
	caps.lines.lines = {"StoryBeat_FakeB": "Written by NEFER"}
	ctx["cam"].global_position = Vector3(1.0, 0.0, 0.0)
	_marker(ctx, "StoryBeat_FakeB", Vector3.ZERO, "[placeholder]")
	caps._scan()
	caps.check_proximity()
	if caps.current_text() != "Written by NEFER":
		fail("text id in the lines file must win, got '%s'" % caps.current_text())
	_despawn(ctx)


func test_second_beat_queues() -> void:
	var ctx: Dictionary = await _spawn()
	var caps: StoryCaptions = ctx["caps"]
	ctx["cam"].global_position = Vector3(1.0, 0.0, 0.0)
	_marker(ctx, "StoryBeat_FakeC", Vector3.ZERO, "first")
	_marker(ctx, "StoryBeat_FakeD", Vector3(2.0, 0.0, 0.0), "second")
	caps._scan()
	caps.check_proximity()
	if caps.current_text() != "first" and caps.current_text() != "second":
		fail("one caption must be on screen")
	if caps.queued_count() != 1:
		fail("the second beat must queue, queued=%d" % caps.queued_count())
	var shown_first: String = caps.current_text()
	caps._on_caption_done()
	if caps.current_text() == shown_first or not caps.is_showing():
		fail("after the first ends, the queued one shows")
	_despawn(ctx)


func test_option_hides_immediately_and_persists() -> void:
	var ctx: Dictionary = await _spawn()
	var caps: StoryCaptions = ctx["caps"]
	ctx["cam"].global_position = Vector3(1.0, 0.0, 0.0)
	_marker(ctx, "StoryBeat_FakeE", Vector3.ZERO, "x")
	_marker(ctx, "StoryBeat_FakeF", Vector3(1.0, 0.0, 0.0), "y")
	caps._scan()
	caps.check_proximity()
	Settings.shared().set_value(&"story_captions", false)
	if caps.is_showing() or caps.queued_count() != 0:
		fail("turning the option off must hide and clear at once")
	var s := SettingsScript.new(TEST_PATH)
	if s.get_value(&"story_captions") != true:
		fail("story_captions defaults to on")
	s.set_value(&"story_captions", false)
	var again := SettingsScript.new(TEST_PATH)
	again.load_and_apply()
	if again.get_value(&"story_captions") != false:
		fail("story_captions must persist across restarts")
	DirAccess.remove_absolute(TEST_PATH)
	_despawn(ctx)


func test_hud_includes_captions_and_never_blocks_input() -> void:
	var hud: Node = preload("res://ui/hud/hud.tscn").instantiate()
	_tree().root.add_child(hud)
	await _tree().process_frame
	var caps: StoryCaptions = hud.get_node_or_null("StoryCaptions")
	if caps == null:
		fail("hud.tscn must instance StoryCaptions")
	else:
		for c: Control in [caps.get_node("%Root"), caps.get_node("%Bubble"), caps.get_node("%CaptionLabel")]:
			if c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				fail("%s must ignore the mouse" % c.name)
	hud.queue_free()
