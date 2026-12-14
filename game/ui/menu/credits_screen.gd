class_name CreditsScreen
extends Control
## Scrap-metal credits page (#2029): who made DEADPUMP, the tools, and every third-party asset row of
## CREDITS.md (asset, author, licence), parsed at runtime so the list never drifts from the file.
## Scrolls with wheel, drag, arrow keys / PageUp / PageDown and the controller stick (ui_up/ui_down).
## B / Escape (ui_cancel) or the Back button emits `closed`.

signal closed

const ComicButtonScript := preload("res://ui/menu/comic_button.gd")
const THEME := preload("res://ui/kit/deadpump_theme.tres")

## The repo-root file is the source of truth; the bundled copy (game/CREDITS.md) is what exports carry.
const SOURCE_PATHS: Array[String] = ["res://../CREDITS.md", "res://CREDITS.md"]
const TEAM_LINE := "Made by NEFER and his team artists, with a swarm of AI agents"
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const SCROLL_SPEED_PX := 900.0
const PAGE_PX := 420.0

const COL_INK := Color("141012")
const COL_CREAM := Color("f5e6cc")
## Headings (the maroon UI light) and the small print under an asset.
const COL_HEADING := Color("e98aa8")
const COL_SOFT := Color("cdb6b9")

var _entries: Array[Dictionary] = []
var _tools_line: String = ""

var _root: Control
var _scroll: ScrollContainer
var _list: VBoxContainer
var _back_button: ComicButtonScript


## Pure parser: returns {"entries": [{asset, used_in, author, licence, source}], "tools": String}.
static func parse_credits(text: String) -> Dictionary:
	var entries: Array[Dictionary] = []
	var tools := ""
	var in_tools := false
	var in_table := false
	for raw: String in text.replace("\r\n", "\n").split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("#"):
			in_tools = line.to_lower().begins_with("## tools")
			in_table = false
			continue
		if in_tools:
			if not line.is_empty() and tools.is_empty():
				tools = line
			continue
		if not line.begins_with("|"):
			in_table = false
			continue
		var cells: PackedStringArray = line.trim_prefix("|").trim_suffix("|").split("|")
		var clean: Array[String] = []
		for c: String in cells:
			clean.append(c.strip_edges().replace("`", ""))
		if clean.size() < 4:
			continue
		if not in_table:
			in_table = true  # header row
			continue
		if clean[0].replace("-", "").replace(":", "").is_empty():
			continue  # |---|---| separator
		entries.append({
			"asset": clean[0],
			"used_in": clean[1],
			"author": clean[2],
			"licence": clean[3],
			"source": clean[4] if clean.size() > 4 else "",
		})
	return {"entries": entries, "tools": tools}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_load_credits()
	_back_button.set_meta(UiSfx.META, &"")
	UiSfx.hook(self)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	visibility_changed.connect(_sync_music)
	tree_exiting.connect(MenuMusic.stop_track.bind(MenuMusic.CREDITS))


## The credits theme follows the page, however it is shown or hidden.
func _sync_music() -> void:
	if is_visible_in_tree():
		MenuMusic.credits()
	else:
		MenuMusic.stop_track(MenuMusic.CREDITS)


func open() -> void:
	visible = true
	_sync_music()
	_scroll.scroll_vertical = 0
	_back_button.grab_focus()


func close() -> void:
	visible = false
	UiSfx.play(&"back")
	closed.emit()


func get_entry_count() -> int:
	return _entries.size()


func get_entry_nodes() -> Array[Node]:
	var out: Array[Node] = []
	for child: Node in _list.get_children():
		if child.name.begins_with("Entry_"):
			out.append(child)
	return out


func get_scroll() -> ScrollContainer:
	return _scroll


func get_back_button() -> Button:
	return _back_button


func get_tools_text() -> String:
	return _tools_line


func scroll_by(pixels: float) -> void:
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	_scroll.scroll_vertical = int(clampf(float(_scroll.scroll_vertical) + pixels, 0.0, maxf(0.0, bar.max_value - bar.page)))


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_page_down"):
		scroll_by(PAGE_PX)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_page_up"):
		scroll_by(-PAGE_PX)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_up"):
		# Held motion is handled in _process; just keep focus from wandering off Back.
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	var axis: float = Input.get_axis(&"ui_up", &"ui_down")
	if absf(axis) > 0.01:
		scroll_by(axis * SCROLL_SPEED_PX * delta)


func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	position = Vector2.ZERO
	size = view
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor


func _load_credits() -> void:
	var text := ""
	for path: String in SOURCE_PATHS:
		if FileAccess.file_exists(path):
			text = FileAccess.get_file_as_string(path)
			break
	var parsed: Dictionary = parse_credits(text)
	_entries.assign(parsed["entries"])
	_tools_line = String(parsed["tools"])
	if _tools_line.is_empty():
		_tools_line = "Made with Godot Engine, Blender and AI agents."

	_add_label(_list, "HeadlineLabel", TEAM_LINE, 30, COL_CREAM, true)
	_add_label(_list, "ToolsHeading", "TOOLS", 22, COL_HEADING, false)
	_add_label(_list, "ToolsLabel", _tools_line, 20, COL_CREAM, true)
	_add_label(_list, "AssetsHeading", "THIRD-PARTY & TEAM ASSETS  (%d)" % _entries.size(), 22, COL_HEADING, false)
	for i: int in range(_entries.size()):
		var e: Dictionary = _entries[i]
		var card := PanelContainer.new()
		card.name = "Entry_%d" % i
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var box := StyleBoxFlat.new()
		box.bg_color = Color("2e131deb")
		box.border_color = Color(COL_CREAM, 0.3)
		box.set_border_width_all(1)
		box.set_content_margin_all(10)
		card.add_theme_stylebox_override("panel", box)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		card.add_child(v)
		_add_label(v, "AssetLabel", String(e["asset"]), 19, COL_CREAM, true)
		_add_label(v, "AuthorLabel", "Author: %s" % e["author"], 16, COL_SOFT, true)
		_add_label(v, "LicenceLabel", "Licence: %s" % e["licence"], 16, COL_SOFT, true)
		_list.add_child(card)


func _add_label(parent: Node, node_name: String, text: String, font_size: int, color: Color, wrap: bool) -> Label:
	var l := Label.new()
	l.name = node_name
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", COL_INK)
	l.add_theme_constant_override("outline_size", 5)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = THEME
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color("14101ce0")
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.position = Vector2(250, 36)
	panel.size = Vector2(780, 648)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("21101af7")
	style.border_color = Color(COL_CREAM, 0.8)
	style.set_border_width_all(2)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	var title := PlateLabel.new()
	title.name = "TitleLabel"
	title.text = "CREDITS"
	title.seed = 11
	title.add_theme_font_size_override("font_size", 34)
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(title)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.focus_mode = Control.FOCUS_NONE
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	_scroll.add_child(_list)

	_back_button = ComicButtonScript.new()
	_back_button.name = "BackButton"
	_back_button.text = "BACK"
	_back_button.name = "BackButton"
	_back_button.halo = true
	_back_button.font_size_px = 21
	_back_button.custom_minimum_size = Vector2(180, 48)
	_back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_back_button.pressed.connect(close)
	body.add_child(_back_button)
	_back_button.focus_neighbor_top = NodePath(".")
	_back_button.focus_neighbor_bottom = NodePath(".")
	_back_button.focus_neighbor_left = NodePath(".")
	_back_button.focus_neighbor_right = NodePath(".")
