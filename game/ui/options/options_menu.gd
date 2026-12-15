class_name OptionsMenu
extends CanvasLayer
## Options screen on the UI kit, over the pause menu. `open()` / `close()`; `closed` fires on
## close. All values go through `Settings`; rows are built from the tables below.

signal closed()

const SettingsScript := preload("res://ui/options/settings.gd")
const Glyphs := preload("res://ui/hud/input_glyphs.gd")
const WeldSlider := preload("res://ui/options/weld_slider.gd")
const ArmPlate := preload("res://ui/options/arm_plate.gd")
const KitTheme := preload("res://ui/kit/deadpump_theme.tres")

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const CRIMSON_HI := Color("e0607f")
## How long RESET TAB stays armed after the first press.
const RESET_ARM_SECONDS := 3.0

const TABS: Array[String] = ["CONTROLS", "BINDINGS", "GAMEPLAY", "VIDEO", "AUDIO"]
## Per tab: [key, label, kind, step]
const ROWS: Dictionary = {
	"CONTROLS": [
		[&"mouse_sensitivity", "MOUSE SENSITIVITY", "slider", 0.01],
		[&"invert_y", "INVERT Y", "toggle"],
		[&"stick_look_speed", "CONTROLLER LOOK SPEED", "slider", 5.0],
		[&"response_curve", "RESPONSE CURVE", "toggle"],
		[&"deadzone_inner", "INNER DEADZONE", "slider", 0.01],
		[&"deadzone_outer", "OUTER DEADZONE", "slider", 0.01],
		[&"aim_assist", "AIM ASSIST", "slider", 5.0],
		[&"vibration", "VIBRATION", "toggle"],
	],
	"GAMEPLAY": [
		[&"gore", "GORE", "toggle"],
		[&"damage_numbers", "DAMAGE NUMBERS", "toggle"],
		[&"damage_number_size", "DAMAGE NUMBER SIZE", "toggle"],
		[&"story_captions", "STORY CAPTIONS", "toggle"],
		[&"lessons", "TUTORIAL PROMPTS", "toggle"],
		[&"speedrun_timer_enabled", "SPEEDRUN TIMER", "toggle"],
		[&"reduce_flashing", "REDUCE FLASHING", "toggle"],
		[&"impact_feel", "CAMERA SHAKE AND HIT-STOP", "slider", 5.0],
		[&"enemy_intros", "ENEMY INTRODUCTIONS", "toggle"],
	],
	"VIDEO": [
		[&"fov", "FIELD OF VIEW", "slider", 1.0],
		[&"window_mode", "WINDOW MODE", "toggle"],
		[&"render_scale", "RENDER SCALE", "slider", 5],
		[&"vsync", "V-SYNC", "toggle"],
		[&"max_fps", "MAX FPS", "toggle"],
		[&"brightness", "BRIGHTNESS", "slider", 0.05],
		[&"quality", "QUALITY", "toggle"],
	],
	"AUDIO": [
		[&"master_volume", "MASTER", "slider", 1],
		[&"music_volume", "MUSIC", "slider", 1],
		[&"sfx_volume", "SOUND EFFECTS", "slider", 1],
		[&"ui_volume", "INTERFACE", "slider", 1],
	],
}
const TEXTS: Dictionary = {"linear": "LINEAR", "exponential": "EXPONENTIAL", "s": "S", "m": "M", "l": "L",
	"windowed": "WINDOWED", "borderless": "BORDERLESS", "fullscreen": "FULLSCREEN",
	"low": "LOW", "high": "HIGH", 0: "UNLIMITED"}
const ACTION_NAMES: Dictionary = {
	&"mode_next": "NEXT GUN MODE", &"mode_prev": "PREVIOUS GUN MODE", &"mode_pistol": "PISTOL MODE",
	&"mode_rifle": "RIFLE MODE", &"mode_volley": "VOLLEY MODE", &"parry": "PARRY / MELEE",
	&"interact": "INTERACT", &"satchel": "THROW / DETONATE SATCHEL", &"rage": "ACTIVATE RAGE",
}

var settings: SettingsScript
## Grows every font and row (1.0 to 1.5). Set it before the menu enters the tree.
var text_scale: float = 1.0

