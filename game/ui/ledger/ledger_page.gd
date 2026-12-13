class_name LedgerPage
extends Control
## D-006 proposal C section 6: one level's Ledger. Found items by name in ink, missing ones as
## bone-white silhouettes with a one-line hint. `open(level_id, title)` / `close()`; `closed` fires.
## Reads `Ledger.get_level` (set `ledger` / `skills` to use others, as tests do). Text comes from
## `remnant_catalog.gd` and `ledger_hints.gd`; labels below are UI wording only.
## #2033: the Deadpump look. Kit fonts and plates: an enamel title plate, Saira headings and text,
## found names on steel, missing ones on shut (corrugated) metal, a rust BACK plate, a thin cream
## outline round the page and each Remnant view, kit bolts for nails. BACK is the one glow.

signal closed()

const Catalog := preload("res://pickups/remnant/remnant_catalog.gd")
const Hints := preload("res://ui/ledger/ledger_hints.gd")
const LevelRowScript := preload("res://ui/menu/level_row_button.gd")

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const PANEL_SIZE := Vector2(1120.0, 640.0)
const INK := Color("141012")
const PAPER := Color("f4ecdf")
const BONE := Color("d9d2c3")
const BONE_DIM := Color("8f8a80")
const TAN := Color("d2bb8d")
const ModelView := preload("res://ui/ledger/remnant_model_view.gd")
const KitTheme := preload("res://ui/kit/deadpump_theme.tres")
const CREAM := Color(0.96, 0.90, 0.80)
const PAGE_BG := Color(0.098, 0.059, 0.071, 0.97)
const SHUT_TEXT := Color(0.94, 0.78, 0.83)
const HINT_TEXT := Color(0.80, 0.72, 0.74)
## #1075 board backing per level: [backing, rim] from kb/art-bible.md -> Palette by zone (shadow, base).
## Level 3 (The Street): ochre with a warm shadow rim (approved in #1057).
const BOARD_COLORS := {
	&"level_1": [Color("505358"), Color("c1ac91")],
	&"level_2": [Color("312b2d"), Color("d2bb8d")],
	&"level_3": [Color("d9a35b"), Color("3b2f2c")],
	&"level_4": [Color("363a23"), Color("afb46e")],
	&"level_5": [Color("2f393b"), Color("cda67d")],
}
## The tool each level's Tool Secret needs: the `tool` values in the level Ledger scenes (the Secret's
## id is `l<N>_tool`, not the tool). Level 5's is `any` and Level 4 has none, so they show no icon.
const MISSING_SECRET_TOOLS: Dictionary[StringName, StringName] = {
	&"level_1": &"grapple",
	&"level_2": &"grapple",
	&"level_3": &"any",
}
const SLOT_WIDTH := 170.0
const SALVAGE_ROW_WIDTH := 1070.0
const LABEL_TITLE := "Ledger"
const LABEL_CLOSE := "BACK"
const LABEL_POINT_EARNED := "Point earned"
const LABEL_MARKS := "Marks"
const SECTION_SALVAGE := "Salvage"
const SECTION_REMNANTS := "Remnants"
const SECTION_SECRETS := "Secrets"
const SECTION_CONTRABAND := "Contraband"

var ledger: Node
var skills: Node
var level_id: StringName = &""

var _panel: PanelContainer
var _body: VBoxContainer
var _close_button: Button
var _header: HBoxContainer
var _title := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = KitTheme
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var box := StyleBoxFlat.new()
	box.bg_color = PAGE_BG
	box.border_color = CREAM
	box.set_border_width_all(2)
	box.set_corner_radius_all(3)
	box.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", box)
	add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 6)
	_panel.add_child(_body)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func open(new_level_id: StringName, title: String = "") -> void:
	level_id = new_level_id
	_title = title
	refresh()
	visible = true
	UiSfx.play(&"ledger_page")
	_fit_to_viewport()
	_close_button.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	UiSfx.play(&"back")
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		close()
		get_viewport().set_input_as_handled()


