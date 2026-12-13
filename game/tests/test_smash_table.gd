extends RefCounted
## Crate smashing numbers from DESIGN.md (fun layer, "Smashing"), pinned in one table so a tuning
## edit that drifts from the design fails here. Test only: change the design first, then the
## number, then this table. Reads res://core/tuning.tres directly.

const TUNING_PATH := "res://core/tuning.tres"

## Field in Tuning -> design value. One line per mismatch is reported with fail().
const TABLE := {
	"fun_cover_hits": 2,
	"fun_arena_cover_drop_cap": 2,
	"fun_drop_collect_m": 3.0,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _load_tuning() -> Tuning:
	return ResourceLoader.load(TUNING_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as Tuning


func test_smash_table_matches_design() -> void:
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
