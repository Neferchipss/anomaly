extends RefCounted
## Keeps README.md honest (#1355): every relative link points at a real file or folder,
## and the controls table matches the input map for the main actions.

const README := "README.md"
const BindingsTest := preload("res://tests/test_default_bindings.gd")

## README table row label -> [action, key label shown in the README]
const ROWS := {
	"Jump": ["jump", "Space"],
	"Fire": ["fire", "LMB"],
	"Reload": ["reload", "R"],
	"Parry / melee": ["parry", "RMB"],
	"Grapple": ["grapple", "E"],
	"Throw satchel / detonate": ["satchel", "G"],
	"Activate Rage": ["rage", "Q"],
	"Dash (Rage only)": ["dash", "Shift"],
	"Interact (skill terminals)": ["interact", "E"],
}
## Key label -> descriptor, as used by test_default_bindings.describe()
const LABELS := {
	"Space": "key %d" % KEY_SPACE, "R": "key %d" % KEY_R, "E": "key %d" % KEY_E,
	"G": "key %d" % KEY_G, "Q": "key %d" % KEY_Q, "Shift": "key %d" % KEY_SHIFT,
	"LMB": "mouse %d" % MOUSE_BUTTON_LEFT, "RMB": "mouse %d" % MOUSE_BUTTON_RIGHT,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _root() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()


func _readme() -> String:
	return FileAccess.get_file_as_string(_root().path_join(README))


func test_readme_relative_links_exist() -> void:
	var text := _readme()
	if text.is_empty():
		fail("%s is missing or empty" % README)
		return
	var re := RegEx.new()
	re.compile("\\]\\(([^)\\s]+)\\)")
	var count := 0
	for m: RegExMatch in re.search_all(text):
		var link := m.get_string(1)
		if link.contains("://") or link.begins_with("#") or link.begins_with("mailto:"):
			continue
		count += 1
		var path := _root().path_join(link.get_slice("#", 0))
		if not (FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)):
			fail("README link '%s' points at nothing" % link)
	if count == 0:
		fail("README has no relative links")


func test_readme_controls_match_input_map() -> void:
	InputMap.load_from_project_settings()
	var text := _readme()
	var found := 0
	for line: String in text.split("\n"):
		if not line.begins_with("|"):
			continue
		var cells := line.split("|")
		if cells.size() < 4:
			continue
		var label := cells[1].strip_edges()
		if not ROWS.has(label):
			continue
		found += 1
		var action: String = ROWS[label][0]
		var shown := cells[2].strip_edges().get_slice(" (", 0)
		if shown != ROWS[label][1]:
			fail("README shows '%s' for %s, expected '%s'" % [shown, action, ROWS[label][1]])
		var want: String = LABELS[shown] if LABELS.has(shown) else ""
		if want.is_empty():
			fail("README key '%s' for %s is not a known key label" % [shown, action])
			continue
		var have: Array[String] = []
		if InputMap.has_action(action):
			for ev: InputEvent in InputMap.action_get_events(StringName(action)):
				have.append(BindingsTest.describe(ev))
		if not have.has(want):
			fail("README says %s is '%s' but the input map has: %s" % [action, shown, ", ".join(have)])
	if found != ROWS.size():
		fail("README controls table has %d of %d expected rows" % [found, ROWS.size()])