## Rebuilds every section from the current Ledger data.
func refresh() -> void:
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var source: Node = ledger if ledger != null else Ledger
	var data: Dictionary = source.get_level(level_id)
	var items: Dictionary = data.get("items", {})
	_build_header(data)
	_body.add_child(_section(SECTION_SALVAGE, _salvage_slots(items.get("salvage", []), int(data.get("salvage_total", 12)))))
	# A level that holds no Remnants or no Secrets has no section for them (#1517).
	var remnants: Array[Dictionary] = _remnant_slots(items.get("remnants", []), data.get("remnant_ids"))
	if not remnants.is_empty():
		_body.add_child(_section(SECTION_REMNANTS, remnants))
	var lower := HBoxContainer.new()
	lower.add_theme_constant_override("separation", 48)
	var secrets: Array[Dictionary] = _secret_slots(items.get("secrets", {}),
		int(data.get("secrets_total", 2)), int(data.get("tool_secrets_total", 1)))
	if not secrets.is_empty():
		lower.add_child(_section(SECTION_SECRETS, secrets))
	lower.add_child(_section(SECTION_CONTRABAND, _contraband_slots(items.get("contraband", []))))
	_body.add_child(lower)
	var back := MetalPlate.new()
	back.kind = "rust"
	back.seed = 11
	back.slant_deg = 1.5
	back.add_theme_font_size_override(&"font_size", 20)
	back.custom_minimum_size = Vector2(130.0, 0.0)
	var back_box: StyleBoxEmpty = PlateArt.text_box(back.slant_deg)
	back_box.content_margin_top = 6.0
	back_box.content_margin_bottom = 6.0
	for style: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		back.add_theme_stylebox_override(style, back_box)
	_close_button = back
	_close_button.name = "CloseButton"
	_close_button.text = LABEL_CLOSE
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_button.pressed.connect(close)
	# BACK sits at the right of the title row, so the page keeps its height (#2033).
	_header.add_child(_close_button)
	_close_button.set_meta(UiSfx.META, &"")
	UiSfx.hook(_close_button)
	# The page sits over the main menu, whose buttons stay visible behind it: no pad direction may
	# move focus off Back onto one of them (#1559, same as the Credits screen's Back).
	for property: StringName in [&"focus_neighbor_left", &"focus_neighbor_right", &"focus_neighbor_top",
			&"focus_neighbor_bottom", &"focus_next", &"focus_previous"]:
		_close_button.set(property, NodePath("."))


## Each slot: { "found": bool, "name": String, "hint": String, "tool": StringName (Secrets only) }.
func _salvage_slots(found: Array, total: int) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for i: int in range(total):
		if i < found.size():
			slots.append({"found": true, "name": Hints.SALVAGE_FOUND_NAME, "hint": ""})
		else:
			slots.append({"found": false, "name": Hints.MISSING_NAME, "hint": Hints.SALVAGE_HINT})
	return slots


## `placed` = the ids the level holds; null (a ledger that doesn't say) shows the whole catalog for the level.
func _remnant_slots(found: Array, placed: Variant) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for id: StringName in Catalog.CATALOG:
		var entry: Dictionary = Catalog.CATALOG[id]
		if entry.get("level_id") != level_id or (placed is Array and not (placed as Array).has(id)):
			continue
		var have: bool = found.has(String(id))
		slots.append({
			"found": have,
			"name": String(entry["name"]) if have else Hints.MISSING_NAME,
			"hint": "" if have else String(entry["hint"]),
			"mesh_id": String(entry.get("mesh_id", "")),
			"model": true,
		})
	return slots


## The tool each Tool Secret needs, by its `secret_id` in the levels' `*_ledger*.tscn` (#1727).
## `any` opens with either tool.
const TOOL_SECRET_TOOLS: Dictionary = {
	&"l1_tool": &"grapple",
	&"l2_tool": &"grapple",
	&"l3_tool": &"satchel",
	&"l4_tool": &"any",
	&"l5_tool": &"any",
}


## The open Secrets first, then the Tool Secrets. A found Tool Secret's tool comes from
## `TOOL_SECRET_TOOLS`; an unknown id has no tool, so no icon.
func _secret_slots(found: Dictionary, total: int, tools: int) -> Array[Dictionary]:
	var open_found := 0
	var tool_ids: Array[StringName] = []
	for key: Variant in found.keys():
		if bool(found[key]):
			tool_ids.append(TOOL_SECRET_TOOLS.get(StringName(str(key)), &""))
		else:
			open_found += 1
	var slots: Array[Dictionary] = []
	for i: int in range(total - tools):
		var have: bool = i < open_found
		slots.append({"found": have, "name": Hints.SECRET_OPEN_NAME if have else Hints.MISSING_NAME,
			"hint": "" if have else Hints.secret_hint(level_id, false)})
	for i: int in range(tools):
		var have: bool = i < tool_ids.size()
		slots.append({"found": have, "name": Hints.SECRET_TOOL_NAME if have else Hints.MISSING_NAME,
			"hint": "" if have else Hints.secret_hint(level_id, true),
			"tool": tool_ids[i] if have else MISSING_SECRET_TOOLS.get(level_id, &"")})
	return slots


