extends RefCounted
## Tool and movement numbers from DESIGN.md (movement, health pickups, grapple, satchel), pinned in
## one table so a tuning edit that drifts from the design fails here. Test only: change the design
## first, then the number, then this table. Reads res://core/tuning.tres directly.

const TUNING_PATH := "res://core/tuning.tres"

## Field in Tuning -> design value. One line per mismatch is reported with fail().
const TABLE := {
	# Movement and health
	"player_run_speed": 10.5,
	"player_jump_height_m": 1.6,
	"player_air_control": 0.7,
	"player_max_health": 100.0,
	# Health pickups
	"health_small_heal": 15.0,
	"health_large_heal": 50.0,
	"health_drop_weakpoint_chance": 0.35,
	# Grapple: aim
	"grapple_range_m": 25.0,
	"grapple_aim_cone_deg": 12.0,
	"grapple_aim_cone_gamepad_deg": 18.0,
	# Grapple: arc and early release
	"grapple_min_pull_time_s": 0.25,
	"grapple_max_pull_time_s": 0.65,
	"grapple_early_release_min_s": 0.15,
	"grapple_early_release_lift_mps": 5.0,
	# Grapple: cooldowns
	"grapple_cooldown_s": 0.0,
	"grapple_same_point_cooldown_s": 2.0,
	# Satchel
	"satchel_max": 3,
	"satchel_start": 2,
	"satchel_damage": 80.0,
	"satchel_radius_m": 5.0,
	"satchel_throw_cooldown_s": 0.8,
	"satchel_blast_jump_m": 8.0,
	"satchel_blast_jump_edge_m": 3.0,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _load_tuning() -> Tuning:
	return ResourceLoader.load(TUNING_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as Tuning


func test_tools_table_matches_design() -> void:
	var t: Tuning = _load_tuning()
	if t == null:
		fail("failed to load %s as Tuning" % TUNING_PATH)
		return
	var fields: Array = TABLE.keys()
	fields.sort()
	for field: String in fields:
		var expected: float = float(TABLE[field])
		var raw: Variant = t.get(field)
		if raw == null or not (raw is float or raw is int):
			fail("%s: expected %s, got %s" % [field, expected, raw])
			continue
		var actual: float = float(raw)
		if not is_equal_approx(actual, expected):
			fail("%s: expected %s, got %s" % [field, expected, actual])
