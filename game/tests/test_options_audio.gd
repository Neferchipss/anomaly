extends RefCounted

const SettingsScript := preload("res://ui/options/settings.gd")
const TEST_PATH := "user://settings_audio_test.cfg"
const KEYS: Array[StringName] = [&"master_volume", &"music_volume", &"sfx_volume", &"ui_volume"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_volumes_saved_and_loaded() -> void:
	AudioBuses.ensure_loaded()
	var a := _fresh()
	var wanted: Dictionary = {&"master_volume": 80, &"music_volume": 50, &"sfx_volume": 30, &"ui_volume": 0}
	for key: StringName in KEYS:
		if a.get_value(key) != 100:
			fail("%s default should be 100" % key)
	for key: StringName in wanted:
		a.set_value(key, wanted[key])
	var b := SettingsScript.new(TEST_PATH)
	b.load_and_apply()
	for key: StringName in wanted:
		if b.get_value(key) != wanted[key]:
			fail("%s: expected %s, got %s" % [key, wanted[key], b.get_value(key)])
	a.set_value(&"music_volume", 250)
	if a.get_value(&"music_volume") != 100:
		fail("volume must clamp to 100")
	_cleanup(a)


func test_volume_drives_bus() -> void:
	AudioBuses.ensure_loaded()
	var s := _fresh()
	var bus: int = AudioServer.get_bus_index(&"Music")
	if bus == -1:
		fail("Music bus missing")
		return
	s.set_value(&"music_volume", 50)
	if not is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.5)):
		fail("50 should be linear_to_db(0.5), got %f" % AudioServer.get_bus_volume_db(bus))
	if AudioServer.is_bus_mute(bus):
		fail("50 must not mute")
	s.set_value(&"music_volume", 0)
	if not AudioServer.is_bus_mute(bus):
		fail("0 must mute the bus")
	s.set_value(&"music_volume", 100)
	if AudioServer.is_bus_mute(bus) or not is_equal_approx(AudioServer.get_bus_volume_db(bus), 0.0):
		fail("100 must unmute at 0 dB")
	_cleanup(s)


## At game start only Master exists: a saved volume must still reach its bus.
func test_saved_volume_applies_before_audio_loads_buses() -> void:
	AudioBuses.ensure_loaded()
	var a := _fresh()
	a.set_value(&"music_volume", 50)
	AudioServer.set_bus_layout(AudioBusLayout.new())
	var b := SettingsScript.new(TEST_PATH)
	b.load_and_apply()
	AudioBuses.ensure_loaded()  # what the game's audio does later
	var bus: int = AudioServer.get_bus_index(&"Music")
	if bus == -1 or not is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.5)):
		fail("saved Music volume was lost when the buses loaded after Settings")
	_cleanup(a)


func test_missing_bus_is_skipped() -> void:
	AudioBuses.ensure_loaded()
	var s := _fresh()
	var bus: int = AudioServer.get_bus_index(&"UI")
	if bus == -1:
		fail("UI bus missing")
		return
	var original: StringName = AudioServer.get_bus_name(bus)
	AudioServer.set_bus_name(bus, &"UI_renamed_for_test")
	s.set_value(&"ui_volume", 40)  # must not error
	if s.get_value(&"ui_volume") != 40:
		fail("value should still be stored with the bus missing")
	AudioServer.set_bus_name(bus, original)
	_cleanup(s)


func _fresh() -> SettingsScript:
	DirAccess.remove_absolute(TEST_PATH)
	return SettingsScript.new(TEST_PATH)


func _cleanup(s: SettingsScript) -> void:
	for key: StringName in KEYS:
		s.set_value(key, 100)
	DirAccess.remove_absolute(TEST_PATH)
