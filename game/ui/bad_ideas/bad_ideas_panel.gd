class_name BadIdeasPanel
extends Control
## D-006 proposal C section 4: the Bad Ideas card, opened from a finished level's row in the level
## select. One card per id in `BadIdeas.IDS` (in that order); a locked one is a silhouette. Cards toggle
## through `BadIdeas.set_active`. `open(level_id, title)` / `close()`; `closed` fires on close.
## Names and card lines are placeholder UI text (NEFER approves one-liners): edit the table below.
## Set `bad_ideas` to use another BadIdeas node (tests do); default is the autoload.

signal closed()

enum Kind { LOOKS, MERCY, SPITE }

## id -> { "name", "line", "kind" }. Ids the table does not know still show (as their id).
const CARDS := {
	&"ink_only": {"name": "Ink Only", "line": "Colour was a luxury", "kind": Kind.LOOKS},
	&"red_ink": {"name": "Red Ink Everywhere", "line": "Medical research", "kind": Kind.LOOKS},
	&"pinata_dead": {"name": "Pinata Dead", "line": "Waste nothing", "kind": Kind.LOOKS},
	&"hot_volley": {"name": "Hot Volley", "line": "Efficient", "kind": Kind.MERCY},
	&"spare_parts": {"name": "Spare Parts", "line": "Someone else's problem", "kind": Kind.MERCY},
	&"dead_weight": {"name": "Dead Weight", "line": "Nothing is free", "kind": Kind.SPITE},
	&"paper_skin": {"name": "Paper Skin", "line": "Brave", "kind": Kind.SPITE},
}
const KIND_NAMES := {Kind.LOOKS: "Looks", Kind.MERCY: "Mercy", Kind.SPITE: "Spite"}
const KIND_RULES := {
	Kind.LOOKS: "Changes nothing that counts",
	Kind.MERCY: "Borrowed Time: no skill points, Marks or badges this run",
	Kind.SPITE: "Counts normally and earns a badge",
}
const LABEL_TITLE := "Bad Ideas"
const LABEL_CLOSE := "Back"
const LABEL_LOCKED := "Contraband needed: %d"
const LABEL_LOCKED_NAME := "???"
const LABEL_ON := "ON"
const LABEL_OFF := "OFF"

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const PANEL_SIZE := Vector2(760.0, 0.0)
const INK := Color("141012")
const PAPER := Color("f4ecdf")
const BONE := Color("d9d2c3")
const BONE_DIM := Color("8f8a80")
const TAN := Color("d2bb8d")

var bad_ideas: Node
var level_id: StringName = &""

var _panel: PanelContainer
var _body: VBoxContainer
var _close_button: Button
var _cards: Dictionary = {}
var _title := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("1b1517")
	box.border_color = TAN
	box.set_border_width_all(4)
	box.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", box)
	add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_panel.add_child(_body)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func open(new_level_id: StringName, title: String = "") -> void:
	level_id = new_level_id
	_title = title
	refresh()
	visible = true
	_fit_to_viewport()
	_focus_first()


func close() -> void:
	if not visible:
		return
	visible = false
	UiSfx.play(&"back")
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		close()


func _source() -> Node:
	return bad_ideas if bad_ideas != null else BadIdeas


## The card button for an id, or null.
func card(id: StringName) -> Button:
	return _cards.get(id) as Button


## Ids listed, in order.
func listed_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: Variant in _cards.keys():
		ids.append(id)
	return ids


## Flips a card. Returns false (and changes nothing) for a locked or unknown idea.
func toggle(id: StringName) -> bool:
	var src: Node = _source()
	if not _cards.has(id) or not bool(src.call(&"unlocked", id)):
		return false
	var want: bool = not bool(src.call(&"is_active", id))
	if not bool(src.call(&"set_active", id, want)):
		return false
	_style_card(_cards[id], id)
	return true


