extends RefCounted

const EXPECTED_SIGNALS: Dictionary = {
	"player_damaged": [
		{"name": "amount", "type": TYPE_FLOAT},
		{"name": "health_left", "type": TYPE_FLOAT},
		{"name": "source", "type": TYPE_OBJECT, "class_name": &"Node"},
	],
	"player_died": [],
	"player_health_changed": [
		{"name": "health", "type": TYPE_FLOAT},
		{"name": "max_health", "type": TYPE_FLOAT},
	],
	"weapon_fired": [
		{"name": "mode", "type": TYPE_STRING_NAME},
		{"name": "origin", "type": TYPE_VECTOR3},
		{"name": "direction", "type": TYPE_VECTOR3},
	],
	"weapon_mode_changed": [
		{"name": "mode", "type": TYPE_STRING_NAME},
	],
	"ammo_changed": [
		{"name": "mode", "type": TYPE_STRING_NAME},
		{"name": "in_mag", "type": TYPE_INT},
		{"name": "reserve", "type": TYPE_INT},
	],
	"hit_landed": [
		{"name": "target", "type": TYPE_OBJECT, "class_name": &"Node"},
		{"name": "point", "type": TYPE_VECTOR3},
		{"name": "normal", "type": TYPE_VECTOR3},
		{"name": "damage", "type": TYPE_FLOAT},
		{"name": "is_weakpoint", "type": TYPE_BOOL},
		{"name": "is_rage_shot", "type": TYPE_BOOL},
	],
	"enemy_killed": [
		{"name": "enemy", "type": TYPE_OBJECT, "class_name": &"Node"},
		{"name": "by_weakpoint", "type": TYPE_BOOL},
	],
	"arena_started": [
		{"name": "arena_id", "type": TYPE_STRING_NAME},
	],
	"arena_cleared": [
		{"name": "arena_id", "type": TYPE_STRING_NAME},
	],
	"wave_started": [
		{"name": "arena_id", "type": TYPE_STRING_NAME},
		{"name": "wave", "type": TYPE_INT},
	],
	"rage_changed": [
		{"name": "value", "type": TYPE_FLOAT},
	],
	"rage_activated": [],
	"rage_ended": [],
}

const EXPECTED_ACTIONS: Array[StringName] = [
	&"move_forward",
	&"move_back",
	&"move_left",
	&"move_right",
	&"look_up",
	&"look_down",
	&"look_left",
	&"look_right",
	&"jump",
	&"fire",
	&"reload",
	&"mode_next",
	&"mode_prev",
	&"mode_pistol",
	&"mode_rifle",
	&"mode_volley",
	&"parry",
	&"grapple",
	&"satchel",
	&"rage",
	&"dash",
	&"pause",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_events_autoload_declares_all_contract_signals() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var events: Node = tree.root.get_node_or_null("Events")
	if events == null:
		fail("autoload /root/Events not found")
		return
	if events != Events:
		fail("global autoload Events does not match /root/Events")

	var script_res: Resource = events.get_script()
	if script_res == null or script_res.resource_path != "res://autoload/events.gd":
		fail("Events script path mismatch: got '%s'" % (script_res.resource_path if script_res else "<null>"))

	var signal_map: Dictionary = {}
	for sig_info: Dictionary in events.get_signal_list():
		signal_map[str(sig_info.get("name", ""))] = sig_info

	for sig_name: String in EXPECTED_SIGNALS.keys():
		if not events.has_signal(sig_name):
			fail("Events is missing contract signal '%s'" % sig_name)
			continue

		var expected_args: Array = EXPECTED_SIGNALS[sig_name]
		var actual_args: Array = signal_map.get(sig_name, {}).get("args", [])
		if actual_args.size() != expected_args.size():
			fail("signal '%s' expected %d args, got %d" % [sig_name, expected_args.size(), actual_args.size()])
			continue

		for i: int in range(expected_args.size()):
			var exp_arg: Dictionary = expected_args[i]
			var act_arg: Dictionary = actual_args[i]
			if str(act_arg.get("name", "")) != str(exp_arg["name"]):
				fail("signal '%s' arg %d expected name '%s', got '%s'" % [
					sig_name, i, str(exp_arg["name"]), str(act_arg.get("name", ""))
				])
			if int(act_arg.get("type", -1)) != int(exp_arg["type"]):
				fail("signal '%s' arg '%s' expected type %d, got %d" % [
					sig_name, str(exp_arg["name"]), int(exp_arg["type"]), int(act_arg.get("type", -1))
				])
			if exp_arg.has("class_name") and StringName(act_arg.get("class_name", &"")) != StringName(exp_arg["class_name"]):
				fail("signal '%s' arg '%s' expected class '%s', got '%s'" % [
					sig_name, str(exp_arg["name"]), str(exp_arg["class_name"]), str(act_arg.get("class_name", ""))
				])

	var received: Array[StringName] = []
	var cb: Callable = func(mode: StringName) -> void:
		received.append(mode)
	events.connect("weapon_mode_changed", cb)
	events.emit_signal("weapon_mode_changed", &"pistol")
	events.disconnect("weapon_mode_changed", cb)
	if received.size() != 1 or received[0] != &"pistol":
		fail("Events.weapon_mode_changed did not deliver payload")


func test_tune_autoload_and_starting_values() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var tune: Node = tree.root.get_node_or_null("Tune")
	if tune == null:
		fail("autoload /root/Tune not found")
		return
	if tune != Tune:
		fail("global autoload Tune does not match /root/Tune")
	if Tune.data == null or not is_equal_approx(Tune.data.player_run_speed, 10.5):
		fail("expected Tune.data.player_run_speed == 10.5, got %s" % str(Tune.data.player_run_speed if Tune.data else null))

	var data: Variant = tune.get("data")
	if not (data is Resource):
		fail("Tune.data is not a Resource (got %s)" % str(data))
		return

	var res: Resource = data as Resource
	if res.resource_path != "res://core/tuning.tres":
		fail("Tune.data expected resource_path 'res://core/tuning.tres', got '%s'" % res.resource_path)

	var script_res: Resource = res.get_script()
	if script_res == null or script_res.resource_path != "res://core/tuning.gd":
		fail("Tune.data expected script 'res://core/tuning.gd', got '%s'" % (script_res.resource_path if script_res else "<null>"))

	var expected_floats: Dictionary = {
		"player_max_health": 100.0,
		"player_run_speed": 10.5,
		"player_jump_height_m": 1.6,
		"player_air_control": 0.7,
		"player_eye_height_m": 1.7,
		"pistol_damage": 30.0,
		"pistol_fire_rate": 3.0,
		"pistol_reload_s": 1.0,
		"pistol_spread_deg": 0.0,
		"rifle_damage": 12.0,
		"rifle_fire_rate": 10.0,
		"rifle_reload_s": 1.6,
		"rifle_spread_deg": 1.5,
		"volley_damage": 14.0,
		"volley_fire_rate": 1.2,
		"volley_reload_s": 2.0,
		"volley_spread_deg": 6.0,
		"mode_switch_s": 0.35,
		"weakpoint_multiplier": 2.5,
	}
	for field: String in expected_floats.keys():
		var val: Variant = res.get(field)
		if val == null or not (val is float):
			fail("Tune.data.%s missing or not float (got %s)" % [field, str(val)])
		elif not is_equal_approx(float(val), float(expected_floats[field])):
			fail("Tune.data.%s expected %s, got %s" % [field, str(expected_floats[field]), str(val)])

	var expected_ints: Dictionary = {
		"pistol_mag_size": 12,
		"pistol_reserve_max": -1,
		"rifle_mag_size": 40,
		"rifle_reserve_max": 160,
		"volley_mag_size": 6,
		"volley_reserve_max": 24,
		"volley_pellets": 8,
	}
	for field: String in expected_ints.keys():
		var val: Variant = res.get(field)
		if val == null or not (val is int):
			fail("Tune.data.%s missing or not int (got %s)" % [field, str(val)])
		elif int(val) != int(expected_ints[field]):
			fail("Tune.data.%s expected %d, got %s" % [field, int(expected_ints[field]), str(val)])


func test_input_actions_exist_in_input_map() -> void:
	for action: StringName in EXPECTED_ACTIONS:
		if not InputMap.has_action(action):
			fail("InputMap is missing contract action '%s'" % str(action))
			continue
		var events: Array[InputEvent] = InputMap.action_get_events(action)
		if events.is_empty():
			fail("InputMap action '%s' has no bound events" % str(action))


func test_input_actions_have_kbm_and_gamepad_bindings() -> void:
	var key_bindings: Dictionary = {
		&"move_forward": KEY_W,
		&"move_back": KEY_S,
		&"move_left": KEY_A,
		&"move_right": KEY_D,
		&"jump": KEY_SPACE,
		&"reload": KEY_R,
		&"mode_pistol": KEY_1,
		&"mode_rifle": KEY_2,
		&"mode_volley": KEY_3,
		&"grapple": KEY_E,
		&"satchel": KEY_G,
		&"rage": KEY_Q,
		&"dash": KEY_SHIFT,
		&"pause": KEY_ESCAPE,
	}
	for action: StringName in key_bindings.keys():
		if not _has_key(action, int(key_bindings[action])):
			fail("action '%s' missing expected key binding %d" % [str(action), int(key_bindings[action])])

	var mouse_bindings: Dictionary = {
		&"fire": MOUSE_BUTTON_LEFT,
		&"parry": MOUSE_BUTTON_RIGHT,
		&"mode_next": MOUSE_BUTTON_WHEEL_UP,
		&"mode_prev": MOUSE_BUTTON_WHEEL_DOWN,
	}
	for action: StringName in mouse_bindings.keys():
		if not _has_mouse_button(action, int(mouse_bindings[action])):
			fail("action '%s' missing expected mouse button %d" % [str(action), int(mouse_bindings[action])])

	var joy_buttons: Dictionary = {
		&"jump": JOY_BUTTON_A,
		&"reload": JOY_BUTTON_X,
		&"mode_next": JOY_BUTTON_Y,
		&"mode_prev": JOY_BUTTON_DPAD_DOWN,
		&"mode_pistol": JOY_BUTTON_DPAD_LEFT,
		&"mode_rifle": JOY_BUTTON_DPAD_UP,
		&"mode_volley": JOY_BUTTON_DPAD_RIGHT,
		&"parry": JOY_BUTTON_RIGHT_SHOULDER,
		&"grapple": JOY_BUTTON_LEFT_SHOULDER,
		&"dash": JOY_BUTTON_B,
		&"pause": JOY_BUTTON_START,
	}
	for action: StringName in joy_buttons.keys():
		if not _has_joy_button(action, int(joy_buttons[action])):
			fail("action '%s' missing expected joypad button %d" % [str(action), int(joy_buttons[action])])

	if not _has_joy_button(&"rage", JOY_BUTTON_LEFT_STICK) or not _has_joy_button(&"rage", JOY_BUTTON_RIGHT_STICK):
		fail("action 'rage' missing the L3 + R3 joypad stick buttons (RageChord turns them into a chord)")

	var joy_axes: Dictionary = {
		&"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
		&"move_back": [JOY_AXIS_LEFT_Y, 1.0],
		&"move_left": [JOY_AXIS_LEFT_X, -1.0],
		&"move_right": [JOY_AXIS_LEFT_X, 1.0],
		&"look_up": [JOY_AXIS_RIGHT_Y, -1.0],
		&"look_down": [JOY_AXIS_RIGHT_Y, 1.0],
		&"look_left": [JOY_AXIS_RIGHT_X, -1.0],
		&"look_right": [JOY_AXIS_RIGHT_X, 1.0],
		&"fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
		&"satchel": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	}
	for action: StringName in joy_axes.keys():
		var pair: Array = joy_axes[action]
		if not _has_joy_axis(action, int(pair[0]), float(pair[1])):
			fail("action '%s' missing expected joypad axis %d (%s)" % [str(action), int(pair[0]), str(pair[1])])


func _has_key(action: StringName, keycode: int) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var key_ev: InputEventKey = ev as InputEventKey
			if key_ev.physical_keycode == keycode or key_ev.keycode == keycode:
				return true
	return false


func _has_mouse_button(action: StringName, button_index: int) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == button_index:
			return true
	return false


func _has_joy_button(action: StringName, button_index: int) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == button_index:
			return true
	return false


func _has_joy_axis(action: StringName, axis: int, axis_value: float) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			var mot: InputEventJoypadMotion = ev as InputEventJoypadMotion
			if mot.axis == axis and is_equal_approx(mot.axis_value, axis_value):
				return true
	return false
