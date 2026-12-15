class_name UpgradesScreen
extends CanvasLayer
## The D-005 skill tree screen: three lanes side by side, each two row-1 nodes, two row-2 nodes and
## a pick-one pair, joined by weld seams that light up as you buy. A detail plate on the right says
## what the selected node does. Pressing an owned node takes it off again (with whatever needed it).
## `open()` / `close()`; `closed` fires on close. Reads only `SkillTree` (data) and `Skills` (state),
## contract `skills`.

signal closed()

const KitTheme := preload("res://ui/kit/deadpump_theme.tres")
const DemoScene := preload("res://ui/tutorials/demo_player.tscn")
const Catalog := preload("res://ui/tutorials/demo_catalog.gd")
const SFX_PATH := "res://audio/skills/skill_sfx.tscn"

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const BACKDROP := Color(0.125, 0.043, 0.066)
const PINK := Color(1.0, 0.78, 0.84)
const CREAM := Color(0.96, 0.9, 0.8)

const OWNED := &"owned"
const AVAILABLE := &"available"
const LOCKED := &"locked"

const LANE_X := 24.0
const LANE_W := 288.0
const LANE_STEP := 300.0
const NODE_SIZE := Vector2(136.0, 72.0)
const ROW_Y: Array[float] = [190.0, 330.0, 470.0]
const SIGN_Y := 100.0
const SIGN_H := 46.0
const SEAM := 10.0
const WELD_S := 0.14
## Seams not welded yet sit back, so the lit path reads at a glance.
const UNWELDED := Color(0.45, 0.4, 0.43)
const DETAIL_RECT := Rect2(928.0, 96.0, 328.0, 540.0)
const DEMO_SIZE := Vector2(276, 155)

const TOOL_REASONS: Dictionary = {
	&"grapple": "Needs the grapple", &"satchel": "Needs the satchel", &"rage": "Needs Rage",
}
## One plain sentence per node, from proposal A §3.
const EFFECTS: Dictionary = {
	&"quick_hands": "After a weakpoint kill you switch modes faster for 1.5 seconds.",
	&"scavenger": "Pistol weakpoint ammo flies to you and is 25% bigger.",
	&"chain_feed": "A weakpoint kill refills the magazine you are holding.",
	&"cold_read": "Weakpoint hits on enemies staggered by a parry or Burst fill 50% more Rage.",
	&"deadeye": "Three pistol weakpoint hits in a row make the next shot pierce three enemies.",
	&"domino": "A weakpoint kill on a small enemy staggers the others within 3 metres.",
	&"hang_time": "A weakpoint hit in the air stops your fall for a quarter second.",
	&"quick_winch": "The same grapple point is ready again after 0.8 seconds instead of 2.",
	&"wind_loader": "While you fly, the guns you are not holding reload in 0.8 seconds.",
	&"return_charge": "A weakpoint kill in a blast jump gives the satchel back.",
	&"comet": "Landing from a flight knocks down small enemies within 4 metres.",
	&"hawk": "In flight the rifle has no spread and the volley reaches further.",
	&"slow_burn": "Rage starts draining after 10 seconds instead of 6.",
	&"riposte": "A parry gives 12 Rage instead of 8.",
	&"blood_rush": "During Rage a weakpoint kill resets your dash.",
	&"aftershock": "Rage Burst reaches 10 metres and cables stay snapped for 6 seconds.",
	&"second_round": "A weakpoint kill with the Rage shot loads a second, half-strength one.",
	&"embers": "Three weakpoint kills in one Rage restart the bar at 30.",
}

## The `Skills` to read and change; empty = the autoload. Tests and proofs set their own.
var skills: Node
## The `SkillSfx` instance, null when the sounds aren't in the build.
var sfx: Node

