extends RefCounted
## kb/INDEX.md must list every kb/*.md and kb/guides/*.md guide, and every .md it points at must exist.

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _repo() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()


func _index_text() -> String:
	return FileAccess.get_file_as_string(_repo().path_join("kb/INDEX.md"))


## Every guide file name must appear in the index.
func test_every_guide_is_listed() -> void:
	var text := _index_text()
	if text.is_empty():
		fail("kb/INDEX.md is missing or empty")
		return
	for dir: String in ["kb", "kb/guides"]:
		for f: String in DirAccess.get_files_at(_repo().path_join(dir)):
			if f.ends_with(".md") and f != "INDEX.md" and not text.contains(f):
				fail("%s/%s is not listed in kb/INDEX.md" % [dir, f])


## Every .md the index links or names must exist.
func test_every_listed_file_exists() -> void:
	var text := _index_text()
	var kb := _repo().path_join("kb")
	var re := RegEx.new()
	re.compile("\\]\\(([^)#\\s]+\\.md)\\)|`(kb/[^`\\s]+\\.md)`")
	var seen := {}
	for m: RegExMatch in re.search_all(text):
		var path := ""
		if m.get_string(1) != "":
			path = kb.path_join(m.get_string(1)).simplify_path()
		else:
			path = _repo().path_join(m.get_string(2)).simplify_path()
		if seen.has(path):
			continue
		seen[path] = true
		if not FileAccess.file_exists(path):
			fail("kb/INDEX.md points at a file that does not exist: " + path.trim_prefix(_repo()))
	if seen.is_empty():
		fail("kb/INDEX.md has no .md links; the test found nothing to check")
