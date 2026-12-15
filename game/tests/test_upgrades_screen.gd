extends RefCounted
## The Upgrades screen (#527): driven through its UI nodes, on a private `Skills` node and temp save.

const SCREEN_PATH := "res://ui/skills/upgrades_screen.tscn"
const PauseScene := preload("res://ui/pause/pause_menu.tscn")
const SkillsScript := preload("res://autoload/skills.gd")
const SkillTreeScript := preload("res://core/skill_tree.gd")
const TEST_PATH := "user://upgrades_screen_test.cfg"
const L3_ARENA := &"l3_a1_slanted_bazaar"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## A `Skills` node of our own with `points` earned. It stays deaf to the bus except for what the
## test calls on it, so the real autoload and other tests are untouched.
func _skills(points: int) -> Node:
	DirAccess.remove_absolute(TEST_PATH)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", TEST_PATH)
	_tree().root.add_child(skills)
	for pair: Array in [[Events.arena_started, &"_on_arena_started"], [Events.arena_cleared, &"_on_arena_cleared"],
			[Events.level_completed, &"_on_level_completed"], [Events.restart_requested, &"_on_restart_requested"]]:
		(pair[0] as Signal).disconnect(Callable(skills, pair[1]))
	if points > 0:
		skills.call(&"award", &"test", points)
	return skills


func _screen(skills: Node) -> Node:
	if not ResourceLoader.exists(SCREEN_PATH):
		fail("%s does not exist" % SCREEN_PATH)
		return null
	var screen: Node = (load(SCREEN_PATH) as PackedScene).instantiate()
	screen.set(&"skills", skills)
	_tree().root.add_child(screen)
	screen.call(&"open")
	return screen


func _drop(nodes: Array) -> void:
	for node: Node in nodes:
		if node != null:
			node.get_parent().remove_child(node)
			node.free()
	_tree().paused = false
	DirAccess.remove_absolute(TEST_PATH)


## A player with no tools: no grapple, no satchel, no Rage.
func _toolless_player() -> Node:
	var script := GDScript.new()
	script.source_code = "extends Node\nfunc is_unlocked(_tool: StringName) -> bool:\n\treturn false\n"
	script.reload()
	var player := Node.new()
	var unlocks := Node.new()
	unlocks.set_script(script)
	unlocks.name = "ToolUnlocks"
	player.add_child(unlocks)
	player.add_to_group(&"player")
	_tree().root.add_child(player)
	return player


func _card(screen: Node, id: StringName) -> Button:
	return screen.call(&"card", id) as Button


func _text(card: Button) -> String:
	var parts := PackedStringArray()
	for label: Node in card.find_children("*", "Label", true, false):
		if (label as Label).visible:
			parts.append((label as Label).text)
	return " | ".join(parts)


## The detail plate on the right, showing `id`.
func _detail(screen: Node, id: StringName) -> String:
	screen.call(&"show_demo", id)
	var parts := PackedStringArray()
	for label: Node in screen.get_node("%Detail").find_children("*", "Label", true, false):
		parts.append((label as Label).text)
	return " | ".join(parts)


func test_every_card_shows_name_and_cost_and_the_plate_says_the_rest() -> void:
	var skills: Node = _skills(2)
	var screen: Node = _screen(skills)
	if screen == null:
		_drop([skills])
		return
	for def: Dictionary in SkillTreeScript.NODES:
		var id: StringName = def["id"]
		var card: Button = _card(screen, id)
		if card == null:
			fail("no card for %s" % id)
			continue
		var text: String = _text(card)
		if not String(id).capitalize().to_upper() in text:
			fail("%s card lacks its name: %s" % [id, text])
		if not "%d PT" % def["cost"] in text:
			fail("%s card lacks its cost: %s" % [id, text])
		var effect: String = screen.call(&"effect_of", id)
		var detail: String = _detail(screen, id)
		if effect == "" or not effect in detail:
			fail("%s detail lacks its effect: %s" % [id, detail])
		if not "Costs %d point" % def["cost"] in detail:
			fail("%s detail lacks its cost: %s" % [id, detail])
		if def["fork_with"] != &"" and not "Locks %s" % String(def["fork_with"]).capitalize() in detail:
			fail("%s detail does not say what it locks: %s" % [id, detail])
	if screen.call(&"state_of", &"quick_hands") != &"available":
		fail("quick_hands should be available with 2 points")
	if not "Needs Quick Hands or Scavenger" in _detail(screen, &"chain_feed"):
		fail("row 2 should name the missing row-1 node: %s" % _detail(screen, &"chain_feed"))
	if not "Forks open in Level 3" in _detail(screen, &"deadeye"):
		fail("fork before Level 3: %s" % _detail(screen, &"deadeye"))
	if not "2" in (screen.get_node("%PointsLabel") as Label).text:
		fail("free points not shown")
	_drop([screen, skills])


