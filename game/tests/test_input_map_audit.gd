extends RefCounted
## Input map audit (#695): a typo in an action name fails silently in Godot, and an action with
## only a keyboard key is unplayable on a controller. This scans game/**/*.gd for action-name
## literals and checks them against the project's input map.

## Actions allowed to lack a gamepad event. One-line reason each. (None today.)
const KEYBOARD_ONLY: Dictionary = {}

## Actions allowed to lack a keyboard/mouse event.
const PAD_ONLY: Dictionary = {
	"look_up": "mouse look reads InputEventMouseMotion directly; the action is the right stick",
	"look_down": "mouse look reads InputEventMouseMotion directly; the action is the right stick",
	"look_left": "mouse look reads InputEventMouseMotion directly; the action is the right stick",
	"look_right": "mouse look reads InputEventMouseMotion directly; the action is the right stick",
}

const FUNCS: Array[String] = [
	"is_action_pressed", "is_action_just_pressed", "is_action_released",
	"is_action_just_released", "get_axis", "get_vector",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## Returns { action_name: [script paths] } for every string literal passed to an input call.
static func scan_actions(root: String = "res://") -> Dictionary:
	var found: Dictionary = {}
	var call_re := RegEx.new()
	call_re.compile("\\b(?:%s)\\(([^)]*)\\)" % "|".join(FUNCS))
	var lit_re := RegEx.new()
	lit_re.compile("&?\"([A-Za-z0-9_]+)\"")
	for path: String in _gd_files(root):
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		for line: String in f.get_as_text().split("\n"):
			var s: String = line.strip_edges()
			if s.begins_with("#"):
				continue
			for m: RegExMatch in call_re.search_all(s):
				for lm: RegExMatch in lit_re.search_all(m.get_string(1)):
					var aname: String = lm.get_string(1)
					if not found.has(aname):
						found[aname] = []
					if not (found[aname] as Array).has(path):
						(found[aname] as Array).append(path)
	return found


static func _gd_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return out
	for sub: String in d.get_directories():
		if sub == "tests" or sub.begins_with(".") or sub == "addons":
			continue
		out.append_array(_gd_files(dir_path.path_join(sub)))
	for fname: String in d.get_files():
		if fname.ends_with(".gd"):
			out.append(dir_path.path_join(fname))
	return out


func test_every_used_action_exists() -> void:
	var found: Dictionary = scan_actions()
	if found.is_empty():
		fail("scan found no action names at all; the scanner is broken")
	for aname: String in found:
		if not InputMap.has_action(aname):
			fail("action '%s' is not in the input map; used in %s" % [aname, ", ".join(found[aname])])


func test_every_game_action_has_keyboard_and_gamepad() -> void:
	for action: StringName in InputMap.get_actions():
		var n: String = String(action)
		if n.begins_with("ui_") or n.begins_with("spatial_editor") or n.begins_with("debug_"):
			continue
		var has_kbm: bool = false
		var has_pad: bool = false
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventKey or ev is InputEventMouseButton:
				has_kbm = true
			elif ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				has_pad = true
		if not has_kbm and not PAD_ONLY.has(n):
			fail("action '%s' has no keyboard or mouse event" % n)
		if not has_pad and not KEYBOARD_ONLY.has(n):
			fail("action '%s' has no gamepad event" % n)
