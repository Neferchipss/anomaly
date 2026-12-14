extends "res://ui/menu/demo_entry_button.gd"
## One level in the level select: the dev-arena comic card plus a lock or check mark.
## Locked rows stay focusable (so pad and keyboard can read them) but are disabled.

enum State { OPEN, FINISHED, LOCKED, NOT_BUILT }

## The picture of the level, left on the plate (16:9), with the lock or the check mark on it (#2034).
const PICTURE_SIZE := Vector2(128.0, 72.0)
const PICTURE_LEFT := 16.0
const CONTENT_LEFT := 166
const ROW_HEIGHT := 110.0
const TITLE_FONT_SIZE := 18
const DESC_FONT_SIZE := 13
const DESC_MAX_LINES := 2
const COL_MARK_LOCKED := Color("8d8488")
const COL_PICTURE_LOCKED := Color(0.3, 0.27, 0.29)
const COL_PICTURE_EMPTY := Color(0.16, 0.1, 0.13)
const COL_BADGE := Color(0.078, 0.063, 0.071, 0.88)
const THEME := preload("res://ui/kit/deadpump_theme.tres")

## Ledger card text (UI labels, not story: reword here).
const LABEL_SALVAGE := "Salvage"
const LABEL_REMNANTS := "Remnants"
const LABEL_SECRETS := "Secrets"
const LABEL_CONTRABAND := "Contraband"
const LABEL_POINT := "Point"
const BADGE_MARK := "◆"
const SEP := " · "
const NBSP := "\u00A0"
const TICK := " ✓"
const BOX_EMPTY := "▢"
const BOX_FULL := "■"
const PIP_LIT := "●"
const PIP_OFF := "○"
const LABEL_GLOBAL_REMNANTS := "Remnants"
const LABEL_GLOBAL_CONTRABAND := "Contraband"
## The Contraband that unlocks every Bad Idea; the global line never counts past it (old saves can).
const CONTRABAND_TOTAL := preload("res://systems/bad_ideas/bad_ideas.gd").CONTRABAND_TOTAL

## Emitted when the row's Ledger button is pressed (mouse, key or gamepad accept).
signal ledger_requested(level_id: StringName)

const LABEL_LEDGER := "Ledger"
const LABEL_BAD_IDEAS := "Bad Ideas"
const BadIdeasPanelScript := preload("res://ui/bad_ideas/bad_ideas_panel.gd")
## The Ledger button sits on its own line along the bottom of the card, below the text (title line plus
## two lines of the Ledger card, #2126), so it never covers the title, the READY / BEST tag or the card;
## with Bad Ideas showing, that button sits right beside it.
## Offsets are from the row's bottom right corner.
const PAIR_TOP := -26.0
const PAIR_BOTTOM := -4.0
const PAIR_FONT_SIZE := 13
const LEDGER_PAIR_X := Vector2(-244.0, -148.0)
const BAD_IDEAS_X := Vector2(-140.0, -16.0)

var level_id: StringName
var ledger_button: Button
## Opens the Bad Ideas card; only visible on a finished level with something unlocked.
var bad_ideas_button: Button
## Which BadIdeas node to read. Null = the `BadIdeas` autoload (tests set their own).
var bad_ideas: Node
var state: State = State.LOCKED

var _style_locked: StyleBoxFlat
var _style_locked_focus: StyleBoxFlat
var _content: MarginContainer
var _plate := PlateArt.new()
var _picture: Texture2D


func _ready() -> void:
	super()
	theme = THEME
	_plate.plate_seed = get_index() + 1
	add_child(_plate, false, Node.INTERNAL_MODE_FRONT)
	_content = get_child(0) as MarginContainer
	_content.add_theme_constant_override("margin_left", CONTENT_LEFT)
	_content.add_theme_constant_override("margin_top", 8)
	_content.add_theme_constant_override("margin_bottom", 10)
	_title_label.uppercase = true
	# Plate lettering: the stencil, in ink. The longest level name must end before the tag.
	_title_label.label_settings.font = PlateArt.STENCIL
	_title_label.label_settings.font_size = TITLE_FONT_SIZE
	_title_label.label_settings.outline_size = 0
	_title_label.label_settings.font_color = PlateArt.INK
	_desc_label.label_settings.font_size = DESC_FONT_SIZE
	# The card is long (five counts and two badges): it wraps onto a second line instead of being cut off.
	_desc_label.clip_text = false
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.max_lines_visible = DESC_MAX_LINES
	_desc_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_desc_label.label_settings.outline_size = 0
	_tag_label.label_settings.outline_size = 0
	_tag_label.label_settings.font_color = PlateArt.CREAM
	custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	var number: int = Progress.LEVELS.find(level_id) + 1
	var path: String = LoadingScreen.picture_path(number) if number > 0 else ""
	_picture = load(path) as Texture2D if path != "" else null
	_build_ledger_button()
	_build_bad_ideas_button()
	var source: Node = _bad_ideas_source()
	if source != null and source.has_signal(&"changed") and not source.is_connected(&"changed", _apply_state):
		source.connect(&"changed", _apply_state)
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