func test_missing_tools_are_named() -> void:
	var player: Node = _toolless_player()
	var skills: Node = _skills(9)
	var screen: Node = _screen(skills)
	if screen != null:
		for pair: Array in [[&"quick_winch", "Needs the grapple"], [&"return_charge", "Needs the satchel"],
				[&"riposte", "Needs Rage"], [&"comet", "Needs the grapple"]]:
			if not pair[1] in _detail(screen, pair[0]):
				fail("%s should say '%s': %s" % [pair[0], pair[1], _detail(screen, pair[0])])
			if screen.call(&"state_of", pair[0]) != &"locked":
				fail("%s should be locked" % pair[0])
	_drop([screen, skills, player])


func test_buying_and_refunding_through_the_ui_changes_skills() -> void:
	var skills: Node = _skills(9)
	skills.call(&"_on_level_completed", &"level_2", 60.0)
	skills.call(&"_on_arena_cleared", L3_ARENA)
	var screen: Node = _screen(skills)
	if screen == null:
		_drop([skills])
		return
	var free: int = skills.call(&"points_free")
	_card(screen, &"chain_feed").pressed.emit()
	if skills.call(&"owns", &"chain_feed"):
		fail("a locked card must not buy")
	_card(screen, &"quick_hands").pressed.emit()
	_card(screen, &"scavenger").pressed.emit()
	_card(screen, &"chain_feed").pressed.emit()
	_card(screen, &"deadeye").pressed.emit()
	for id: StringName in [&"quick_hands", &"scavenger", &"chain_feed", &"deadeye"]:
		if not skills.call(&"owns", id):
			fail("pressing %s did not buy it" % id)
		if screen.call(&"state_of", id) != &"owned" or not "OWNED" in _text(_card(screen, id)):
			fail("%s card does not read owned" % id)
	if skills.call(&"points_free") != free - 7:
		fail("points not spent")
	if not "Locked: you took Deadeye" in _detail(screen, &"domino"):
		fail("other side of the fork: %s" % _detail(screen, &"domino"))
	var sfx: Node = screen.get(&"sfx")
	if sfx == null or int((sfx.get(&"play_counts") as Dictionary).get(&"buy", 0)) != 4:
		fail("buy sound should play once per purchase")
	(screen.get_node("%RefundButton") as Button).pressed.emit()
	if skills.call(&"owns", &"deadeye") or skills.call(&"points_free") != free:
		fail("Refund all did not give the points back")
	if screen.call(&"state_of", &"quick_hands") != &"available":
		fail("cards not refreshed after refund")
	_drop([screen, skills])


## D-005 costs (row 1 = 1, row 2 = 2, fork = 3): 9 points buy the five picks below (8 spent).
func test_taking_a_node_off_takes_what_depended_on_it() -> void:
	var skills: Node = _skills(9)
	skills.call(&"_on_level_completed", &"level_2", 60.0)
	skills.call(&"_on_arena_cleared", L3_ARENA)
	var screen: Node = _screen(skills)
	if screen == null:
		_drop([skills])
		return
	var free: int = skills.call(&"points_free")
	for id: StringName in [&"quick_hands", &"scavenger", &"chain_feed", &"deadeye", &"hang_time"]:
		_card(screen, id).pressed.emit()
	# One row-1 node gone: row 2 still stands on the other, the fork has only two nodes left.
	_card(screen, &"quick_hands").pressed.emit()
	var kept: Array = [&"scavenger", &"chain_feed", &"hang_time"]
	for def: Dictionary in SkillTreeScript.NODES:
		var id: StringName = def["id"]
		if skills.call(&"owns", id) != kept.has(id):
			fail("after taking Quick Hands off, %s owned = %s" % [id, skills.call(&"owns", id)])
	if skills.call(&"points_free") != free - 4:
		fail("expected %d points free, got %d" % [free - 4, skills.call(&"points_free")])
	# The last row-1 node takes the row-2 one with it; the other lane is left alone.
	_card(screen, &"scavenger").pressed.emit()
	if skills.call(&"owns", &"chain_feed") or not skills.call(&"owns", &"hang_time"):
		fail("row 2 should fall with its last row-1 node, and only in its lane")
	if skills.call(&"points_free") != free - 1:
		fail("points not given back: %d" % skills.call(&"points_free"))
	skills.call(&"_on_arena_started", L3_ARENA)
	_card(screen, &"hang_time").pressed.emit()
	if not skills.call(&"owns", &"hang_time"):
		fail("nothing comes off during a fight")
	_drop([screen, skills])


func _press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		_tree().root.push_input(event)


func _focus_owner() -> Control:
	return _tree().root.gui_get_focus_owner()


