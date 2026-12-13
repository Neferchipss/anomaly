class_name UpgradesScreen
extends CanvasLayer
## The D-005 skill tree screen (proposal A §2-3). `open()` / `close()`; `closed` fires on close.
## Reads only `SkillTree` (data) and `Skills` (state), contract `skills`. Each column reads bottom-up:
## row 1 at the bottom, row 2 above it, the either/or fork side by side on top.

signal closed()

const Halftone := preload("res://ui/pause/comic_halftone.gd")
const DemoScene := preload("res://ui/tutorials/demo_player.tscn")
const Catalog := preload("res://ui/tutorials/demo_catalog.gd")
const SFX_PATH := "res://audio/skills/skill_sfx.tscn"

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const INK := Color("141012")
const PAPER := Color("f4ecdf")
const TAN := Color("d2bb8d")
const CRIMSON := Color("b8265a")
const CRIMSON_HI := Color("d83a71")
const MUTED := Color("8f8288")

const OWNED := &"owned"
const AVAILABLE := &"available"
const LOCKED := &"locked"

const CARD_HEIGHT := 84.0
const FORK_HEIGHT := 150.0
const DEMO_SIZE := Vector2(280, 158)

const TOOL_REASONS: Dictionary = {
	&"grapple": "Needs the grapple", &"satchel": "Needs the satchel", &"rage": "Needs Rage",
}
## One line per node, from proposal A §3.
const EFFECTS: Dictionary = {
	&"quick_hands": "Weakpoint kill: 0.20 s mode switch for 1.5 s",
	&"scavenger": "Pistol weakpoint ammo flies to you, 25% bigger",
	&"chain_feed": "Weakpoint kill refills the held magazine",
	&"cold_read": "+50% Rage from weakpoint hits on staggered foes",
	&"deadeye": "3 pistol weakpoint hits in a row: next shot pierces 3",
	&"domino": "Fodder weakpoint kill staggers fodder within 3 m",
	&"hang_time": "Airborne weakpoint hit stops your fall for 0.25 s",
	&"quick_winch": "Same grapple point relocks in 0.8 s, not 2 s",
	&"wind_loader": "Stowed modes reload in 0.8 s while flying",
	&"return_charge": "Weakpoint kill mid blast jump returns the satchel",
	&"comet": "Landing from a flight knocks down fodder within 4 m",
	&"hawk": "In flight: no rifle spread, longer volley reach",
	&"slow_burn": "Rage starts draining after 10 s, not 6",
	&"riposte": "A parry gives +12 Rage",
	&"blood_rush": "During Rage, a weakpoint kill resets your dash",
	&"aftershock": "Rage Burst reaches 10 m, cables stay snapped 6 s",
	&"second_round": "Rage-shot weakpoint kill loads a half-strength one",
	&"embers": "3 weakpoint kills in one Rage: bar restarts at 30",
}

## The `Skills` to read and change; empty = the autoload. Tests and proofs set their own.
var skills: Node
## The `SkillSfx` instance, null when the sounds aren't in the build.
var sfx: Node

var _root: Control
var _cards: Dictionary = {}  # id -> Button
var _parts: Dictionary = {}  # id -> {name, cost, effect, locks (forks), state: Label}
var _states: Dictionary = {}  # id -> &"owned" | &"available" | &"locked"
var _styles: Dictionary = {}  # state -> {normal, hover, pressed: StyleBoxFlat}
var _points_label: Label
var _refund_button: Button
var _back_button: Button
var _hint: Label
var _demo: DemoPlayer
var _demo_title: Label
var _demo_effect: Label
## The skill whose demo is showing.
var demo_skill: StringName = &""
## Left null it is `Settings.shared()`; tests set their own.
var settings: Settings
var _hint_device: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if skills == null:
		skills = Skills
	if ResourceLoader.exists(SFX_PATH):
		sfx = (load(SFX_PATH) as PackedScene).instantiate()
		add_child(sfx)
	if settings == null:
		settings = Settings.shared()
	_build_styles()
	_build()
	_hint_device = MenuHints.track(self, settings, _refresh_hint)
	_refresh_hint(false)
	_setup_focus()
	# Buy, refund and denied come from `sfx`; BACK from `close`.
	for silent: Button in _cards.values() + [_refund_button, _back_button]:
		silent.set_meta(UiSfx.META, &"")
	UiSfx.hook(self)
	Events.skills_changed.connect(_refresh)
	Events.skill_points_changed.connect(_on_points_changed)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_root.visible = false


