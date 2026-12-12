extends RefCounted
## Default bindings audit (#1091): the input map must match the Controls table in
## design/DESIGN.md, so a stray edit to project.godot can't quietly move Fire or Reload.
## test_input_map_audit.gd (#695) only checks that each action has *a* key and *a* pad event.
## This one checks which one. Each expected event is a descriptor string:
##   "key <physical_keycode>", "mouse <button_index>", "pad <button_index>",
##   "axis <axis> <1|-1>" (joypad motion, sign of axis_value).

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## Expected keyboard/mouse events per action (DESIGN.md → Controls, column 1).
static func keyboard_mouse_table() -> Dictionary:
	return {
		"move_forward": ["key %d" % KEY_W],
		"move_back": ["key %d" % KEY_S],
		"move_left": ["key %d" % KEY_A],
		"move_right": ["key %d" % KEY_D],
		"jump": ["key %d" % KEY_SPACE],
		"fire": ["mouse %d" % MOUSE_BUTTON_LEFT],
		"mode_next": ["mouse %d" % MOUSE_BUTTON_WHEEL_UP],
		"mode_prev": ["mouse %d" % MOUSE_BUTTON_WHEEL_DOWN],
		"mode_pistol": ["key %d" % KEY_1],
		"mode_rifle": ["key %d" % KEY_2],
		"mode_volley": ["key %d" % KEY_3],
		"reload": ["key %d" % KEY_R],
		"parry": ["mouse %d" % MOUSE_BUTTON_RIGHT],
		"grapple": ["key %d" % KEY_E],
		"interact": ["key %d" % KEY_E],
		"satchel": ["key %d" % KEY_G],
		"rage": ["key %d" % KEY_Q],
		"dash": ["key %d" % KEY_SHIFT],
		"pause": ["key %d" % KEY_ESCAPE],
	}


## Expected gamepad events per action (DESIGN.md → Controls, column 2).
## rage is not listed: its pad binding is an open question for NEFER.
static func gamepad_table() -> Dictionary:
	return {
		"move_forward": ["axis 1 -1"],
		"move_back": ["axis 1 1"],
		"move_left": ["axis 0 -1"],
		"move_right": ["axis 0 1"],
		"look_up": ["axis 3 -1"],
		"look_down": ["axis 3 1"],
		"look_left": ["axis 2 -1"],
		"look_right": ["axis 2 1"],
		"jump": ["pad %d" % JOY_BUTTON_A],
		"fire": ["axis %d 1" % JOY_AXIS_TRIGGER_RIGHT],
		"mode_next": ["pad %d" % JOY_BUTTON_Y],
		"mode_prev": ["pad %d" % JOY_BUTTON_DPAD_DOWN],
		"mode_pistol": ["pad %d" % JOY_BUTTON_DPAD_LEFT],
		"mode_rifle": ["pad %d" % JOY_BUTTON_DPAD_UP],
		"mode_volley": ["pad %d" % JOY_BUTTON_DPAD_RIGHT],
		"reload": ["pad %d" % JOY_BUTTON_X],
		"parry": ["pad %d" % JOY_BUTTON_RIGHT_SHOULDER],
		"grapple": ["pad %d" % JOY_BUTTON_LEFT_SHOULDER],
		"interact": ["pad %d" % JOY_BUTTON_X],
		"satchel": ["axis %d 1" % JOY_AXIS_TRIGGER_LEFT],
		"dash": ["pad %d" % JOY_BUTTON_B],
		"pause": ["pad %d" % JOY_BUTTON_START],
	}


## Descriptor of an input event, or "" for event types the table doesn't cover.
static func describe(ev: InputEvent) -> String:
	if ev is InputEventKey:
		return "key %d" % (ev as InputEventKey).physical_keycode
	if ev is InputEventMouseButton:
		return "mouse %d" % (ev as InputEventMouseButton).button_index
	if ev is InputEventJoypadButton:
		return "pad %d" % (ev as InputEventJoypadButton).button_index
	if ev is InputEventJoypadMotion:
		var m: InputEventJoypadMotion = ev as InputEventJoypadMotion
		return "axis %d %s" % [m.axis, "1" if m.axis_value > 0.0 else "-1"]
	return ""


## Checks each expected descriptor is among the action's events. One fail() per missing event.
func _check_table(table: Dictionary, kind: String) -> void:
	for action: String in table:
		if not InputMap.has_action(action):
			fail("action '%s' is missing from the input map" % action)
			continue
		var have: Array[String] = []
		for ev: InputEvent in InputMap.action_get_events(StringName(action)):
			var d: String = describe(ev)
			if not d.is_empty():
				have.append(d)
		for expected: String in (table[action] as Array):
			if not have.has(expected):
				fail("action '%s' is missing its default %s event '%s' (has: %s)"
					% [action, kind, expected, ", ".join(have)])


func _load_project_bindings() -> void:
	# Other suites (options, HUD) change InputMap at runtime and may leave it changed.
	# Reload exactly what project.godot defines; saved user bindings are not applied.
	InputMap.load_from_project_settings()


func test_keyboard_mouse_bindings_match_design() -> void:
	_load_project_bindings()
	_check_table(keyboard_mouse_table(), "keyboard/mouse")


func test_gamepad_bindings_match_design() -> void:
	_load_project_bindings()
	_check_table(gamepad_table(), "gamepad")
