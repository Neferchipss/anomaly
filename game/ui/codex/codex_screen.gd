class_name CodexScreen
extends CanvasLayer
## #1953: the CODEX page. Enemy list on the left, the chosen one's model on the right (drag or right
## stick turns it, wheel or triggers zoom) with its text. Unmet enemies are black silhouettes named
## "???". Child of the pause menu and the title screen: `open()`, `close()`, `closed`.

signal closed()

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const UNKNOWN := "???"

## The `EnemyCodex` read; empty = the autoload. Tests and proofs may set their own.
var codex: Node

var _rows: Array[Button] = []
var _pad_armed: JoyButton = JOY_BUTTON_INVALID

@onready var _root: Control = %Root
@onready var _list: VBoxContainer = %List
@onready var _view_slot: Control = %ViewSlot
@onready var _name: Label = %NameLabel
@onready var _line: Label = %LineLabel
@onready var _facts: Label = %FactsLabel
@onready var _beat: Label = %BeatLabel
@onready var _back: Button = %BackButton
var _view: EnemyModelView
var _shown_id: StringName = &""


func _ready() -> void:
	if codex == null:
		codex = EnemyCodex
	_view = EnemyModelView.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_slot.add_child(_view)
	_back.pressed.connect(close)
	for entry: Dictionary in CodexEntries.ENTRIES:
		var row := Button.new()
		row.name = String(entry["id"])
		row.custom_minimum_size = Vector2(0, 46)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override(&"font_size", 20)
		for style: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
			row.add_theme_stylebox_override(style, _back.get_theme_stylebox(style))
		row.focus_entered.connect(select.bind(entry["id"]))
		row.pressed.connect(select.bind(entry["id"]))
		_list.add_child(row)
		_rows.append(row)
	for i: int in _rows.size():
		var up: Button = _rows[i - 1] if i > 0 else _back
		var down: Button = _rows[i + 1] if i < _rows.size() - 1 else _back
		_rows[i].focus_neighbor_top = _rows[i].get_path_to(up)
		_rows[i].focus_neighbor_bottom = _rows[i].get_path_to(down)
		_rows[i].focus_neighbor_left = NodePath(".")
		_rows[i].focus_neighbor_right = NodePath(".")
	_back.focus_neighbor_top = _back.get_path_to(_rows[_rows.size() - 1])
	_back.focus_neighbor_bottom = _back.get_path_to(_rows[0])
	UiSfx.hook(self)
	get_viewport().size_changed.connect(_fit)
	_fit()
	visible = false


func is_open() -> bool:
	return visible


func open() -> void:
	for i: int in _rows.size():
		var entry: Dictionary = CodexEntries.ENTRIES[i]
		_rows[i].text = "  " + (str(entry["name"]) if codex.call(&"has_seen", entry["id"]) else UNKNOWN)
	visible = true
	_shown_id = &""
	_rows[0].grab_focus()
	select(CodexEntries.ENTRIES[0]["id"])


func close() -> void:
	if not visible:
		return
	visible = false
	_pad_armed = JOY_BUTTON_INVALID
	_view.clear()
	_shown_id = &""
	closed.emit()


func select(id: StringName) -> void:
	if id == _shown_id:
		return
	_shown_id = id
	var entry: Dictionary = CodexEntries.find(id)
	var met: bool = codex.call(&"has_seen", id)
	_view.show_entry(entry, not met)
	_name.text = entry["name"] if met else UNKNOWN
	_line.text = entry["line"] if met else "Not met yet."
	_facts.text = CodexEntries.facts(entry, _view.weakpoint_ids) if met else ""
	_beat.text = entry["beat"] if met else ""


func model_view() -> EnemyModelView:
	return _view


## B backs out and A presses the focused button. Under the title menu both are already on `ui_*`
## actions; in a level they are not. Escape and `pause` close only this page.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()
		return
	var pad := event as InputEventJoypadButton
	if pad == null or not (pad.button_index == JOY_BUTTON_A or pad.button_index == JOY_BUTTON_B):
		return
	if InputMap.event_is_action(event, &"ui_accept" if pad.button_index == JOY_BUTTON_A else &"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if pad.pressed:
		_pad_armed = pad.button_index
		return
	if pad.button_index != _pad_armed:
		return
	_pad_armed = JOY_BUTTON_INVALID
	if pad.button_index == JOY_BUTTON_B:
		close()
	else:
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused != null:
			focused.pressed.emit()


func _fit() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor
