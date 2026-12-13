extends RefCounted
## #1957: the full-screen ITEM OBTAINED card, driven through the real HUD.

const HUD := preload("res://ui/hud/hud.tscn")
const ProgressScript := preload("res://player/progress.gd")
const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const TEST_PATH := "user://item_obtained_test.cfg"
const ITEMS: Array[StringName] = [&"grapple", &"volley", &"satchel", &"rage"]
const NAMES: Array[String] = ["GRAPPLE", "VOLLEY GUN", "SATCHEL CHARGE", "RAGE"]
const DEMO_IDS: Array[StringName] = [&"grapple", &"volley", &"satchel", &"rage"]

var _failed: Array[String] = []
var _hud: Node
var _screen: ItemObtainedScreen


func fail(msg: String) -> void:
	_failed.append(msg)


func test_each_item_shows_once_with_a_live_demo() -> void:
	_wipe()
	await _spawn()
	for i: int in ITEMS.size():
		Events.tool_unlocked.emit(ITEMS[i])
		_screen.step(0.31)
		var demo: DemoPlayer = _screen.get_node("%Demo")
		if not _screen.is_open() or not _tree().paused:
			fail("%s: screen must open and pause" % ITEMS[i])
		if _screen.name_text() != NAMES[i]:
			fail("%s: name is '%s', want '%s'" % [ITEMS[i], _screen.name_text(), NAMES[i]])
		if not demo.is_playing() or demo.demo_id != DEMO_IDS[i]:
			fail("%s: demo must be playing, got '%s'" % [ITEMS[i], demo.demo_id])
		if (_hud.get_node("ToolGetCard") as ToolGetCard).is_showing():
			fail("%s: the small card must not show too" % ITEMS[i])
		await _frames(3)
		_screen.close()
		if _screen.is_open() or _tree().paused or demo.is_playing():
			fail("%s: close must stop the demo and unpause" % ITEMS[i])
		Events.tool_unlocked.emit(ITEMS[i])
		_screen.step(1.0)
		if _screen.is_open():
			fail("%s: must not show twice" % ITEMS[i])
	await _despawn()
	# once per save: a fresh HUD on the reloaded file
	await _spawn()
	for item: StringName in ITEMS:
		Events.tool_unlocked.emit(item)
		_screen.step(1.0)
		if _screen.is_open():
			fail("%s: must not show again after the save is reloaded" % item)
	await _despawn()
	_wipe()


func test_any_key_or_pad_button_closes_after_half_a_second() -> void:
	_wipe()
	InputMap.load_from_project_settings()
	await _spawn()
	var rows: Array = [
		[&"grapple", _key(KEY_Q, true), _key(KEY_Q, false), false],
		[&"volley", _pad(JOY_BUTTON_X, true), _pad(JOY_BUTTON_X, false), true],
		[&"satchel", _click(true), _click(false), false],
		[&"rage", _trigger(1.0), _trigger(0.0), true],
	]
	var connections: int = Events.tool_unlocked.get_connections().size()
	var mouse: Input.MouseMode = Input.mouse_mode
	for row: Array in rows:
		var item: StringName = row[0]
		Events.tool_unlocked.emit(item)
		_screen.step(0.31)
		_screen.step(0.4)
		_push(row[1])
		_push(row[2])
		if not _screen.is_open():
			fail("%s: a press at 0.4 s must not close it" % item)
		_screen.step(0.11)
		_push(row[2])
		if not _screen.is_open():
			fail("%s: a release alone must not close it" % item)
		_push(row[1])
		if not _screen.is_open() or not _tree().paused:
			fail("%s: it must close on release, so the press stays out of the game" % item)
		var action: StringName = &"grapple" if item == &"grapple" else &""
		if action != &"":
			var want: String = "[%s] Grapple" % InputGlyphsScript.get_action_label(action, row[3])
			if not _screen.keys_text().contains(want):
				fail("%s: keys line '%s' must contain '%s'" % [item, _screen.keys_text(), want])
		elif row[3] and not _screen.keys_text().contains(
				"[%s]" % InputGlyphsScript.get_action_label(_first_action(item), true)):
			fail("%s: keys line must show pad glyphs: %s" % [item, _screen.keys_text()])
		_push(row[2])
		if _screen.is_open() or _tree().paused:
			fail("%s: %s must close it and resume the game" % [item, row[1].as_text()])
		if Events.tool_unlocked.get_connections().size() != connections:
			fail("%s: the bus listeners must be back as they were" % item)
		if Input.mouse_mode != mouse:
			fail("%s: mouse mode must be restored" % item)
	await _despawn()
	_wipe()


