extends RefCounted
## #916: the synthesized sound code is gone. No script references a `*_synth.gd` class, no such file
## exists, and every id in `audio/sfx/SFX-LIST.md` has a recorded file under `audio/sfx/`.

const SFX_DIR := "res://audio/sfx"
const SFX_LIST := "res://audio/sfx/SFX-LIST.md"

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func test_no_script_references_a_synth() -> void:
	var files: Array[String] = []
	_collect("res://", [".gd", ".tscn"], files)
	var rx := RegEx.new()
	# a `*_synth.gd` path or a `FooSynth` / `FooSfxSynth` class name
	rx.compile("\\w+_synth\\.gd|\\b[A-Z]\\w*Synth(Script)?\\b")
	for path: String in files:
		_check(not path.ends_with("_synth.gd"), "%s is a synth sound builder" % path)
		if path.begins_with("res://tests/"):
			continue
		var found: RegExMatch = rx.search(FileAccess.get_file_as_string(path))
		_check(found == null, "%s references %s" % [path, "" if found == null else found.get_string()])
	_check(files.size() > 100, "only %d scripts scanned" % files.size())


func test_every_sfx_list_id_has_a_file() -> void:
	var audio_files: Array[String] = []
	_collect(SFX_DIR, [".ogg"], audio_files)
	var take := RegEx.new()
	take.compile("_\\d\\d\\.ogg$")
	var have: Dictionary = {}
	for path: String in audio_files:
		have[take.sub(path.get_file(), "")] = true
	var row := RegEx.new()
	row.compile("(?m)^\\|\\s*`(sfx_[a-z0-9_]+)`")
	var ids: Array[RegExMatch] = row.search_all(FileAccess.get_file_as_string(SFX_LIST))
	_check(ids.size() >= 200, "SFX-LIST has %d ids, expected the full list" % ids.size())
	for found: RegExMatch in ids:
		_check(have.has(found.get_string(1)), "%s has no file under %s" % [found.get_string(1), SFX_DIR])


func _collect(dir: String, endings: Array, out: Array[String]) -> void:
	for sub: String in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			_collect(dir.path_join(sub), endings, out)
	for file: String in DirAccess.get_files_at(dir):
		for ending: String in endings:
			if file.ends_with(ending):
				out.append(dir.path_join(file))
