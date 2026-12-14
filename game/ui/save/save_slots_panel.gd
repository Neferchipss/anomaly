class_name SaveSlotsPanel
extends CanvasLayer
## The save slot list (#1952). SAVE mode (pause menu SAVE GAME) writes the last checkpoint to one of the five
## manual slots, asking before it overwrites one. LOAD mode (title LOAD GAME) lists the autosave and the five
## slots with level, arena, play time and date; picking one emits `load_chosen`, DELETE removes a slot after a
## confirm. A damaged slot shows as damaged: it cannot be loaded but can be deleted or saved over.
## NEW_GAME mode (title NEW GAME while an autosave exists) only asks whether to start over; focus starts on NO.
## Mouse, keys and pad: A presses the focused button and B backs out (the confirm first), on release, as on the
## pause menu.

enum Mode { SAVE, LOAD, NEW_GAME }

## The panel closed (BACK, Escape or B). The menu that opened it takes focus back.
signal closed()
## LOAD mode: the player picked this slot. The title menu loads it.
signal load_chosen(slot: int)
## NEW_GAME mode: the player said yes to starting over. The panel has closed by then.
signal new_game_chosen()

## The save slots it shows. Left null it is the `SaveSlots` autoload. Tests set their own.
var save_slots: Node = null

var _mode: Mode = Mode.SAVE
var _is_open: bool = false
## Slot of each shown row, in order, and its buttons.
var _rows: Array[Dictionary] = []
var _confirm_action: StringName = &""
var _confirm_slot: int = -1
var _confirm_return_focus: Button
var _pad_armed: JoyButton = JOY_BUTTON_INVALID
var _pad_armed_focus: Button

@onready var _root: Control = %Root
@onready var _title: Label = %TitleLabel
@onready var _note: Label = %NoteLabel
@onready var _rows_box: VBoxContainer = %Rows
@onready var _template: HBoxContainer = %RowTemplate
@onready var _confirm: Control = %Confirm
@onready var _confirm_label: Label = %ConfirmLabel
@onready var _yes: Button = %YesButton
@onready var _no: Button = %NoButton
@onready var _back: Button = %BackButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if save_slots == null:
		save_slots = get_node_or_null(^"/root/SaveSlots")
	_template.visible = false
	_root.visible = false
	_confirm.visible = false
	_back.pressed.connect(close)
	_yes.pressed.connect(_on_yes)
	_no.pressed.connect(close_confirm)
	UiSfx.hook(self)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


## The project has no stretch mode: the panel is laid out at 1280x720 and scaled up (#2236).
func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var k: float = minf(view.x / 1280.0, view.y / 720.0)
	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_root.scale = Vector2(k, k)
	_root.size = view / k


func is_open() -> bool:
	return _is_open


func is_confirm_open() -> bool:
	return _confirm.visible


func mode() -> Mode:
	return _mode


func open(new_mode: Mode) -> void:
	_mode = new_mode
	_is_open = true
	_pad_armed = JOY_BUTTON_INVALID
	_confirm.visible = false
	var asking: bool = _mode == Mode.NEW_GAME
	_rows_box.visible = not asking
	_back.visible = not asking
	if asking:
		_title.text = "NEW GAME"
		_note.text = "Your five save slots stay; the autosave becomes the new game's."
		_clear_rows()
		_root.visible = true
		open_confirm(&"new_game", -1)
		return
	_title.text = "SAVE GAME" if _mode == Mode.SAVE else "LOAD GAME"
	_note.text = _save_note() if _mode == Mode.SAVE else "Pick a save to carry on from the start of its arena."
	refresh()
	_root.visible = true
	_focus_first()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	_confirm.visible = false
	_confirm_action = &""
	_root.visible = false
	closed.emit()


## Rebuilds the rows from the slots on disk.
func refresh() -> void:
	_clear_rows()
	var first: int = 1 if _mode == Mode.SAVE else 0
	for slot: int in range(first, int(save_slots.get(&"SLOT_COUNT")) + 1):
		var info: Dictionary = save_slots.call(&"slot_info", slot)
		# Without the template's signal links: each row gets its own below.
		var row: HBoxContainer = _template.duplicate(Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS) as HBoxContainer
		row.name = "Row%d" % slot
		row.visible = true
		_rows_box.add_child(row)
		var button: Button = row.get_node(^"SlotButton") as Button
		var delete: Button = row.get_node(^"DeleteButton") as Button
		button.text = row_text(info)
		button.pressed.connect(_on_slot_pressed.bind(slot))
		delete.pressed.connect(_on_delete_pressed.bind(slot))
		delete.visible = _mode == Mode.LOAD and not bool(info["empty"])
		button.disabled = _mode == Mode.LOAD and (bool(info["empty"]) or bool(info["damaged"]))
		# A slot that cannot be picked is the shut, corrugated plate.
		(button as MetalPlate).kind = "shut" if button.disabled else "steel"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_rows.append({"slot": slot, "node": row, "button": button, "delete": delete})
	_wire_focus()
	UiSfx.hook(self)


## "SLOT 2  ·  LEVEL 1 · Outskirts to the Junkyard" over "Windmill Basin  ·  12:05  ·  13 Dec 2026 14:02"
static func row_text(info: Dictionary) -> String:
	var name: String = "AUTOSAVE" if int(info["slot"]) == 0 else "SLOT %d" % int(info["slot"])
	if bool(info["empty"]):
		return "%s  ·  EMPTY" % name
	if bool(info["damaged"]):
		return "%s  ·  DAMAGED SAVE" % name
	# Two lines, so every part shows in full: where you are, then how long and when.
	return "%s  ·  %s\n%s  ·  %s  ·  %s" % [name, info["level_name"], info["arena_name"], info["play_time"],
			info["date"]]


