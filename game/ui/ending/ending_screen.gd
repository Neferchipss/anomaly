class_name EndingScreen
extends CanvasLayer
## "THE END" card after the boss: NEFER's ending line, best time per level with the total, Credits and
## Main menu. Same pause and mouse handling as `LevelClearScreen`. Instance it once in the boss stage.
## Opens once on `Events.level_completed(&"boss", t)`, never over the death screen.
## In the boss stage the closing cinematic stands in for the card (#2027): the screen opens without
## showing it, and the card is only met by backing out of the credits.

signal opened()
signal closed()
signal main_menu_requested()

const GROUP_END_CARD := LevelClearScreen.GROUP_END_CARD
## The pause menu skips focus-loss and pad-loss pauses while a node here is open (#1549).
const GROUP := &"ending_screen"
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const MAIN_MENU_SCENE_PATH := LevelClearScreen.MAIN_MENU_SCENE_PATH
const CREDITS_SCENE := preload("res://ui/menu/credits_screen.tscn")
const STORY_LINES_PATH := "res://ui/story/story_lines.tres"
const STORY_ID := "ending"
const STORY_PLACEHOLDER := "The pump stopped. They can lie down now."
const FINAL_LEVEL := LevelClearScreen.ENDING_LEVEL
const OPEN_ANIM_S := 0.18
const SLAM_START_SCALE := Vector2(1.35, 1.35)

const COL_INK := Color("141012")
const COL_CREAM := Color("f4ecdf")
const COL_SAND := Color("d2bb8d")
const COL_SUNSET := Color("d96743")
const COL_HIGHLIGHT := Color("b8265a")

## Set false in headless tests so the runner tree is not replaced.
@export var allow_scene_change: bool = true

## What the table reads. Left null it is `Progress.shared()`; tests and proofs set their own.
var progress: Progress
## Where the Ledger strip reads from. Left null it is the `Ledger` autoload; tests set their own.
var ledger: Node = null

## Set before the boss stage completes: the card stays hidden, for the closing cinematic to play over.
var after_cinematic: bool = false

var _is_open: bool = false
var _run_time_s: float = 0.0
var _has_opened: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _has_saved_mouse_mode: bool = false
var _credits: CreditsScreen
## Points paid by the final clear: boss, level and feat (#1655).
var _fresh_skill_points: int = 0

@onready var _root: Control = %Root
@onready var _backdrop: ColorRect = %Backdrop
@onready var _card: PanelContainer = %Card
@onready var _story: Label = %StoryLabel
@onready var _table: VBoxContainer = %Table
@onready var _credits_button: Button = %CreditsButton
@onready var _menu_button: Button = %MainMenuButton
@onready var _hint: Label = %HintLabel
@onready var _strip_label: Label = %LedgerStripLabel
@onready var _skill_points_label: Label = %SkillPointsLabel
## Left null it is `Settings.shared()`; tests set their own before adding the screen.
var settings: Settings
var _hint_device: Node


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if progress == null:
		Progress.shared()  # must be listening so the best time includes this run
	Events.level_completed.connect(_on_level_completed)
	Events.skill_point_awarded.connect(_on_skill_point_awarded)
	if settings == null:
		settings = Settings.shared()
	_hint_device = MenuHints.track(self, settings, _refresh_hint)
	_refresh_hint(false)
	_credits_button.pressed.connect(open_credits)
	_menu_button.pressed.connect(go_to_main_menu)
	add_to_group(GROUP_END_CARD)
	UiSfx.hook(self)
	for button: Button in _buttons():
		# Godot draws "focus" over the text, so the focused look is swapped into "normal".
		var focused := button.get_theme_stylebox(&"hover").duplicate() as StyleBoxFlat
		focused.border_width_left = 10
		button.set_meta(&"focused", focused)
		button.set_meta(&"normal", button.get_theme_stylebox(&"normal"))
		button.focus_entered.connect(_style_button.bind(button, &"focused"))
		button.focus_exited.connect(_style_button.bind(button, &"normal"))
		button.mouse_entered.connect(_on_button_mouse_entered.bind(button))
	_story.text = _story_text()
	_credits = CREDITS_SCENE.instantiate() as CreditsScreen
	add_child(_credits)
	_credits.closed.connect(_on_credits_closed)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_root.visible = false


func _exit_tree() -> void:
	if not _is_open:
		return
	_is_open = false
	get_tree().paused = false
	if _has_saved_mouse_mode:
		Input.mouse_mode = _previous_mouse_mode


