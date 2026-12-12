extends RefCounted
## Cut features stay cut (#1447, DESIGN.md "Decided 2026-12-11" -> Cut): no Phase 2 petal saws, no
## Level 5 Overclock breaker-box vault, no difficulty setting. res://tests/ is skipped (this file names
## them); .import files are not one of the scanned types.

const SCANNED_TYPES: Array[String] = ["gd", "tscn", "tres", "cfg"]
const CUT_WORDS: Array[String] = ["petal_saw", "petal saw", "petalsaw", "overclock"]
## "difficulty" is only banned in the scripts where a setting would live.
const DIFFICULTY_ROOTS: Array[String] = ["res://ui/options/", "res://autoload/", "res://core/"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## The banned words that `text`, read from the file at `path`, contains.
func banned_in(path: String, text: String) -> Array[String]:
	var found: Array[String] = []
	var lower: String = text.to_lower()
	for word: String in CUT_WORDS:
		if lower.contains(word):
			found.append(word)
	if path.get_extension() == "gd" and lower.contains("difficulty"):
		for root_path: String in DIFFICULTY_ROOTS:
			if path.begins_with(root_path):
				found.append("difficulty")
				break
	return found


func _collect(dir_path: String, results: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		fail("cannot open %s" % dir_path)
		return
	for file_name: String in dir.get_files():
		if file_name.get_extension() in SCANNED_TYPES:
			results.append(dir_path.path_join(file_name))
	for sub_dir: String in dir.get_directories():
		var sub_path: String = dir_path.path_join(sub_dir)
		if not sub_dir.begins_with(".") and sub_path != "res://tests":
			_collect(sub_path, results)


func test_no_cut_feature_in_the_game() -> void:
	var files: Array[String] = []
	_collect("res://", files)
	if not "res://core/tuning.gd" in files:
		fail("the walk did not reach res://core/tuning.gd (%d files)" % files.size())
	for path: String in files:
		for word: String in banned_in(path, FileAccess.get_file_as_string(path)):
			fail("%s contains the cut \"%s\"" % [path, word])


func test_each_banned_spelling_is_caught_in_any_case() -> void:
	for text: String in ["# petal_saw", "Petal Saw", "PetalSaw", "Overclock vault"]:
		if banned_in("res://levels/a.tscn", text).is_empty():
			fail("not caught: %s" % text)


func test_difficulty_is_banned_only_in_options_autoload_and_core_scripts() -> void:
	for path: String in ["res://ui/options/a.gd", "res://autoload/a.gd", "res://core/a.gd"]:
		if banned_in(path, "var Difficulty := 1") != ["difficulty"]:
			fail("difficulty not caught in %s" % path)
	for path: String in ["res://enemies/a.gd", "res://core/a.tres"]:
		if not banned_in(path, "difficulty").is_empty():
			fail("difficulty wrongly banned in %s" % path)
