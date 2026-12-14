extends RefCounted
## Every Remnant, story beat, sign and Bad Idea must have a row in `design/story-placeholders.md`
## (#1450), so a new placeholder cannot ship without NEFER seeing it. Rows are matched on the exact
## backticked id cell.

const RemnantCatalog := preload("res://pickups/remnant/remnant_catalog.gd")
const SignTextsScript := preload("res://art/props/signs/sign_texts.gd")
const LedgerHintsScript := preload("res://ui/ledger/ledger_hints.gd")
const BadIdeasPanelScript := preload("res://ui/bad_ideas/bad_ideas_panel.gd")
const STORY_LINES_PATH := "res://ui/story/story_lines.tres"
const LEVELS_ROOT := "res://levels"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_remnant_has_a_row() -> void:
	_check_listed(RemnantCatalog.CATALOG.keys(), "Remnant")


func test_every_story_line_has_a_row() -> void:
	var story := load(STORY_LINES_PATH) as StoryLines
	if story == null:
		fail("cannot load %s" % STORY_LINES_PATH)
		return
	_check_listed(story.lines.keys(), "story line")


func test_every_story_beat_marker_in_the_levels_has_a_row() -> void:
	var beats: Dictionary = {}
	var pattern := RegEx.create_from_string('\\[node name="(StoryBeat_\\w+)"')
	for path: String in _scenes(LEVELS_ROOT):
		for found: RegExMatch in pattern.search_all(FileAccess.get_file_as_string(path)):
			beats[found.get_string(1)] = true
	if beats.is_empty():
		fail("found no StoryBeat_* markers: the check would pass without checking anything")
	_check_listed(beats.keys(), "story beat marker")


func test_every_sign_and_bad_idea_has_a_row() -> void:
	_check_listed(SignTextsScript.TEXTS.keys(), "sign")
	_check_listed(BadIdeasPanelScript.CARDS.keys(), "Bad Idea")


func _check_listed(ids: Array, kind: String) -> void:
	var doc_path: String = ProjectSettings.globalize_path("res://").path_join("../design/story-placeholders.md")
	var doc: String = FileAccess.get_file_as_string(doc_path)
	if doc.is_empty():
		fail("cannot read %s" % doc_path)
		return
	if ids.is_empty():
		fail("no %s ids to check" % kind)
	for id: Variant in ids:
		if not doc.contains("| `%s` |" % id):
			fail("%s '%s' has no row in design/story-placeholders.md" % [kind, id])


func _scenes(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(dir_path):
		if file.ends_with(".tscn"):
			found.append(dir_path.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir_path):
		found.append_array(_scenes(dir_path.path_join(sub)))
	return found


## The player must never read a stand-in such as "Remnant L1-1", "SIGN TEXT 06" or "[STORY BEAT: ...]".
func test_no_stand_in_text_ships() -> void:
	var stand_in := RegEx.create_from_string("(?i)^\\[|^(remnant|hint|secret hint|contraband hint) l\\d|^sign text")
	var texts: Array[String] = []
	for id: StringName in RemnantCatalog.CATALOG:
		var row: Dictionary = RemnantCatalog.CATALOG[id]
		for key: String in ["name", "hint", "caption"]:
			texts.append(String(row.get(key, "")))
	for key: String in SignTextsScript.TEXTS:
		texts.append(String(SignTextsScript.TEXTS[key]))
	var story := load(STORY_LINES_PATH) as StoryLines
	for key: Variant in story.lines:
		texts.append(String(story.lines[key]))
	for level: int in range(1, 6):
		var level_id := StringName("level_%d" % level)
		texts.append(LedgerHintsScript.secret_hint(level_id, false))
		texts.append(LedgerHintsScript.secret_hint(level_id, true))
		texts.append(LedgerHintsScript.contraband_hint(level_id))
	for text: String in texts:
		if text.is_empty() or stand_in.search(text) != null:
			fail("stand-in text would ship: '%s'" % text)
