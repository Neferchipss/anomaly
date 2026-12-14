class_name InputGlyphs
extends RefCounted
## Reads an InputMap action and returns a short human-readable key or gamepad glyph.
## Keeps UI prompts synced with project.godot bindings and runtime key rebinds.

const MOUSE_LABELS: Dictionary[int, String] = {
	MOUSE_BUTTON_LEFT: "LMB",
	MOUSE_BUTTON_RIGHT: "RMB",
	MOUSE_BUTTON_MIDDLE: "MMB",
	MOUSE_BUTTON_WHEEL_UP: "MWHEEL UP",
	MOUSE_BUTTON_WHEEL_DOWN: "MWHEEL DOWN",
	MOUSE_BUTTON_XBUTTON1: "MB4",
	MOUSE_BUTTON_XBUTTON2: "MB5",
}

const JOY_BUTTON_LABELS: Dictionary[int, String] = {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "BACK",
	JOY_BUTTON_START: "START",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-UP",
	JOY_BUTTON_DPAD_DOWN: "D-DOWN",
	JOY_BUTTON_DPAD_LEFT: "D-LEFT",
	JOY_BUTTON_DPAD_RIGHT: "D-RIGHT",
}

## PlayStation face/shoulder labels; any button not listed falls back to JOY_BUTTON_LABELS.
const PS_JOY_BUTTON_LABELS: Dictionary[int, String] = {
	JOY_BUTTON_A: "✕",
	JOY_BUTTON_B: "○",
	JOY_BUTTON_X: "□",
	JOY_BUTTON_Y: "△",
	JOY_BUTTON_BACK: "SHARE",
	JOY_BUTTON_START: "OPTIONS",
	JOY_BUTTON_LEFT_SHOULDER: "L1",
	JOY_BUTTON_RIGHT_SHOULDER: "R1",
}


## True when a joypad name (Input.get_joy_name) looks like a PlayStation pad. Pure.
static func is_playstation(joy_name: String) -> bool:
	var n: String = joy_name.to_lower()
	return n.contains("ps") or n.contains("dualsense") or n.contains("dualshock")


## Tests set this to fake a pad name ("PS5 Controller"); "" means read the connected pad.
static var joy_name_override: String = ""


## Name of the first connected pad, "" without one (or `joy_name_override` when set).
static func active_joy_name() -> String:
	if joy_name_override != "":
		return joy_name_override
	var pads: Array[int] = Input.get_connected_joypads()
	return Input.get_joy_name(pads[0]) if not pads.is_empty() else ""


## One menu hint line built from the real bindings, e.g. "ENTER: SELECT   ·   W/S: NAVIGATE".
static func menu_hint(gamepad: bool, joy_name: String = "") -> String:
	if joy_name == "":
		joy_name = active_joy_name()
	var accept: String = get_action_label(&"ui_accept", gamepad, joy_name)
	if gamepad:
		if _find_gamepad_label(InputMap.action_get_events(&"ui_accept"), false) == "":
			accept = (PS_JOY_BUTTON_LABELS if is_playstation(joy_name) else JOY_BUTTON_LABELS)[JOY_BUTTON_A]
		return "%s: SELECT   ·   D-PAD: NAVIGATE" % accept
	var up: String = get_action_label(&"ui_up", false, joy_name)
	var down: String = get_action_label(&"ui_down", false, joy_name)
	return "%s: SELECT   ·   %s / %s: NAVIGATE" % [accept, up, down]


## The HUD's InputDevice node (group `input_device`), or null in a scene without a HUD.
static func input_device(tree: SceneTree) -> Node:
	return tree.get_first_node_in_group(&"input_device") if tree != null else null


static func using_gamepad(tree: SceneTree) -> bool:
	var dev: Node = input_device(tree)
	return dev != null and bool(dev.get("using_gamepad"))


## Calls `refresh` (no arguments) when bindings change or the device in use changes.
## Connections end with the node (a freed Callable target disconnects itself).
static func watch(node: Node, refresh: Callable) -> void:
	var settings: Object = load("res://ui/options/settings.gd").shared()
	settings.settings_changed.connect(refresh.unbind(1))
	var dev: Node = input_device(node.get_tree())
	if dev != null:
		dev.changed.connect(refresh.unbind(1))
	else:
		# In a level the HUD, which holds the tracker, enters after the props and the player (#2347).
		_watch_late.call_deferred(node, refresh)


