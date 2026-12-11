extends RefCounted

const SettingsScript := preload("res://ui/options/settings.gd")
const OptionsMenuScene := preload("res://ui/options/options_menu.tscn")
const TEST_PATH := "user://settings_video_test.cfg"
const KEYS: Array[StringName] = [&"window_mode", &"render_scale", &"vsync", &"max_fps", &"brightness", &"quality"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _fresh() -> SettingsScript:
	DirAccess.remove_absolute(TEST_PATH)
	return SettingsScript.new(TEST_PATH)


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func test_defaults_are_todays_behaviour() -> void:
	var s: SettingsScript = _fresh()
	var want: Dictionary = {&"window_mode": "windowed", &"render_scale": 100, &"vsync": true,
		&"max_fps": 0, &"brightness": 1.0, &"quality": "high"}
	for key: StringName in KEYS:
		if s.get_value(key) != want[key]:
			fail("%s default: want %s, got %s" % [key, want[key], s.get_value(key)])


func test_saves_and_reloads() -> void:
	var s: SettingsScript = _fresh()
	var fps: int = Engine.max_fps
	var scale: float = _root().scaling_3d_scale
	var changed: Dictionary = {&"window_mode": "borderless", &"render_scale": 70, &"vsync": false,
		&"max_fps": 144, &"brightness": 1.1, &"quality": "low"}
	for key: StringName in changed:
		s.set_value(key, changed[key])
	var b := SettingsScript.new(TEST_PATH)
	b.load_and_apply()
	for key: StringName in changed:
		if not is_equal_approx(float(b.get_value(key)), float(changed[key])) \
				if changed[key] is float or changed[key] is int else b.get_value(key) != changed[key]:
			fail("%s did not reload: %s" % [key, b.get_value(key)])
	s.set_value(&"render_scale", 10)
	if s.get_value(&"render_scale") != 50:
		fail("render scale must clamp to 50")
	s.set_value(&"max_fps", 99)
	if s.get_value(&"max_fps") != 0:
		fail("unknown max fps must fall back to unlimited")
	s.reset_section("video")
	for key: StringName in KEYS:
		if s.get_value(key) != s.get_default(key):
			fail("reset must restore %s" % key)
	Engine.max_fps = fps
	_root().scaling_3d_scale = scale
	DirAccess.remove_absolute(TEST_PATH)


func test_apply_sets_engine_values() -> void:
	var s: SettingsScript = _fresh()
	var root: Window = _root()
	var fps: int = Engine.max_fps
	var scale: float = root.scaling_3d_scale
	s.set_value(&"render_scale", 75)
	if not is_equal_approx(root.scaling_3d_scale, 0.75):
		fail("scaling_3d_scale: want 0.75, got %s" % root.scaling_3d_scale)
	s.set_value(&"max_fps", 60)
	if Engine.max_fps != 60:
		fail("Engine.max_fps: want 60, got %d" % Engine.max_fps)
	s.set_value(&"vsync", false)
	if s.applied_vsync_mode != DisplayServer.VSYNC_DISABLED:
		fail("vsync off must request VSYNC_DISABLED")
	s.set_value(&"vsync", true)
	if s.applied_vsync_mode != DisplayServer.VSYNC_ENABLED:
		fail("vsync on must request VSYNC_ENABLED")
	s.set_value(&"window_mode", "fullscreen")
	if s.applied_window_mode != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		fail("fullscreen mode not requested")
	s.set_value(&"window_mode", "borderless")
	if s.applied_window_mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		fail("borderless mode not requested")
	s.set_value(&"window_mode", "windowed")
	if s.applied_window_mode != DisplayServer.WINDOW_MODE_WINDOWED:
		fail("windowed mode not requested")
	s.set_value(&"render_scale", 60)
	s.set_value(&"max_fps", 30)
	s.reset_section("video")
	if not is_equal_approx(root.scaling_3d_scale, 1.0) or Engine.max_fps != 0:
		fail("reset must restore render scale 1.0 and unlimited fps")
	Engine.max_fps = fps
	root.scaling_3d_scale = scale
	DirAccess.remove_absolute(TEST_PATH)


func test_brightness_and_quality_on_scene_nodes() -> void:
	var s: SettingsScript = _fresh()
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	var light := DirectionalLight3D.new()
	light.shadow_enabled = true
	s.set_value(&"brightness", 1.2)
	s.apply_brightness_to(world)
	if not world.environment.adjustment_enabled or not is_equal_approx(world.environment.adjustment_brightness, 1.2):
		fail("brightness 1.2 must set the environment adjustment")
	s.reset_section("video")
	s.apply_brightness_to(world)
	if world.environment.adjustment_enabled or not is_equal_approx(world.environment.adjustment_brightness, 1.0):
		fail("brightness back at 1.0 must restore the scene's own values")
	s.set_value(&"quality", "low")
	s.apply_quality_to(light)
	if light.shadow_enabled:
		fail("low quality must turn light shadows off")
	s.set_value(&"quality", "high")
	s.apply_quality_to(light)
	if not light.shadow_enabled:
		fail("high quality must give the light's shadows back")
	world.free()
	light.free()
	DirAccess.remove_absolute(TEST_PATH)


func test_fov_helper() -> void:
	var text: String = SettingsScript.fov_text(68.0, 16.0 / 9.0)
	if text != "68° V (100° H)":
		fail("fov text at 16:9: got %s" % text)


func test_web_hides_rows() -> void:
	for key: StringName in [&"window_mode", &"vsync", &"max_fps"]:
		if SettingsScript.video_key_visible(key, true):
			fail("%s must be hidden on web" % key)
		if not SettingsScript.video_key_visible(key, false):
			fail("%s must show on desktop" % key)
	for key: StringName in [&"fov", &"render_scale", &"brightness", &"quality"]:
		if not SettingsScript.video_key_visible(key, true):
			fail("%s must stay on web" % key)


func test_options_menu_has_rows() -> void:
	var menu: OptionsMenu = OptionsMenuScene.instantiate()
	menu.settings = _fresh()
	_root().add_child(menu)
	await _root().get_tree().process_frame
	for key: StringName in KEYS:
		if not menu._controls.has(key):
			fail("Video tab is missing the %s row" % key)
	if menu._slider_text(&"fov", 68.0).find(" V (") == -1:
		fail("options FOV label must show both axes")
	menu.queue_free()
	DirAccess.remove_absolute(TEST_PATH)