var _root: Control
var _tab_buttons: Array[Button] = []
var _pages: Array[ScrollContainer] = []
var _controls: Dictionary = {}  # key -> HSlider or Button
var _value_labels: Dictionary = {}  # key -> Label
var _bind_buttons: Dictionary = {}  # "action/device" -> Button
var _back_button: Button
var _reset_buttons: Array[Button] = []  # one per tab, in TABS order
var _armed_reset: Button
var _armed_left: float = 0.0
var _prompt: Control
var _prompt_title: Label
var _prompt_body: Label
var _prompt_buttons: HBoxContainer
var _swap_button: Button
var _cancel_button: Button
var _tab: int = 0
## The direction the stick already stepped the focused slider in during this push; 0 once it is let go.
var _stick_step: int = 0
var _page_rows: Array[Array] = []  # per tab: rows of focusable controls, top to bottom
var _listen_action: StringName = &""
var _listen_device: StringName = &""
var _pending_event: InputEvent
var _hint: Label
var _hint_device: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if settings == null:
		settings = SettingsScript.shared()
	_build()
	UiSfx.hook(self)
	_hint_device = MenuHints.track(self, settings, _refresh_hint)
	_refresh_hint(false)
	settings.settings_changed.connect(_on_settings_changed)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_root.visible = false


func _exit_tree() -> void:
	if settings != null and settings.settings_changed.is_connected(_on_settings_changed):
		settings.settings_changed.disconnect(_on_settings_changed)


func is_open() -> bool:
	return _root.visible


func is_listening() -> bool:
	return _listen_action != &"" and _pending_event == null


func open(tab: int = 0) -> void:
	_root.visible = true
	_refresh()
	show_tab(tab)


func close() -> void:
	if not _root.visible:
		return
	cancel_rebind()
	_disarm_reset()
	_root.visible = false
	UiSfx.play(&"back")
	closed.emit()


func show_tab(index: int) -> void:
	_disarm_reset()
	_tab = wrapi(index, 0, TABS.size())
	for i: int in range(TABS.size()):
		_pages[i].visible = i == _tab
		_tab_buttons[i].set_pressed_no_signal(i == _tab)
	_wire_back_focus()
	_tab_buttons[_tab].grab_focus()


func start_rebind(action: StringName, device: StringName) -> void:
	_listen_action = action
	_listen_device = device
	_pending_event = null
	var pad: bool = device == SettingsScript.PAD
	_prompt_title.text = _action_name(action)
	_prompt_body.text = ("PRESS A GAMEPAD BUTTON, TRIGGER OR STICK\nESC / BACK TO CANCEL" if pad
		else "PRESS A KEY OR MOUSE BUTTON\nESC OR %s TO CANCEL" % Glyphs.pad_button_label(JOY_BUTTON_B))
	_prompt_buttons.visible = false
	_prompt.visible = true
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()


## Takes the captured input: binds it, or shows the conflict warning first.
func offer_event(event: InputEvent) -> void:
	if _listen_action == &"" or SettingsScript.device_of(event) != _listen_device:
		return
	var clashes: Array[StringName] = settings.find_conflicts(_listen_action, event)
	if clashes.is_empty():
		settings.rebind(_listen_action, event)
		cancel_rebind()
		return
	_pending_event = event
	var names := PackedStringArray()
	for other: StringName in clashes:
		names.append(_action_name(other))
	_prompt_title.text = "ALREADY IN USE"
	_prompt_body.text = "%s is bound to %s.\nSWAP gives %s the old binding of %s." % [
		_events_label([event]), ", ".join(names), ", ".join(names), _action_name(_listen_action)]
	_prompt_buttons.visible = true
	_cancel_button.grab_focus()


func confirm_swap() -> void:
	if _pending_event != null:
		settings.rebind(_listen_action, _pending_event)
	cancel_rebind()


func cancel_rebind() -> void:
	if _listen_action == &"":
		return
	var button: Button = _bind_buttons.get("%s/%s" % [_listen_action, _listen_device])
	_listen_action = &""
	_pending_event = null
	_prompt.visible = false
	if button != null and _root.visible:
		button.grab_focus()


