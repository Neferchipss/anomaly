extends RefCounted
## Every external resource a level scene points at must exist. Scenes are read as
## text (no instantiation, so it stays fast): each [ext_resource ... path="res://..."]
## line is checked with ResourceLoader.exists(). A moved or deleted file fails here
## with the scene and the missing path, instead of only when someone opens the level.

const ROOT := "res://levels"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_level_scene_resource_exists() -> void:
	var scenes: Array[String] = []
	_collect_scenes(ROOT, scenes)
	if scenes.is_empty():
		fail("no .tscn scenes found under %s" % ROOT)
		return
	scenes.sort()

	var checked := 0
	for scene: String in scenes:
		var text := FileAccess.get_file_as_string(scene)
		if text.is_empty():
			fail("%s: could not read the scene file" % scene)
			continue
		for line: String in text.split("\n"):
			if not line.begins_with("[ext_resource"):
				continue
			var path := _path_of(line)
			if path.is_empty():
				continue
			checked += 1
			if not ResourceLoader.exists(path):
				fail("%s: missing external resource %s" % [scene, path])

	if checked == 0:
		fail("no ext_resource paths found under %s: the scan is broken" % ROOT)


## Returns the res:// path in an [ext_resource ...] line, or "" if it has none.
func _path_of(line: String) -> String:
	var start := line.find("path=\"res://")
	if start == -1:
		return ""
	start += 6
	var end := line.find("\"", start)
	if end == -1:
		return ""
	return line.substr(start, end - start)


func _collect_scenes(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		if file_name.ends_with(".tscn"):
			out.append(dir_path.path_join(file_name))
	for sub: String in dir.get_directories():
		_collect_scenes(dir_path.path_join(sub), out)