func _contraband_slots(found: Array) -> Array[Dictionary]:
	var have: bool = not found.is_empty()
	return [{"found": have, "name": Hints.CONTRABAND_NAME if have else Hints.MISSING_NAME,
		"hint": "" if have else Hints.contraband_hint(level_id)}]


## The tool icon only shows once `Skills.is_tool_available` says the tool is owned
## (`any`: the grapple or the satchel).
func tool_icon_visible(slot_tool: StringName) -> bool:
	if slot_tool == &"":
		return false
	var s: Node = skills if skills != null else Skills
	if s == null:
		return false
	if slot_tool == &"any":
		return bool(s.call(&"is_tool_available", &"grapple")) or bool(s.call(&"is_tool_available", &"satchel"))
	return bool(s.call(&"is_tool_available", slot_tool))


func _build_header(data: Dictionary) -> void:
	var top := HBoxContainer.new()
	top.name = "Header"
	top.add_theme_constant_override("separation", 18)
	_header = top
	_body.add_child(top)
	var heading: String = "%s · %s" % [LABEL_TITLE, _title] if _title != "" else LABEL_TITLE
	var title := PlateLabel.new()
	title.kind = "enamel"
	title.seed = 5
	title.slant_deg = -1.5
	title.text = heading.to_upper()
	title.add_theme_font_size_override(&"font_size", 24)
	var title_box: StyleBoxEmpty = PlateArt.text_box(title.slant_deg)
	title_box.content_margin_top = 6.0
	title_box.content_margin_bottom = 6.0
	title.add_theme_stylebox_override(&"normal", title_box)
	title.name = "TitleLabel"
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	top.add_child(title)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var marks: Dictionary = data.get("marks", {})
	var ticks := _label("%s: %s %s · %s %s · Secret %s" % [LABEL_MARKS,
		SECTION_SALVAGE, _tick(marks.get("salvage", false)),
		SECTION_REMNANTS, _tick(marks.get("remnants", false)),
		_tick(marks.get("secret", false))], 16, CREAM)
	ticks.name = "MarksLabel"
	ticks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(ticks)
	var card := _label(LevelRowScript.format_card(data), 16, BONE)
	card.name = "CardLabel"
	_body.add_child(card)
	if data.get("mark_done", false) and _point_paid():
		var earned := _label(LABEL_POINT_EARNED, 16, CREAM)
		earned.name = "PointEarnedLabel"
		_body.add_child(earned)


func _tick(done: bool) -> String:
	return "✓" if done else "○"


## The first Mark pays one point under `fun:<level>` (Skills `_paid`). Without Skills, a done Mark counts.
func _point_paid() -> bool:
	var s: Node = skills if skills != null else Skills
	if s == null:
		return true
	var paid: Variant = s.get(&"_paid")
	if paid is Dictionary:
		return (paid as Dictionary).has(StringName("fun:" + String(level_id)))
	return true


func _section(heading: String, slots: Array[Dictionary]) -> Container:
	var v := VBoxContainer.new()
	v.name = "Section" + heading
	# Past 12 Salvage the slots are narrow: their identical hint is said once, beside the heading (#1517).
	var compact: bool = heading == SECTION_SALVAGE and slots.size() > 12
	if compact:
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 16)
		head.add_child(_heading(heading))
		var shared := _label(Hints.SALVAGE_HINT, 12, HINT_TEXT, true)
		shared.name = "SharedHintLabel"
		head.add_child(shared)
		v.add_child(head)
		for slot: Dictionary in slots:
			slot["hint"] = ""
	else:
		v.add_child(_heading(heading))
	var grid := GridContainer.new()
	grid.name = "Slots"
	match heading:
		SECTION_SALVAGE:
			grid.columns = maxi(6, ceili(slots.size() / 2.0))
		SECTION_REMNANTS:
			grid.columns = 5
		SECTION_SECRETS:
			grid.columns = 3
		_:
			grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	if heading == SECTION_REMNANTS:
		v.add_child(_board(grid))
	else:
		v.add_child(grid)
	# Two rows at most: past 12 slots they narrow instead of adding rows (#1517).
	var width: float = SLOT_WIDTH
	if compact:
		width = floorf((SALVAGE_ROW_WIDTH - 10.0 * (grid.columns - 1)) / grid.columns)
	for slot: Dictionary in slots:
		grid.add_child(_slot_node(slot, width))
	return v