func _input(event: InputEvent) -> void:
	if not _root.visible:
		return
	if is_listening():
		_capture(event)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		if _listen_action != &"":
			cancel_rebind()
		else:
			close()
		get_viewport().set_input_as_handled()
		return
	if _step_focused_slider(event):
		get_viewport().set_input_as_handled()
		return
	var pad := event as InputEventJoypadButton
	if pad == null or not pad.pressed:
		return
	if _listen_action == &"" and pad.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		show_tab(_tab + (1 if pad.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1))
		get_viewport().set_input_as_handled()
	elif pad.button_index == JOY_BUTTON_B:
		# Opened from the pause card, B is not on `ui_cancel` (only the title menu maps it).
		if _listen_action != &"":
			cancel_rebind()
		else:
			close()
		get_viewport().set_input_as_handled()
	elif pad.button_index == JOY_BUTTON_A and not InputMap.event_is_action(event, &"ui_accept"):
		var button := get_viewport().gui_get_focus_owner() as Button
		if button != null:
			button.pressed.emit()
			get_viewport().set_input_as_handled()


## Godot's HSlider ignores gamepad d-pad and stick events (they would only move focus away), so
## left / right from a pad steps the focused slider here. Returns true when it handled the event.
## A stick reports all the way along its travel: one push is one step (#2387). The rest of that push
## is still taken, so it neither steps again nor moves focus.
func _step_focused_slider(event: InputEvent) -> bool:
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return false
	var slider := get_viewport().gui_get_focus_owner() as HSlider
	if slider == null or not _root.is_ancestor_of(slider):
		return false
	var direction: int = 0
	if event.is_action_pressed(&"ui_left", true):
		direction = -1
	elif event.is_action_pressed(&"ui_right", true):
		direction = 1
	if event is InputEventJoypadMotion:
		if direction == 0:
			_stick_step = 0
			return false
		# Several motion events can arrive in one frame, all "just pressed": `_stick_step` keeps it to one.
		var action: StringName = &"ui_left" if direction < 0 else &"ui_right"
		if not Input.is_action_just_pressed(action) or _stick_step == direction:
			return true
		_stick_step = direction
	elif direction == 0:
		return false
	slider.value += float(direction) * slider.step
	return true


