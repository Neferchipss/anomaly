extends "res://ui/menu/demo_entry_button.gd"
## One level in the level select: the dev-arena comic card plus a lock or check mark.
## Locked rows stay focusable (so pad and keyboard can read them) but are disabled.

enum State { OPEN, FINISHED, LOCKED, NOT_BUILT }

const MARK_CENTER_X := 40.0
const CONTENT_LEFT := 66
const COL_BG_LOCKED := Color("1f1a1cf0")
const COL_BORDER_LOCKED := Color("4a4245ff")
const COL_MARK_LOCKED := Color("8d8488")

var level_id: StringName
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


func is_locked() -> bool:
	return state == State.LOCKED or state == State.NOT_BUILT


## Whole seconds as m:ss (161.4 -> "2:41").
static func format_time(seconds: float) -> String:
	var total: int = floori(seconds)
	@warning_ignore("integer_division")
	return "%d:%02d" % [total / 60, total % 60]


func _apply_state() -> void:
	disabled = is_locked()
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
