extends RefCounted
## The design's weapons table (DESIGN.md → Weapons and tools) checked against the shipped
## `res://core/tuning.tres`. Each Multi-F Gun mode's numbers, the switching and reload times, the
## weakpoint multiplier and the ammo drop amounts are pinned here. If a tuning pass moves one of
## them, this test fails: change the design first, then the number, then this table.

const TuningScript := preload("res://core/tuning.gd")
const TUNING_PATH := "res://core/tuning.tres"

## Field on Tuning → design value. Reserve -1 means infinite reserve.
const PISTOL_FIELDS := {
	"pistol_damage": 30.0,
	"pistol_fire_rate": 3.0,
	"pistol_mag_size": 12,
	"pistol_reserve_max": -1,
	"pistol_spread_deg": 0.0,
	"pistol_reload_s": 1.0,
}

const RIFLE_FIELDS := {
	"rifle_damage": 12.0,
	"rifle_fire_rate": 10.0,
	"rifle_mag_size": 40,
	"rifle_reserve_max": 160,
	"rifle_reload_s": 1.6,
	"rifle_falloff_start_m": 15.0,
	"rifle_falloff_end_m": 30.0,
	"rifle_falloff_min": 0.5,
}

const VOLLEY_FIELDS := {
	"volley_pellets": 8,
	"volley_damage": 14.0,
	"volley_fire_rate": 1.2,
	"volley_mag_size": 6,
	"volley_reserve_max": 24,
	"volley_falloff_start_m": 8.0,
	"volley_falloff_end_m": 15.0,
	"volley_falloff_min": 0.25,
}

const SHARED_FIELDS := {
	"mode_switch_s": 0.35,
	"stowed_reload_s": 2.0,
	"weakpoint_multiplier": 2.5,
	"ammo_drop_rifle_rounds": 20,
	"ammo_drop_volley_shells": 4,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _load_tuning() -> Resource:
	var res: Resource = load(TUNING_PATH)
	if res == null or res.get_script() != TuningScript:
		fail("%s: expected a Tuning resource, got %s" % [TUNING_PATH, "<null>" if res == null else str(res.get_script())])
		return null
	return res


## Compare one field against its design value; one fail line per mismatch.
func _check_fields(t: Resource, fields: Dictionary) -> void:
	for field: String in fields:
		var expected: float = float(fields[field])
		var got: Variant = t.get(field)
		if got == null or not (got is float or got is int) or absf(float(got) - expected) > 0.0001:
			fail("%s: expected %s, got %s" % [field, str(fields[field]), str(got)])


func test_pistol_matches_design_table() -> void:
	var t: Resource = _load_tuning()
	if t != null:
		_check_fields(t, PISTOL_FIELDS)


func test_rifle_matches_design_table() -> void:
	var t: Resource = _load_tuning()
	if t != null:
		_check_fields(t, RIFLE_FIELDS)
		var spread: Variant = t.get("rifle_spread_deg")
		if not (spread is float or spread is int) or float(spread) <= 0.0:
			fail("rifle_spread_deg: expected > 0 (slight spread), got %s" % str(spread))


func test_volley_matches_design_table() -> void:
	var t: Resource = _load_tuning()
	if t != null:
		_check_fields(t, VOLLEY_FIELDS)


func test_shared_gun_numbers_match_design_table() -> void:
	var t: Resource = _load_tuning()
	if t != null:
		_check_fields(t, SHARED_FIELDS)