func _refresh_hint(gamepad: bool) -> void:
	_hint.text = MenuHints.line([[&"ui_accept", "SELECT"], [[&"ui_up", &"ui_down"], "NAVIGATE"]], gamepad)


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	var in_credits: bool = _credits.visible
	# The pause menu must not open over the screen; on the credits these keys go back.
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if in_credits:
			_credits.close()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var pad := event as InputEventJoypadButton
	# Pad B is not on `ui_cancel` here, so the credits would have no way back on a controller.
	if in_credits and pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		_credits.close()
		return
	# Controller mappings without A on `ui_accept` still work (as on the death screen).
	if pad != null and pad.pressed and pad.button_index == JOY_BUTTON_A and not InputMap.event_is_action(event, &"ui_accept"):
		var target := focused as Button
		if target != null and (target == _credits.get_back_button() or _buttons().has(target)):
			get_viewport().set_input_as_handled()
			target.pressed.emit()
			return
	if in_credits:
		return  # The credits page scrolls itself.
	var ours: bool = focused is Button and _buttons().has(focused)
	var up: bool = event.is_action_pressed(&"ui_up") or (event is InputEventKey and event.is_action_pressed(&"move_forward"))
	var down: bool = event.is_action_pressed(&"ui_down") or (event is InputEventKey and event.is_action_pressed(&"move_back"))
	# A stick reports all the way along its travel: one push is one step.
	if event is InputEventJoypadMotion:
		up = up and Input.is_action_just_pressed(&"ui_up")
		down = down and Input.is_action_just_pressed(&"ui_down")
	if pad != null and pad.pressed:
		up = up or pad.button_index == JOY_BUTTON_DPAD_UP
		down = down or pad.button_index == JOY_BUTTON_DPAD_DOWN
	if up or down:
		# Two buttons: either direction goes to the other one.
		if ours and focused == _credits_button:
			_menu_button.grab_focus()
		else:
			_credits_button.grab_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept") and not ours:
		_credits_button.grab_focus()
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _is_open


func open(time_sec: float) -> void:
	if _has_opened or _death_screen_up():
		return
	_has_opened = true
	_is_open = true
	_previous_mouse_mode = Input.mouse_mode
	_has_saved_mouse_mode = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_run_time_s = time_sec
	_fill_table(time_sec)
	_show_rewards()
	if after_cinematic:
		(%TitleLabel as Label).text = "DEMO FINISHED"
		_story.text = "Thanks for playing"
	else:
		_root.visible = true
		_credits_button.grab_focus()
		_play_slam()
	opened.emit()


## This run's results in one line, for the closing cinematic.
func results_line() -> String:
	var save: Progress = progress if progress != null else Progress.shared()
	var parts: PackedStringArray = ["This run %s" % LevelClearScreen.format_time(_run_time_s)]
	if total_time(save) != Progress.NO_TIME:
		parts.append("Total %s" % LevelClearScreen.format_time(total_time(save)))
	if _fresh_skill_points > 0:
		parts.append(LevelClearScreen.points_text(_fresh_skill_points))
	return "   ·   ".join(parts)


func open_credits() -> void:
	if not _is_open:
		return
	_root.visible = false
	_credits.open()


func get_credits_screen() -> CreditsScreen:
	return _credits


func go_to_main_menu() -> void:
	if not _is_open:
		return
	main_menu_requested.emit()
	_is_open = false
	# Do not restore a captured mouse when the old level is torn down.
	_has_saved_mouse_mode = false
	_root.visible = false
	get_tree().paused = false
	closed.emit()
	if allow_scene_change:
		SceneLoader.go(MAIN_MENU_SCENE_PATH)


## Sum of all the best times, or `Progress.NO_TIME` while any level is unfinished.
static func total_time(save: Progress) -> float:
	var total: float = 0.0
	for id: StringName in Progress.LEVELS:
		var best: float = save.best_time(id)
		if best == Progress.NO_TIME:
			return Progress.NO_TIME
		total += best
	return total


func apply_viewport_size(view: Vector2) -> void:
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor


func _fill_table(run_time_sec: float) -> void:
	var save: Progress = progress if progress != null else Progress.shared()
	for child: Node in _table.get_children():
		_table.remove_child(child)
		child.queue_free()
	_add_row("Header", "LEVEL", "THIS RUN", "BEST TIME", COL_SAND, 14)
	for i: int in range(Progress.LEVELS.size()):
		var id: StringName = Progress.LEVELS[i]
		var final_level: bool = id == FINAL_LEVEL
		_add_row(
			"Row_%s" % id,
			"%d  %s" % [i + 1, String(LevelClearScreen.LEVEL_NAMES[id]).to_upper()],
			LevelClearScreen.format_time(run_time_sec) if final_level else "",
			LevelClearScreen.format_time(save.best_time(id)),
			COL_CREAM, 21, final_level,
		)
	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = COL_SAND
	rule.custom_minimum_size = Vector2(0, 3)
	_table.add_child(rule)
	_add_row("Total", "TOTAL", "", LevelClearScreen.format_time(total_time(save)), COL_SUNSET, 27)


## The boss has no Ledger page, so only the points it paid show (a final level with one shows its result too): no Level Clear card opens for it.
func _show_rewards() -> void:
	var source: Node = ledger if ledger != null else get_node_or_null(^"/root/Ledger")
	_strip_label.visible = source != null and Ledger.LEVEL_IDS.has(String(FINAL_LEVEL))
	if _strip_label.visible:
		_strip_label.text = LevelClearScreen.strip_text(source.call(&"get_level", FINAL_LEVEL))
	_skill_points_label.visible = _fresh_skill_points > 0
	_skill_points_label.text = LevelClearScreen.points_text(_fresh_skill_points)


func _on_skill_point_awarded(source_id: StringName, amount: int) -> void:
	var source: String = String(source_id)
	if source == "boss_clear" or source.begins_with("level:") or source.begins_with("feat:"):
		_fresh_skill_points += amount


func _add_row(row_name: String, title: String, run: String, best: String, color: Color, font_size: int, highlighted: bool = false) -> void:
	var panel := PanelContainer.new()
	panel.name = row_name
	var box := StyleBoxFlat.new()
	box.bg_color = COL_HIGHLIGHT if highlighted else Color(0, 0, 0, 0)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 2.0
	panel.add_theme_stylebox_override(&"panel", box)
	var line := HBoxContainer.new()
	line.name = "Line"
	panel.add_child(line)
	_add_cell(line, "Name", title, color, font_size, 0)
	_add_cell(line, "Run", run, color, font_size, 120)
	_add_cell(line, "Best", best, color, font_size, 130)
	_table.add_child(panel)


## `width` 0 is the stretching name column; the time columns are right-aligned.
func _add_cell(line: HBoxContainer, cell_name: String, text: String, color: Color, font_size: int, width: int) -> void:
	var label := Label.new()
	label.name = cell_name
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", COL_INK)
	label.add_theme_constant_override(&"outline_size", 5)
	if width == 0:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		label.custom_minimum_size = Vector2(width, 0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(label)


func _story_text() -> String:
	if ResourceLoader.exists(STORY_LINES_PATH):
		var lines := load(STORY_LINES_PATH) as StoryLines
		if lines != null:
			return lines.text_for(STORY_ID, STORY_PLACEHOLDER)
	return STORY_PLACEHOLDER


func _fit_to_viewport() -> void:
	apply_viewport_size(get_viewport().get_visible_rect().size)


func _death_screen_up() -> bool:
	for node: Node in get_tree().get_nodes_in_group(LevelClearScreen.GROUP_DEATH_SCREEN):
		if node.has_method(&"is_open") and node.call(&"is_open"):
			return true
	return false


func _buttons() -> Array[Button]:
	return [_credits_button, _menu_button]


## The card drops in oversized and hits the page.
func _play_slam() -> void:
	_card.pivot_offset = _card.get_combined_minimum_size() * 0.5
	_card.scale = SLAM_START_SCALE
	_card.modulate.a = 0.0
	_backdrop.modulate.a = 0.0
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	tween.tween_property(_card, ^"scale", Vector2.ONE, OPEN_ANIM_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_card, ^"modulate:a", 1.0, OPEN_ANIM_S * 0.5)
	tween.tween_property(_backdrop, ^"modulate:a", 1.0, OPEN_ANIM_S)


func _style_button(button: Button, style: StringName) -> void:
	button.add_theme_stylebox_override(&"normal", button.get_meta(style) as StyleBox)


func _on_button_mouse_entered(button: Button) -> void:
	if _is_open:
		button.grab_focus()


func _on_credits_closed() -> void:
	if not _is_open:
		return
	_root.visible = true
	_credits_button.grab_focus()


func _on_level_completed(level_id: StringName, time_sec: float) -> void:
	if level_id != FINAL_LEVEL:
		return
	# Deferred so Progress has saved this run whichever of us connected first.
	open.call_deferred(time_sec)