func _capture(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	if (key != null and key.pressed and key.physical_keycode == KEY_ESCAPE) \
			or (key != null and key.pressed and key.keycode == KEY_ESCAPE) \
			or (pad != null and pad.pressed and (pad.button_index == JOY_BUTTON_BACK
				# B backs out of a keyboard / mouse prompt; a pad capture can still bind it (#1824).
				or (pad.button_index == JOY_BUTTON_B and _listen_device == SettingsScript.KBM))):
		cancel_rebind()
		return
	var usable: bool = false
	if key != null:
		usable = key.pressed and not key.echo
	elif event is InputEventMouseButton or pad != null:
		usable = event.is_pressed()
	elif event is InputEventJoypadMotion:
		usable = absf((event as InputEventJoypadMotion).axis_value) > 0.6
	if usable:
		offer_event(event)


func _process(delta: float) -> void:
	if _armed_reset == null:
		return
	_armed_left -= delta
	if _armed_left <= 0.0:
		_disarm_reset()


func _refresh_hint(gamepad: bool) -> void:
	# tabs: the pad's shoulder buttons only on a pad; keys have no tab action but the mouse
	var tabs: String = "%s / %s: TABS    " % [Glyphs.pad_button_label(JOY_BUTTON_LEFT_SHOULDER),
			Glyphs.pad_button_label(JOY_BUTTON_RIGHT_SHOULDER)] if gamepad else ""
	_hint.text = tabs + MenuHints.line([[&"ui_cancel", "BACK"]], gamepad)


func _on_settings_changed(_key: StringName) -> void:
	_refresh()


func _refresh() -> void:
	for key: StringName in _controls:
		var value: Variant = settings.get_value(key)
		var control: Control = _controls[key]
		if control is HSlider:
			(control as HSlider).set_value_no_signal(value)
			_value_labels[key].text = _slider_text(key, value)
		else:
			(control as Button).text = _toggle_text(value)
	for entry: String in _bind_buttons:
		var parts: PackedStringArray = entry.split("/")
		_bind_buttons[entry].text = _events_label(
			SettingsScript.get_events(StringName(parts[0]), StringName(parts[1])))


func _slider_text(key: StringName, value: float) -> String:
	match key:
		&"mouse_sensitivity": return "%.2f" % value
		&"stick_look_speed": return "%d°/s" % roundi(value)
		&"fov": return SettingsScript.fov_text(value)
		&"render_scale": return "%d%%" % roundi(value)
		&"brightness": return "%d%%" % roundi(value * 100.0)
		&"aim_assist", &"impact_feel", &"master_volume", &"music_volume", &"sfx_volume", &"ui_volume":
			return "%d%%" % roundi(value)
	return "%d%%" % roundi(value * 100.0)


func _toggle_text(value: Variant) -> String:
	if value is bool:
		return "ON" if value else "OFF"
	return TEXTS.get(value, str(value))


func _cycle(key: StringName) -> void:
	var value: Variant = settings.get_value(key)
	if value is bool:
		settings.set_value(key, not value)
		UiSfx.play(&"toggle_off" if value else &"toggle_on")
	else:
		UiSfx.play(&"click")
		var choices: Array = SettingsScript.CHOICES[key]
		settings.set_value(key, choices[(choices.find(value) + 1) % choices.size()])


func _action_name(action: StringName) -> String:
	return ACTION_NAMES.get(action, String(action).replace("_", " ").to_upper())


func _events_label(events: Array[InputEvent]) -> String:
	var labels := PackedStringArray()
	for event: InputEvent in events:
		labels.append(_event_label(event))
	return " + ".join(labels) if not labels.is_empty() else "—"


func _event_label(event: InputEvent) -> String:
	var motion := event as InputEventJoypadMotion
	if motion != null and motion.axis <= JOY_AXIS_RIGHT_Y:
		var stick: String = "LS" if motion.axis <= JOY_AXIS_LEFT_Y else "RS"
		var horizontal: bool = motion.axis == JOY_AXIS_LEFT_X or motion.axis == JOY_AXIS_RIGHT_X
		if horizontal:
			return stick + (" RIGHT" if motion.axis_value > 0.0 else " LEFT")
		return stick + (" DOWN" if motion.axis_value > 0.0 else " UP")
	if SettingsScript.device_of(event) == SettingsScript.PAD:
		var pad: Array[InputEvent] = [event]
		return Glyphs._find_gamepad_label(pad, Glyphs.is_playstation(Glyphs.active_joy_name()))
	var kbm: Array[InputEvent] = [event]
	return Glyphs._find_kbm_label(kbm)


# --- Building ---------------------------------------------------------------

func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor


func _build() -> void:
	_root = Control.new()
	_root.theme = KitTheme
	add_child(_root)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.2, 0.055, 0.11, 0.9)
	_fill(_root, backdrop)
	var center := CenterContainer.new()
	_fill(_root, center)

	var column := VBoxContainer.new()
	var wide: float = 940.0 + (text_scale - 1.0) * 560.0
	column.custom_minimum_size = Vector2(wide, 672)
	column.add_theme_constant_override(&"separation", 14)
	center.add_child(column)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override(&"separation", 24)
	column.add_child(header_row)
	var title := _sign("OPTIONS", 40, 3)
	title.custom_minimum_size = Vector2(270, 68)
	title.slant_deg = -4.0
	header_row.add_child(title)
	_hint = _label("", 15, PlateArt.CREAM, true)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header_row.add_child(_hint)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 12)
	column.add_child(tabs)
	for i: int in range(TABS.size()):
		var tab := _button(TABS[i], 20, i)
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(show_tab.bind(i))
		tabs.add_child(tab)
		_tab_buttons.append(tab)

	for tab_name: String in TABS:
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		column.add_child(scroll)
		_pages.append(scroll)
		var pad := MarginContainer.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad.add_theme_constant_override(&"margin_left", 10)
		pad.add_theme_constant_override(&"margin_right", 20)
		pad.add_theme_constant_override(&"margin_top", 6)
		pad.add_theme_constant_override(&"margin_bottom", 8)
		scroll.add_child(pad)
		var list := VBoxContainer.new()
		list.add_theme_constant_override(&"separation", 10)
		pad.add_child(list)
		if tab_name == "BINDINGS":
			_build_bindings(list)
		else:
			for row: Array in ROWS[tab_name]:
				if SettingsScript.video_key_visible(row[0]):
					_build_row(list, row)
		_build_reset_row(list)

	var footer := HBoxContainer.new()
	column.add_child(footer)
	_back_button = _button("BACK", 24, 5)
	_back_button.custom_minimum_size = Vector2(280, 48)
	_back_button.pressed.connect(close)
	_back_button.set_meta(UiSfx.META, &"")
	footer.add_child(_back_button)

	_build_prompt()
	_wire_page_focus()


