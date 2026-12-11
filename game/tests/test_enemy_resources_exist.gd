extends RefCounted
## #1056: every enemy scene's external resources exist. Rigged GLBs and textures are swapped in per enemy, so a
## renamed or deleted file must fail here, not at runtime. Scenes are discovered from the folder (recursive), the
## `[ext_resource ... path="res://..."]` lines are read as text, and nothing is instantiated.

const ENEMIES_DIR := "res://enemies"
const EXT_PATH_PATTERN := 'path="(res://[^"]+)"'

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _scenes_under(dir_path: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if dir.current_is_dir():
			if not entry.begins_with("."):
				_scenes_under(dir_path.path_join(entry), out)
		elif entry.get_extension() == "tscn":
			out.append(dir_path.path_join(entry))
		entry = dir.get_next()
	dir.list_dir_end()


func test_every_enemy_scene_ext_resource_exists() -> void:
	var scenes: Array[String] = []
	_scenes_under(ENEMIES_DIR, scenes)
	if scenes.is_empty():
		fail("no enemy scenes found under %s" % ENEMIES_DIR)
		return
	var regex: RegEx = RegEx.new()
	regex.compile(EXT_PATH_PATTERN)
	for scene_path: String in scenes:
		var text: String = FileAccess.get_file_as_string(scene_path)
		for line: String in text.split("\n"):
			if not line.begins_with("[ext_resource"):
				continue
			var match_result: RegExMatch = regex.search(line)
			if match_result == null:
				continue
			var res_path: String = match_result.get_string(1)
			if not ResourceLoader.exists(res_path):
				fail("%s references missing %s" % [scene_path, res_path])