## The Remnants board: the level's palette behind the five slots (#1075).
func _board(grid: Control) -> Control:
	var colors: Array = BOARD_COLORS.get(level_id, BOARD_COLORS[&"level_3"])
	var board := PanelContainer.new()
	board.name = "RemnantBoard"
	var style := StyleBoxFlat.new()
	style.bg_color = colors[0]
	style.border_color = colors[1]
	style.set_border_width_all(2)
	style.set_content_margin_all(8)
	board.add_theme_stylebox_override("panel", style)
	board.set_meta(&"backing", colors[0])
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board.add_child(grid)
	return board


func _slot_node(slot: Dictionary, width: float = SLOT_WIDTH) -> Control:
	var found: bool = slot["found"]
	var node := VBoxContainer.new()
	node.name = "Found" if found else "Missing"
	node.set_meta(&"found", found)
	node.custom_minimum_size = Vector2(width, 0.0)
	var name_label := _label(str(slot["name"]), 15, INK if found else SHUT_TEXT, true)
	name_label.name = "NameLabel"
	node.add_child(name_label)
	_on_plate(name_label, &"steel" if found else &"shut")
	if not found and str(slot["hint"]) != "":
		var plate := StyleBoxFlat.new()
		plate.bg_color = PAGE_BG
		plate.border_color = Color(CREAM, 0.55)
		plate.set_border_width_all(1)
		plate.set_content_margin_all(4)
		node.add_child(_hint_label(str(slot["hint"]), width, plate))
	if tool_icon_visible(slot.get("tool", &"")):
		var icon := _label("⚙", 15, CREAM)
		icon.name = "ToolIcon"
		node.add_child(icon)
	if slot.get("model", false):
		if found:
			var art: Control = _nailed_model(str(slot.get("mesh_id", "")))
			node.add_child(art)
			node.move_child(art, 0)
		else:
			# The hint fills the space the model will take, above the name plate like a found one.
			var shape: Label = node.get_node("HintLabel") as Label
			shape.custom_minimum_size = Vector2(ModelView.VIEW_SIZE)
			shape.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			shape.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			node.move_child(shape, 0)
	return node


func _hint_label(text: String, width: float, plate: StyleBox) -> Label:
	var hint := _label(text, 12, HINT_TEXT, true)
	hint.name = "HintLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(width - 10.0, 0.0)
	# The same dark plate as the name, so the hint reads on every board colour.
	hint.add_theme_stylebox_override("normal", plate)
	return hint


## The model in its small viewport with a nail at the top. Not a focus stop.
func _nailed_model(mesh_id: String) -> Control:
	var holder := Control.new()
	holder.name = "NailedModel"
	holder.custom_minimum_size = Vector2(ModelView.VIEW_SIZE)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(ModelView.make(mesh_id))
	# The same thin cream outline as the page, then one kit bolt for the nail.
	var frame := Panel.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style := StyleBoxFlat.new()
	frame_style.draw_center = false
	frame_style.border_color = Color(CREAM, 0.7)
	frame_style.set_border_width_all(1)
	frame.add_theme_stylebox_override("panel", frame_style)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(frame)
	var nail := TextureRect.new()
	nail.name = "Nail"
	nail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nail.texture = PlateArt.BOLT
	nail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	nail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	nail.size = Vector2(14.0, 14.0)
	nail.position = Vector2(ModelView.VIEW_SIZE.x * 0.5 - 7.0, 2.0)
	holder.add_child(nail)
	return holder


## Saira body text from the kit theme. `plain` is kept for callers; nothing is outlined on the dark page.
func _label(text: String, font_size: int, color: Color, _plain: bool = false) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"Body"
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


## A section heading in the kit's Saira heading style.
func _heading(text: String) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"Heading"
	l.text = text.to_upper()
	l.add_theme_font_size_override("font_size", 17)
	return l


## Puts a kit plate of `kind` behind a small label (the plate's own margins are for big plates).
func _on_plate(label: Label, kind: StringName) -> void:
	var art := PlateArt.new()
	art.kind = kind
	art.plate_seed = label.text.hash() & 0xff
	label.add_child(art, false, Node.INTERNAL_MODE_FRONT)
	var box := StyleBoxEmpty.new()
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 3.0
	box.content_margin_bottom = 3.0
	label.add_theme_stylebox_override("normal", box)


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
	_panel.size = PANEL_SIZE
	_panel.position = (view - PANEL_SIZE * factor) * 0.5
