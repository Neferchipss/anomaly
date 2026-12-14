class_name TutorialsScreen
extends CanvasLayer
## The Tutorials page (pause menu and title screen): a list by section, and for the focused entry a
## live demo, its text and the keys for the current bindings and device. `open()` / `close()`.

signal closed()

const Catalog := preload("res://ui/tutorials/demo_catalog.gd")
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const PATH := "user://tutorials.cfg"
const HEADLESS_PATH := "user://tutorials_headless.cfg"
const TOOL_NAMES: Dictionary = {
	&"grapple": "the grapple", &"volley": "the volley gun", &"satchel": "the satchel",
	&"rage": "Rage",
}

## Where "already seen" lives (for the NEW mark). Tests set it before adding the screen.
var seen_path: String = ""
## Left null it is `Settings.shared()`; tests set their own.
var settings: Settings

var _buttons: Dictionary = {}  # id -> Button
var _locked: Dictionary = {}  # id -> bool
var _selected: StringName = &""
var _gamepad: bool = false
var _hint_device: Node

@onready var _root: Control = %Root
@onready var _list: VBoxContainer = %List
@onready var _demo: DemoPlayer = %Demo
@onready var _title: Label = %EntryTitle
@onready var _text: Label = %Text
@onready var _keys: Label = %Keys
@onready var _hint: Label = %Hint
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if settings == null:
		settings = Settings.shared()
	if seen_path == "":
		seen_path = HEADLESS_PATH if DisplayServer.get_name() == "headless" else PATH
	_build_list()
	_hint_device = MenuHints.track(self, settings, _on_device_changed)
	_on_device_changed(false)
	_back_button.pressed.connect(close)
	_back_button.set_meta(UiSfx.META, &"")
	UiSfx.hook(self)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_root.visible = true
	# a fresh tracker has seen no input: take the device from one that has
	for device: Node in get_tree().get_nodes_in_group(&"input_device"):
		if device != _hint_device:
			_hint_device.set(&"using_gamepad", device.get(&"using_gamepad"))
			_on_device_changed(device.get(&"using_gamepad"))
			break
	DemoPlayer.stop_active()
	_refresh_entries()
	var first: Button = _buttons[Catalog.ENTRIES[0]["id"]]
	first.grab_focus()
	select(Catalog.ENTRIES[0]["id"])


func close() -> void:
	if not _root.visible:
		return
	_demo.stop()
	_selected = &""
	_root.visible = false
	UiSfx.play(&"back")
	closed.emit()


func button_for(id: StringName) -> Button:
	return _buttons.get(id) as Button


func is_locked(id: StringName) -> bool:
	return _locked.get(id, false)


## Shows `id`: its demo (none while locked), text and keys.
func select(id: StringName) -> void:
	var item: Dictionary = Catalog.entry(id)
	if item.is_empty() or not _root.visible or id == _selected:
		return
	_selected = id
	_title.text = str(item["title"]).to_upper()
	if is_locked(id):
		_demo.stop()
		_text.text = "Locked: you do not have %s yet." % TOOL_NAMES.get(item["tool"], "this")
		_keys.text = ""
		return
	_text.text = item["text"]
	_refresh_keys()
	_demo.play(id)
	if item["tool"] != &"":
		_mark_seen(id)


func _build_list() -> void:
	_list.add_theme_constant_override(&"separation", 8)
	for section: String in Catalog.SECTIONS:
		var heading := Label.new()
		heading.theme_type_variation = &"StencilPlate"
		heading.add_theme_font_size_override(&"font_size", 20)
		heading.text = section
		_list.add_child(heading)
		for item: Dictionary in Catalog.ENTRIES:
			if item["section"] != section:
				continue
			var id: StringName = item["id"]
			var button := MetalPlate.new()
			button.name = String(id)
			button.seed = _buttons.size() + 10
			button.custom_minimum_size = Vector2(0, 38)
			button.add_theme_font_size_override(&"font_size", 17)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.focus_entered.connect(select.bind(id))
			button.pressed.connect(select.bind(id))
			_list.add_child(button)
			_buttons[id] = button
	var order: Array = _buttons.values()
	order.append(_back_button)
	for i: int in range(order.size()):
		var button: Button = order[i]
		button.focus_neighbor_top = button.get_path_to(order[i - 1])
		button.focus_neighbor_bottom = button.get_path_to(order[(i + 1) % order.size()])
		button.focus_neighbor_left = NodePath(".")
		button.focus_neighbor_right = NodePath(".")


## Locks and NEW marks, read before any demo runs.
func _refresh_entries() -> void:
	var seen: PackedStringArray = _seen()
	for item: Dictionary in Catalog.ENTRIES:
		var id: StringName = item["id"]
		var tool: StringName = item["tool"]
		_locked[id] = not Skills.is_tool_available(tool)
		var label: String = item["title"]
		if _locked[id]:
			label += "  ·  LOCKED"
		elif tool != &"" and not seen.has(String(id)):
			label += "  ·  NEW"
		var button: MetalPlate = _buttons[id]
		button.text = label
		button.kind = "shut" if _locked[id] else "steel"


func _seen() -> PackedStringArray:
	var config := ConfigFile.new()
	if not FileAccess.file_exists(seen_path) or config.load(seen_path) != OK:
		return PackedStringArray()
	var value: Variant = config.get_value("tutorials", "seen", PackedStringArray())
	return value if value is PackedStringArray else PackedStringArray()


func _mark_seen(id: StringName) -> void:
	var seen: PackedStringArray = _seen()
	if seen.has(String(id)):
		return
	seen.append(String(id))
	var config := ConfigFile.new()
	config.set_value("tutorials", "seen", seen)
	if not SafeSave.write_config(config, seen_path):
		push_warning("Tutorials: could not save %s" % seen_path)


func _on_device_changed(gamepad: bool) -> void:
	_gamepad = gamepad
	_hint.text = MenuHints.line([[[&"ui_up", &"ui_down"], "CHOOSE"], [&"ui_cancel", "BACK"]], gamepad)
	_refresh_keys()


func _refresh_keys() -> void:
	var item: Dictionary = Catalog.entry(_selected)
	if item.is_empty() or is_locked(_selected):
		return
	var parts := PackedStringArray()
	for pair: Array in item["keys"]:
		parts.append("%s: %s" % [pair[1],
				InputGlyphs.get_action_label(pair[0], _gamepad, InputGlyphs.active_joy_name())])
	_keys.text = "   ·   ".join(parts)


func _input(event: InputEvent) -> void:
	if not _root.visible:
		return
	var pad := event as InputEventJoypadButton
	var back_pad: bool = pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B
	if back_pad or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()
	elif pad != null and pad.pressed and pad.button_index == JOY_BUTTON_A \
			and not InputMap.event_is_action(event, &"ui_accept"):
		var button := get_viewport().gui_get_focus_owner() as Button
		if button != null:
			get_viewport().set_input_as_handled()
			button.pressed.emit()


func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor
