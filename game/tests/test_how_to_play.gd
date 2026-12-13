extends RefCounted
## #1310: the player guide (game/HOW-TO-PLAY.md) can't drift from the real controls. Every action in its Controls
## table exists in the InputMap, and every key or button the guide names for a row is one the default binding uses.
## The labels are what a player reads ("LMB", "RT", "Mouse wheel"), derived from the real default events.

const GUIDE_PATH := "res://HOW-TO-PLAY.md"
const CONTROLS_HEADING := "## Controls"
## #1478: the sections that explain what DESIGN.md adds on top of the controls.
const REQUIRED_SECTIONS: Array[String] = [
	"## Dying and retrying", "## The Ledger", "## Skill terminals", "## Bad Ideas",
	# #1662: the tools and the parry, with the numbers checked against Tune.data below.
	"## Grapple", "## Satchel charge", "## Parry",
	"## Enemies",
]

## Controls table row label -> the InputMap actions that row covers.
const ROW_ACTIONS := {
	"Move": ["move_forward", "move_back", "move_left", "move_right"],
	"Look": ["look_up", "look_down", "look_left", "look_right"],
	"Jump": ["jump"],
	"Fire": ["fire"],
	"Next / previous gun mode": ["mode_next", "mode_prev", "mode_pistol", "mode_rifle", "mode_volley"],
	"Reload": ["reload"],
	"Parry / melee": ["parry"],
	"Grapple": ["grapple"],
	"Throw satchel / detonate": ["satchel"],
	"Activate Rage": ["rage"],
	"Dash (Rage only)": ["dash"],
	"Interact (skill terminals)": ["interact"],
}

const MOUSE_LABELS := {1: "LMB", 2: "RMB", 4: "Mouse wheel", 5: "Mouse wheel"}
const PAD_LABELS := {
	0: "A", 1: "B", 2: "X", 3: "Y", 6: "Start", 7: "L3", 8: "R3", 9: "LB", 10: "RB",
	11: "d-pad", 12: "d-pad", 13: "d-pad", 14: "d-pad",
}
const AXIS_LABELS := {0: "Left stick", 1: "Left stick", 2: "Right stick", 3: "Right stick", 4: "LT", 5: "RT"}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## The label a player reads for one default event, or "" if the test doesn't know how to name it.
static func label_of(ev: InputEvent) -> String:
	if ev is InputEventKey:
		return OS.get_keycode_string((ev as InputEventKey).physical_keycode)
	if ev is InputEventMouseButton:
		return str(MOUSE_LABELS.get((ev as InputEventMouseButton).button_index, ""))
	if ev is InputEventJoypadButton:
		return str(PAD_LABELS.get((ev as InputEventJoypadButton).button_index, ""))
	if ev is InputEventJoypadMotion:
		return str(AXIS_LABELS.get((ev as InputEventJoypadMotion).axis, ""))
	return ""


static func _guide_text() -> String:
	return FileAccess.get_file_as_string(GUIDE_PATH)