## The card with each entry held together, so the line breaks fall between entries, never inside one.
static func wrappable(card: String) -> String:
	var parts: PackedStringArray = card.split(SEP)
	for i: int in range(parts.size()):
		parts[i] = parts[i].replace(" ", NBSP)
	return SEP.join(parts)


## "Paper Skin" for `paper_skin`: the idea's display name, else its id tidied up.
static func badge_name(id: StringName) -> String:
	var names: Dictionary = {&"dead_weight": "Dead Weight", &"paper_skin": "Paper Skin"}
	return String(names.get(id, String(id).capitalize()))


static func remnant_total() -> int:
	var total := 0
	for id: String in Ledger.LEVEL_IDS:
		total += int(Ledger.totals(StringName(id))["remnants"])
	return total


## "Remnants 3/8 · Contraband 2/7" summed over `Ledger.LEVEL_IDS`; `ledger` needs `get_level()`.
static func format_global(ledger: Object) -> String:
	var remnants := 0
	var contraband := 0
	for id: String in Ledger.LEVEL_IDS:
		var d: Dictionary = ledger.get_level(StringName(id))
		remnants += int(d.get("remnants", 0))
		contraband += int(d.get("contraband", 0))
	return "%s %d/%d%s%s %d/%d" % [LABEL_GLOBAL_REMNANTS, remnants, remnant_total(), SEP, LABEL_GLOBAL_CONTRABAND, mini(contraband, CONTRABAND_TOTAL), CONTRABAND_TOTAL]


## Shows the card on open or finished rows (locked rows keep their unlock hint).
func set_ledger(data: Dictionary) -> void:
	if has_ledger_page() and (state == State.OPEN or state == State.FINISHED):
		var card: Dictionary = data.duplicate()
		var ideas: Node = _bad_ideas_source()
		if not card.has("badges") and ideas != null and ideas.has_method(&"badges"):
			card["badges"] = ideas.call(&"badges", level_id)
		entry_description = format_card(card)
		if _desc_label != null:
			_desc_label.text = wrappable(entry_description)


## The boss has no Ledger page: no card and no Ledger button on its row.
func has_ledger_page() -> bool:
	return Ledger.LEVEL_IDS.has(String(level_id))


## A small rust plate on the card's bottom line, `x` = left and right offsets from the card's right edge.
func _small_plate(node_name: String, label: String, x: Vector2) -> MetalPlate:
	var plate := MetalPlate.new()
	plate.name = node_name
	plate.text = label
	plate.kind = "rust"
	plate.focus_mode = Control.FOCUS_ALL
	plate.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	plate.offset_left = x.x
	plate.offset_right = x.y
	plate.offset_top = PAIR_TOP
	plate.offset_bottom = PAIR_BOTTOM
	plate.add_theme_font_size_override("font_size", PAIR_FONT_SIZE)
	# The kit's text margins are for big plates: this one is a strip.
	var box := StyleBoxEmpty.new()
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 2.0
	for style: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		plate.add_theme_stylebox_override(style, box)
	add_child(plate)
	return plate


## The Ledger button sits on the card's bottom line, whether or not Bad Ideas shows.
func _build_ledger_button() -> void:
	ledger_button = _small_plate("LedgerButton", LABEL_LEDGER, LEDGER_PAIR_X)
	ledger_button.pressed.connect(func() -> void: ledger_requested.emit(level_id))


## Sits right of the Ledger button on the title line; pad and keys
## reach it with "right" from the Ledger button.
func _build_bad_ideas_button() -> void:
	bad_ideas_button = _small_plate("BadIdeasButton", LABEL_BAD_IDEAS, BAD_IDEAS_X)
	# The menu wires the Ledger button's up, down and left; "right" reaches this button.
	ledger_button.focus_neighbor_right = ledger_button.get_path_to(bad_ideas_button)
	bad_ideas_button.focus_neighbor_left = bad_ideas_button.get_path_to(ledger_button)
	bad_ideas_button.focus_neighbor_right = bad_ideas_button.get_path_to(bad_ideas_button)
	bad_ideas_button.visible = false
	bad_ideas_button.pressed.connect(open_bad_ideas)


func _bad_ideas_source() -> Node:
	if bad_ideas != null:
		return bad_ideas
	return Engine.get_main_loop().root.get_node_or_null("BadIdeas") if Engine.get_main_loop() is SceneTree else null


