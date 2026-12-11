extends "res://ui/menu/demo_entry_button.gd"
## One level in the level select: the dev-arena comic card plus a lock or check mark.
## Locked rows stay focusable (so pad and keyboard can read them) but are disabled.

enum State { OPEN, FINISHED, LOCKED, NOT_BUILT }

const MARK_CENTER_X := 40.0
const CONTENT_LEFT := 66
const COL_BG_LOCKED := Color("1f1a1cf0")
const COL_BORDER_LOCKED := Color("4a4245ff")
const COL_MARK_LOCKED := Color("8d8488")

## Ledger card text (UI labels, not story: reword here).
const LABEL_SALVAGE := "Salvage"
const LABEL_REMNANTS := "Remnants"
const LABEL_SECRETS := "Secrets"
const LABEL_CONTRABAND := "Contraband"
const LABEL_POINT := "Point"
const BADGE_MARK := "◆"
const SEP := " · "
const TICK := " ✓"
const BOX_EMPTY := "▢"
const BOX_FULL := "■"
const PIP_LIT := "●"
const PIP_OFF := "○"
const LABEL_GLOBAL_REMNANTS := "Remnants"
const LABEL_GLOBAL_CONTRABAND := "Contraband"
## Contraband in the whole game: 5 Tool Secrets, the Dump, a 100% Ledger.
const CONTRABAND_TOTAL := 7

## Emitted when the row's Ledger button is pressed (mouse, key or gamepad accept).
signal ledger_requested(level_id: StringName)

const LABEL_LEDGER := "Ledger"

var level_id: StringName
var ledger_button: Button
var state: State = State.LOCKED

var _style_locked: StyleBoxFlat
var _style_locked_focus: StyleBoxFlat
var _content: MarginContainer


func _ready() -> void:
	super()
	_content = get_child(0) as MarginContainer
	_content.add_theme_constant_override("margin_left", CONTENT_LEFT)
	_content.add_theme_constant_override("margin_top", 7)
	_content.add_theme_constant_override("margin_bottom", 7)
	_title_label.uppercase = true
	custom_minimum_size = Vector2(0.0, 66.0)
	_build_ledger_button()
	_apply_state()


## `best_sec` <= 0 means no recorded time; `previous` is the level number to finish first.
func set_level_state(new_state: State, best_sec: float, previous: int) -> void:
	state = new_state
	match state:
		State.FINISHED:
			var tag: String = "BEST %s" % format_time(best_sec) if best_sec > 0.0 else "FINISHED"
			configure(entry_title, tag, "Finished. Play it again to beat your time.", scene_path)
			tooltip_text = ""
		State.OPEN:
			configure(entry_title, "READY", "Not finished yet.", scene_path)
			tooltip_text = ""
		State.NOT_BUILT:
			configure(entry_title, "NOT BUILT YET", "This level is still being made.", scene_path)
			tooltip_text = "Not built yet"
		State.LOCKED:
			var hint: String = "Finish level %d to unlock" % previous
			configure(entry_title, "LOCKED", hint + ".", scene_path)
			tooltip_text = hint
	_apply_state()


## The one-line level card from `Ledger.get_level()` data.
## "Salvage 7/12 · Remnants 3/5 ✓ · Secrets 1/2 · Contraband ▢ · ● Point"
static func format_card(data: Dictionary) -> String:
	var marks: Dictionary = data.get("marks", {})
	var parts: Array[String] = [
		"%s %d/%d%s" % [LABEL_SALVAGE, int(data.get("salvage", 0)), int(data.get("salvage_total", 12)), TICK if marks.get("salvage", false) else ""],
		"%s %d/%d%s" % [LABEL_REMNANTS, int(data.get("remnants", 0)), int(data.get("remnants_total", 5)), TICK if marks.get("remnants", false) else ""],
		"%s %d/%d%s" % [LABEL_SECRETS, int(data.get("secrets", 0)), int(data.get("secrets_total", 2)), TICK if marks.get("secret", false) else ""],
		"%s %s" % [LABEL_CONTRABAND, BOX_FULL if int(data.get("contraband", 0)) > 0 else BOX_EMPTY],
		"%s %s" % [PIP_LIT if data.get("mark_done", false) else PIP_OFF, LABEL_POINT],
	]
	for badge: Variant in data.get("badges", []):
		parts.append("%s %s" % [BADGE_MARK, badge_name(StringName(str(badge)))])
	return SEP.join(parts)


## "Paper Skin" for `paper_skin`: the idea's display name, else its id tidied up.
static func badge_name(id: StringName) -> String:
	var names: Dictionary = {&"dead_weight": "Dead Weight", &"paper_skin": "Paper Skin"}
	return String(names.get(id, String(id).capitalize()))


