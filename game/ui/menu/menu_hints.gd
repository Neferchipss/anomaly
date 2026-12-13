class_name MenuHints
extends RefCounted
## Builds a footer hint line ("ENTER: SELECT    ESC: BACK") from the input map, for one device only.
## No scene code, so every screen (and the HUD cards) can reuse it.

const SEPARATOR := "    "
## Godot's built-in `ui_accept` / `ui_cancel` have no pad button, yet these screens answer pad A / B
## themselves (see `ending_screen.gd`, `upgrades_screen.gd`). Used only when the map has none; the
## label follows the connected pad (A / B on Xbox, ✕ / ○ on PlayStation).
const PAD_FALLBACK: Dictionary[StringName, JoyButton] = {&"ui_accept": JOY_BUTTON_A, &"ui_cancel": JOY_BUTTON_B}


## `pairs` is `[[action, verb], ...]`; an action may be an Array of actions that share one
## verb ("W / S" for `ui_up` + `ui_down`). `gamepad` picks the pad glyphs, otherwise keys.
static func line(pairs: Array, gamepad: bool) -> String:
	var parts: PackedStringArray = []
	for pair: Array in pairs:
		parts.append("%s: %s" % [glyphs(pair[0], gamepad), pair[1]])
	return SEPARATOR.join(parts)


## Glyph text for one action, or several joined with " / ".
static func glyphs(actions: Variant, gamepad: bool) -> String:
	var list: Array = actions if actions is Array else [actions]
	var labels: PackedStringArray = []
	for action: Variant in list:
		var label: String = _label(StringName(action), gamepad)
		if not labels.has(label):
			labels.append(label)
	return " / ".join(labels)


static func _label(action: StringName, gamepad: bool) -> String:
	if gamepad and PAD_FALLBACK.has(action) and not _has_pad_event(action):
		return InputGlyphs.pad_button_label(PAD_FALLBACK[action])
	return InputGlyphs.get_action_label(action, gamepad)


static func _has_pad_event(action: StringName) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			return true
	return false


## Screen glue: a child `InputDevice` tracks the last device; `rebuild.call(gamepad: bool)` runs
## on a device change and after a rebind (`bindings` on `settings`). Returns the device node.
## Call `rebuild` once yourself for the first text. Disconnect with `untrack` in `_exit_tree`.
static func track(owner: Node, settings: Object, rebuild: Callable) -> Node:
	var device: Node = preload("res://ui/hud/input_device.gd").new()
	device.name = "HintDevice"
	owner.add_child(device)
	device.connect(&"changed", rebuild)
	var on_changed := func(key: StringName) -> void:
		if key == &"bindings" and is_instance_valid(device):
			rebuild.call(device.get(&"using_gamepad"))
	settings.connect(&"settings_changed", on_changed)
	owner.tree_exiting.connect(func() -> void:
		if settings.is_connected(&"settings_changed", on_changed):
			settings.disconnect(&"settings_changed", on_changed))
	return device
