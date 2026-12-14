class_name CodexScreen
extends CanvasLayer
## #1953: the CODEX page. #2033: in the Deadpump look. The enemy list as metal plates on the left
## (met = steel, unmet = shut "NOT MET YET"), the chosen one's live model in the middle (drag or
## right stick turns it, wheel or triggers zoom) with callout lines from the notes on the right to
## its real weak point (amber) and parry tell (cyan), its name on an enamel plate below. Unmet
## enemies are black shapes named "???". The focused row is the screen's one glow.
## Child of the pause menu and the title screen: `open()`, `close()`, `closed`.

signal closed()

const GearPageScript := preload("res://ui/codex/gear_page.gd")

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const UNKNOWN := "???"
const NOT_MET := "NOT MET YET"
const NOT_MET_LINE := "Not met yet."
const AMBER := Color("ffb21f")
const CYAN := Color("36f0ff")
const INK := Color("141012")
const CREAM := Color(0.96, 0.90, 0.80)
const RING_RADIUS := 15.0
const LINE_WIDTH := 3.0
const ROW_HEIGHT := 58.0
const NAME_FONT := 40
const NAME_FONT_MIN := 22

## The `EnemyCodex` read; empty = the autoload. Tests and proofs may set their own.
var codex: Node
## The entries listed, in order. Tests may set their own before the screen enters the tree.
var entries: Array[Dictionary] = CodexEntries.ENTRIES

var _rows: Array[MetalPlate] = []
var _pad_armed: JoyButton = JOY_BUTTON_INVALID

@onready var _root: Control = %Root
@onready var _list: VBoxContainer = %List
@onready var _view_slot: Control = %ViewSlot
@onready var _callouts: Control = %Callouts
@onready var _name: PlateLabel = %NameLabel
@onready var _line: Label = %LineLabel
@onready var _voice: Label = %VoiceLabel
@onready var _health_row: Control = %HealthRow
@onready var _health: DotNumber = %HealthNumber
@onready var _parry_note: PlateLabel = %ParryNote
@onready var _parry_heading: Label = %ParryHeading
@onready var _parry_line: Label = %ParryLine
@onready var _weak_note: PlateLabel = %WeakNote
@onready var _weak_heading: Label = %WeakHeading
@onready var _weak_line: Label = %WeakLine
@onready var _info: PanelContainer = %Info
@onready var _back: MetalPlate = %BackButton
var _view: EnemyModelView
var _shown_id: StringName = &""
var _shown_met: bool = false
## The GEAR page (#2299) and the header button that swaps between it and the enemies.
var _gear: GearPageScript
var _gear_button: MetalPlate
var _gear_open: bool = false


func _ready() -> void:
	if codex == null:
		codex = EnemyCodex
	_view = EnemyModelView.new()
	_view.show_rings = false
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_slot.add_child(_view)
	_info.add_theme_stylebox_override(&"panel", _outline_box())
	_callouts.draw.connect(_draw_callouts)
	_back.pressed.connect(close)
	for i: int in entries.size():
		var entry: Dictionary = entries[i]
		var row := MetalPlate.new()
		row.name = String(entry["id"])
		row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override(&"font_size", 22)
		row.seed = 40 + i
		row.slant_deg = [-1.0, 0.8, -0.6, 1.2, -1.2, 0.6][i % 6]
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
	_build_gear()
	_back.focus_neighbor_top = _back.get_path_to(_rows[_rows.size() - 1])
	_back.focus_neighbor_bottom = _back.get_path_to(_rows[0])
	_back.focus_neighbor_left = NodePath(".")
	_back.focus_neighbor_right = NodePath(".")
	_wire_gear(false)
	UiSfx.hook(self)
	get_viewport().size_changed.connect(_fit)
	_fit()
	visible = false


func is_open() -> bool:
	return visible


func open() -> void:
	for i: int in _rows.size():
		var entry: Dictionary = entries[i]
		var met: bool = codex.call(&"has_seen", entry["id"])
		_rows[i].text = str(entry["name"]) if met else NOT_MET
		_rows[i].kind = "steel" if met else "shut"
	show_gear(false)
	visible = true
	_shown_id = &""
	_rows[0].grab_focus()
	select(entries[0]["id"])


func close() -> void:
	if not visible:
		return
	visible = false
	_pad_armed = JOY_BUTTON_INVALID
	_gear.stop()
	_view.clear()
	_shown_id = &""
	_callouts.queue_redraw()
	closed.emit()