var _root: Control
var _cards: Dictionary = {}  # id -> Button
var _parts: Dictionary = {}  # id -> {plate: PlateLabel, cost: Label}
var _states: Dictionary = {}  # id -> &"owned" | &"available" | &"locked"
var _seams: Array[Dictionary] = []  # {bar: WeldBar, lit: Callable}
var _weld: Tween
var _points_label: DotNumber
var _refund_button: MetalPlate
var _back_button: MetalPlate
var _hint: Label
var _demo: DemoPlayer
var _demo_lane: Label
var _demo_title: Label
var _demo_effect: Label
var _demo_cost: Label
var _demo_state: Label
## The skill whose demo is showing.
var demo_skill: StringName = &""
## Left null it is `Settings.shared()`; tests set their own.
var settings: Settings
var _hint_device: Node
## The button focused when pad A went down on this screen, until it comes up (null = none).
var _pad_armed_focus: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if skills == null:
		skills = Skills
	if ResourceLoader.exists(SFX_PATH):
		sfx = (load(SFX_PATH) as PackedScene).instantiate()
		add_child(sfx)
	if settings == null:
		settings = Settings.shared()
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
	_hint.text = MenuHints.line([[&"ui_accept", "BUY / TAKE OFF"], [&"ui_cancel", "BACK"]], gamepad)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_pad_armed_focus = null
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
	_stop_weld()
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
	elif pad != null and pad.button_index == JOY_BUTTON_A \
			and not InputMap.event_is_action(event, &"ui_accept"):
		# Acts on release: BACK unpauses at once, and A is also `jump` (#2368).
		var button := get_viewport().gui_get_focus_owner() as Button
		if pad.pressed:
			_pad_armed_focus = button
			if button != null:
				get_viewport().set_input_as_handled()
			return
		var armed: Button = _pad_armed_focus
		_pad_armed_focus = null
		if button != null and button == armed:
			get_viewport().set_input_as_handled()
			button.pressed.emit()


func _on_card_pressed(id: StringName) -> void:
	# the demo holds the autoload's picks: hand them back before anything is saved
	_demo.stop()
	_stop_weld()
	if _states[id] == OWNED:
		_play(&"play_refund" if _take_off(id) else &"play_denied")
		_refresh()
	else:
		var before: Array[float] = []
		for seam: Dictionary in _seams:
			before.append((seam["bar"] as WeldBar).value)
		if skills.call(&"buy", id):
			_play(&"play_buy")
			_refresh()
			_play_weld(before)
		else:
			_play(&"play_denied")
	_replay_demo()


## The owned picks left once `id` comes off: anything that no longer meets the D-005 rules goes too.
func _kept_without(id: StringName) -> Array[StringName]:
	var kept: Array[StringName] = _owned_ids()
	kept.erase(id)
	var changed: bool = true
	while changed:
		changed = false
		for other: StringName in kept:
			var def: Dictionary = SkillTree.get_def(other)
			var same_column: int = 0
			var has_row_1: bool = false
			for mate: StringName in kept:
				var mate_def: Dictionary = SkillTree.get_def(mate)
				if mate != other and mate_def["column"] == def["column"]:
					same_column += 1
					has_row_1 = has_row_1 or mate_def["row"] == 1
			if (def["row"] == 2 and not has_row_1) \
					or (def["row"] == SkillTree.FORK_ROW and same_column < SkillTree.FORK_NEEDS_OWNED):
				kept.erase(other)
				changed = true
				break
	return kept


## Takes one node off through the public `refund_all` and re-buys what stays. False (nothing
## changed) in a fight, or if a node that stays could not be bought again here.
func _take_off(id: StringName) -> bool:
	if not skills.call(&"is_open"):
		return false
	var kept: Array[StringName] = _kept_without(id)
	for other: StringName in kept:
		if not skills.call(&"is_tool_available", SkillTree.get_def(other)["needs_tool"]):
			return false
	skills.call(&"refund_all")
	for def: Dictionary in SkillTree.NODES:
		if kept.has(def["id"]):
			skills.call(&"buy", def["id"])
	return true


func _on_refund_pressed() -> void:
	if _owned_ids().is_empty() or not skills.call(&"is_open"):
		_play(&"play_denied")
		return
	_demo.stop()
	_stop_weld()
	skills.call(&"refund_all")
	_play(&"play_refund")
	_refresh()
	_replay_demo()


## Plays `id`'s move with the skill on, in the detail plate.
func show_demo(id: StringName) -> void:
	if not _root.visible or id == demo_skill:
		return
	demo_skill = id
	# the last demo still holds its own picks: hand them back before the reason is read
	_demo.stop()
	_paint_detail()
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
	_points_label.value = int(skills.call(&"points_free"))
	for def: Dictionary in SkillTree.NODES:
		var id: StringName = def["id"]
		var state: StringName = LOCKED
		if skills.call(&"owns", id):
			state = OWNED
		elif skills.call(&"can_buy", id):
			state = AVAILABLE
		_states[id] = state
		_paint(id, state)
	for seam: Dictionary in _seams:
		var bar: WeldBar = seam["bar"]
		var lit: bool = (seam["lit"] as Callable).call()
		bar.value = 1.0 if lit else 0.0
		bar.modulate = Color.WHITE if lit else UNWELDED
		bar.heat = 0.0
		bar.queue_redraw()
	_refund_button.modulate.a = 0.5 if _owned_ids().is_empty() else 1.0
	_paint_detail()