## "Remnants 8/25 · Contraband 2/7" summed over `Progress.LEVELS`; `ledger` needs `get_level()`.
static func format_global(ledger: Object) -> String:
	var remnants := 0
	var contraband := 0
	for id: StringName in Progress.LEVELS:
		var d: Dictionary = ledger.get_level(id)
		remnants += int(d.get("remnants", 0))
		contraband += int(d.get("contraband", 0))
	return "%s %d/%d%s%s %d/%d" % [LABEL_GLOBAL_REMNANTS, remnants, Progress.LEVELS.size() * 5, SEP, LABEL_GLOBAL_CONTRABAND, contraband, CONTRABAND_TOTAL]


## Shows the card on open or finished rows (locked rows keep their unlock hint).
func set_ledger(data: Dictionary) -> void:
	if state == State.OPEN or state == State.FINISHED:
		var card: Dictionary = data.duplicate()
		var ideas: Node = Engine.get_main_loop().root.get_node_or_null(^"BadIdeas") if Engine.get_main_loop() is SceneTree else null
		if not card.has("badges") and ideas != null and ideas.has_method(&"badges"):
			card["badges"] = ideas.call(&"badges", level_id)
		entry_description = format_card(card)
		if _desc_label != null:
			_desc_label.text = entry_description


## The Ledger button sits inside the row's right edge, beside the card, never in the main column.
func _build_ledger_button() -> void:
	ledger_button = Button.new()
	ledger_button.name = "LedgerButton"
	ledger_button.text = LABEL_LEDGER
	ledger_button.focus_mode = Control.FOCUS_ALL
	ledger_button.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	ledger_button.offset_left = -130.0
	ledger_button.offset_right = -14.0
	ledger_button.offset_top = -19.0
	ledger_button.offset_bottom = 19.0
	ledger_button.pressed.connect(func() -> void: ledger_requested.emit(level_id))
	add_child(ledger_button)


func is_locked() -> bool:
	return state == State.LOCKED or state == State.NOT_BUILT


## Whole seconds as m:ss (161.4 -> "2:41").
static func format_time(seconds: float) -> String:
	var total: int = floori(seconds)
	@warning_ignore("integer_division")
	return "%d:%02d" % [total / 60, total % 60]


func _apply_state() -> void:
	disabled = is_locked()
	if ledger_button != null:
		ledger_button.visible = not disabled
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	if _content != null:
		_content.modulate = Color(1.0, 1.0, 1.0, 0.55) if disabled else Color.WHITE
	_apply_visual_state(has_focus())


func _build_styles() -> void:
	super()
	_style_locked = _make_box(COL_BG_LOCKED, COL_BORDER_LOCKED, 3, 20.0, 4)
	_style_locked_focus = _make_box(COL_BG_LOCKED, COL_BG_ACTIVE, 4, 20.0, 6)


func _apply_visual_state(highlighted: bool) -> void:
	# A locked row never fills red: only a red border shows where focus is.
	super(highlighted and not disabled)
	if _style_locked != null:
		add_theme_stylebox_override("disabled", _style_locked_focus if highlighted else _style_locked)


func _draw() -> void:
	var c := Vector2(MARK_CENTER_X, size.y * 0.5)
	if is_locked():
		draw_arc(c + Vector2(0.0, -4.0), 7.0, PI, TAU, 16, COL_INK, 8.0)
		draw_arc(c + Vector2(0.0, -4.0), 7.0, PI, TAU, 16, COL_MARK_LOCKED, 4.0)
		var body := Rect2(c + Vector2(-12.0, -4.0), Vector2(24.0, 18.0))
		draw_rect(body.grow(2.5), COL_INK)
		draw_rect(body, COL_MARK_LOCKED)
		draw_rect(Rect2(c + Vector2(-2.0, 1.0), Vector2(4.0, 8.0)), COL_INK)
	elif state == State.FINISHED:
		var tick := PackedVector2Array([c + Vector2(-13.0, 0.0), c + Vector2(-4.0, 10.0), c + Vector2(14.0, -11.0)])
		draw_polyline(tick, COL_INK, 11.0)
		draw_polyline(tick, COL_CREAM, 5.0)
	else:
		var play := PackedVector2Array([c + Vector2(-8.0, -11.0), c + Vector2(11.0, 0.0), c + Vector2(-8.0, 11.0)])
		draw_colored_polygon(play, COL_CREAM)
		draw_polyline(play + PackedVector2Array([play[0]]), COL_INK, 3.0)
