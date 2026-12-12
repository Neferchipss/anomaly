extends RefCounted
## #1217: the Settings defaults are the values the game plays. A fresh install, and Reset controls /
## Reset tab, must leave every Tune field this menu owns equal to the value in res://core/tuning.tres.

const SettingsScript := preload("res://ui/options/settings.gd")
const TuningScript := preload("res://core/tuning.gd")
const TUNING_PATH := "res://core/tuning.tres"
const TEST_PATH := "user://settings_defaults_match_test.cfg"
## Every Tune field a Settings default writes (menu key -> Tune field).
const MAPPED_FIELDS: Array[String] = [
	"look_stick_curve", "look_stick_deadzone_inner", "look_stick_deadzone_outer", "aim_assist_strength",
	"vibration_strength", "look_invert_y", "player_mouse_sensitivity_deg", "player_stick_look_speed_deg",
	"player_fov_deg", "impact_feel_intensity", "gore_enabled", "damage_numbers_enabled", "damage_numbers_scale",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_defaults_leave_tune_at_the_tuning_resource_values() -> void:
	var tres: TuningScript = ResourceLoader.load(TUNING_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as TuningScript
	if tres == null:
		fail("could not load %s" % TUNING_PATH)
		return
	var saved: Dictionary = _snapshot()
	DirAccess.remove_absolute(TEST_PATH)

	# A fresh install: no saved file, so Tune is what the game loaded from tuning.tres.
	var s := SettingsScript.new(TEST_PATH)
	for section: String in ["controls", "gameplay", "video"]:
		s.reset_section(section)

	for field: String in MAPPED_FIELDS:
		var got: Variant = Tune.data.get(field)
		var wanted: Variant = tres.get(field)
		var same: bool = is_equal_approx(got, wanted) if wanted is float else got == wanted
		if not same:
			fail("%s: defaults leave Tune at %s, tuning.tres has %s" % [field, got, wanted])

	var curve_name: String = SettingsScript.CHOICES[&"response_curve"][tres.look_stick_curve]
	if s.get_value(&"response_curve") != curve_name:
		fail("response_curve shows %s, the game plays %s" % [s.get_value(&"response_curve"), curve_name])

	_restore(saved)
	DirAccess.remove_absolute(TEST_PATH)


func _snapshot() -> Dictionary:
	var values: Dictionary = {}
	for field: String in MAPPED_FIELDS:
		values[field] = Tune.data.get(field)
	return values


func _restore(values: Dictionary) -> void:
	for field: String in values:
		Tune.data.set(field, values[field])