func _paint(id: StringName, state: StringName) -> void:
	var plate: PlateLabel = _parts[id]["plate"]
	plate.kind = "powered" if state == OWNED else ("steel" if state == AVAILABLE else "shut")
	var cost: Label = _parts[id]["cost"]
	cost.text = "OWNED" if state == OWNED else "%d PT" % SkillTree.get_def(id)["cost"]
	cost.add_theme_color_override(&"font_color", PlateArt.TEXT[StringName(plate.kind)])


func _paint_detail() -> void:
	if demo_skill == &"":
		return
	var def: Dictionary = SkillTree.get_def(demo_skill)
	var cost: int = def["cost"]
	_demo_lane.text = String(def["column"]).capitalize()
	_demo_title.text = _name_of(demo_skill).to_upper()
	_demo_effect.text = effect_of(demo_skill)
	_demo_cost.text = "Costs %d point%s." % [cost, "" if cost == 1 else "s"]
	var line: String = ""
	match state_of(demo_skill):
		OWNED:
			line = "Welded on. Select it again to take it off."
		AVAILABLE:
			line = "Ready to weld on."
		LOCKED:
			line = _lock_reason(def) + "."
	if def["fork_with"] != &"" and not skills.call(&"owns", def["fork_with"]):
		line += " Locks %s." % _name_of(def["fork_with"])
	_demo_state.text = line


func _name_of(id: StringName) -> String:
	return String(id).capitalize()


# --- Weld seams -------------------------------------------------------------

func _stop_weld() -> void:
	if _weld != null:
		_weld.kill()
		_weld = null
	for seam: Dictionary in _seams:
		var bar: WeldBar = seam["bar"]
		if (seam["lit"] as Callable).call():
			bar.value = 1.0
		bar.heat = 0.0
		bar.queue_redraw()


## Welds the seams that just lit, one after the other from the top: the glow is on their hot tip.
func _play_weld(before: Array[float]) -> void:
	var fresh: Array[WeldBar] = []
	for i: int in _seams.size():
		var bar: WeldBar = _seams[i]["bar"]
		if bar.value > 0.0 and before[i] == 0.0:
			fresh.append(bar)
	if fresh.is_empty():
		return
	_weld = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
	for bar: WeldBar in fresh:
		bar.value = 0.0
		bar.heat = 0.0
		_weld.tween_property(bar, "value", 1.0, WELD_S)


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
	_root.name = "Root"
	_root.theme = KitTheme
	add_child(_root)
	var backdrop := ColorRect.new()
	backdrop.color = BACKDROP
	_fill(_root, backdrop)
	var center := CenterContainer.new()
	_fill(_root, center)
	var page := Control.new()
	page.custom_minimum_size = DESIGN_SIZE
	center.add_child(page)

	_sign(page, "UPGRADES", "enamel", Rect2(24, 18, 300, 62), 34)

	var points := _sign(page, "POINTS", "powered", Rect2(DETAIL_RECT.position.x, 18, DETAIL_RECT.size.x, 62), 28)
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_points_label = DotNumber.new()
	_points_label.name = "PointsLabel"
	_points_label.position = Vector2(42, 6)
	_points_label.size = Vector2(90, 50)
	_points_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	points.add_child(_points_label)
	_points_label.owner = self
	_points_label.unique_name_in_owner = true

	for c: int in SkillTree.COLUMNS.size():
		_build_column(page, SkillTree.COLUMNS[c], LANE_X + LANE_STEP * c)
	_build_detail(page)

	var note := _text(page, "Swapping is free. Open it any time between fights.", &"Body", 17, CREAM,
			Rect2(LANE_X, 594, 888, 30))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_refund_button = _footer_button(page, "RefundButton", "REFUND ALL (FREE)", Rect2(24, 650, 300, 48))
	_refund_button.pressed.connect(_on_refund_pressed)
	_hint = _text(page, "", &"Body", 16, PINK, Rect2(336, 659, 580, 30))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_back_button = _footer_button(page, "BackButton", "BACK",
			Rect2(DETAIL_RECT.position.x, 650, DETAIL_RECT.size.x, 48))
	_back_button.pressed.connect(close)


