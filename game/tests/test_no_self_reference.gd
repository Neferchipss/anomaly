extends RefCounted
## A script that names its own `class_name` in code (`HudPlate.new()`, `HudPlate.cover.bind()`) holds on to itself. When
## its base script was loaded first, Godot 4.6 can then not free it at exit and the game crashes on quitting (2026-12-14: every
## quit from a level). Inside the class, write `new()` and `cover` without the name.

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_script_names_itself() -> void:
	var name_line := RegEx.create_from_string("(?m)^class_name\\s+(\\w+)")
	var checked: int = 0
	for path: String in _scripts("res://"):
		var text: String = FileAccess.get_file_as_string(path)
		var found: RegExMatch = name_line.search(text)
		if found == null:
			continue
		checked += 1
		var use := RegEx.create_from_string("(?<![\\w.\"&/])%s\\.\\w" % found.get_string(1))
		var line_no: int = 0
		for line: String in text.split("\n"):
			line_no += 1
			if use.search(line.get_slice("#", 0)) != null:
				fail("%s:%d names its own class: %s" % [path, line_no, line.strip_edges()])
	if checked < 50:
		fail("only %d scripts with a class_name found" % checked)


func _scripts(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			out.append_array(_scripts(dir.path_join(sub)))
	return out