func gear_page() -> GearPageScript:
	return _gear


func is_gear_open() -> bool:
	return _gear_open


## Swaps between the enemy list and the GEAR page.
func show_gear(on: bool) -> void:
	_gear_open = on
	_gear_button.text = "ENEMIES" if on else "GEAR"
	_list.visible = not on
	_gear.rows.visible = on
	_gear.visible = on
	for node: Control in [_view_slot, _callouts, %NameLabel.get_parent(), _info.get_parent()]:
		node.visible = not on
	_wire_gear(on)
	if not on:
		_gear.stop()
	if not visible:
		return
	if on:
		_gear.refresh()
	else:
		_shown_id = &""
		_rows[0].grab_focus()
		select(entries[0]["id"])


func _build_gear() -> void:
	_gear = GearPageScript.new()
	_gear.name = "Gear"
	_gear.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gear.visible = false
	_root.add_child(_gear)
	var left: Control = _list.get_parent()
	_gear.rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_gear.rows.visible = false
	left.add_child(_gear.rows)
	left.move_child(_gear.rows, _list.get_index() + 1)
	_gear_button = MetalPlate.new()
	_gear_button.name = "GearButton"
	_gear_button.text = "GEAR"
	_gear_button.kind = "rust"
	_gear_button.seed = 17
	_gear_button.add_theme_font_size_override(&"font_size", 20)
	_gear_button.position = Vector2(196.0, 30.0)
	_gear_button.size = Vector2(134.0, 52.0)
	_gear_button.pressed.connect(func() -> void: show_gear(not _gear_open))
	_root.add_child(_gear_button)


## Up and down run GEAR button, the page's rows, BACK, and round again.
func _wire_gear(gear: bool) -> void:
	var list: Array[Button] = []
	if gear:
		for row: Node in _gear.rows.get_children():
			list.append(row as Button)
	else:
		for row: MetalPlate in _rows:
			list.append(row)
	var ring: Array[Button] = [_gear_button]
	ring.append_array(list)
	ring.append(_back)
	for i: int in ring.size():
		var button: Button = ring[i]
		button.focus_neighbor_top = button.get_path_to(ring[i - 1])
		button.focus_neighbor_bottom = button.get_path_to(ring[(i + 1) % ring.size()])
		button.focus_neighbor_left = NodePath(".")
		button.focus_neighbor_right = NodePath(".")


func select(id: StringName) -> void:
	if id == _shown_id:
		return
	_shown_id = id
	var entry: Dictionary = _find(id)
	var met: bool = codex.call(&"has_seen", id)
	_shown_met = met
	_view.show_entry(entry, not met)
	_name.text = str(entry["name"]) if met else UNKNOWN
	_fit_name()
	_line.text = str(entry["line"]) if met else NOT_MET_LINE
	var voice: String = str(entry.get("voice_line", ""))
	_voice.text = "“%s”" % voice if met and voice != "" else ""
	_voice.visible = _voice.text != ""
	_health.value = CodexEntries.health(entry) if met else 0
	_health_row.visible = met
	var weak: Array = entry.get("weak_note", [])
	_weak_note.visible = met and weak.size() == 2 and not _view.weak_points().is_empty()
	_weak_heading.text = str(weak[0]) if _weak_note.visible else ""
	_weak_line.text = str(weak[1]) if _weak_note.visible else ""
	var parry: Array = entry.get("parry_note", [])
	_parry_note.visible = met and parry.size() == 2 and _view.has_parry()
	_parry_heading.text = str(parry[0]) if _parry_note.visible else ""
	_parry_line.text = str(parry[1]) if _parry_note.visible else ""
	_callouts.queue_redraw()


## The name plate's lettering shrinks until the longest name (THE HEART OF THE WRECK) fits under
## the model.
func _fit_name() -> void:
	var room: float = (_name.get_parent() as Control).size.x
	if room <= 0.0:
		return
	var font: Font = _name.get_theme_font(&"font")
	var margins: float = PlateArt.text_box(_name.slant_deg).get_minimum_size().x
	var px: int = NAME_FONT
	while px > NAME_FONT_MIN and font.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x \
			+ margins > room:
		px -= 2
	_name.add_theme_font_size_override(&"font_size", px)