func _build_detail(page: Control) -> void:
	var box := Control.new()
	box.name = "Detail"
	box.position = DETAIL_RECT.position
	box.size = DETAIL_RECT.size
	page.add_child(box)
	box.owner = self
	box.unique_name_in_owner = true
	_sign(box, "", "powered", Rect2(Vector2.ZERO, DETAIL_RECT.size), 16)
	var w: float = DEMO_SIZE.x
	_demo_lane = _text(box, "", &"Body", 17, PINK, Rect2(26, 20, w, 24))
	_demo_title = _text(box, "", &"StencilPlate", 30, CREAM, Rect2(26, 46, w, 44))
	_demo = DemoScene.instantiate() as DemoPlayer
	_demo.name = "Demo"
	box.add_child(_demo)
	_demo.custom_minimum_size = DEMO_SIZE
	_demo.position = Vector2(26, 100)
	_demo.size = DEMO_SIZE
	_demo.owner = self
	_demo.unique_name_in_owner = true
	_demo_effect = _text(box, "", &"Body", 19, CREAM, Rect2(26, 270, w, 130))
	_demo_cost = _text(box, "", &"Heading", 19, PINK, Rect2(26, 408, w, 28))
	_demo_state = _text(box, "", &"Body", 16, CREAM, Rect2(26, 444, w, 78))
	for label: Label in [_demo_effect, _demo_state]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP


func _build_column(page: Control, column: StringName, x: float) -> void:
	var rows: Array = [[], [], []]
	for row: int in [1, 2, SkillTree.FORK_ROW]:
		for id: StringName in SkillTree.ids_in_column(column):
			if SkillTree.get_def(id)["row"] == row:
				rows[row - 1].append(id)
	var centres: Array[float] = [x + NODE_SIZE.x * 0.5, x + LANE_W - NODE_SIZE.x * 0.5]
	var middle: float = x + LANE_W * 0.5
	# Seams first, so the plates sit on top of their ends. Gap `g` ends at row `g`.
	for g: int in 3:
		var top: float = SIGN_Y + SIGN_H if g == 0 else ROW_Y[g - 1] + NODE_SIZE.y
		var bar_y: float = (top + ROW_Y[g]) * 0.5
		var above: Array = [] if g == 0 else rows[g - 1]
		if g == 0:
			_seam(page, Vector2(middle, top - 4), Vector2(middle, bar_y), _any_owned.bind(rows[0]))
		for i: int in 2:
			var ends: Array = [rows[g][i]]
			if g > 0:
				ends.append(above[i])
				_seam(page, Vector2(centres[i], top - 4), Vector2(centres[i], bar_y),
						_any_owned.bind([above[i]]))
			_seam(page, Vector2(middle, bar_y), Vector2(centres[i], bar_y), _any_owned.bind(ends))
			_seam(page, Vector2(centres[i], bar_y), Vector2(centres[i], ROW_Y[g] + 4),
					_any_owned.bind([rows[g][i]]))

	var sign_plate := _sign(page, String(column).to_upper(), "enamel",
			Rect2(x + 30, SIGN_Y, LANE_W - 60, SIGN_H), 24)
	sign_plate.seed = SkillTree.COLUMNS.find(column) + 1
	for r: int in 3:
		for i: int in rows[r].size():
			_build_card(page, rows[r][i], Vector2(centres[i] - NODE_SIZE.x * 0.5, ROW_Y[r]))
	var pick := _text(page, "Pick one", &"Body", 17, CREAM,
			Rect2(x, ROW_Y[2] + NODE_SIZE.y + 10, LANE_W, 24))
	pick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _any_owned(ids: Array) -> bool:
	for id: StringName in ids:
		if skills.call(&"owns", id):
			return true
	return false


## A straight weld from `from` to `to` (horizontal or vertical), filled in that direction.
func _seam(page: Control, from: Vector2, to: Vector2, lit: Callable) -> void:
	var bar := WeldBar.new()
	bar.custom_minimum_size = Vector2.ZERO
	bar.color = CREAM
	var run: Vector2 = to - from
	bar.size = Vector2(run.length(), SEAM)
	bar.rotation = run.angle()
	bar.position = from - Vector2(0, SEAM * 0.5).rotated(bar.rotation)
	page.add_child(bar)
	_seams.append({"bar": bar, "lit": lit})