## Godot's geometric d-pad search skipped whole pages (down from the BINDINGS tab landed on BACK), so
## each page gets an explicit chain: tab -> rows top to bottom (keeping the column) -> BACK.
func _wire_page_focus() -> void:
	for i: int in range(_pages.size()):
		var list: Control = _pages[i].get_child(0).get_child(0)
		var rows: Array[Array] = []
		for line: Node in list.get_children():
			var found: Array[Control] = []
			_collect_focusable(line, found)
			if not found.is_empty():
				rows.append(found)
		_page_rows.append(rows)
		for r: int in range(rows.size()):
			var above: Array = rows[r - 1] if r > 0 else [_tab_buttons[i]]
			var below: Array = rows[r + 1] if r < rows.size() - 1 else [_back_button]
			for c: int in range(rows[r].size()):
				var control: Control = rows[r][c]
				control.focus_neighbor_top = control.get_path_to(above[mini(c, above.size() - 1)])
				control.focus_neighbor_bottom = control.get_path_to(below[mini(c, below.size() - 1)])
				if rows[r].size() > 1:  # BINDINGS: keyboard / mouse beside gamepad
					control.focus_neighbor_left = control.get_path_to(rows[r][maxi(c - 1, 0)])
					control.focus_neighbor_right = control.get_path_to(rows[r][mini(c + 1, rows[r].size() - 1)])
		if not rows.is_empty():
			_tab_buttons[i].focus_neighbor_bottom = _tab_buttons[i].get_path_to(rows[0][0])


func _collect_focusable(node: Node, found: Array[Control]) -> void:
	var control := node as Control
	if control != null and control.focus_mode != Control.FOCUS_NONE and control.visible:
		found.append(control)
	for child: Node in node.get_children():
		_collect_focusable(child, found)


## BACK steps up into the open tab's last row.
func _wire_back_focus() -> void:
	var rows: Array = _page_rows[_tab]
	if rows.is_empty():
		return
	var last: Array = rows[rows.size() - 1]
	_back_button.focus_neighbor_top = _back_button.get_path_to(last[0])


func _build_reset_row(list: VBoxContainer) -> void:
	var button: Button = ArmPlate.new()
	button.set(&"kind", "rust")
	button.set(&"seed", 60 + _reset_buttons.size())
	_style_button(button, "RESET TAB", 18)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.custom_minimum_size.x = 260.0 * text_scale
	button.pressed.connect(_on_reset_pressed.bind(button))
	list.add_child(button)
	_reset_buttons.append(button)


## First press arms the row, a second press while armed resets the open tab.
func _on_reset_pressed(button: Button) -> void:
	if _armed_reset != button:
		_disarm_reset()
		_armed_reset = button
		_armed_left = RESET_ARM_SECONDS
		button.set(&"armed_ink", CRIMSON_HI)
		return
	_disarm_reset()
	if TABS[_tab] == "BINDINGS":
		settings.reset_bindings()
	else:
		settings.reset_section(TABS[_tab].to_lower())


func _disarm_reset() -> void:
	if _armed_reset == null:
		return
	_armed_reset.set(&"armed_ink", Color(0, 0, 0, 0))
	_armed_reset = null


func _build_row(list: VBoxContainer, row: Array) -> void:
	var key: StringName = row[0]
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 16)
	list.add_child(line)
	var caption := _label(row[1], 18, PlateArt.CREAM)
	caption.custom_minimum_size = Vector2(300 + (text_scale - 1.0) * 300.0, 40)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(caption)
	if row[2] == "slider":
		var slider := HSlider.new()
		var limits: Array = SettingsScript.RANGES[key]
		slider.min_value = limits[0]
		slider.max_value = limits[1]
		slider.step = row[3]
		slider.custom_minimum_size = Vector2(0, 28)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(func(value: float) -> void: settings.set_value(key, value))
		line.add_child(slider)
		WeldSlider.attach(slider)
		var shown := _label("", 24, PlateArt.HOT)
		shown.add_theme_font_override(&"font", DotNumber.FONT)
		shown.custom_minimum_size = Vector2((250 if key == &"fov" else 120) * text_scale, 0)
		shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(shown)
		_controls[key] = slider
		_value_labels[key] = shown
	else:
		var toggle := _button("", 18, hash(key) % 90)
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.pressed.connect(_cycle.bind(key))
		toggle.set_meta(UiSfx.META, &"") # `_cycle` knows which way it went
		line.add_child(toggle)
		_controls[key] = toggle


