class_name CreditsScreen
extends Control
## Scrap-metal credits page (#2029, #2220): who made DEADPUMP and the tools, as grouped game credits.
## CREDITS.md is our record; the screen reads its rows at runtime and shows each as a plain
## "what - who" line from LINES. A row LINES does not know still shows, stripped of its notes.
## Scrolls with wheel, drag, arrow keys / PageUp / PageDown and the controller stick (ui_up/ui_down).
## B / Escape (ui_cancel) or the Back button emits `closed`.

signal closed

const ComicButtonScript := preload("res://ui/menu/comic_button.gd")
const THEME := preload("res://ui/kit/deadpump_theme.tres")

## The repo-root file is the source of truth; the bundled copy (game/CREDITS.md) is what exports carry.
const SOURCE_PATHS: Array[String] = ["res://../CREDITS.md", "res://CREDITS.md"]
const TEAM_LINE := "Made by NEFER and his team artists,\nwith a swarm of AI agents"
## Group headings, in the order they are shown. ALSO holds rows LINES does not know.
const GROUPS: Array[String] = ["CHARACTERS", "WEAPONS", "WORLD", "MUSIC", "SOUND & VOICE", "TYPE", "ALSO"]
## [group, what, who, keys]: the line shows when a CREDITS.md asset cell contains one of its keys.
const LINES: Array[Array] = [
	["CHARACTERS", "Muzzle", "Sculpted by NEFER's team artists, built by AI agents",
		["Muzzle sculpt", "Muzzle game model"]],
	["CHARACTERS", "Springheel", "Built by AI agents from the team's Muzzle sculpt",
		["Springheel game model"]],
	["CHARACTERS", "Shrike", "NEFER with Higgsfield, finished by AI agents", ["Shrike model"]],
	["CHARACTERS", "Drayman", "NEFER and team artists, with Higgsfield",
		["Drayman sculpt", "Drayman model"]],
	["CHARACTERS", "Tannoy", "NEFER with Higgsfield (Hunyuan3D), finished by AI agents",
		["Tannoy model"]],
	["CHARACTERS", "The Deadpump", "Built by AI agents in Blender, parts via Higgsfield",
		["Boss models", "SAM 3D boss parts"]],
	["WEAPONS", "Multi-F gun", "NEFER", ["Multi-F gun model"]],
	["WORLD", "Building kit", "NEFER's team artists", ["modular environment kit"]],
	["WORLD", "The wreck on the horizon", "DEADPUMP art team, concept by Aarya Chavan",
		["Horizon wreck", "Wreck backdrop"]],
	["WORLD", "Level props", "Higgsfield and Meta SAM 3D", ["SAM 3D props"]],
	["WORLD", "Painted textures", "Google Nano Banana and OpenAI GPT Image, via Higgsfield",
		["level textures"]],
	["WORLD", "Remnants", "Built by AI agents in Blender", ["Remnant props"]],
	["MUSIC", "Opening film score", "Suno", ["Opening film score"]],
	["MUSIC", "First arena", "Suno, layers split with Demucs", ["Arena level 1"]],
	["MUSIC", "Arenas, boss and menus",
		"ElevenLabs Music via Higgsfield, layers split with Demucs",
		["Arena level 2", "Arena level 3", "Boss music", "level clear music"]],
	["SOUND & VOICE", "Sound effects", "ElevenLabs", ["ElevenLabs sound effects"]],
	["SOUND & VOICE", "Voices and film sound", "ElevenLabs", ["ElevenLabs voice"]],
	["SOUND & VOICE", "Parry chime and kill stings", "Synthesised by AI agents",
		["parry chime"]],
	["TYPE", "Saira and Saira Stencil", "Omnibus-Type", ["Fonts:"]],
	["TYPE", "Doto", "Oliver Lalan", ["Fonts:"]],
]
const DEFAULT_TOOLS := "Godot Engine, Blender, Claude and Gemini"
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


## Pure: the lines the player sees, [{group, what, who}] in GROUPS order, from parsed rows.
static func build_lines(entries: Array[Dictionary]) -> Array[Dictionary]:
	var known: Array[Dictionary] = []
	var used: Dictionary = {}
	for line: Array in LINES:
		var matched := false
		for i: int in range(entries.size()):
			for key: String in line[3]:
				if String(entries[i]["asset"]).contains(key):
					used[i] = true
					matched = true
		if matched:
			known.append({"group": line[0], "what": line[1], "who": line[2]})
	for i: int in range(entries.size()):
		if not used.has(i):
			known.append({"group": "ALSO", "what": _plain(entries[i]["asset"]), "who": _plain(entries[i]["author"])})
	return known


## A cell without its bracketed and trailing notes.
static func _plain(cell: String) -> String:
	var brackets := RegEx.create_from_string("\\s*\\([^)]*\\)")
	return brackets.sub(cell, "", true).get_slice(":", 0).get_slice(";", 0).strip_edges()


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
	_entries.assign(parse_credits(text)["entries"])
	_tools_line = DEFAULT_TOOLS

	_add_centered("HeadlineLabel", TEAM_LINE, 28, COL_CREAM)
	var shown: Array[Dictionary] = build_lines(_entries)
	var index := 0
	for group: String in GROUPS:
		var headed := false
		for line: Dictionary in shown:
			if line["group"] != group:
				continue
			if not headed:
				var heading: Label = _add_centered("Group_%s" % group, group, 22, COL_HEADING)
				heading.custom_minimum_size.y = 44.0
				heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
				headed = true
			var row := HBoxContainer.new()
			row.name = "Entry_%d" % index
			row.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_theme_constant_override("separation", 24)
			var what: Label = _add_label(row, "WhatLabel", line["what"], 17, COL_SOFT, true)
			what.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_add_label(row, "WhoLabel", line["who"], 19, COL_CREAM, true)
			_list.add_child(row)
			index += 1
	var tools_heading: Label = _add_centered("ToolsHeading", "MADE WITH", 22, COL_HEADING)
	tools_heading.custom_minimum_size.y = 44.0
	tools_heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_add_centered("ToolsLabel", _tools_line, 19, COL_CREAM)


func _add_centered(node_name: String, text: String, font_size: int, color: Color) -> Label:
	var l: Label = _add_label(_list, node_name, text, font_size, color, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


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
	_list.add_theme_constant_override("separation", 6)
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
