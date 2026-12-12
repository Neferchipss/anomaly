extends RefCounted

## A damaged or hand-edited settings file loads sane options, and save never leaves a half-written file.

const SettingsScript := preload("res://ui/options/settings.gd")
const TEST_PATH := "user://settings_damage_test.cfg"
const TMP_PATH := TEST_PATH + ".tmp"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _clean() -> void:
	for path: String in [TEST_PATH, TMP_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _write_text(text: String) -> void:
	var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _codes(action: StringName, device: StringName) -> Array:
	var found: Array = []
	for ev: InputEvent in SettingsScript.get_events(action, device):
		found.append(SettingsScript.encode_event(ev))
	return found


func _default_codes(action: StringName, device: StringName) -> Array:
	var found: Array = []
	for ev: InputEvent in SettingsScript.default_events(action, device):
		found.append(SettingsScript.encode_event(ev))
	return found


## Every key the settings file can hold has its default, and the look/FOV values are the Tune defaults.
func _expect_defaults(s: SettingsScript, label: String) -> void:
	for key: StringName in [&"fov", &"mouse_sensitivity", &"aim_assist", &"gore", &"invert_y", &"window_mode"]:
		if s.get_value(key) != s.get_default(key):
			fail("%s: %s should be default %s, got %s" % [label, key, s.get_default(key), s.get_value(key)])
	if not is_equal_approx(Tune.data.player_fov_deg, s.get_default(&"fov")):
		fail("%s: Tune FOV should be the default, got %s" % [label, Tune.data.player_fov_deg])


func test_garbage_text_gives_defaults() -> void:
	_clean()
	_write_text("[options.video\nfov = {{{ not a file ]]\n@@@ %%% \"unclosed\n")
	var s := SettingsScript.new(TEST_PATH)
	s.load_and_apply()
	_expect_defaults(s, "garbage")
	_clean()


func test_empty_file_gives_defaults() -> void:
	_clean()
	_write_text("")
	var s := SettingsScript.new(TEST_PATH)
	s.load_and_apply()
	_expect_defaults(s, "empty file")
	_clean()


func test_wrong_values_are_replaced_one_by_one() -> void:
	_clean()
	var cfg := ConfigFile.new()
	cfg.set_value("options.video", "fov", 9999.0)
	cfg.set_value("options.controls", "mouse_sensitivity", -5.0)
	cfg.set_value("options.controls", "aim_assist", "lots")
	cfg.set_value("options.controls", "invert_y", true)
	cfg.set_value("options.gameplay", "gore", false)
	cfg.set_value("options.video", "quality", "ultra")
	cfg.save(TEST_PATH)

	var s := SettingsScript.new(TEST_PATH)
	s.load_and_apply()
	if s.get_value(&"fov") != s.get_default(&"fov") or not is_equal_approx(Tune.data.player_fov_deg, s.get_default(&"fov")):
		fail("FOV 9999 must give the default FOV, got %s" % s.get_value(&"fov"))
	if s.get_value(&"mouse_sensitivity") != s.get_default(&"mouse_sensitivity") \
			or not is_equal_approx(Tune.data.player_mouse_sensitivity_deg, s.get_default(&"mouse_sensitivity")):
		fail("sensitivity -5 must give the default, got %s" % s.get_value(&"mouse_sensitivity"))
	if s.get_value(&"aim_assist") != 50 or not is_equal_approx(Tune.data.aim_assist_strength, 0.5):
		fail("aim assist as a string must give 50 %% (0.5), got %s / %s" % [s.get_value(&"aim_assist"), Tune.data.aim_assist_strength])
	if s.get_value(&"quality") != "high":
		fail("unknown quality choice must give the default, got %s" % s.get_value(&"quality"))
	if s.get_value(&"invert_y") != true or s.get_value(&"gore") != false:
		fail("valid values next to bad ones must be kept (invert_y, gore)")
	_clean()


func test_rebind_to_unknown_action_or_missing_key_is_ignored() -> void:
	_clean()
	var cfg := ConfigFile.new()
	cfg.set_value("options.bindings", "not_an_action/kbm", PackedStringArray(["key:%d" % KEY_Z]))
	cfg.set_value("options.bindings", "jump/kbm", PackedStringArray(["key:99999999"]))
	cfg.set_value("options.bindings", "fire/kbm", PackedStringArray(["key:%d" % KEY_F]))
	cfg.save(TEST_PATH)

	var s := SettingsScript.new(TEST_PATH)
	s.load_and_apply()
	if InputMap.has_action(&"not_an_action"):
		fail("an unknown action must not appear in the InputMap")
	if _codes(&"jump", &"kbm") != _default_codes(&"jump", &"kbm"):
		fail("a binding to a key that does not exist must fall back to the default, got %s" % str(_codes(&"jump", &"kbm")))
	if _codes(&"fire", &"kbm") != ["key:%d" % KEY_F]:
		fail("a valid binding in the same file must still load, got %s" % str(_codes(&"fire", &"kbm")))
	s.rebind(&"not_an_action", SettingsScript.decode_event("key:%d" % KEY_Z))
	if InputMap.has_action(&"not_an_action"):
		fail("rebinding an unknown action must not create it")
	s.reset_bindings()
	_clean()


## Guard: the real-key check must not drop any key the project binds by default.
func test_default_bindings_survive_a_file_load() -> void:
	_clean()
	var cfg := ConfigFile.new()
	for action: StringName in SettingsScript.ACTIONS:
		for device: StringName in [&"kbm", &"pad"]:
			var codes := PackedStringArray()
			for ev: InputEvent in SettingsScript.default_events(action, device):
				codes.append(SettingsScript.encode_event(ev))
			if not codes.is_empty():
				cfg.set_value("options.bindings", "%s/%s" % [action, device], codes)
	cfg.save(TEST_PATH)
	var s := SettingsScript.new(TEST_PATH)
	s.load_and_apply()
	for action: StringName in SettingsScript.ACTIONS:
		for device: StringName in [&"kbm", &"pad"]:
			if _codes(action, device) != _default_codes(action, device):
				fail("default %s %s binding lost on load: %s" % [action, device, str(_codes(action, device))])
	s.reset_bindings()
	_clean()


func test_normal_save_leaves_no_tmp_file() -> void:
	_clean()
	var s := SettingsScript.new(TEST_PATH)
	s.set_value(&"gore", false)
	s.set_value(&"fov", 80.0)
	if FileAccess.file_exists(TMP_PATH):
		fail("a successful save must not leave %s behind" % TMP_PATH)
	var reloaded := SettingsScript.new(TEST_PATH)
	reloaded.load_and_apply()
	if reloaded.get_value(&"gore") != false or not is_equal_approx(reloaded.get_value(&"fov"), 80.0):
		fail("saved values did not reload")
	s.reset_section("video")
	s.reset_section("gameplay")
	_clean()