## `node` is untyped: it may have been freed since `watch`.
static func _watch_late(node: Variant, refresh: Callable) -> void:
	if not is_instance_valid(node) or not (node as Node).is_inside_tree():
		return
	var dev: Node = input_device((node as Node).get_tree())
	if dev != null:
		dev.changed.connect(refresh.unbind(1))
		refresh.call()


## Label for `action`. With no `joy_name`, the connected pad decides between Xbox and PlayStation
## names (#1548), so every prompt matches the pad in the player's hands.
static func get_action_label(action: StringName, prefer_gamepad: bool = false, joy_name: String = "") -> String:
	if joy_name == "":
		joy_name = active_joy_name()
	if not InputMap.has_action(action):
		return "?"
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	if events.is_empty():
		return "?"
	var kbm_label: String = _find_kbm_label(events)
	var pad_label: String = _find_gamepad_label(events, is_playstation(joy_name))
	if prefer_gamepad:
		if pad_label != "":
			return pad_label
		return kbm_label if kbm_label != "" else "?"
	if kbm_label != "":
		return kbm_label
	return pad_label if pad_label != "" else "?"


static func _find_kbm_label(events: Array[InputEvent]) -> String:
	for ev: InputEvent in events:
		if ev is InputEventKey:
			var label: String = _format_key_event(ev as InputEventKey)
			if label != "":
				return label
		elif ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			return MOUSE_LABELS.get(mb.button_index, "MB%d" % mb.button_index)
	return ""


## Label of one pad button, PlayStation or Xbox by `joy_name` ("" = the connected pad).
static func pad_button_label(button: JoyButton, joy_name: String = "") -> String:
	if joy_name == "":
		joy_name = active_joy_name()
	var fallback: String = JOY_BUTTON_LABELS.get(button, "BTN%d" % button)
	return PS_JOY_BUTTON_LABELS.get(button, fallback) if is_playstation(joy_name) else fallback


static func _find_gamepad_label(events: Array[InputEvent], ps: bool = false) -> String:
	var buttons: Array[String] = []
	for ev: InputEvent in events:
		if ev is InputEventJoypadButton:
			var jb: InputEventJoypadButton = ev as InputEventJoypadButton
			var fallback: String = JOY_BUTTON_LABELS.get(jb.button_index, "BTN%d" % jb.button_index)
			buttons.append(PS_JOY_BUTTON_LABELS.get(jb.button_index, fallback) if ps else fallback)
		elif ev is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
			if jm.axis == JOY_AXIS_TRIGGER_LEFT:
				buttons.append("L2" if ps else "LT")
			elif jm.axis == JOY_AXIS_TRIGGER_RIGHT:
				buttons.append("R2" if ps else "RT")
			elif jm.axis <= JOY_AXIS_RIGHT_Y:
				# Same text as Options' `_event_label` (#1703).
				var stick: String = "LS" if jm.axis <= JOY_AXIS_LEFT_Y else "RS"
				if jm.axis == JOY_AXIS_LEFT_X or jm.axis == JOY_AXIS_RIGHT_X:
					buttons.append(stick + (" RIGHT" if jm.axis_value > 0.0 else " LEFT"))
				else:
					buttons.append(stick + (" DOWN" if jm.axis_value > 0.0 else " UP"))
	if buttons.is_empty():
		return ""
	return " + ".join(buttons)


static func _format_key_event(ev: InputEventKey) -> String:
	var code: Key = ev.keycode
	if code == KEY_NONE and ev.physical_keycode != KEY_NONE:
		# The headless display server has no keyboard layout and logs an error for this call (#1669).
		var mapped: Key = KEY_NONE
		if DisplayServer.get_name() != "headless":
			mapped = DisplayServer.keyboard_get_keycode_from_physical(ev.physical_keycode)
		code = mapped if mapped != KEY_NONE else ev.physical_keycode
	if code == KEY_NONE and ev.key_label != KEY_NONE:
		code = ev.key_label
	if code == KEY_NONE:
		return ""
	var key_name: String = OS.get_keycode_string(code).to_upper()
	if key_name == "":
		return ""
	var parts: Array[String] = []
	if ev.ctrl_pressed:
		parts.append("CTRL")
	if ev.alt_pressed:
		parts.append("ALT")
	if ev.shift_pressed:
		parts.append("SHIFT")
	if ev.meta_pressed:
		parts.append("META")
	parts.append(key_name)
	return "+".join(parts)
