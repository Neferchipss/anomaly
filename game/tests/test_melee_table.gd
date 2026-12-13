extends RefCounted
## Parry and melee numbers from DESIGN.md (Parry / melee), pinned in one table so a tuning edit that
## drifts from the design fails here. Test only: change the design first, then the number, then this
## table. Reads res://core/tuning.tres directly.

const TUNING_PATH := "res://core/tuning.tres"

## Field in Tuning -> design value. One line per mismatch is reported with fail().
const TABLE := {
	# Parry
	"parry_window_s": 0.15,
	"parry_late_grace_s": 0.05,
	"parry_arc_deg": 150.0,
	"parry_hitstop_s": 0.15,
	# Melee
	"melee_damage": 20.0,
	"melee_connect_s": 0.12,
	"melee_recovery_s": 0.5,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _load_tuning() -> Tuning:
	return ResourceLoader.load(TUNING_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as Tuning


func test_melee_table_matches_design() -> void:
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
