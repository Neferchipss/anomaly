extends RefCounted
## Level READMEs (#1395): each game/levels/levelN/README.md must name every arena, connector and
## boss scene (l<N>_a*, l<N>_c*, l<N>_boss*.tscn) in that folder, and every l<N>_*.tscn it names
## must exist. Proof scenes (name contains "proof") and the proof/ kit_lite/ subfolders are skipped.

const LEVELS_DIR := "res://levels/"
const LEVEL_COUNT := 5

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## Scene file names in `folder` that the README must list.
func required_scenes(folder: String, n: int) -> Array[String]:
	var out: Array[String] = []
	var dir: DirAccess = DirAccess.open(folder)
	if dir == null:
		return out
	for f: String in dir.get_files():
		if not f.ends_with(".tscn") or f.contains("proof"):
			continue
		for prefix: String in ["l%d_a" % n, "l%d_c" % n, "l%d_boss" % n]:
			if f.begins_with(prefix):
				out.append(f)
				break
	return out


## Returns problems for one README text against the scene files on disk.
func check_readme(text: String, scenes: Array[String], n: int) -> Array[String]:
	var problems: Array[String] = []
	for f: String in scenes:
		if not text.contains(f):
			problems.append("level%d README does not name %s" % [n, f])
	var re := RegEx.create_from_string("l%d_[A-Za-z0-9_]+\\.tscn" % n)
	var seen: Dictionary = {}
	for m: RegExMatch in re.search_all(text):
		var scene_name: String = m.get_string()
		if seen.has(scene_name):
			continue
		seen[scene_name] = true
		if not scene_name.contains("proof") and not scenes.has(scene_name) \
				and not _has_scene_file(LEVELS_DIR + "level%d" % n, scene_name):
			problems.append("level%d README names %s but no such file exists" % [n, scene_name])
	return problems


## True if `file_name` is anywhere under `folder`: a README may name a side room in a subfolder,
## e.g. `dump/l3_dump.tscn`.
func _has_scene_file(folder: String, file_name: String) -> bool:
	var dir: DirAccess = DirAccess.open(folder)
	if dir == null:
		return false
	if dir.get_files().has(file_name):
		return true
	for sub: String in dir.get_directories():
		if _has_scene_file(folder.path_join(sub), file_name):
			return true
	return false


func test_readmes_match_scenes() -> void:
	for n in range(1, LEVEL_COUNT + 1):
		var folder: String = LEVELS_DIR + "level%d/" % n
		var readme: String = FileAccess.get_file_as_string(folder + "README.md")
		if readme.is_empty():
			fail("level%d README.md missing or empty" % n)
			continue
		for p: String in check_readme(readme, required_scenes(folder, n), n):
			fail(p)


## The check must catch a renamed scene (scratch text, no files touched).
func test_detects_rename() -> void:
	var scenes: Array[String] = ["l1_a1_dry_cistern.tscn"]
	if check_readme("`l1_a1_old_name.tscn`", scenes, 1).size() != 2:
		fail("rename not detected as one missing + one stale name")
	if not check_readme("`l1_a1_dry_cistern.tscn`", scenes, 1).is_empty():
		fail("correct README flagged")