## True on a finished level when at least one Bad Idea is unlocked.
func bad_ideas_available() -> bool:
	if state != State.FINISHED:
		return false
	var source: Node = _bad_ideas_source()
	if source == null:
		return false
	for id: StringName in source.get(&"IDS"):
		if bool(source.call(&"unlocked", id)):
			return true
	return false


## Opens the Bad Ideas card for this level; closing it puts focus back on this row's button.
func open_bad_ideas() -> void:
	var panel: Control = BadIdeasPanelScript.new()
	panel.set("bad_ideas", bad_ideas)
	get_tree().root.add_child(panel)
	panel.connect(&"closed", _on_bad_ideas_closed.bind(panel))
	panel.call(&"open", level_id, entry_title)


func _on_bad_ideas_closed(panel: Control) -> void:
	if is_instance_valid(panel):
		panel.get_parent().remove_child(panel)
		panel.queue_free()
	if bad_ideas_button != null and bad_ideas_button.is_visible_in_tree():
		bad_ideas_button.grab_focus()
	elif ledger_button != null and ledger_button.is_visible_in_tree():
		ledger_button.grab_focus()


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
		ledger_button.visible = not disabled and has_ledger_page()
	if bad_ideas_button != null:
		bad_ideas_button.visible = bad_ideas_available()
		if ledger_button != null:
			ledger_button.add_theme_font_size_override("font_size", PAIR_FONT_SIZE)
			ledger_button.offset_left = LEDGER_PAIR_X.x
			ledger_button.offset_right = LEDGER_PAIR_X.y
			ledger_button.offset_top = PAIR_TOP
			ledger_button.offset_bottom = PAIR_BOTTOM
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	_apply_visual_state(has_focus())


## The kit's plate draws the card, so the comic boxes are blank (they only keep the text margins).
func _build_styles() -> void:
	super()
	var blank := StyleBoxFlat.new()
	blank.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	blank.content_margin_left = 20.0
	blank.content_margin_right = 18.0
	_style_idle = blank
	_style_active = blank
	_style_pressed = blank
	_style_locked = blank
	_style_locked_focus = blank
	for style: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		add_theme_stylebox_override(style, blank)


## Steel at rest, shut when locked, powered and glowing on the one that has focus.
func _apply_visual_state(highlighted: bool) -> void:
	super(highlighted and not disabled)
	if _plate == null or _desc_label == null:
		return
	var kind: StringName = &"shut" if is_locked() else (&"powered" if highlighted else &"steel")
	var ink: Color = PlateArt.TEXT.get(kind, PlateArt.INK)
	_plate.kind = kind
	_plate.glow = highlighted
	_title_label.label_settings.font_color = ink
	_desc_label.label_settings.font_color = ink
	_badge_style.bg_color = COL_BADGE
	_badge_style.border_color = Color(PlateArt.CREAM, 0.8)
	_badge_style.set_border_width_all(1)
	_badge_style.skew = Vector2.ZERO


func _picture_rect() -> Rect2:
	return Rect2(Vector2(PICTURE_LEFT, (size.y - PICTURE_SIZE.y) * 0.5), PICTURE_SIZE)


func _draw() -> void:
	var window: Rect2 = _picture_rect()
	draw_rect(window.grow(3.0), PlateArt.INK)
	if _picture != null:
		draw_texture_rect(_picture, window, false, COL_PICTURE_LOCKED if is_locked() else Color.WHITE)
	else:
		draw_rect(window, COL_PICTURE_EMPTY)
	var c: Vector2 = window.get_center()
	if is_locked():
		draw_arc(c + Vector2(0.0, -4.0), 9.0, PI, TAU, 16, PlateArt.INK, 9.0)
		draw_arc(c + Vector2(0.0, -4.0), 9.0, PI, TAU, 16, COL_MARK_LOCKED, 4.0)
		var body := Rect2(c + Vector2(-15.0, -4.0), Vector2(30.0, 22.0))
		draw_rect(body.grow(2.5), PlateArt.INK)
		draw_rect(body, COL_MARK_LOCKED)
		draw_rect(Rect2(c + Vector2(-2.5, 2.0), Vector2(5.0, 9.0)), PlateArt.INK)
	elif state == State.FINISHED:
		var corner: Vector2 = window.end - Vector2(18.0, 16.0)
		draw_circle(corner, 13.0, PlateArt.INK)
		var tick := PackedVector2Array([corner + Vector2(-6.5, 0.0), corner + Vector2(-2.0, 5.0), corner + Vector2(7.0, -5.5)])
		draw_polyline(tick, PlateArt.CREAM, 3.5)
