extends RefCounted
## #2205 naming pass: nothing a player can read carries an old stand-in name. Reads every text
## literal in the game's scripts, scenes and resources (dev, proof, test and spike files left out),
## the credits rows the Credits screen shows, and the names the real screens are fed.

## The old enemy and boss names. "claw" in lower case or all caps is a body part and stays.
const OLD_NAMES := "(?i:\\bjackals?\\b|\\bpouncers?\\b|\\bscrap kites?\\b|\\bkites?\\b|\\bbrutes?\\b|\\bheralds?\\b|heart of the wreck)|\\bClaws?\\b|\\bAnomaly\\b"
## Text properties of a scene or resource file.
const SCENE_TEXT := "^\"?(?:text|title|caption|subtitle|line|hint|name|placeholder_text|tooltip_text|dialog_text)\"?\\s*[=:]\\s*\"(.*)\"[,\\s]*$"
const SKIP_DIRS: Array[String] = ["tests", "tools", "proof", "dev", "spikes", "demo", "art-src", ".godot", "blockout"]
## Script lines whose strings only developers see.
const DEV_LINES: Array[String] = ["#", "@export_group", "@export_subgroup", "push_warning", "push_error", "print", "assert"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_old_name_in_any_text_literal() -> void:
	var old := RegEx.create_from_string(OLD_NAMES)
	var literal := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var property := RegEx.create_from_string(SCENE_TEXT)
	var read: int = 0
	for path: String in _files("res://"):
		var script: bool = path.ends_with(".gd")
		var number: int = 0
		for raw: String in FileAccess.get_file_as_string(path).split("\n"):
			number += 1
			var line: String = raw.strip_edges()
			var texts: PackedStringArray = []
			if not script:
				var found: RegExMatch = property.search(line)
				if found != null:
					texts.append(found.get_string(1))
			elif not DEV_LINES.any(func(start: String) -> bool: return line.begins_with(start)):
				for found: RegExMatch in literal.search_all(line):
					var text: String = found.get_string(1)
					# Ids, paths, node and group names have no space and no capital-only word.
					if text.contains(" ") or (text == text.to_upper() and not text.contains("_")):
						texts.append(text)
			for text: String in texts:
				read += 1
				if old.search(text) != null:
					fail("%s:%d shows an old name: \"%s\"" % [path, number, text])
	if read < 200:
		fail("only %d strings read: the check would pass without checking anything" % read)


func test_credits_rows_use_the_new_names() -> void:
	var old := RegEx.create_from_string(OLD_NAMES)
	var parsed: Dictionary = CreditsScreen.parse_credits(FileAccess.get_file_as_string("res://CREDITS.md"))
	var entries: Array = parsed["entries"]
	if entries.is_empty():
		fail("no credits rows read")
	for entry: Dictionary in entries:
		for column: String in ["asset", "author", "licence"]:
			if old.search(String(entry[column])) != null:
				fail("credits %s shows an old name: %s" % [column, entry[column]])


func test_the_screens_are_fed_the_new_names() -> void:
	var expected: Dictionary = {
		&"jackal_claw": "MUZZLE", &"jackal_pouncer": "SPRINGHEEL", &"scrap_kite": "SHRIKE",
		&"brute": "DRAYMAN", &"herald": "TANNOY", &"boss_heart": "THE DEADPUMP",
	}
	for id: StringName in expected:
		var got: String = CodexEntries.find(id).get("name", "")
		if got != expected[id]:
			fail("Codex name of %s is '%s', not '%s'" % [id, got, expected[id]])
	if BossPips.TITLE != "THE DEADPUMP":
		fail("boss bar title is '%s'" % BossPips.TITLE)
	if preload("res://ui/hud/boss_title_card.gd").BOSS_NAME != "THE DEADPUMP":
		fail("boss title card still shows the old name")
	if LevelClearScreen.LEVEL_NAMES[&"boss"] != "The Deadpump":
		fail("boss level name is '%s'" % LevelClearScreen.LEVEL_NAMES[&"boss"])


func _files(folder: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in ["gd", "tscn", "tres"]:
			out.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		if not sub in SKIP_DIRS:
			out.append_array(_files(folder.path_join(sub)))
	return out