func _build_card(page: Control, id: StringName, at: Vector2) -> void:
	var button := Button.new()
	button.name = String(id)
	button.position = at
	button.size = NODE_SIZE
	for style: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	button.pressed.connect(_on_card_pressed.bind(id))
	button.focus_entered.connect(show_demo.bind(id))
	button.mouse_entered.connect(show_demo.bind(id))
	button.draw.connect(_draw_brackets.bind(button))
	page.add_child(button)
	_cards[id] = button

	var plate := PlateLabel.new()
	plate.seed = SkillTree.NODES.find(SkillTree.get_def(id)) + 10
	plate.text = _name_of(id).to_upper()
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	plate.add_theme_font_size_override(&"font_size", 16)
	plate.add_theme_constant_override(&"line_spacing", -9)
	var box := StyleBoxEmpty.new()
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 4
	box.content_margin_bottom = 20
	plate.add_theme_stylebox_override(&"normal", box)
	_fill(button, plate)
	var cost := _text(button, "", &"Heading", 13, CREAM, Rect2(0, NODE_SIZE.y - 24, NODE_SIZE.x, 18))
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_parts[id] = {"plate": plate, "cost": cost}


## The selection mark: four cream corners around the focused node (no halo, the weld has that).
func _draw_brackets(button: Button) -> void:
	if not button.has_focus():
		return
	var rect := Rect2(Vector2.ZERO, button.size).grow(8.0)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var at: Vector2 = rect.position + rect.size * corner
		var inward: Vector2 = Vector2.ONE - corner * 2.0
		button.draw_line(at, at + Vector2(16 * inward.x, 0), CREAM, 3.0)
		button.draw_line(at, at + Vector2(0, 16 * inward.y), CREAM, 3.0)


func _sign(parent: Control, text: String, kind: String, rect: Rect2, font_size: int) -> PlateLabel:
	var plate := PlateLabel.new()
	plate.kind = kind
	plate.text = text
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_theme_font_size_override(&"font_size", font_size)
	# The stencil's line box is tall: the kit's own margins would push the plate past `rect`.
	var box := StyleBoxEmpty.new()
	box.content_margin_left = 30
	box.content_margin_right = 30
	plate.add_theme_stylebox_override(&"normal", box)
	plate.position = rect.position
	plate.size = rect.size
	parent.add_child(plate)
	return plate


func _text(parent: Control, text: String, variation: StringName, font_size: int, color: Color,
		rect: Rect2) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.position = rect.position
	label.size = rect.size
	parent.add_child(label)
	return label


func _footer_button(page: Control, node_name: String, text: String, rect: Rect2) -> MetalPlate:
	var button := MetalPlate.new()
	button.name = node_name
	button.text = text
	button.add_theme_font_size_override(&"font_size", 20)
	button.position = rect.position
	button.size = rect.size
	page.add_child(button)
	button.owner = self
	button.unique_name_in_owner = true
	return button


## Explicit d-pad / stick neighbours, following the tree: each lane is three rows of two, lanes side
## by side, the footer below. Edges point at themselves so focus never wanders off.
func _setup_focus() -> void:
	var grid: Array = []  # row -> Array[Button], left to right across the lanes
	for row: int in [1, 2, SkillTree.FORK_ROW]:
		var line: Array[Button] = []
		for column: StringName in SkillTree.COLUMNS:
			for id: StringName in SkillTree.ids_in_column(column):
				if SkillTree.get_def(id)["row"] == row:
					line.append(_cards[id])
		grid.append(line)

	for r: int in grid.size():
		var line: Array[Button] = grid[r]
		for i: int in line.size():
			var button: Button = line[i]
			var down: Button = _back_button if i >= line.size() - 2 else _refund_button
			if r < grid.size() - 1:
				down = grid[r + 1][i]
			var up: Button = button if r == 0 else grid[r - 1][i]
			_neighbors(button, line[maxi(i - 1, 0)], line[mini(i + 1, line.size() - 1)], up, down)
	var forks: Array[Button] = grid.back()
	_neighbors(_refund_button, _refund_button, _back_button, forks[0], _refund_button)
	_neighbors(_back_button, _refund_button, _back_button, forks.back(), _back_button)


func _neighbors(from: Button, left: Button, right: Button, up: Button, down: Button) -> void:
	from.focus_neighbor_left = from.get_path_to(left)
	from.focus_neighbor_right = from.get_path_to(right)
	from.focus_neighbor_top = from.get_path_to(up)
	from.focus_neighbor_bottom = from.get_path_to(down)


func _fill(parent: Control, child: Control) -> void:
	parent.add_child(child)
	child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
