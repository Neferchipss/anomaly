extends RefCounted
## Every playtest scenario (res://tools/playtest/scenarios/*.json) parses, uses known step kinds, and only presses
## actions that exist in the InputMap (#705).

const SCENARIO_DIR := "res://tools/playtest/scenarios"
const STEP_KINDS: Array[String] = [
	"wait", "wait_event", "press", "look", "look_at", "teleport", "set_prop", "call_method", "ui_press", "mark", "log_group", "loop",
	"pad_button", "pad_axis", "pad_stick", "pad_look_at", "expect_scene", "expect_event",
]
## Step kinds a pad scenario may use: no key, action, mouse or click steps.
const PAD_ONLY_KINDS: Array[String] = [
	"wait", "wait_event", "mark", "loop", "teleport", "set_prop", "log_group",
	"pad_button", "pad_axis", "pad_stick", "pad_look_at", "expect_scene", "expect_event",
]
const PAD_SCENARIOS: Array[String] = ["pad_menu_to_level1", "pad_arena_fight"]
## What the fight scenario must exercise, as the InputMap action each pad control stands for.
const FIGHT_ACTIONS: Array[StringName] = [
	&"move_forward", &"look_right", &"fire", &"mode_next", &"reload", &"parry", &"grapple", &"satchel",
]
const RunnerScript := preload("res://tools/playtest/playtest_runner.gd")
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


func test_the_five_scenarios_exist() -> void:
	var names: Array[String] = []
	for p: String in _scenario_files():
		names.append(p.get_file().get_basename())
	for want: String in ["menu_to_level1", "grapple_course", "weapons", "arena_fight", "satchel_rage"]:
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


func _load_scenario(name: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [SCENARIO_DIR, name]))
	if typeof(parsed) != TYPE_DICTIONARY:
		fail("%s.json is missing or not a JSON object" % name)
		return {}
	return parsed


func _walk(steps: Array, out: Array[Dictionary]) -> void:
	for s: Variant in steps:
		if s is Dictionary:
			out.append(s)
			if (s as Dictionary).get("steps") is Array:
				_walk((s as Dictionary)["steps"] as Array, out)


func _actions_for_button(index: int) -> Array[StringName]:
	var found: Array[StringName] = []
	for action: StringName in InputMap.get_actions():
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == index:
				found.append(action)
	return found


func _actions_for_axis(axis: int, value: float) -> Array[StringName]:
	var found: Array[StringName] = []
	if absf(value) <= 0.0:
		return found
	for action: StringName in InputMap.get_actions():
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis == axis \
					and signf((ev as InputEventJoypadMotion).axis_value) == signf(value):
				found.append(action)
	return found


## Every InputMap action a pad scenario drives; fails for a control that nothing in the input map is bound to.
func _pad_actions_used(name: String) -> Array[StringName]:
	var used: Array[StringName] = []
	var steps: Array[Dictionary] = []
	_walk(_load_scenario(name).get("steps", []) as Array, steps)
	var buttons: Dictionary = RunnerScript.PAD_BUTTONS
	var axes: Dictionary = RunnerScript.PAD_AXES
	for step: Dictionary in steps:
		var hits: Array[StringName] = []
		match str(step.get("kind", "")):
			"pad_button":
				var b: String = str(step.get("button", ""))
				if not buttons.has(b):
					fail("%s: unknown pad button '%s'" % [name, b])
					continue
				hits = _actions_for_button(int(buttons[b]))
				if hits.is_empty():
					fail("%s: pad button '%s' is not bound to any action in the input map" % [name, b])
			"pad_axis":
				var a: String = str(step.get("axis", ""))
				if not axes.has(a):
					fail("%s: unknown pad axis '%s'" % [name, a])
					continue
				hits = _actions_for_axis(int(axes[a]), float(step.get("value", 1.0)))
				if hits.is_empty():
					fail("%s: pad axis '%s' is not bound to any action in the input map" % [name, a])
			"pad_stick":
				var left: bool = str(step.get("stick", "left")) == "left"
				hits.append_array(_actions_for_axis(int(axes["left_x" if left else "right_x"]), float(step.get("x", 0.0))))
				hits.append_array(_actions_for_axis(int(axes["left_y" if left else "right_y"]), float(step.get("y", 0.0))))
				if hits.is_empty():
					fail("%s: pad stick step %s is not bound to any action" % [name, str(step)])
			"pad_look_at":
				hits.append_array(_actions_for_axis(int(axes["right_x"]), 1.0))
				hits.append_array(_actions_for_axis(int(axes["right_y"]), -1.0))
				if hits.is_empty():
					fail("%s: the right stick is not bound to look actions" % name)
		for h: StringName in hits:
			if not used.has(h):
				used.append(h)
	return used