## Rebuilds the cards from the current BadIdeas state.
func refresh() -> void:
	if _body == null:
		return
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_cards.clear()
	var heading: String = "%s · %s" % [LABEL_TITLE, _title] if _title != "" else LABEL_TITLE
	var title := _label(heading, 28, PAPER)
	title.name = "TitleLabel"
	_body.add_child(title)
	var kinds: Array[int] = []
	for id: StringName in _source().get(&"IDS"):
		var entry: Dictionary = _entry(id)
		if not kinds.has(int(entry["kind"])):
			kinds.append(int(entry["kind"]))
		var button := _make_card(id)
		_cards[id] = button
		_body.add_child(button)
	kinds.sort()
	for kind: int in kinds:
		var rule := _label("%s: %s" % [KIND_NAMES[kind], KIND_RULES[kind]], 15, BONE, true)
		rule.name = "Rule" + String(KIND_NAMES[kind])
		_body.add_child(rule)
	_close_button = Button.new()
	_close_button.name = "CloseButton"
	_close_button.text = LABEL_CLOSE
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_close_button.pressed.connect(close)
	_body.add_child(_close_button)
	_close_button.set_meta(UiSfx.META, &"")
	UiSfx.hook(self)
	_wire_focus()


func _entry(id: StringName) -> Dictionary:
	return CARDS.get(id, {"name": String(id), "line": "", "kind": Kind.LOOKS})


func _make_card(id: StringName) -> Button:
	var b := Button.new()
	b.name = "Card_" + String(id)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0.0, 52.0)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("focus", _focus_box())
	b.pressed.connect(toggle.bind(id))
	_style_card(b, id)
	return b


func _style_card(b: Button, id: StringName) -> void:
	var entry: Dictionary = _entry(id)
	var src: Node = _source()
	var open_card: bool = bool(src.call(&"unlocked", id))
	var on: bool = open_card and bool(src.call(&"is_active", id))
	b.set_meta(&"locked", not open_card)
	b.set_meta(&"on", on)
	var fill := Color("2a2326")
	var border := BONE_DIM
	var ink := BONE_DIM
	var kind_name: String = KIND_NAMES[entry["kind"]]
	if open_card:
		fill = TAN if on else Color("2f2629")
		border = PAPER if on else BONE
		ink = INK if on else PAPER
		b.text = "%s   [%s]   %s\n%s" % [entry["name"], kind_name, LABEL_ON if on else LABEL_OFF, entry["line"]]
	var hint: String = "" if open_card else LABEL_LOCKED % int(src.call(&"contraband_needed", id))
	if not open_card:
		b.text = "%s   [%s]\n%s" % [LABEL_LOCKED_NAME, kind_name, hint]
	b.tooltip_text = hint
	b.focus_mode = Control.FOCUS_ALL if open_card else Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if open_card else Control.CURSOR_ARROW
	for state: String in ["normal", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, _box(fill, border, 2))
	b.add_theme_stylebox_override("hover", _box(fill.lightened(0.1), TAN, 3))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, ink)


func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(8)
	return s


## A thick frame just outside the card, so pad and keyboard players see which one is selected.
func _focus_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = PAPER
	s.set_border_width_all(4)
	s.set_expand_margin_all(3)
	return s


## Cards are a vertical ring with Back; locked cards are skipped by focus.
func _wire_focus() -> void:
	var ring: Array[Control] = []
	for id: StringName in _cards:
		if (_cards[id] as Button).focus_mode != Control.FOCUS_NONE:
			ring.append(_cards[id])
	ring.append(_close_button)
	for i: int in range(ring.size()):
		var prev_ctrl: Control = ring[(i - 1 + ring.size()) % ring.size()]
		var next_ctrl: Control = ring[(i + 1) % ring.size()]
		ring[i].focus_neighbor_top = ring[i].get_path_to(prev_ctrl)
		ring[i].focus_neighbor_bottom = ring[i].get_path_to(next_ctrl)
		ring[i].focus_neighbor_left = ring[i].get_path_to(ring[i])
		ring[i].focus_neighbor_right = ring[i].get_path_to(ring[i])


func _focus_first() -> void:
	for id: StringName in _cards:
		if (_cards[id] as Button).focus_mode != Control.FOCUS_NONE:
			(_cards[id] as Button).grab_focus()
			return
	_close_button.grab_focus()


func _label(text: String, font_size: int, color: Color, plain: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if not plain:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", 4)
	return l


func _fit_to_viewport() -> void:
	if _panel == null:
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	position = Vector2.ZERO
	size = view
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	_panel.scale = Vector2(factor, factor)
	# Height shrinks to the cards (3 now, up to 7 later); only the width is fixed.
	_panel.size = Vector2(PANEL_SIZE.x, 0.0)
	_panel.position = (view - _panel.size * factor) * 0.5
