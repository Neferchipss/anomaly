extends RefCounted
## Every playtest scenario (res://tools/playtest/scenarios/*.json) parses, uses known step kinds, and only presses
## actions that exist in the InputMap (#705).

const SCENARIO_DIR := "res://tools/playtest/scenarios"
const STEP_KINDS: Array[String] = [
	"wait", "wait_event", "press", "look", "look_at", "teleport", "set_prop", "call_method", "ui_press", "mark", "log_group", "loop",
]
const MOVE_DIRS: Array[String] = ["forward", "back", "left", "right"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _scenario_files() -> Array[String]:
	var found: Array[String] = []
	var dir: DirAccess = DirAccess.open(SCENARIO_DIR)
	if dir == null:
		return found
	for f: String in dir.get_files():
		if f.ends_with(".json"):
			found.append(SCENARIO_DIR.path_join(f))
	found.sort()
	return found


func test_the_nine_scenarios_exist() -> void:
	var names: Array[String] = []
	for p: String in _scenario_files():
		names.append(p.get_file().get_basename())
	for want: String in [
		"menu_to_level1", "grapple_course", "weapons", "arena_fight", "satchel_rage",
		"l2_grapple_kites", "l3_brute_volley", "l4_herald_yard", "l5_foundry_boss",
	]:
		if not names.has(want):
			fail("missing scenario %s.json" % want)


func test_the_flow_scenarios_exist() -> void:
	var names: Array[String] = []
	for p: String in _scenario_files():
		names.append(p.get_file().get_basename())
	for want: String in ["pause_options_resume", "die_restart_clear", "l5_boss_heart"]:
		if not names.has(want):
			fail("missing scenario %s.json" % want)


func test_every_scenario_parses_and_presses_real_actions() -> void:
	for path: String in _scenario_files():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) != TYPE_DICTIONARY:
			fail("%s is not a JSON object" % path)
			continue
		var scenario: Dictionary = parsed
		var start: String = str(scenario.get("start", ""))
		if start != "main_menu" and not ResourceLoader.exists(start):
			fail("%s: start '%s' is not 'main_menu' or an existing scene" % [path.get_file(), start])
		if not (scenario.get("steps") is Array) or (scenario["steps"] as Array).is_empty():
			fail("%s has no steps" % path.get_file())
			continue
		_check_steps(path.get_file(), scenario["steps"] as Array)


func test_level_scenarios_start_on_their_level_stay_under_120s_and_mark_proof() -> void:
	var starts: Dictionary = {
		"l2_grapple_kites": "level_2.tscn", "l3_brute_volley": "level_3.tscn",
		"l4_herald_yard": "level_4.tscn", "l5_foundry_boss": "level_5.tscn",
	}
	for sc: String in starts:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCENARIO_DIR.path_join(sc + ".json")))
		if typeof(parsed) != TYPE_DICTIONARY:
			fail("%s did not parse" % sc)
			continue
		var scenario: Dictionary = parsed
		if not str(scenario.get("start", "")).ends_with(str(starts[sc])):
			fail("%s must start at %s" % [sc, starts[sc]])
		if float(scenario.get("max_total_s", 999.0)) > 120.0:
			fail("%s max_total_s is over 120" % sc)
		var steps: Array = scenario.get("steps", [])
		if steps.is_empty() or str((steps[steps.size() - 1] as Dictionary).get("kind", "")) != "mark":
			fail("%s must end with a mark step" % sc)


func _check_steps(file: String, steps: Array) -> void:
	for i: int in steps.size():
		if not (steps[i] is Dictionary):
			fail("%s step %d is not an object" % [file, i])
			continue
		var step: Dictionary = steps[i]
		var kind: String = str(step.get("kind", ""))
		if not STEP_KINDS.has(kind):
			fail("%s step %d: unknown kind '%s'" % [file, i, kind])
			continue
		match kind:
			"press":
				var action: String = str(step.get("action", ""))
				if action == "move":
					if not MOVE_DIRS.has(str(step.get("dir", "forward"))):
						fail("%s step %d: bad move dir '%s'" % [file, i, str(step.get("dir"))])
				elif not InputMap.has_action(StringName(action)):
					fail("%s step %d: press action '%s' is not in the InputMap" % [file, i, action])
			"look_at":
				if not step.has("group") and not step.has("node_path"):
					fail("%s step %d: look_at needs a group or node_path" % [file, i])
			"loop":
				if not (step.get("steps") is Array):
					fail("%s step %d: loop needs steps" % [file, i])
				else:
					_check_steps(file, step["steps"] as Array)
			"call_method":
				if (not step.has("node_path") and not step.has("group")) or str(step.get("method", "")) == "":
					fail("%s step %d: call_method needs node_path or group, and method" % [file, i])
			"teleport":
				if not step.has("pos") and not step.has("to_group"):
					fail("%s step %d: teleport needs pos or to_group" % [file, i])
			"ui_press":
				if str(step.get("button_path", "")) == "" and str(step.get("button_text", "")) == "" \
						and str(step.get("row_label", "")) == "":
					fail("%s step %d: ui_press needs button_path, button_text or row_label" % [file, i])
