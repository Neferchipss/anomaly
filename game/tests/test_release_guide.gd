extends RefCounted
# Keeps kb/guides/release.md honest: every game/ or scripts/ path it names must exist in the repo.

const GUIDE := "kb/guides/release.md"
const MIN_PATHS := 3 # the guide names at least the export script, the presets and the test runner

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _repo_root() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()


func test_release_guide_paths_exist() -> void:
	var root := _repo_root()
	var guide_path := root.path_join(GUIDE)
	if not FileAccess.file_exists(guide_path):
		fail("%s does not exist" % GUIDE)
		return

	var text := FileAccess.get_file_as_string(guide_path)
	var re := RegEx.new()
	# game/... or scripts/... not preceded by a word character, slash, dot or dash (so 'tools/scripts/x' is skipped)
	re.compile("(?<![\\w/.-])(?:game|scripts)/[A-Za-z0-9_./-]*[A-Za-z0-9_-]")

	var named: Array[String] = []
	for m: RegExMatch in re.search_all(text):
		var rel := m.get_string()
		if not named.has(rel):
			named.append(rel)

	if named.size() < MIN_PATHS:
		fail("%s names only %d game/ or scripts/ paths; expected at least %d" % [GUIDE, named.size(), MIN_PATHS])

	for rel: String in named:
		var target := root.path_join(rel)
		if not (FileAccess.file_exists(target) or DirAccess.dir_exists_absolute(target)):
			fail("%s names %s, which does not exist in the repo" % [GUIDE, rel])
