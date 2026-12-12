extends RefCounted
## Lane files (#1448): swarm/lanes.json and swarm/lanes/*.md match one to one, and every lane file
## stays at most 150 lines (PROTOCOL → "Keeping lane files fresh"), so workers never read bloat.

const LANES_DIR := "../swarm/lanes"
const LANES_JSON := "../swarm/lanes.json"
const SKIP_FILE := "_TEMPLATE.md"
const MAX_LINES := 150

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _repo_path(rel: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join(rel).simplify_path()


func _lane_ids() -> Array[String]:
	var ids: Array[String] = []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_repo_path(LANES_JSON)))
	if data is Dictionary:
		for lane: Dictionary in data.get("lanes", []):
			ids.append(str(lane.get("id", "")))
	if ids.is_empty():
		fail("cannot read any lane from %s" % _repo_path(LANES_JSON))
	return ids


func _lane_files() -> Array[String]:
	var files: Array[String] = []
	var dir: DirAccess = DirAccess.open(_repo_path(LANES_DIR))
	if dir == null:
		fail("cannot open lane folder %s" % _repo_path(LANES_DIR))
		return files
	for fname: String in dir.get_files():
		if fname.ends_with(".md") and fname != SKIP_FILE:
			files.append(fname)
	return files


func _line_count(text: String) -> int:
	return text.trim_suffix("\n").split("\n").size()


func test_lanes_and_lane_files_match() -> void:
	var ids: Array[String] = _lane_ids()
	var files: Array[String] = _lane_files()
	for id: String in ids:
		if not files.has(id + ".md"):
			fail("lane `%s` in lanes.json has no swarm/lanes/%s.md" % [id, id])
	for fname: String in files:
		if not ids.has(fname.trim_suffix(".md")):
			fail("swarm/lanes/%s is not a lane in swarm/lanes.json" % fname)


func test_lane_files_are_short() -> void:
	for fname: String in _lane_files():
		var path: String = _repo_path(LANES_DIR).path_join(fname)
		var count: int = _line_count(FileAccess.get_file_as_string(path))
		if count > MAX_LINES:
			fail("swarm/lanes/%s is %d lines (max %d): move detail into kb/guides and link it" % [fname, count, MAX_LINES])