func _refresh_hint(gamepad: bool) -> void:
	_hint.text = MenuHints.line([[&"ui_accept", "BUY"], [&"ui_cancel", "BACK"]], gamepad)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_root.visible = true
	UiSfx.play(&"upgrades_open")
	DemoPlayer.stop_active()
	_sync_hint_device()
	_refresh()
	var first: Button = _cards[&"quick_hands"]
	for def: Dictionary in SkillTree.NODES:
		if _states[def["id"]] == AVAILABLE:
			first = _cards[def["id"]]
			break
	first.grab_focus()
	show_demo(first.name)


## A fresh tracker has seen no input, so the hint takes the device from one that has (the HUD's).
func _sync_hint_device() -> void:
	for device: Node in get_tree().get_nodes_in_group(&"input_device"):
		if device != _hint_device:
			var gamepad: bool = device.get(&"using_gamepad")
			_hint_device.set(&"using_gamepad", gamepad)
			_refresh_hint(gamepad)
			return


func close() -> void:
	if not _root.visible:
		return
	_demo.stop()
	demo_skill = &""
	_root.visible = false
	UiSfx.play(&"back")
	closed.emit()


func card(id: StringName) -> Button:
	return _cards.get(id) as Button


func state_of(id: StringName) -> StringName:
	return _states.get(id, &"")


func effect_of(id: StringName) -> String:
	return EFFECTS.get(id, "")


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


func _on_card_pressed(id: StringName) -> void:
	if _states[id] == OWNED:
		return
	# the demo holds the autoload's picks: hand them back before anything is saved
	_demo.stop()
	if skills.call(&"buy", id):
		_play(&"play_buy")
		_refresh()
	else:
		_play(&"play_denied")
	_replay_demo()


func _on_refund_pressed() -> void:
	if _owned_ids().is_empty() or not skills.call(&"is_open"):
		_play(&"play_denied")
		return
	_demo.stop()
	skills.call(&"refund_all")
	_play(&"play_refund")
	_refresh()
	_replay_demo()


## Plays `id`'s move with the skill on, beside the tree.
func show_demo(id: StringName) -> void:
	if not _root.visible or id == demo_skill:
		return
	demo_skill = id
	_demo_title.text = _name_of(id).to_upper()
	_demo_effect.text = effect_of(id)
	_replay_demo()


func _replay_demo() -> void:
	if demo_skill != &"":
		_demo.play(Catalog.skill_demo_id(demo_skill))


func _play(method: StringName) -> void:
	if sfx != null:
		sfx.call(method)


func _on_points_changed(_earned: int, _free: int) -> void:
	_refresh()


func _owned_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for def: Dictionary in SkillTree.NODES:
		if skills.call(&"owns", def["id"]):
			out.append(def["id"])
	return out


