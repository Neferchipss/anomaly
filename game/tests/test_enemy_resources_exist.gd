extends RefCounted
## Every external resource an enemy scene references must exist (no instancing).

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _collect(dir_path: String, out: Array[String]) -> void:
	for sub: String in DirAccess.get_directories_at(dir_path):
		_collect(dir_path.path_join(sub), out)
	for f: String in DirAccess.get_files_at(dir_path):
		if f.ends_with(".tscn"):
			out.append(dir_path.path_join(f))


func test_enemy_scene_resources_exist() -> void:
	var scenes: Array[String] = []
	_collect("res://enemies", scenes)
	if scenes.is_empty():
		fail("no .tscn files found under res://enemies/")
		return
	var re: RegEx = RegEx.new()
	re.compile("^\\[ext_resource\\b[^\\]]*\\bpath=\"(res://[^\"]+)\"")
	for scene: String in scenes:
		var text: String = FileAccess.get_file_as_string(scene)
		for line: String in text.split("\n"):
			var m: RegExMatch = re.search(line)
			if m == null:
				continue
			var p: String = m.get_string(1)
			if not ResourceLoader.exists(p):
				fail("%s references missing resource %s" % [scene, p])
