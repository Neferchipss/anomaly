extends RefCounted
## Every @export on Tuning must be read by the game. A field that nothing mentions is a dead
## knob: a balance pass edits it and nothing changes (design/BALANCE.md).
## A field kept on purpose for later goes in ALLOWED_UNUSED with a one-line reason.

const TuningScript := preload("res://core/tuning.gd")
const TUNING_FILES: Array[String] = ["res://core/tuning.gd", "res://core/tuning.tres"]
const EXCLUDED_DIR := "res://tests"
const SCANNED_EXTENSIONS: Array[String] = ["gd", "tscn", "tres"]
## Weapon modes read `Tune.data.<mode>_<key>` by building the name at runtime ("%s_%s" % [id, field]),
## so their fields are checked by the key that the mode quotes here, not by the full name.
const MODE_FIELD_SOURCE := "res://weapons/multi_f/weapon_mode.gd"
const MODE_IDS: Array[String] = ["pistol", "rifle", "volley"]

## field name -> why it may stay unused for now
const ALLOWED_UNUSED: Dictionary = {}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_tuning_field_is_used() -> void:
	var fields := _tuning_fields()
	if fields.is_empty():
		fail("found no @export fields on Tuning; the test is not looking at anything")
		return

	var mentioned := _mentioned_identifiers()
	var mode_source := FileAccess.get_file_as_string(MODE_FIELD_SOURCE)
	var dead: Array[String] = []
	for field in fields:
		if ALLOWED_UNUSED.has(field):
			continue
		if mentioned.has(field) or _mode_field_quoted(field, mode_source):
			continue
		dead.append(field)

	if not dead.is_empty():
		fail("Tuning fields that no game file uses (delete them, or allow with a reason): %s" % ", ".join(dead))


## Names of the @export variables on Tuning (not plain script vars, not Resource's own properties).
func _tuning_fields() -> Array[String]:
	var names: Array[String] = []
	for prop in TuningScript.new().get_property_list():
		var usage := int(prop["usage"])
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_EDITOR:
			names.append(String(prop["name"]))
	return names


## True when `field` is `<mode>_<key>` and the mode source quotes `"<key>"` (e.g. `_tuned("reload_s")`).
func _mode_field_quoted(field: String, mode_source: String) -> bool:
	for mode in MODE_IDS:
		if field.begins_with(mode + "_"):
			var key := field.substr(mode.length() + 1)
			if mode_source.contains("\"%s\"" % key):
				return true
	return false


## Every identifier-like word in the game's .gd, .tscn and .tres files, except the tuning
## files themselves and the tests.
func _mentioned_identifiers() -> Dictionary:
	var words := {}
	var word_re := RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*")
	for path in _project_files("res://"):
		if path in TUNING_FILES or path.begins_with(EXCLUDED_DIR + "/"):
			continue
		var text := FileAccess.get_file_as_string(path)
		for match in word_re.search_all(text):
			words[match.get_string()] = true
	return words


func _project_files(dir_path: String) -> Array[String]:
	var files: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return files
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var path := dir_path.path_join(entry)
			if dir.current_is_dir():
				files.append_array(_project_files(path))
			elif entry.get_extension() in SCANNED_EXTENSIONS:
				files.append(path)
		entry = dir.get_next()
	dir.list_dir_end()
	return files
