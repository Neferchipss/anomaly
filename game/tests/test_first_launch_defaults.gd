extends RefCounted
## A first launch (no settings file) gives the design's defaults: aim assist 50 %,
## gore, damage numbers and vibration on, FOV 68. DESIGN.md -> Controls, Mechanics.

const SettingsScript := preload("res://ui/options/settings.gd")
const TEST_PATH := "user://settings_first_launch_test.cfg"
const PLAYER_SCRIPT := "res://player/player.gd"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_first_launch_values() -> void:
	DirAccess.remove_absolute(TEST_PATH)
	var s := SettingsScript.new(TEST_PATH)  # never the player's own file
	s.load_and_apply()
	var saved: Array = [Tune.data.aim_assist_strength, Tune.data.vibration_strength]
	var want: Dictionary = {
		&"aim_assist": 50, &"vibration": true, &"gore": true, &"damage_numbers": true,
		&"damage_number_size": "m", &"invert_y": false, &"story_captions": true,
		&"speedrun_timer_enabled": false, &"reduce_flashing": false,
		&"window_mode": "windowed", &"vsync": true, &"quality": "high",
		&"master_volume": 100, &"music_volume": 100, &"sfx_volume": 100, &"ui_volume": 100,
	}
	for key: StringName in want:
		_expect(s.get_value(key), want[key], "first-launch %s" % key)
		_expect(s.get_default(key), want[key], "default %s" % key)
	_expect(SettingsScript.RANGES[&"aim_assist"], [0, 100], "aim assist range")
	_expect(SettingsScript.RANGES[&"fov"], [40.0, 100.0], "fov range")
	_expect(s.get_value(&"fov"), 68.0, "first-launch fov")
	_expect(Tune.data.player_fov_deg, 68.0, "Tune fov")
	# apply writes the Tune fields gameplay reads
	s._apply_controls(&"aim_assist", s.get_value(&"aim_assist"))
	s._apply_controls(&"vibration", s.get_value(&"vibration"))
	_expect(Tune.data.aim_assist_strength, 0.5, "Tune aim_assist_strength")
	_expect(Tune.data.vibration_strength, 1.0, "Tune vibration_strength")
	Tune.data.aim_assist_strength = saved[0]
	Tune.data.vibration_strength = saved[1]
	DirAccess.remove_absolute(TEST_PATH)


func test_fresh_file_loads_with_no_keys() -> void:
	DirAccess.remove_absolute(TEST_PATH)
	var s := SettingsScript.new(TEST_PATH)
	s.load_and_apply()
	if not s._values.is_empty():
		fail("a missing file must load with no stored keys, got %s" % str(s._values.keys()))


func test_defaults_sit_inside_their_ranges() -> void:
	var s := SettingsScript.new(TEST_PATH)
	for key: StringName in SettingsScript.DEFAULTS:
		var value: Variant = s.get_default(key)
		if SettingsScript.RANGES.has(key):
			var r: Array = SettingsScript.RANGES[key]
			if float(value) < float(r[0]) or float(value) > float(r[1]):
				fail("%s default %s outside range %s" % [key, value, r])
		if SettingsScript.CHOICES.has(key) and not SettingsScript.CHOICES[key].has(value):
			fail("%s default %s not in choices %s" % [key, value, SettingsScript.CHOICES[key]])


func test_mouse_look_never_reads_aim_assist() -> void:
	var text: String = FileAccess.get_file_as_string(PLAYER_SCRIPT)
	if text.is_empty():
		fail("could not read %s" % PLAYER_SCRIPT)
	if text.contains("aim_assist") or text.contains("AimAssist"):
		fail("player.gd (mouse look path) must not reference aim assist: controllers only")


func _expect(got: Variant, want: Variant, what: String) -> void:
	var same: bool = is_equal_approx(got, want) if got is float and want is float else got == want
	if not same:
		fail("%s: expected %s, got %s" % [what, str(want), str(got)])
