extends RefCounted
## #1275: every external resource that a UI, effect, weapon, player, pickup, system, audio, art or shader scene
## points at must exist. A broken path only shows up in play (pink mesh, silent sound, empty UI), so this walks
## every .tscn and .tres under res:// (and every preload()/load() string literal in the .gd files) and fails with
## the file and the missing path. Text only: nothing is instantiated.
## Skipped: res://tests, res://tools, and any folder named proof or dev at any depth. An imported asset counts
## as existing when its .import file does. Levels and enemies have their own tests; the overlap is harmless.

const ROOT := "res://"
const SKIP_TOP_LEVEL := ["tests", "tools"]
const SKIP_NAMES := ["proof", "dev"]
const EXT_PATH_PATTERN := 'path="(res://[^"]+)"'
const LOAD_PATH_PATTERN := '\\b(?:preload|load)\\(\\s*"(res://[^"]+)"\\s*\\)'

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_menu_effect_weapon_and_player_path_exists() -> void:
	var files: Array[String] = []
	_collect(ROOT, files)
	files.sort()
	if files.is_empty():
		fail("no .tscn, .tres or .gd files found under %s: the scan is broken" % ROOT)
		return

	var ext_regex := RegEx.new()
	ext_regex.compile(EXT_PATH_PATTERN)
	var load_regex := RegEx.new()
	load_regex.compile(LOAD_PATH_PATTERN)

	var paths_checked := 0
	var files_read := 0
	for file_path: String in files:
		var text := FileAccess.get_file_as_string(file_path)
		if text.is_empty():
			fail("%s: could not read the file" % file_path)
			continue
		files_read += 1
		for res_path: String in _refs_in_text(file_path, text, ext_regex, load_regex):
			paths_checked += 1
			if not _exists(res_path):
				fail("%s: missing %s" % [file_path, res_path])

	print("test_no_missing_resources: checked %d files, %d paths" % [files_read, paths_checked])
	if paths_checked == 0:
		fail("no resource paths found under %s: the scan is broken" % ROOT)


## A broken path in a string copy of a scene must be reported. Guards the checker itself.
func test_checker_flags_a_broken_path_in_a_string_copy() -> void:
	var ext_regex := RegEx.new()
	ext_regex.compile(EXT_PATH_PATTERN)
	var load_regex := RegEx.new()
	load_regex.compile(LOAD_PATH_PATTERN)
	var copy := '[gd_scene format=3]\n[ext_resource type="Texture2D" path="res://ui/__no_such_file__.png" id="1_a"]\n'
	var missing: Array[String] = []
	for res_path: String in _refs_in_text("copy.tscn", copy, ext_regex, load_regex):
		if not _exists(res_path):
			missing.append(res_path)
	if missing != ["res://ui/__no_such_file__.png"]:
		fail("checker missed a broken path in a string copy (found %s)" % str(missing))


## Returns every res:// path a file refers to: ext_resource lines for .tscn/.tres, preload/load literals for .gd.
func _refs_in_text(file_path: String, text: String, ext_regex: RegEx, load_regex: RegEx) -> Array[String]:
	var refs: Array[String] = []
	if file_path.ends_with(".gd"):
		for m: RegExMatch in load_regex.search_all(text):
			refs.append(m.get_string(1))
		return refs
	for line: String in text.split("\n"):
		if not line.begins_with("[ext_resource"):
			continue
		var m: RegExMatch = ext_regex.search(line)
		if m != null:
			refs.append(m.get_string(1))
	return refs


func _exists(res_path: String) -> bool:
	return FileAccess.file_exists(res_path) or FileAccess.file_exists(res_path + ".import")


func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		var ext := file_name.get_extension()
		if ext == "tscn" or ext == "tres" or ext == "gd":
			out.append(dir_path.path_join(file_name))
	for sub: String in dir.get_directories():
		if sub.begins_with(".") or sub in SKIP_NAMES:
			continue
		if dir_path == ROOT and sub in SKIP_TOP_LEVEL:
			continue
		_collect(dir_path.path_join(sub), out)