func _clear_rows() -> void:
	for row: Dictionary in _rows:
		(row["node"] as Node).queue_free()
		_rows_box.remove_child(row["node"])
	_rows.clear()


func slot_button(slot: int) -> Button:
	for row: Dictionary in _rows:
		if int(row["slot"]) == slot:
			return row["button"]
	return null


func delete_button(slot: int) -> Button:
	for row: Dictionary in _rows:
		if int(row["slot"]) == slot:
			return row["delete"]
	return null


func confirm_text() -> String:
	return _confirm_label.text


func open_confirm(action: StringName, slot: int) -> void:
	_confirm_action = action
	_confirm_slot = slot
	_confirm_return_focus = get_viewport().gui_get_focus_owner() as Button
	var name: String = "the autosave" if slot == 0 else "SLOT %d" % slot
	match action:
		&"overwrite":
			_confirm_label.text = "Overwrite %s with your last checkpoint?" % name
			_yes.text = "OVERWRITE"
		&"new_game":
			_confirm_label.text = "Start over from Level 1? The game in the autosave is lost."
			_yes.text = "START OVER"
		_:
			_confirm_label.text = "Delete %s? This can't be undone." % name
			_yes.text = "DELETE"
	_confirm.visible = true
	_no.grab_focus()


func close_confirm(restore_focus: bool = true) -> void:
	if not _confirm.visible:
		return
	_confirm.visible = false
	_confirm_action = &""
	if _mode == Mode.NEW_GAME:
		close()  # The question is the whole panel: NO or B closes it.
		return
	if restore_focus and is_instance_valid(_confirm_return_focus) and _confirm_return_focus.is_inside_tree():
		_confirm_return_focus.grab_focus()
	elif restore_focus:
		_focus_first()


func _on_slot_pressed(slot: int) -> void:
	if _mode == Mode.LOAD:
		load_chosen.emit(slot)
		return
	if bool(save_slots.call(&"is_empty", slot)):
		_save_to(slot)
	else:
		open_confirm(&"overwrite", slot)


func _on_delete_pressed(slot: int) -> void:
	open_confirm(&"delete", slot)


func _on_yes() -> void:
	var action: StringName = _confirm_action
	var slot: int = _confirm_slot
	if action == &"new_game":
		close()
		new_game_chosen.emit()
		return
	close_confirm(false)
	if action == &"overwrite":
		_save_to(slot)
	elif action == &"delete":
		save_slots.call(&"delete_slot", slot)
		refresh()
		_note.text = "Deleted %s." % ("the autosave" if slot == 0 else "SLOT %d" % slot)
		_focus_first()


func _save_to(slot: int) -> void:
	var ok: bool = bool(save_slots.call(&"save_manual", slot))
	refresh()
	_note.text = "Saved to SLOT %d." % slot if ok else "Couldn't save to SLOT %d." % slot
	var button: Button = slot_button(slot)
	if button != null:
		button.grab_focus()


func _save_note() -> String:
	var capture: Dictionary = save_slots.get(&"last_capture")
	var level: String = str(capture.get("level", save_slots.get(&"level_path")))
	var arena: String = str(capture.get("arena", ""))
	return "Saves your last checkpoint: %s, %s." % [save_slots.call(&"level_name", level),
			save_slots.call(&"arena_name", arena)]


func _focus_first() -> void:
	for row: Dictionary in _rows:
		var button: Button = row["button"]
		if not button.disabled:
			button.grab_focus()
			return
	_back.grab_focus()


func _wire_focus() -> void:
	var order: Array[Button] = []
	for row: Dictionary in _rows:
		order.append(row["button"])
	order.append(_back)
	for i: int in range(order.size()):
		order[i].focus_neighbor_top = order[i - 1].get_path() if i > 0 else order[order.size() - 1].get_path()
		order[i].focus_neighbor_bottom = order[(i + 1) % order.size()].get_path()
	for row: Dictionary in _rows:
		var button: Button = row["button"]
		var delete: Button = row["delete"]
		button.focus_neighbor_right = delete.get_path() if delete.visible else NodePath()
		delete.focus_neighbor_left = button.get_path()
		delete.focus_neighbor_top = button.focus_neighbor_top
		delete.focus_neighbor_bottom = button.focus_neighbor_bottom


## A presses the focused button and B backs out (the confirm box first), on release, as on the pause menu.
func _input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if pad == null or not (pad.button_index == JOY_BUTTON_A or pad.button_index == JOY_BUTTON_B):
		return
	if not _is_open:
		_pad_armed = JOY_BUTTON_INVALID
		return
	var action: StringName = &"ui_accept" if pad.button_index == JOY_BUTTON_A else &"ui_cancel"
	if InputMap.event_is_action(event, action):
		return
	get_viewport().set_input_as_handled()
	var focused := get_viewport().gui_get_focus_owner() as Button
	if pad.pressed:
		_pad_armed = pad.button_index
		_pad_armed_focus = focused
		return
	if pad.button_index != _pad_armed:
		return
	_pad_armed = JOY_BUTTON_INVALID
	if pad.button_index == JOY_BUTTON_B:
		_back_out()
	elif focused != null and focused == _pad_armed_focus and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_action_pressed(&"ui_cancel", false) or event.is_action_pressed(&"pause", false):
		_back_out()
		get_viewport().set_input_as_handled()


func _back_out() -> void:
	if is_confirm_open():
		close_confirm()
	else:
		close()
