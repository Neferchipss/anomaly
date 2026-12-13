extends RefCounted
## `interact` action (#1483): E / pad X, shared with Grapple / Reload; consumed only while a
## prompt is registered with InteractGate. Also listed, rebindable and resettable in Options.

const SettingsScript := preload("res://ui/options/settings.gd")
const OPTIONS := preload("res://ui/options/options_menu.tscn")
const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const TEST_PATH := "user://settings_interact_test.cfg"

var _failed: Array[String] = []
var _started: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_action_exists_with_key_e_and_pad_button_2() -> void:
	if not InputMap.has_action(&"interact"):
		fail("no interact action")
		return
	var key_ok: bool = false
	var pad_ok: bool = false
	for ev: InputEvent in InputMap.action_get_events(&"interact"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_E:
			key_ok = true
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == 2:
			pad_ok = true
	if not key_ok:
		fail("interact has no key E (physical 69)")
	if not pad_ok:
		fail("interact has no pad button 2")


func test_gate_register_unregister() -> void:
	InteractGate.clear()
	var n := Node.new()
	if InteractGate.is_prompt_active():
		fail("gate active with nothing registered")
	InteractGate.register_prompt(n)
	InteractGate.register_prompt(n)
	if not InteractGate.is_prompt_active():
		fail("gate not active after register")
	InteractGate.unregister_prompt(n)
	if InteractGate.is_prompt_active():
		fail("gate still active after unregister (double register must not stack)")
	InteractGate.register_prompt(n)
	n.free()
	if InteractGate.is_prompt_active():
		fail("a freed prompt node must not keep the gate active")
	InteractGate.clear()


func test_prompt_consumes_press_for_reload() -> void:
	InteractGate.clear()
	var prompt := Node.new()
	_press_shared(&"reload")
	if not InteractGate.just_pressed(&"reload"):
		fail("no prompt: reload press must pass")
	_release_all()
	await _tree().process_frame
	InteractGate.register_prompt(prompt)
	_press_shared(&"reload")
	if InteractGate.just_pressed(&"reload"):
		fail("prompt showing: the interact press must not also reload")
	_release_all()
	await _tree().process_frame
	# a plain reload press (interact not pressed) still reloads while a prompt shows
	Input.action_press(&"reload")
	if not InteractGate.just_pressed(&"reload"):
		fail("a reload press without interact must pass even with a prompt")
	_release_all()
	InteractGate.clear()
	prompt.free()


func test_real_grapple_only_fires_without_a_prompt() -> void:
	InteractGate.clear()
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	col.shape = box
	floor_body.add_child(col)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	world.add_child(floor_body)
	var player: Player = PLAYER_SCENE.instantiate() as Player
	world.add_child(player)
	var pt: Node3D = GRAPPLE_POINT_SCENE.instantiate() as Node3D
	pt.position = Vector3(0.0, 1.7, -10.0)
	world.add_child(pt)
	_tree().root.add_child(world)
	var cb: Callable = func(_p: Node3D) -> void: _started += 1
	Events.grapple_started.connect(cb)
	for i: int in 4:
		await _tree().physics_frame
	var prompt := Node.new()
	InteractGate.register_prompt(prompt)
	_started = 0
	_press_shared(&"grapple")
	for i: int in 4:
		await _tree().physics_frame
	_release_all()
	if _started != 0:
		fail("E at a prompt also grappled")
	InteractGate.unregister_prompt(prompt)
	for i: int in 3:
		await _tree().physics_frame
	_press_shared(&"grapple")
	for i: int in 4:
		await _tree().physics_frame
	_release_all()
	if _started != 1:
		fail("E with no prompt must grapple (started=%d)" % _started)
	Events.grapple_started.disconnect(cb)
	world.queue_free()
	prompt.free()
	InteractGate.clear()
	await _tree().process_frame


func test_weapon_reload_reads_the_gate() -> void:
	var src: String = FileAccess.get_file_as_string("res://weapons/multi_f/multi_f.gd")
	if not src.contains("InteractGate.just_pressed(&\"reload\")"):
		fail("multi_f reload must go through InteractGate")
	if src.contains("is_action_just_pressed(&\"reload\")"):
		fail("multi_f still reads reload directly")


func test_options_lists_rebinds_and_resets_interact() -> void:
	DirAccess.remove_absolute(TEST_PATH)
	InputMap.load_from_project_settings()
	var menu: OptionsMenu = OPTIONS.instantiate()
	menu.settings = SettingsScript.new(TEST_PATH)
	_tree().root.add_child(menu)
	await _tree().process_frame
	menu.open()
	var s: SettingsScript = menu.settings
	if not SettingsScript.ACTIONS.has(&"interact"):
		fail("interact missing from Settings.ACTIONS")
	if menu._action_name(&"interact") != "INTERACT":
		fail("label is '%s'" % menu._action_name(&"interact"))
	if not s.find_conflicts(&"interact", _key(KEY_E)).is_empty():
		fail("sharing E with grapple is on purpose, not a conflict")
	menu.start_rebind(&"interact", SettingsScript.KBM)
	menu._capture(_key(KEY_F))
	if SettingsScript.encode_event(s.get_events(&"interact", SettingsScript.KBM)[0]) != "key:%d" % KEY_F:
		fail("interact did not rebind to F")
	if SettingsScript.encode_event(s.get_events(&"grapple", SettingsScript.KBM)[0]) != "key:%d" % KEY_E:
		fail("rebinding interact changed grapple")
	menu.start_rebind(&"interact", SettingsScript.PAD)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_PADDLE1
	b.pressed = true
	menu._capture(b)
	if SettingsScript.encode_event(s.get_events(&"interact", SettingsScript.PAD)[0]) != "joy:%d" % JOY_BUTTON_PADDLE1:
		fail("interact did not rebind on the pad")
	s.reset_bindings()
	if SettingsScript.encode_event(s.get_events(&"interact", SettingsScript.KBM)[0]) != "key:%d" % KEY_E:
		fail("reset did not restore interact key")
	if SettingsScript.encode_event(s.get_events(&"interact", SettingsScript.PAD)[0]) != "joy:2":
		fail("reset did not restore interact pad")
	menu.queue_free()
	DirAccess.remove_absolute(TEST_PATH)
	InputMap.load_from_project_settings()
	await _tree().process_frame


func test_swapping_interact_to_space_leaves_no_key_on_two_things() -> void:
	var menu: OptionsMenu = await _open_menu()
	menu.start_rebind(&"interact", SettingsScript.KBM)
	menu._capture(_key(KEY_SPACE))
	menu.confirm_swap()
	var s: SettingsScript = menu.settings
	_expect_codes(s, &"interact", SettingsScript.KBM, "key:%d" % KEY_SPACE)
	_expect_codes(s, &"grapple", SettingsScript.KBM, "key:%d" % KEY_SPACE)
	_expect_codes(s, &"jump", SettingsScript.KBM, "key:%d" % KEY_E)
	_expect_no_double_binding(s, SettingsScript.KBM)
	await _close_menu(menu)


func test_swapping_interact_to_pad_a_leaves_no_button_on_two_things() -> void:
	var menu: OptionsMenu = await _open_menu()
	menu.start_rebind(&"interact", SettingsScript.PAD)
	menu._capture(_pad(JOY_BUTTON_A))
	menu.confirm_swap()
	var s: SettingsScript = menu.settings
	_expect_codes(s, &"interact", SettingsScript.PAD, "joy:%d" % JOY_BUTTON_A)
	_expect_codes(s, &"reload", SettingsScript.PAD, "joy:%d" % JOY_BUTTON_A)
	_expect_codes(s, &"jump", SettingsScript.PAD, "joy:%d" % JOY_BUTTON_X)
	_expect_no_double_binding(s, SettingsScript.PAD)
	await _close_menu(menu)


func test_swapping_grapple_to_space_takes_interact_with_it() -> void:
	var menu: OptionsMenu = await _open_menu()
	menu.start_rebind(&"grapple", SettingsScript.KBM)
	menu._capture(_key(KEY_SPACE))
	menu.confirm_swap()
	var s: SettingsScript = menu.settings
	_expect_codes(s, &"grapple", SettingsScript.KBM, "key:%d" % KEY_SPACE)
	_expect_codes(s, &"interact", SettingsScript.KBM, "key:%d" % KEY_SPACE)
	_expect_codes(s, &"jump", SettingsScript.KBM, "key:%d" % KEY_E)
	_expect_no_double_binding(s, SettingsScript.KBM)
	await _close_menu(menu)


func _open_menu() -> OptionsMenu:
	DirAccess.remove_absolute(TEST_PATH)
	InputMap.load_from_project_settings()
	var menu: OptionsMenu = OPTIONS.instantiate()
	menu.settings = SettingsScript.new(TEST_PATH)
	_tree().root.add_child(menu)
	await _tree().process_frame
	menu.open()
	return menu


func _close_menu(menu: OptionsMenu) -> void:
	menu.queue_free()
	DirAccess.remove_absolute(TEST_PATH)
	InputMap.load_from_project_settings()
	await _tree().process_frame


func _expect_codes(s: SettingsScript, action: StringName, device: StringName, code: String) -> void:
	var codes: PackedStringArray = _codes(s, action, device)
	if codes != PackedStringArray([code]):
		fail("%s %s is %s, want %s" % [action, device, codes, code])


func _codes(s: SettingsScript, action: StringName, device: StringName) -> PackedStringArray:
	var codes := PackedStringArray()
	for ev: InputEvent in s.get_events(action, device):
		codes.append(SettingsScript.encode_event(ev))
	return codes


## Only Interact may share a binding, with Grapple or with Reload.
func _expect_no_double_binding(s: SettingsScript, device: StringName) -> void:
	var users: Dictionary = {}
	for action: StringName in SettingsScript.ACTIONS:
		for code: String in _codes(s, action, device):
			for other: StringName in users.get(code, []):
				var pair: Array = [action, other]
				if not (pair.has(&"interact") and (pair.has(&"grapple") or pair.has(&"reload"))):
					fail("%s does both %s and %s" % [code, other, action])
			users[code] = users.get(code, []) + [action]


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	return e


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


## One physical press: `interact` and the shared action go down on the same frame.
func _press_shared(action: StringName) -> void:
	Input.action_press(&"interact")
	Input.action_press(action)


func _release_all() -> void:
	for a: StringName in [&"interact", &"grapple", &"reload"]:
		Input.action_release(a)
