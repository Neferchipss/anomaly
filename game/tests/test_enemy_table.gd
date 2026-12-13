extends RefCounted
## The enemy roster table from DESIGN, Enemies (D-001), pinned as one set of numbers. Arenas are
## tuned around these values, so a change here is a design change: update DESIGN and this table
## together. Reads `res://core/tuning.tres` directly. Each mismatch is one `fail("<field>: expected X,
## got Y")` line. Same idea as `balance/test_balance_targets.gd`, but exact values, not ranges.

const TUNING_PATH := "res://core/tuning.tres"

var _failed: Array[String] = []
var _data: Resource = null


func fail(msg: String) -> void:
	_failed.append(msg)


func _tuning() -> Resource:
	if _data == null:
		_data = load(TUNING_PATH)
	return _data


## Compare one `Tuning` field with the table value. Missing fields and type mismatches fail too.
func _expect(field: String, expected: Variant) -> void:
	var data: Resource = _tuning()
	if data == null:
		fail("%s: expected %s, got no tuning resource at %s" % [field, str(expected), TUNING_PATH])
		return
	var got: Variant = data.get(field)
	if got == null:
		fail("%s: expected %s, got no such field" % [field, str(expected)])
		return
	var same: bool = false
	if expected is float or got is float:
		same = (got is float or got is int) and is_equal_approx(float(got), float(expected))
	else:
		same = typeof(got) == typeof(expected) and got == expected
	if not same:
		fail("%s: expected %s, got %s" % [field, str(expected), str(got)])


func test_jackal_claw_table() -> void:
	_expect("jackal_claw_max_health", 60.0)
	_expect("jackal_claw_swipe_tell_s", 0.55)


func test_pouncer_table() -> void:
	_expect("pouncer_health", 40.0)
	_expect("pouncer_orbit_min_m", 8.0)
	_expect("pouncer_orbit_max_m", 12.0)
	_expect("pouncer_tell_s", 0.7)


func test_brute_health_and_tells_table() -> void:
	_expect("brute_max_health", 1200.0)
	_expect("brute_gatling_spinup_s", 1.0)
	_expect("brute_stomp_tell_s", 0.9)


func test_brute_weakpoint_table() -> void:
	_expect("brute_drum_break_damage", 500.0)
	_expect("brute_tank_break_damage", 390.0)
	_expect("brute_tank_blast_fraction", 0.25)
	_expect("brute_tank_stagger_s", 3.0)
	_expect("brute_charge_stun_s", 2.0)


func test_scrap_kite_table() -> void:
	_expect("kite_health", 150.0)
	_expect("kite_altitude_min_m", 6.0)
	_expect("kite_altitude_max_m", 12.0)
	_expect("kite_orbit_min_m", 6.0)
	_expect("kite_orbit_max_m", 12.0)


func test_herald_table() -> void:
	_expect("herald_max_health", 220.0)
	_expect("herald_max_cables", 3)
	_expect("herald_cable_range_m", 15.0)
	_expect("herald_cabled_body_scale", 0.25)
	_expect("herald_crown_break_damage", 150.0)
	_expect("herald_blast_trigger_m", 4.0)
	_expect("herald_blast_tell_s", 0.9)


func test_attack_token_caps_table() -> void:
	_expect("enemy_attack_tokens_melee", 2)
	_expect("enemy_attack_tokens_ranged", 1)