func test_it_waits_for_death_pause_cards_and_parry_tells() -> void:
	_wipe()
	await _spawn()
	Events.player_died.emit()
	Events.tool_unlocked.emit(&"grapple")
	_screen.step(2.0)
	_expect_waiting("during a death")
	Events.player_respawned.emit()
	_tree().paused = true
	_screen.step(2.0)
	_expect_waiting("under a menu or end card")
	_tree().paused = false
	var attack := ParryableAttack.new()
	_tree().root.add_child(attack)
	attack.arm()
	_screen.step(2.0)
	_expect_waiting("during a parry tell")
	attack.disarm()
	var boss_card: Node = _hud.get_node("Root/BossTitleCard")
	var phases: Array[int] = [6, 6, 6]
	Events.boss_started.emit(phases)
	_screen.step(2.0)
	_expect_waiting("under the boss title card")
	boss_card.call(&"step", 60.0)
	_screen.step(0.31)
	if _screen.current_item() != &"grapple":
		fail("it must show once nothing is in the way")
	_screen.close()
	attack.free()
	await _despawn()
	_wipe()


func test_pause_menu_does_not_open_over_it_and_skills_are_left_out() -> void:
	_wipe()
	await _spawn()
	Events.tool_unlocked.emit(&"quick_hands")
	_screen.step(1.0)
	if _screen.is_open():
		fail("only the four items get the screen")
	Events.tool_unlocked.emit(&"volley")
	_screen.step(0.31)
	var pause_menu: PauseMenu = _hud.get_node("PauseMenu")
	pause_menu.call(&"_on_window_focus_lost")
	if pause_menu.is_menu_open():
		fail("the pause menu must not open over the item screen")
	if (_hud.get_node("Root") as Control).visible:
		fail("the HUD must hide under the item screen")
	_screen.close()
	if not (_hud.get_node("Root") as Control).visible:
		fail("the HUD must come back")
	await _despawn()
	_wipe()


func test_freeing_it_while_open_unpauses() -> void:
	_wipe()
	await _spawn()
	Events.tool_unlocked.emit(&"satchel")
	_screen.step(0.31)
	await _despawn()
	if _tree().paused:
		fail("leaving the level while it is open must not leave the game paused")
	_wipe()


func _expect_waiting(when: String) -> void:
	if _screen.is_open() or _screen.pending() != [&"grapple"]:
		fail("must wait %s" % when)


func _first_action(item: StringName) -> StringName:
	return {&"volley": &"mode_volley", &"rage": &"rage"}[item]


func _key(code: Key, down: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	return event


func _click(down: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	return event


func _pad(button: JoyButton, down: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	return event


func _trigger(value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_TRIGGER_RIGHT
	event.axis_value = value
	return event


func _push(event: InputEvent) -> void:
	_tree().root.push_input(event)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int) -> void:
	for i: int in count:
		await _tree().process_frame


func _spawn() -> void:
	_hud = HUD.instantiate()
	_screen = _hud.get_node("ItemObtainedScreen")
	_screen.progress = ProgressScript.new(TEST_PATH)
	_tree().root.add_child(_hud)
	await _frames(1)
	# timers are stepped by hand
	_screen.set_process(false)


func _despawn() -> void:
	_hud.get_parent().remove_child(_hud)
	_hud.free()
	await _frames(1)


func _wipe() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)
