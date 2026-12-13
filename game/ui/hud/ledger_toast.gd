class_name LedgerToast
extends CanvasLayer
## Top-left comic toasts for the Ledger (#834): `REMNANT 2/5 — <name>` with NEFER's caption under it,
## `SALVAGE 7/12`, `SECRET 1/2`, `CONTRABAND 2/4`, and `MARK! +1 POINT` when a level's first Mark completes (that
## toast flashes in place of the count it was about). 2.5 s each, at most 2 on screen, the rest queue.
## Held back while an arena fight runs (`arena_started` .. `arena_cleared`, also across a death: the
## arena restarts its fight without a new `arena_started`) and while a story caption shows (same
## corner; the stack never moves into the screen's middle). `player_respawned` drops the stale toasts
## but keeps the fight hold; `boss_defeated` and `level_completed` end any hold (#1550). Off with the
## same option as story captions.

const RemnantCatalog := preload("res://pickups/remnant/remnant_catalog.gd")
## `StoryCaptions.GROUP`: the captions node to hold for.
const CAPTIONS_GROUP := &"story_captions"
const CONTRABAND_TOTAL := preload("res://systems/bad_ideas/bad_ideas.gd").CONTRABAND_TOTAL

const SHOW_SECONDS := 2.5
const MAX_VISIBLE := 2
const MAX_QUEUED := 8
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const MARK_TEXT := "MARK! +1 POINT"
const INK := Color(0.078, 0.063, 0.071, 1)
const PAPER := Color(0.957, 0.925, 0.875, 1)

## Replaceable for tests. `ledger` needs `get_level(level_id) -> Dictionary`; `catalog` is
## `remnant_id -> {name, caption?}` (defaults to the Remnant catalog; an empty or missing caption
## shows the name only).
var ledger: Node = null
var catalog: Dictionary = RemnantCatalog.CATALOG
var settings: Settings = null
## The story captions to hold for (`is_showing() -> bool`); null = the first in `CAPTIONS_GROUP`.
var captions: Node = null

## Entries: { title, caption, level, kind, mark, time_left, panel }.
var _visible: Array[Dictionary] = []
var _queue: Array[Dictionary] = []
var _fights: Dictionary = {}
var _italic: FontVariation

@onready var _root: Control = %Root
@onready var _stack: VBoxContainer = %Stack


func _ready() -> void:
	if ledger == null:
		ledger = get_node_or_null(^"/root/Ledger")
	_italic = FontVariation.new()
	_italic.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.22, 1.0), Vector2.ZERO)
	set_process(false)
	Events.ledger_item_found.connect(_on_item_found)
	Events.ledger_mark_completed.connect(_on_mark_completed)
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.player_respawned.connect(_on_player_respawned)
	Events.boss_defeated.connect(_end_holds)
	Events.level_completed.connect(_on_level_completed)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func _process(delta: float) -> void:
	step(delta)


## Advances every shown toast; `_process` calls it, tests call it directly.
func step(delta: float) -> void:
	for entry: Dictionary in _visible.duplicate():
		entry["time_left"] = float(entry["time_left"]) - delta
		if float(entry["time_left"]) <= 0.0:
			_visible.erase(entry)
			(entry["panel"] as Node).queue_free()
	_release()
	# Keep ticking while only a caption holds the queue, to show it the moment the caption ends.
	if _visible.is_empty() and (_queue.is_empty() or not _fights.is_empty()):
		set_process(false)


func shown_titles() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in _visible:
		out.append(String(entry["title"]))
	return out


func shown_captions() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in _visible:
		out.append(String(entry["caption"]))
	return out


func queued_count() -> int:
	return _queue.size()


func is_held() -> bool:
	return not _fights.is_empty() or _caption_up()


func _caption_up() -> bool:
	var node: Node = captions
	if node == null and is_inside_tree():
		node = get_tree().get_first_node_in_group(CAPTIONS_GROUP)
	return node != null and node.has_method(&"is_showing") and bool(node.call(&"is_showing"))


func _enabled() -> bool:
	var s: Settings = settings if settings != null else Settings.shared()
	return bool(s.get_value(&"story_captions"))


func _on_item_found(level_id: StringName, kind: StringName, item_id: StringName) -> void:
	if not _enabled():
		return
	var level: Dictionary = ledger.get_level(level_id) if ledger != null else {}
	var title := ""
	var caption := ""
	match kind:
		&"remnant":
			var entry: Dictionary = catalog.get(item_id, {})
			var shown_name: String = String(entry.get("name", ""))
			if shown_name == "":
				shown_name = String(item_id)
			title = "REMNANT %d/%d — %s" % [int(level.get("remnants", 0)), int(level.get("remnants_total", 5)), shown_name]
			caption = String(entry.get("caption", ""))
		&"salvage":
			title = "SALVAGE %d/%d" % [int(level.get("salvage", 0)), int(level.get("salvage_total", 12))]
		&"secret":
			title = "SECRET %d/%d" % [int(level.get("secrets", 0)), int(level.get("secrets_total", 2))]
		&"contraband":
			title = "CONTRABAND %d/%d" % [mini(_contraband_found(), CONTRABAND_TOTAL), CONTRABAND_TOTAL]
		_:
			return
	_enqueue({"title": title, "caption": caption, "level": level_id, "kind": kind, "mark": false})