## Why a node can't be bought right now, most permanent cause first.
func _lock_reason(def: Dictionary) -> String:
	if not skills.call(&"is_open"):
		return "Locked during a fight"
	var tool: StringName = def["needs_tool"]
	if not skills.call(&"is_tool_available", tool):
		return TOOL_REASONS.get(tool, "Locked")
	var column: StringName = def["column"]
	var row: int = def["row"]
	var owned_here: int = 0
	var has_row_1: bool = false
	var row_1_names := PackedStringArray()
	for id: StringName in SkillTree.ids_in_column(column):
		var other: Dictionary = SkillTree.get_def(id)
		var owned: bool = skills.call(&"owns", id)
		if owned:
			owned_here += 1
		if other["row"] == 1:
			has_row_1 = has_row_1 or owned
			row_1_names.append(_name_of(id))
	if row == SkillTree.FORK_ROW:
		if skills.call(&"owns", def["fork_with"]):
			return "Locked: you took %s" % _name_of(def["fork_with"])
		if not skills.call(&"forks_open"):
			return "Forks open in Level %d" % SkillTree.FORKS_OPEN_FROM_LEVEL
		if owned_here < SkillTree.FORK_NEEDS_OWNED:
			return "Needs %d %s upgrades" % [SkillTree.FORK_NEEDS_OWNED, String(column).capitalize()]
	elif row == 2 and not has_row_1:
		return "Needs %s" % " or ".join(row_1_names)
	var short: int = int(def["cost"]) - int(skills.call(&"points_free"))
	if short > 0:
		return "Needs %d more point%s" % [short, "" if short == 1 else "s"]
	return "Locked"


func _refresh() -> void:
	if _root == null or not _root.visible:
		return
	_points_label.text = "POINTS FREE  %d" % int(skills.call(&"points_free"))
	for def: Dictionary in SkillTree.NODES:
		var id: StringName = def["id"]
		var state: StringName = LOCKED
		var line: String = ""
		if skills.call(&"owns", id):
			state = OWNED
			line = "OWNED"
		elif skills.call(&"can_buy", id):
			state = AVAILABLE
			line = "BUY"
		else:
			line = _lock_reason(def)
		_states[id] = state
		_paint(id, state, line)
	_refund_button.modulate.a = 0.5 if _owned_ids().is_empty() else 1.0


func _paint(id: StringName, state: StringName, line: String) -> void:
	var button: Button = _cards[id]
	for style_name: String in _styles[state]:
		button.add_theme_stylebox_override(style_name, _styles[state][style_name])
	var parts: Dictionary = _parts[id]
	var dim: bool = state == LOCKED
	(parts["name"] as Label).add_theme_color_override(&"font_color", MUTED if dim else PAPER)
	(parts["effect"] as Label).add_theme_color_override(&"font_color", MUTED if dim else PAPER)
	(parts["cost"] as Label).add_theme_color_override(&"font_color", MUTED if dim else TAN)
	if parts["locks"] != null:
		(parts["locks"] as Label).add_theme_color_override(&"font_color", PAPER if state == OWNED else TAN)
	var status: Label = parts["state"]
	status.text = line
	status.add_theme_color_override(&"font_color", PAPER if state == OWNED else TAN)


func _name_of(id: StringName) -> String:
	return String(id).capitalize()


# --- Building ---------------------------------------------------------------

func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor


func _build_styles() -> void:
	# state -> [normal fill, hover fill, border]
	var looks: Dictionary = {
		OWNED: [CRIMSON, CRIMSON_HI, INK],
		AVAILABLE: [Color("3d3438"), Color("4d383f"), TAN],
		LOCKED: [Color("1e181c"), Color("2a2227"), INK],
	}
	for state: StringName in looks:
		var normal: StyleBoxFlat = _box(looks[state][0], looks[state][2], 3, 0, 4)
		var hover: StyleBoxFlat = _box(looks[state][1], looks[state][2], 3, 0, 4)
		_styles[state] = {"normal": normal, "hover": hover, "pressed": hover}


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.theme = _make_theme()
	add_child(_root)
	var backdrop := ColorRect.new()
	backdrop.color = Color(INK, 0.8)
	_fill(_root, backdrop)
	var center := CenterContainer.new()
	_fill(_root, center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1260, 696)
	panel.add_theme_stylebox_override(&"panel", _box(Color(0.149, 0.118, 0.137, 0.98), INK, 5, 0, 8))
	center.add_child(panel)
	panel.add_child(Halftone.new())
	var margin := MarginContainer.new()
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 10)
	margin.add_child(page)

	var header := PanelContainer.new()
	var header_box: StyleBoxFlat = _box(Color("3a0c20"), CRIMSON, 4, 4, 5)
	header_box.skew = Vector2(0.12, 0)
	header_box.content_margin_left = 22
	header_box.content_margin_right = 22
	header.add_theme_stylebox_override(&"panel", header_box)
	page.add_child(header)
	var header_row := HBoxContainer.new()
	header.add_child(header_row)
	header_row.add_child(_label("UPGRADES", 30, PAPER, true))
	_points_label = _label("", 24, PAPER)
	_points_label.name = "PointsLabel"
	header_row.add_child(_points_label)
	_points_label.owner = self
	_points_label.unique_name_in_owner = true

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 18)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)
	for column: StringName in SkillTree.COLUMNS:
		_build_column(columns, column)
	_build_demo(columns)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 14)
	page.add_child(footer)
	_refund_button = _footer_button(footer, "RefundButton", "REFUND ALL (FREE)")
	_refund_button.pressed.connect(_on_refund_pressed)
	_hint = _label("", 14, TAN, true)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_child(_hint)
	_back_button = _footer_button(footer, "BackButton", "BACK")
	_back_button.pressed.connect(close)


func _build_demo(columns: HBoxContainer) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	columns.add_child(box)
	_demo_title = _label("", 20, TAN)
	box.add_child(_demo_title)
	_demo = DemoScene.instantiate() as DemoPlayer
	_demo.name = "Demo"
	_demo.custom_minimum_size = DEMO_SIZE
	box.add_child(_demo)
	_demo.owner = self
	_demo.unique_name_in_owner = true
	_demo_effect = _label("", 15, PAPER)
	_demo_effect.custom_minimum_size = Vector2(DEMO_SIZE.x, 0)
	_demo_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_demo_effect)


func _footer_button(footer: HBoxContainer, node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(260, 40)
	footer.add_child(button)
	button.owner = self
	button.unique_name_in_owner = true
	return button


func _build_column(columns: HBoxContainer, column: StringName) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(box)
	var title := _label(String(column).to_upper(), 22, TAN)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var fork := HBoxContainer.new()
	fork.add_theme_constant_override(&"separation", 10)
	box.add_child(fork)
	for row: int in [SkillTree.FORK_ROW, 2, 1]:
		for id: StringName in SkillTree.ids_in_column(column):
			if SkillTree.get_def(id)["row"] != row:
				continue
			if row == SkillTree.FORK_ROW:
				_build_card(fork, id, FORK_HEIGHT)
			else:
				_build_card(box, id, CARD_HEIGHT)


func _build_card(parent: Container, id: StringName, height: float) -> void:
	var def: Dictionary = SkillTree.get_def(id)
	var is_fork: bool = def["fork_with"] != &""
	var button := Button.new()
	button.name = String(id)
	button.custom_minimum_size = Vector2(0, height)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_contents = false
	button.pressed.connect(_on_card_pressed.bind(id))
	button.focus_entered.connect(show_demo.bind(id))
	button.mouse_entered.connect(show_demo.bind(id))
	parent.add_child(button)
	_cards[id] = button

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 5)
	_fill(button, margin)
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override(&"separation", 1)
	margin.add_child(lines)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(top)
	var title := _label(_name_of(id).to_upper(), 15 if is_fork else 17, PAPER, true)
	var cost := _label("%d PT" % def["cost"], 14, TAN)
	top.add_child(title)
	if not is_fork:
		top.add_child(cost)
	var effect := _label(effect_of(id), 12, PAPER)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if is_fork:
		effect.size_flags_vertical = Control.SIZE_EXPAND_FILL
		effect.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	lines.add_child(effect)
	var locks: Label = null
	if is_fork:
		cost.visible = false
		lines.add_child(cost)
		locks = _label("%d PT  ·  Locks %s" % [def["cost"], _name_of(def["fork_with"])], 11, TAN)
		locks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(locks)
	var status := _label("", 11 if is_fork else 12, TAN)
	if is_fork:
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(status)
	_parts[id] = {"name": title, "cost": cost, "effect": effect, "locks": locks, "state": status}


## Explicit d-pad / stick neighbours: five visual rows per column (fork pair, then four cards),
## then the footer. Edges point at themselves so focus never wanders off.
func _setup_focus() -> void:
	var grid: Array = []  # column -> visual row -> Array[Button]
	for column: StringName in SkillTree.COLUMNS:
		var rows: Array = [[]]
		for row: int in [SkillTree.FORK_ROW, 2, 1]:
			for id: StringName in SkillTree.ids_in_column(column):
				if SkillTree.get_def(id)["row"] != row:
					continue
				if row == SkillTree.FORK_ROW:
					rows[0].append(_cards[id])
				else:
					rows.append([_cards[id]])
		grid.append(rows)

	for c: int in range(grid.size()):
		var rows: Array = grid[c]
		var footer: Button = _back_button if c == grid.size() - 1 else _refund_button
		for r: int in range(rows.size()):
			for i: int in range(rows[r].size()):
				var button: Button = rows[r][i]
				var left: Button = button
				if i > 0:
					left = rows[r][i - 1]
				elif c > 0:
					left = grid[c - 1][r].back()
				var right: Button = button
				if i < rows[r].size() - 1:
					right = rows[r][i + 1]
				elif c < grid.size() - 1:
					right = grid[c + 1][r].front()
				var up: Button = button if r == 0 else rows[r - 1].front()
				var down: Button = footer if r == rows.size() - 1 else rows[r + 1].front()
				_neighbors(button, left, right, up, down)
	_neighbors(_refund_button, _refund_button, _back_button, grid.front().back().front(), _refund_button)
	_neighbors(_back_button, _refund_button, _back_button, grid.back().back().front(), _back_button)


func _neighbors(from: Button, left: Button, right: Button, up: Button, down: Button) -> void:
	from.focus_neighbor_left = from.get_path_to(left)
	from.focus_neighbor_right = from.get_path_to(right)
	from.focus_neighbor_top = from.get_path_to(up)
	from.focus_neighbor_bottom = from.get_path_to(down)


func _fill(parent: Control, child: Control) -> void:
	parent.add_child(child)
	child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _label(text: String, size: int, color: Color, expand: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", INK)
	label.add_theme_constant_override(&"outline_size", 4)
	if expand:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _box(fill: Color, border: Color, width: int, margin: int, shadow: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_content_margin_all(margin)
	if shadow > 0:
		box.shadow_color = INK
		box.shadow_size = 1
		box.shadow_offset = Vector2(shadow, shadow)
	return box


## The pause and options menus' button look; the focus ring is heavier so a card reads from the sofa.
func _make_theme() -> Theme:
	var theme := Theme.new()
	var focus: StyleBoxFlat = _box(Color.TRANSPARENT, PAPER, 5, 0, 0)
	focus.draw_center = false
	focus.set_expand_margin_all(4)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("normal", "Button", _box(Color("312b2d"), INK, 3, 6, 4))
	theme.set_stylebox("hover", "Button", _box(Color("4d383f"), TAN, 3, 6, 4))
	theme.set_stylebox("pressed", "Button", _box(CRIMSON, INK, 3, 6, 2))
	for color_name: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		theme.set_color(color_name, "Button", PAPER)
	theme.set_color("font_outline_color", "Button", INK)
	theme.set_constant("outline_size", "Button", 5)
	theme.set_font_size("font_size", "Button", 17)
	return theme