func _build_bindings(list: VBoxContainer) -> void:
	var head := HBoxContainer.new()
	list.add_child(head)
	for title: String in ["ACTION", "KEYBOARD / MOUSE", "GAMEPAD"]:
		var caption := _label(title, 15, PlateArt.HOT, true)
		caption.custom_minimum_size = Vector2(240, 0)
		head.add_child(caption)
	for action: StringName in SettingsScript.ACTIONS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override(&"separation", 14)
		list.add_child(line)
		var caption := _label(_action_name(action), 17, PlateArt.CREAM, true)
		caption.custom_minimum_size = Vector2(240, 0)
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_child(caption)
		for device: StringName in [SettingsScript.KBM, SettingsScript.PAD]:
			# Mouse look is the mouse itself; only the stick side of look_* is rebindable.
			if device == SettingsScript.KBM and String(action).begins_with("look_"):
				var fixed := _label("MOUSE", 17, PlateArt.CREAM)
				fixed.custom_minimum_size = Vector2(260 + (text_scale - 1.0) * 160.0, 40)
				fixed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				line.add_child(fixed)
				continue
			var button := _button("", 17, _bind_buttons.size())
			button.custom_minimum_size = Vector2(260 + (text_scale - 1.0) * 160.0, 42)
			button.clip_text = true
			button.pressed.connect(start_rebind.bind(action, device))
			line.add_child(button)
			_bind_buttons["%s/%s" % [action, device]] = button


func _build_prompt() -> void:
	var shade := ColorRect.new()
	shade.color = Color(PlateArt.INK, 0.9)
	_fill(_root, shade)
	_prompt = shade
	var center := CenterContainer.new()
	_fill(shade, center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(680, 0)
	column.add_theme_constant_override(&"separation", 22)
	center.add_child(column)
	var title := _sign("", 30, 11)
	title.custom_minimum_size = Vector2(0, 72)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_title = title
	column.add_child(_prompt_title)
	_prompt_body = _label("", 20, PlateArt.CREAM)
	_prompt_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_prompt_body)
	_prompt_buttons = HBoxContainer.new()
	_prompt_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompt_buttons.add_theme_constant_override(&"separation", 26)
	column.add_child(_prompt_buttons)
	_swap_button = _button("SWAP", 22, 12)
	_swap_button.custom_minimum_size = Vector2(200, 50)
	_swap_button.pressed.connect(confirm_swap)
	_prompt_buttons.add_child(_swap_button)
	_cancel_button = _button("CANCEL", 22, 13)
	_cancel_button.custom_minimum_size = Vector2(200, 50)
	_cancel_button.pressed.connect(cancel_rebind)
	_prompt_buttons.add_child(_cancel_button)
	# Keep focus inside the warning while it is up.
	for pair: Array in [[_swap_button, _cancel_button], [_cancel_button, _swap_button]]:
		var from: Button = pair[0]
		var to: NodePath = from.get_path_to(pair[1])
		from.focus_neighbor_left = to
		from.focus_neighbor_right = to
		from.focus_neighbor_top = NodePath(".")
		from.focus_neighbor_bottom = NodePath(".")
		from.focus_next = to
		from.focus_previous = to
	_prompt.visible = false


func _fill(parent: Control, child: Control) -> void:
	parent.add_child(child)
	child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _label(text: String, size: int, color: Color, expand: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", _scaled(size))
	label.add_theme_color_override(&"font_color", color)
	if expand:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _sign(text: String, size: int, plate_seed: int) -> PlateLabel:
	var plate := PlateLabel.new()
	plate.text = text
	plate.seed = plate_seed
	plate.add_theme_font_size_override(&"font_size", _scaled(size))
	return plate


func _button(text: String, size: int, plate_seed: int) -> Button:
	var button := MetalPlate.new()
	button.seed = plate_seed
	_style_button(button, text, size)
	return button


func _style_button(button: Button, text: String, size: int) -> void:
	button.text = text
	button.add_theme_font_size_override(&"font_size", _scaled(size))
	button.custom_minimum_size = Vector2(0, 42.0 * text_scale)


func _scaled(size: int) -> int:
	return roundi(size * text_scale)
