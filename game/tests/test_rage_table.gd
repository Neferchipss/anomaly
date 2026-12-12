extends RefCounted
## Rage, parry and melee numbers from DESIGN.md → Signature mechanic and Parry / melee. Test only:
## pins every value in one table so a tuning edit that drifts from the design fails here, not in a
## playtest. Nothing else pins these numbers as one table; the behaviour tests check how they play.

const TUNING_PATH := "res://core/tuning.tres"

var _failed: Array[String] = []
var _tuning: Tuning = null


func fail(msg: String) -> void:
	_failed.append(msg)


func _load_tuning() -> Tuning:
	if _tuning == null:
		_tuning = load(TUNING_PATH) as Tuning
	return _tuning


func _check(label: String, actual: float, expected: float) -> void:
	if not is_equal_approx(actual, expected):
		fail("%s: expected %s, got %s" % [label, expected, actual])


func _check_field(field: String, expected: float) -> void:
	var t: Tuning = _load_tuning()
	if t == null:
		fail("failed to load %s" % TUNING_PATH)
		return
	_check(field, float(t.get(field)), expected)


func test_rage_meter() -> void:
	_check_field("rage_max", 100.0)
	_check_field("rage_gain_per_weakpoint_damage", 0.1)
	_check_field("rage_gain_parry", 8.0)


func test_rage_drain_and_duration() -> void:
	_check_field("rage_drain_delay_s", 6.0)
	_check_field("rage_drain_per_s", 5.0)
	_check_field("rage_drain_floor", 50.0)
	_check_field("rage_duration_s", 8.0)


func test_rage_shots() -> void:
	var t: Tuning = _load_tuning()
	if t == null:
		fail("failed to load %s" % TUNING_PATH)
		return
	_check_field("rage_shot_damage", 200.0)
	_check("rage_shot_damage * weakpoint_multiplier", t.rage_shot_damage * t.weakpoint_multiplier, 500.0)
	_check_field("rage_pistol_pierce_count", 3.0)
	_check_field("rage_rifle_burst_rounds", 10.0)
	_check_field("rage_rifle_burst_duration_s", 0.3)
	_check_field("rage_volley_pellets", 16.0)
	_check("rage_shot_damage / rage_rifle_burst_rounds", t.rage_shot_damage / float(t.rage_rifle_burst_rounds), 20.0)
	_check("rage_shot_damage / rage_volley_pellets", t.rage_shot_damage / float(t.rage_volley_pellets), 12.5)


func test_rage_dash() -> void:
	_check_field("rage_dash_distance_m", 7.0)
	_check_field("rage_dash_time_s", 0.15)
	_check_field("rage_dash_cooldown_s", 0.5)


func test_rage_burst_and_herald_snap() -> void:
	_check_field("rage_burst_radius_m", 8.0)
	_check_field("rage_burst_damage", 40.0)
	_check_field("rage_burst_stagger_s", 1.5)
	_check_field("herald_burst_snap_s", 4.0)


func test_parry_window_and_arc() -> void:
	_check_field("parry_window_s", 0.15)
	_check_field("parry_window_rage_s", 0.30)
	_check_field("parry_late_grace_s", 0.05)
	_check_field("parry_arc_deg", 150.0)


func test_parry_stagger_and_weakpoint() -> void:
	_check_field("parry_stagger_s", 1.5)
	_check_field("parry_weakpoint_mult", 1.5)
	_check_field("brute_backhand_parry_stagger_s", 1.0)


func test_melee() -> void:
	_check_field("melee_damage", 20.0)
	_check_field("melee_connect_s", 0.12)
	_check_field("melee_recovery_s", 0.5)