## Rows of the table under "## Controls" as {label, keyboard, gamepad}. Header and separator rows are skipped.
static func _control_rows(text: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var in_section := false
	for line: String in text.split("\n"):
		var t := line.strip_edges()
		if t.begins_with("## "):
			in_section = t == CONTROLS_HEADING
			continue
		if not in_section or not t.begins_with("|"):
			continue
		var cells: PackedStringArray = t.trim_prefix("|").trim_suffix("|").split("|")
		if cells.size() != 3:
			continue
		var label := cells[0].strip_edges()
		if label == "Action" or label.begins_with("---"):
			continue
		rows.append({"label": label, "keyboard": cells[1].strip_edges(), "gamepad": cells[2].strip_edges()})
	return rows


func test_guide_file_exists() -> void:
	if not FileAccess.file_exists(GUIDE_PATH):
		fail("game/HOW-TO-PLAY.md is missing")
		return
	if not _guide_text().contains(CONTROLS_HEADING):
		fail("the guide has no '%s' section" % CONTROLS_HEADING)


func test_controls_table_has_every_row_and_no_unknown_row() -> void:
	var labels: Array[String] = []
	for row: Dictionary in _control_rows(_guide_text()):
		labels.append(row["label"])
	for want: String in ROW_ACTIONS:
		if not labels.has(want):
			fail("the Controls table has no '%s' row" % want)
	for got: String in labels:
		if not ROW_ACTIONS.has(got):
			fail("Controls row '%s' has no actions in test_how_to_play.gd; add it to ROW_ACTIONS" % got)


func test_every_action_in_the_controls_table_exists_in_the_input_map() -> void:
	InputMap.load_from_project_settings() # other suites may have changed the map at runtime
	for label: String in ROW_ACTIONS:
		for action: String in ROW_ACTIONS[label]:
			if not InputMap.has_action(action):
				fail("Controls row '%s' names action '%s', which is not in the InputMap" % [label, action])


func test_guide_names_the_default_keys_and_buttons() -> void:
	InputMap.load_from_project_settings()
	var rows := {}
	for row: Dictionary in _control_rows(_guide_text()):
		rows[row["label"]] = row
	for label: String in ROW_ACTIONS:
		if not rows.has(label):
			continue # reported by test_controls_table_has_every_row_and_no_unknown_row
		var row: Dictionary = rows[label]
		if label == "Look":
			# Mouse look is not an InputMap action, so the bindings can't check it; the table must still say Mouse.
			if not String(row["keyboard"]).contains("Mouse"):
				fail("Controls row 'Look' should name the mouse for keyboard/mouse")
		for action: String in ROW_ACTIONS[label]:
			if not InputMap.has_action(action):
				continue # reported above
			for ev: InputEvent in InputMap.action_get_events(action):
				var name := label_of(ev)
				var column := "keyboard" if ev is InputEventKey or ev is InputEventMouseButton else "gamepad"
				if name.is_empty():
					fail("action '%s' has a default %s event this test can't name; add it to the label tables" % [action, column])
				elif not String(row[column]).contains(name):
					fail("guide's %s cell for '%s' does not name '%s', the default key or button for '%s'"
						% [column, label, name, action])


func test_pause_key_and_button_are_named_in_the_guide() -> void:
	# Pause is not in DESIGN.md's Controls table, but the guide tells the player to open Upgrades from the pause menu.
	InputMap.load_from_project_settings()
	var text := _guide_text()
	for ev: InputEvent in InputMap.action_get_events("pause"):
		var name := label_of(ev)
		if name.is_empty() or not text.contains(name):
			fail("the guide does not name the default pause input '%s'" % name)


func test_guide_explains_retrying_ledger_terminals_and_bad_ideas() -> void:
	var headings: Array[String] = []
	for line: String in _guide_text().split("\n"):
		if line.strip_edges().begins_with("## "):
			headings.append(line.strip_edges())
	for want: String in REQUIRED_SECTIONS:
		if not headings.has(want):
			fail("the guide has no '%s' section" % want)


## #1705: the Interact row is in the table, and the retry section states the health floor and the boss phases.
func test_guide_has_interact_and_the_retry_health_floor() -> void:
	var labels: Array[String] = []
	for row: Dictionary in _control_rows(_guide_text()):
		labels.append(row["label"])
	if not labels.has("Interact (skill terminals)"):
		fail("the Controls table has no 'Interact (skill terminals)' row")
	var retry := _section(_guide_text(), "## Dying and retrying")
	var percent := "%d%%" % roundi(Tune.data.respawn_health_floor_frac * 100.0)
	if not retry.contains(percent):
		fail("the retry section must state the %s health floor: %s" % [percent, retry])
	if not retry.to_lower().contains("boss") or not retry.to_lower().contains("phase"):
		fail("the retry section must say the boss fight restarts from the start of a phase")


## The text under `heading`, up to the next "## " heading.
static func _section(text: String, heading: String) -> String:
	var out: PackedStringArray = []
	var inside := false
	for line: String in text.split("\n"):
		if line.strip_edges().begins_with("## "):
			inside = line.strip_edges() == heading
			continue
		if inside:
			out.append(line)
	return "\n".join(out)


## #1625: one-press grapple with early release, the satchel blast jump, and the respawn health floor.
func test_guide_teaches_grapple_release_satchel_jump_and_respawn_health() -> void:
	var text := _guide_text()
	for want: String in [
		"The grapple is one press",
		"`jump` during the pull lets go early and throws you upward",
		"The satchel is thrown",
		"press it again to detonate",
		"blasts you upward with no self-damage",
	]:
		if not text.contains(want):
			fail("the guide does not say '%s'" % want)
	if not _section(_guide_text(), "## Dying and retrying").contains("at least half health"):
		fail("'Dying and retrying' does not say you come back with at least half health")


## A Tune.data number as the guide writes it: whole numbers without ".0".
static func _num(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return str(value)


## #1662: each number the Grapple, Satchel charge and Parry sections state is the live tuning value.
func test_tool_and_parry_sections_state_the_tuned_numbers() -> void:
	var t: Tuning = Tune.data
	var text := _guide_text()
	var checks: Array[Array] = [
		["## Grapple", "within %s m" % _num(t.grapple_range_m), "grapple_range_m"],
		["## Grapple", "locks for %s seconds" % _num(t.grapple_same_point_cooldown_s), "grapple_same_point_cooldown_s"],
		["## Satchel charge", "up to %d satchels" % t.satchel_max, "satchel_max"],
		["## Satchel charge", "%s damage" % _num(t.satchel_damage), "satchel_damage"],
		["## Satchel charge", "within %s m" % _num(t.satchel_radius_m), "satchel_radius_m"],
		["## Parry", "gives %s Rage" % _num(t.rage_gain_parry), "rage_gain_parry"],
		["## Parry", "once every %s seconds" % _num(t.skill_return_charge_limit_s), "skill_return_charge_limit_s"],
	]
	for check: Array in checks:
		var section := _section(text, check[0])
		if section.is_empty():
			continue # reported by test_guide_explains_retrying_ledger_terminals_and_bad_ideas
		if not section.contains(check[1]):
			fail("the guide's '%s' section should say '%s' (Tune.data.%s)" % [check[0], check[1], check[2]])


## #1807: each of the five enemies is named with where to shoot it.
func test_enemies_section_names_all_five_and_where_to_shoot() -> void:
	var section := _section(_guide_text(), "## Enemies")
	if section.is_empty():
		fail("the guide has no '## Enemies' section")
		return
	for want: String in ["Jackal Claw", "Jackal Pouncer", "Brute", "Scrap Kite", "Herald",
			"mask", "bottles", "drum", "tank", "core", "crown"]:
		if not section.contains(want):
			fail("the '## Enemies' section does not say '%s'" % want)