func test_pad_scenarios_only_use_pad_input() -> void:
	for name: String in PAD_SCENARIOS:
		var scenario: Dictionary = _load_scenario(name)
		if scenario.is_empty():
			continue
		var steps: Array[Dictionary] = []
		_walk(scenario.get("steps", []) as Array, steps)
		var pad_inputs: int = 0
		for step: Dictionary in steps:
			var kind: String = str(step.get("kind", ""))
			if not PAD_ONLY_KINDS.has(kind):
				fail("%s: step kind '%s' is keyboard or mouse input, a pad scenario may not use it" % [name, kind])
			if kind.begins_with("pad_"):
				pad_inputs += 1
		if pad_inputs == 0:
			fail("%s has no pad steps" % name)


func test_pad_menu_scenario_presses_a_and_ends_in_level_1() -> void:
	var steps: Array[Dictionary] = []
	_walk(_load_scenario("pad_menu_to_level1").get("steps", []) as Array, steps)
	var presses_a: bool = false
	var expects_level: bool = false
	for step: Dictionary in steps:
		if step.get("kind") == "pad_button" and step.get("button") == "a":
			presses_a = true
		if step.get("kind") == "expect_scene" and str(step.get("contains", "")).contains("level_1"):
			expects_level = true
	if not presses_a:
		fail("pad_menu_to_level1 never presses A on the menu")
	if not expects_level:
		fail("pad_menu_to_level1 never checks that Level 1 is loaded (expect_scene level_1)")
	# Godot puts pad A on ui_accept only on some display servers, so the menu presses with A itself
	# (test_main_menu_a_presses_and_b_backs_out_without_ui_bindings).
	if not InputMap.has_action(&"ui_accept"):
		fail("ui_accept is missing: no menu button can be pressed")


func test_pad_fight_drives_every_action_and_each_is_in_the_input_map() -> void:
	var used: Array[StringName] = _pad_actions_used("pad_arena_fight")
	var names: PackedStringArray = PackedStringArray()
	for a: StringName in used:
		names.append(String(a))
	print("  pad_arena_fight drives: %s" % ", ".join(names))
	for want: StringName in FIGHT_ACTIONS:
		if not InputMap.has_action(want):
			fail("action '%s' is not in the input map" % want)
		elif not used.has(want):
			fail("pad_arena_fight never drives '%s' with a pad control the input map binds to it" % want)
	var steps: Array[Dictionary] = []
	_walk(_load_scenario("pad_arena_fight").get("steps", []) as Array, steps)
	var reports_clear: bool = false
	for step: Dictionary in steps:
		if step.get("kind") == "expect_event" and step.get("name") == "arena_cleared" and str(step.get("why", "")) != "":
			reports_clear = true
	if not reports_clear:
		fail("pad_arena_fight must report whether the arena was cleared, with a reason (expect_event arena_cleared + why)")


func test_runner_pad_names_map_to_real_pad_controls() -> void:
	var buttons: Dictionary = RunnerScript.PAD_BUTTONS
	for need: String in ["a", "b", "x", "y", "lb", "rb", "dpad_up", "dpad_down", "dpad_left", "dpad_right"]:
		if not buttons.has(need):
			fail("runner PAD_BUTTONS lacks '%s'" % need)
	var axes: Dictionary = RunnerScript.PAD_AXES
	for need: String in ["left_x", "left_y", "right_x", "right_y", "lt", "rt"]:
		if not axes.has(need):
			fail("runner PAD_AXES lacks '%s'" % need)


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


## #1319: the pad menu scenario found it. Godot leaves pad A off `ui_accept` on some display servers
## (the X11 run here), so on the title screen A did nothing. A presses the focused button, B backs out.
func test_main_menu_a_presses_and_b_backs_out_without_ui_bindings() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var menu: MainMenu = (load("res://ui/menu/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	menu.allow_scene_change = false
	menu.allow_quit = false
	tree.root.add_child(menu)
	await tree.process_frame
	await tree.process_frame
	# Make sure neither button is on a ui_* action, whatever the display server decided.
	var removed: Array = []
	for pair: Array in [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]:
		for ev: InputEvent in InputMap.action_get_events(pair[0]):
			var jb := ev as InputEventJoypadButton
			if jb != null and jb.button_index == pair[1]:
				InputMap.action_erase_event(pair[0], ev)
				removed.append([pair[0], ev])
	var launched: Array[String] = []
	menu.scene_launch_requested.connect(func(path: String) -> void: launched.append(path))

	var level_select := menu.get_node("%LevelSelectButton") as Button
	level_select.grab_focus()
	await _pad_press(tree, JOY_BUTTON_A)
	if menu.get_viewport().gui_get_focus_owner() == level_select:
		fail("A on Level select did not open the level list")
	await _pad_press(tree, JOY_BUTTON_B)
	if menu.get_viewport().gui_get_focus_owner() != level_select:
		fail("B did not back out of the level list to Level select (focus on %s)" % menu.get_viewport().gui_get_focus_owner())

	(menu.get_node("%PlayButton") as Button).grab_focus()
	await _pad_press(tree, JOY_BUTTON_A)
	if launched.is_empty():
		fail("A on New Game launched nothing")

	for r: Array in removed:
		InputMap.action_add_event(r[0], r[1])
	tree.root.remove_child(menu)
	menu.free()
	await tree.process_frame


func _pad_press(tree: SceneTree, button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await tree.process_frame
		await tree.process_frame