func test_dpad_alone_reaches_every_card() -> void:
	var skills: Node = _skills(0)
	var screen: Node = _screen(skills)
	if screen == null:
		_drop([skills])
		return
	await _tree().process_frame
	# Flood fill with real `ui_*` presses from wherever the screen puts the focus.
	var start: Control = _focus_owner()
	if start == null:
		fail("opening the screen must focus a card")
		_drop([screen, skills])
		return
	var seen: Dictionary = {start: true}
	var queue: Array[Control] = [start]
	while not queue.is_empty():
		var from: Control = queue.pop_back()
		for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
			from.grab_focus()
			_press(action)
			var to: Control = _focus_owner()
			if to == null or not screen.is_ancestor_of(to):
				fail("%s from %s left the screen" % [action, from.name])
				continue
			if not seen.has(to):
				seen[to] = true
				queue.append(to)
	for def: Dictionary in SkillTreeScript.NODES:
		if not seen.has(_card(screen, def["id"])):
			fail("d-pad never reaches %s" % def["id"])
	for button: String in ["%RefundButton", "%BackButton"]:
		if not seen.has(screen.get_node(button)):
			fail("d-pad never reaches %s" % button)
	# Down follows the tree.
	_card(screen, &"quick_hands").grab_focus()
	_press(&"ui_down")
	if _focus_owner() != _card(screen, &"chain_feed"):
		fail("down from Quick Hands should be Chain Feed")
	_press(&"ui_down")
	if _focus_owner() != _card(screen, &"deadeye"):
		fail("down from Chain Feed should be Deadeye")
	# The fork pair is side by side.
	_card(screen, &"deadeye").grab_focus()
	_press(&"ui_right")
	if _focus_owner() != _card(screen, &"domino"):
		fail("right of Deadeye should be Domino")
	_press(&"ui_right")
	if _focus_owner() != _card(screen, &"comet"):
		fail("right of Domino should be Comet")
	_drop([screen, skills])


func test_pause_entry_is_greyed_in_a_fight_and_back_returns() -> void:
	var skills: Node = _skills(1)
	var menu: Node = PauseScene.instantiate()
	menu.set(&"skills", skills)
	_tree().root.add_child(menu)
	await _tree().process_frame
	var button: Button = menu.get_node_or_null("%UpgradesButton") as Button
	if button == null:
		fail("pause menu has no Upgrades entry")
		_drop([menu, skills])
		return

	skills.call(&"_on_arena_started", &"l1_a1_dry_cistern")
	menu.call(&"pause")
	if not button.disabled or not "FIGHT" in button.text:
		fail("in a fight the entry is greyed with a reason: disabled=%s text=%s" % [button.disabled, button.text])
	var screen: Node = menu.get_node("%UpgradesScreen")
	button.pressed.emit()
	if screen.call(&"is_open"):
		fail("screen must not open during a fight")
	menu.call(&"resume")

	skills.call(&"_on_arena_cleared", &"l1_a1_dry_cistern")
	menu.call(&"pause")
	if button.disabled or button.text != "UPGRADES":
		fail("between arenas the entry is enabled: disabled=%s text=%s" % [button.disabled, button.text])
	button.pressed.emit()
	if not screen.call(&"is_open") or (menu.get_node("%Root") as Control).visible:
		fail("Upgrades should replace the pause card")
	_press(&"ui_cancel")
	if screen.call(&"is_open") or not menu.call(&"is_menu_open") or _focus_owner() != button:
		fail("Escape must go back to the pause menu with Upgrades focused")

	button.pressed.emit()
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	_tree().root.push_input(b)
	if screen.call(&"is_open") or not menu.call(&"is_menu_open"):
		fail("B must go back to the pause menu")
	menu.call(&"resume")
	_drop([menu, skills])


## #2389: the Cold Read card names the staggers that pay (D-005), and its words fit the detail plate.
func test_cold_read_names_parry_and_burst_and_fits_the_plate() -> void:
	var skills: Node = _skills(0)
	var screen: Node = _screen(skills)
	if screen == null:
		_drop([skills])
		return
	var effect: String = screen.call(&"effect_of", &"cold_read")
	if not "parry" in effect.to_lower() or not "burst" in effect.to_lower():
		fail("the Cold Read text should name the parry and Burst staggers: '%s'" % effect)
	screen.call(&"show_demo", &"cold_read")
	var box: Control = screen.get_node("%Detail") as Control
	var label: Label = null
	for node: Node in box.find_children("*", "Label", true, false):
		if (node as Label).text == effect:
			label = node as Label
	if label == null:
		fail("the detail plate does not show the Cold Read text")
	else:
		var needed: float = label.get_line_count() * label.get_line_height()
		var rect := Rect2(label.position, Vector2(label.size.x, maxf(label.size.y, needed)))
		if needed > label.size.y + 0.5 or not Rect2(Vector2.ZERO, box.size).encloses(rect):
			fail("the Cold Read text runs out of the detail plate: %s needs %.0f px in %s" % [rect, needed, box.size])
		if not is_equal_approx(box.size.x, screen.get(&"DETAIL_RECT").size.x) \
				or not is_equal_approx(box.size.y, screen.get(&"DETAIL_RECT").size.y):
			fail("the detail plate should be DETAIL_RECT, is %s" % box.size)
	_drop([screen, skills])