## Contraband found across every level (it unlocks Bad Ideas game-wide, not per level).
func _contraband_found() -> int:
	var found := 0
	for id: String in Ledger.LEVEL_IDS:
		var level: Dictionary = ledger.get_level(StringName(id)) if ledger != null else {}
		found += int(level.get("contraband", 0))
	return found


func _on_mark_completed(level_id: StringName, mark: StringName) -> void:
	if not _enabled() or ledger == null:
		return
	var marks: Dictionary = ledger.get_level(level_id).get("marks", {})
	var done: int = 0
	for v: Variant in marks.values():
		if bool(v):
			done += 1
	if done != 1:
		return  # only the first Mark pays a point
	var kind: StringName = &"remnant" if mark == &"remnants" else mark
	# Turn the newest toast of this level and kind into the flash, shown or still queued.
	for list: Array[Dictionary] in [_queue, _visible]:
		for i: int in range(list.size() - 1, -1, -1):
			var entry: Dictionary = list[i]
			if entry["level"] == level_id and entry["kind"] == kind and not entry["mark"]:
				_make_mark(entry)
				return
	_enqueue({"title": MARK_TEXT, "caption": "", "level": level_id, "kind": kind, "mark": true})


func _make_mark(entry: Dictionary) -> void:
	entry["title"] = MARK_TEXT
	entry["caption"] = ""
	entry["mark"] = true
	if entry.has("panel"):
		entry["time_left"] = SHOW_SECONDS
		_fill(entry)


func _on_arena_started(arena_id: StringName) -> void:
	_fights[arena_id] = true


func _on_arena_cleared(arena_id: StringName) -> void:
	_fights.erase(arena_id)
	_release()


func _on_player_respawned() -> void:
	# The fight goes on (the arena restarts Wave 1 itself): keep its hold, drop what was waiting.
	_queue.clear()
	for entry: Dictionary in _visible:
		(entry["panel"] as Node).queue_free()
	_visible.clear()
	set_process(false)


func _on_level_completed(_level_id: StringName, _time_sec: float) -> void:
	_end_holds()


## The boss is down or the level is done: no fight can still be holding the toasts.
func _end_holds() -> void:
	_fights.clear()
	_release()


func _enqueue(entry: Dictionary) -> void:
	_queue.append(entry)
	while _queue.size() > MAX_QUEUED:
		_queue.pop_front()
	_release()


func _release() -> void:
	while not is_held() and not _queue.is_empty() and _visible.size() < MAX_VISIBLE:
		var entry: Dictionary = _queue.pop_front()
		entry["time_left"] = SHOW_SECONDS
		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry["panel"] = panel
		_stack.add_child(panel)
		_fill(entry)
		_visible.append(entry)
		set_process(true)
	if not _queue.is_empty() and _fights.is_empty() and _caption_up():
		set_process(true)


func _fill(entry: Dictionary) -> void:
	var panel: PanelContainer = entry["panel"]
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	var is_mark: bool = entry["mark"]
	var style := StyleBoxFlat.new()
	# Mark flash: inverted paper panel with a thick ink border (no reserved amber/cyan/red).
	style.bg_color = Color(PAPER, 0.96) if is_mark else Color(INK, 0.92)
	style.border_color = INK if is_mark else PAPER
	style.set_border_width_all(6 if is_mark else 3)
	style.skew = Vector2(0.18, 0.0)
	style.content_margin_left = 22.0
	style.content_margin_right = 20.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 8.0
	style.shadow_color = INK
	style.shadow_size = 3
	panel.add_theme_stylebox_override(&"panel", style)
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override(&"separation", -2)
	panel.add_child(lines)
	var title := Label.new()
	title.name = "Title"
	title.text = entry["title"]
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override(&"font_size", 26)
	title.add_theme_color_override(&"font_color", INK if is_mark else PAPER)
	title.add_theme_color_override(&"font_outline_color", PAPER if is_mark else INK)
	title.add_theme_constant_override(&"outline_size", 6)
	lines.add_child(title)
	if String(entry["caption"]) != "":
		var caption := Label.new()
		caption.name = "Caption"
		caption.text = entry["caption"]
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.custom_minimum_size.x = 360.0
		caption.add_theme_font_override(&"font", _italic)
		caption.add_theme_font_size_override(&"font_size", 18)
		caption.add_theme_color_override(&"font_color", Color(PAPER, 0.85))
		caption.add_theme_color_override(&"font_outline_color", INK)
		caption.add_theme_constant_override(&"outline_size", 4)
		lines.add_child(caption)
	# the blink is a 5 Hz strobe: Reduce flashing (#691) keeps the toast steady (#1599)
	if is_mark and panel.is_inside_tree() and not _reduce_flashing():
		var tween: Tween = panel.create_tween().set_loops(3)
		tween.tween_property(panel, "modulate", Color(0.55, 0.55, 0.55), 0.1)
		tween.tween_property(panel, "modulate", Color.WHITE, 0.1)


func _reduce_flashing() -> bool:
	var s: Settings = settings if settings != null else Settings.shared()
	return s.get_value(&"reduce_flashing") == true


func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor
