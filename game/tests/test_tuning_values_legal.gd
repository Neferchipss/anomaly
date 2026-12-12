extends RefCounted
## Checks the shipped tuning resource as a whole (#1274): every @export_range holds, no float is NaN or
## infinite, no duration / distance / speed (`_s`, `_m`, `_mps`) is negative, and tuning.tres stores no key
## the Tuning script no longer declares. #1220 checks that every setting is used; this checks the values are legal.

const TuningScript := preload("res://core/tuning.gd")
const TUNING_PATH := "res://core/tuning.tres"
const SIGN_CHECKED_SUFFIXES: Array[String] = ["_s", "_m", "_mps"]
## Built-in Resource property every resource file stores; not a Tuning field.
const BUILTIN_RESOURCE_KEYS: Array[String] = ["script"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_shipped_values_within_export_range() -> void:
	var tuning: Resource = _load_shipped()
	if tuning == null:
		return
	if _range_prop_count() == 0:
		fail("Tuning has no PROPERTY_HINT_RANGE fields; the range check would pass without checking anything")
	for problem: String in _range_problems(tuning):
		fail(problem)


func test_shipped_floats_are_finite() -> void:
	var tuning: Resource = _load_shipped()
	if tuning == null:
		return
	for problem: String in _finite_problems(tuning):
		fail(problem)


func test_shipped_durations_distances_speeds_not_negative() -> void:
	var tuning: Resource = _load_shipped()
	if tuning == null:
		return
	for problem: String in _sign_problems(tuning):
		fail(problem)


func test_shipped_file_has_no_stale_keys() -> void:
	if not FileAccess.file_exists(TUNING_PATH):
		fail("%s does not exist" % TUNING_PATH)
		return
	var text: String = FileAccess.get_file_as_string(TUNING_PATH)
	for problem: String in _stale_key_problems(text):
		fail(problem)


## The checkers must catch a bad value. Each case works on a duplicate, never on the shipped file.
func test_checker_catches_out_of_range_value_in_duplicate() -> void:
	var tuning: Resource = _load_shipped()
	if tuning == null:
		return
	var dup: Resource = tuning.duplicate()
	dup.set("player_run_speed", 500.0) # range 0.5 .. 50.0
	if not is_equal_approx(float(dup.get("player_run_speed")), 500.0):
		fail("duplicate did not take the out-of-range value (test setup broken)")
		return
	if not _any_mentions(_range_problems(dup), "player_run_speed"):
		fail("range check missed player_run_speed = 500.0 (range 0.5 .. 50.0) in a duplicate")


func test_checker_catches_nan_in_duplicate() -> void:
	var tuning: Resource = _load_shipped()
	if tuning == null:
		return
	var dup: Resource = tuning.duplicate()
	dup.set("player_fall_death_depth_m", NAN)
	if not _any_mentions(_finite_problems(dup), "player_fall_death_depth_m"):
		fail("finite check missed NaN in player_fall_death_depth_m of a duplicate")


func test_checker_catches_negative_duration_in_duplicate() -> void:
	var tuning: Resource = _load_shipped()
	if tuning == null:
		return
	var dup: Resource = tuning.duplicate()
	dup.set("player_accel_s", -0.5)
	if not _any_mentions(_sign_problems(dup), "player_accel_s"):
		fail("sign check missed player_accel_s = -0.5 in a duplicate")


func test_checker_catches_stale_key_in_tres_text() -> void:
	if not FileAccess.file_exists(TUNING_PATH):
		fail("%s does not exist" % TUNING_PATH)
		return
	var text: String = FileAccess.get_file_as_string(TUNING_PATH) + "\nremoved_old_setting = 1.0\n"
	if not _any_mentions(_stale_key_problems(text), "removed_old_setting"):
		fail("stale-key check missed a key the script does not declare (removed_old_setting)")


func _load_shipped() -> Resource:
	var res: Resource = load(TUNING_PATH)
	if res == null or res.get_script() != TuningScript:
		fail("%s did not load as a Tuning resource" % TUNING_PATH)
		return null
	return res


## Properties declared by the Tuning script itself (exported fields, groups excluded by the caller).
func _declared_props() -> Array:
	var script: Script = TuningScript
	return script.get_script_property_list()


func _is_stored(prop: Dictionary) -> bool:
	return (int(prop.get("usage", 0)) & PROPERTY_USAGE_STORAGE) != 0


func _is_number(prop: Dictionary) -> bool:
	var kind: int = int(prop.get("type", TYPE_NIL))
	return kind == TYPE_FLOAT or kind == TYPE_INT


func _range_prop_count() -> int:
	var count: int = 0
	for prop: Dictionary in _declared_props():
		if int(prop.get("hint", PROPERTY_HINT_NONE)) == PROPERTY_HINT_RANGE:
			count += 1
	return count


func _range_problems(res: Resource) -> Array[String]:
	var problems: Array[String] = []
	for prop: Dictionary in _declared_props():
		if int(prop.get("hint", PROPERTY_HINT_NONE)) != PROPERTY_HINT_RANGE or not _is_number(prop):
			continue
		var name: String = str(prop.get("name", ""))
		var parts: PackedStringArray = str(prop.get("hint_string", "")).split(",")
		if parts.size() < 2:
			problems.append("%s has a range hint without min and max" % name)
			continue
		var lo: float = parts[0].strip_edges().to_float()
		var hi: float = parts[1].strip_edges().to_float()
		var value: float = float(res.get(name))
		if value < lo or value > hi:
			problems.append("%s = %s is outside its legal range %s .. %s" % [name, str(value), str(lo), str(hi)])
	return problems


func _finite_problems(res: Resource) -> Array[String]:
	var problems: Array[String] = []
	for prop: Dictionary in _declared_props():
		if not _is_stored(prop) or int(prop.get("type", TYPE_NIL)) != TYPE_FLOAT:
			continue
		var name: String = str(prop.get("name", ""))
		var value: float = float(res.get(name))
		if is_nan(value) or is_inf(value):
			problems.append("%s = %s is not a finite number" % [name, str(value)])
	return problems


func _sign_problems(res: Resource) -> Array[String]:
	var problems: Array[String] = []
	for prop: Dictionary in _declared_props():
		if not _is_stored(prop) or not _is_number(prop):
			continue
		var name: String = str(prop.get("name", ""))
		var checked: bool = false
		for suffix: String in SIGN_CHECKED_SUFFIXES:
			if name.ends_with(suffix):
				checked = true
				break
		if not checked:
			continue
		var value: float = float(res.get(name))
		if value < 0.0:
			problems.append("%s = %s is negative; durations, distances and speeds must be 0 or more" % [name, str(value)])
	return problems


## Keys of the `[resource]` section of the .tres text that the Tuning script does not declare.
func _stale_key_problems(text: String) -> Array[String]:
	var declared: Dictionary = {}
	for prop: Dictionary in _declared_props():
		declared[str(prop.get("name", ""))] = true

	var problems: Array[String] = []
	var in_resource: bool = false
	var key_count: int = 0
	for raw_line: String in text.split("\n"):
		var line: String = raw_line.strip_edges()
		if line.begins_with("["):
			in_resource = line == "[resource]"
			continue
		if not in_resource or line.is_empty() or line.begins_with(";"):
			continue
		var eq: int = line.find(" = ")
		if eq <= 0:
			continue
		var key: String = line.substr(0, eq).strip_edges()
		key_count += 1
		if not declared.has(key) and not BUILTIN_RESOURCE_KEYS.has(key):
			problems.append("%s stores '%s', which Tuning no longer declares (remove the key or restore the field)" % [TUNING_PATH, key])
	if key_count == 0:
		problems.append("no keys found in the [resource] section of %s; the stale-key check cannot run" % TUNING_PATH)
	return problems


func _any_mentions(problems: Array[String], needle: String) -> bool:
	for problem: String in problems:
		if problem.contains(needle):
			return true
	return false