func model_view() -> EnemyModelView:
	return _view


## Where each shown callout line ends on the enemy, in `Callouts` coordinates: `weak` and `parry`,
## each present only while that note shows and the point faces the camera.
func callout_ends() -> Dictionary:
	var ends: Dictionary = {}
	if not visible or _gear_open or not _shown_met:
		return ends
	if _weak_note.visible:
		var points: PackedVector3Array = _view.weak_points()
		if not points.is_empty() and _view.faces_camera(points[0]):
			ends["weak"] = _to_callouts(points[0])
	if _parry_note.visible and _view.has_parry() and _view.faces_camera(_view.parry_point()):
		ends["parry"] = _to_callouts(_view.parry_point())
	return ends


## Where each callout line starts: the left edge of its note, in `Callouts` coordinates.
func callout_starts() -> Dictionary:
	var starts: Dictionary = {}
	for pair: Array in [["weak", _weak_note], ["parry", _parry_note]]:
		var note: Control = pair[1]
		if note.visible:
			var rect: Rect2 = note.get_global_rect()
			starts[pair[0]] = _callouts.get_global_transform().affine_inverse() \
					* Vector2(rect.position.x, rect.get_center().y)
	return starts


## From the ring's rim to the note. `around`: straight up first and then across, over the enemy's head instead of
## through its body.
static func callout_line(at: Vector2, from: Vector2, around: bool) -> PackedVector2Array:
	if around and at.y - from.y > RING_RADIUS * 2.0:
		return PackedVector2Array([at + Vector2.UP * RING_RADIUS, Vector2(at.x, from.y), from])
	var toward: Vector2 = (from - at).normalized() if from != at else Vector2.RIGHT
	return PackedVector2Array([at + toward * RING_RADIUS, from])


func _view_centre_x() -> float:
	return (_callouts.get_global_transform().affine_inverse() * _view.get_global_rect().get_center()).x


func _process(_delta: float) -> void:
	if visible:
		_callouts.queue_redraw()


func _draw_callouts() -> void:
	var ends: Dictionary = callout_ends()
	var starts: Dictionary = callout_starts()
	for key: String in ["weak", "parry"]:
		if not ends.has(key) or not starts.has(key):
			continue
		var color: Color = AMBER if key == "weak" else CYAN
		var at: Vector2 = ends[key]
		var from: Vector2 = starts[key]
		var line: PackedVector2Array = callout_line(at, from, key == "parry" and at.x < _view_centre_x())
		_callouts.draw_polyline(line, INK, LINE_WIDTH + 4.0, true)
		_callouts.draw_polyline(line, color, LINE_WIDTH, true)
		_callouts.draw_circle(from, 5.0, color)
		_callouts.draw_arc(at, RING_RADIUS, 0.0, TAU, 40, INK, LINE_WIDTH + 4.0, true)
		_callouts.draw_arc(at, RING_RADIUS, 0.0, TAU, 40, color, LINE_WIDTH, true)
	# The other weakpoints get a ring too, without a line (the Pouncer's second bottle, the valves).
	if ends.has("weak"):
		var points: PackedVector3Array = _view.weak_points()
		for i: int in range(1, points.size()):
			if _view.faces_camera(points[i]):
				var at: Vector2 = _to_callouts(points[i])
				_callouts.draw_arc(at, RING_RADIUS * 0.8, 0.0, TAU, 32, INK, LINE_WIDTH + 3.0, true)
				_callouts.draw_arc(at, RING_RADIUS * 0.8, 0.0, TAU, 32, AMBER, LINE_WIDTH - 0.5, true)


func _to_callouts(world: Vector3) -> Vector2:
	var global: Vector2 = _view.get_global_transform() * _view.project(world)
	return _callouts.get_global_transform().affine_inverse() * global


func _find(id: StringName) -> Dictionary:
	for entry: Dictionary in entries:
		if entry["id"] == id:
			return entry
	return {}


## The notes' backing: dark, with the thin cream outline everything but the one glow gets.
func _outline_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.098, 0.059, 0.071, 0.96)
	box.border_color = CREAM
	box.set_border_width_all(2)
	box.set_corner_radius_all(3)
	box.content_margin_left = 20.0
	box.content_margin_right = 20.0
	box.content_margin_top = 16.0
	box.content_margin_bottom = 14.0
	return box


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
	_fit_name.call_deferred()
