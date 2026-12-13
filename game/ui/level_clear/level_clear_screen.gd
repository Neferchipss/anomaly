class_name LevelClearScreen
extends CanvasLayer
## Comic "LEVEL CLEAR" card, same pause and mouse handling as `DeathScreen`.
## Instance it in a level. Opens on `Events.level_completed`, never over the death screen.

signal opened()
signal closed()
signal main_menu_requested()
signal next_level_requested(scene_path: String)

const GROUP_END_CARD := &"end_card"

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const MAIN_MENU_SCENE_PATH := "res://ui/menu/main_menu.tscn"
const GROUP_DEATH_SCREEN := &"death_screen"
const LEVEL_NAMES: Dictionary[StringName, String] = {
	&"level_1": "Abandoned Outskirts",
	&"level_2": "Outpost 1",
	&"level_3": "The Street",
	&"level_4": "Outpost 2",
	&"level_5": "Inside the Factory",
}
## Level id -> entry scene of the level after it. `ENDING_LEVEL` has no entry.
const NEXT_LEVEL_SCENES: Dictionary[StringName, String] = {
	&"level_1": "res://levels/level2/level_2.tscn",
	&"level_2": "res://levels/level3/level_3.tscn",
	&"level_3": "res://levels/level4/level_4.tscn",
	&"level_4": "res://levels/level5/level_5.tscn",
}
## The last level ends on its own ending screen, so it opens no card.
const ENDING_LEVEL := &"level_5"
const UPGRADES_SCENE_PATH := "res://ui/skills/upgrades_screen.tscn"
const COMING_SOON_TEXT := "NEXT LEVEL · COMING SOON"
const OPEN_ANIM_S := 0.18
const SLAM_START_SCALE := Vector2(1.35, 1.35)
## The Ledger strip types in over this long at most (D-006 C §6: the whole card is done in 5 s).
const STRIP_ANIM_S := 1.5
## Gap between the counting ticks while the strip types in.
const TALLY_TICK_S := 0.09
## The NEW BEST stamp lands after the sting's first hit.
const NEW_BEST_DELAY_S := 0.8
const TICK := "✓"

## Set false in headless tests so the runner tree is not replaced.
@export var allow_scene_change: bool = true
## Decides whether a next-level scene can be offered. Tests swap it.
var scene_exists: Callable = ResourceLoader.exists

var _is_open: bool = false
var _next_scene: String = ""
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _has_saved_mouse_mode: bool = false
## Scene the Upgrades button opens (tests swap in a stand-in).
var upgrades_scene_path: String = UPGRADES_SCENE_PATH
## Where the strip reads Marks from (tests swap in a private `Ledger`).
var ledger: Node = null
## `fun:<level_id>` sources paid since the last card; the "earned" line shows once per payment.
var _fresh_points: Dictionary = {}
## `level:` and `feat:` points paid since the last card (#1655).
var _fresh_skill_points: int = 0
var _strip_tween: Tween = null
var _tally_tween: Tween = null
## The Upgrades screen while it is open over the card.
var _upgrades: Node = null

@onready var _root: Control = %Root
@onready var _hint_label: Label = %HintLabel
@onready var _backdrop: ColorRect = %Backdrop
@onready var _card: PanelContainer = %Card
@onready var _level_name: Label = %LevelNameLabel
@onready var _time: Label = %TimeLabel
@onready var _best: Label = %BestLabel
@onready var _new_best: Label = %NewBestLabel
@onready var _next_button: Button = %NextLevelButton
@onready var _upgrades_button: Button = %UpgradesButton
@onready var _menu_button: Button = %MainMenuButton
@onready var _strip: Control = %LedgerStrip
@onready var _marks_label: Label = %MarksLabel
@onready var _point_label: Label = %PointLabel
@onready var _skill_points_label: Label = %SkillPointsLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Progress.shared()  # must be listening so the best time includes this run
	Events.level_completed.connect(_on_level_completed)
	Events.skill_point_awarded.connect(_on_skill_point_awarded)
	_next_button.pressed.connect(go_to_next_level)
	InputGlyphs.watch(self, refresh_hint)
	refresh_hint()
	_upgrades_button.pressed.connect(open_upgrades)
	_menu_button.pressed.connect(go_to_main_menu)
	for button: Button in _buttons():
		# Godot draws "focus" over the text, so the focused look is swapped into "normal".
		var focused := button.get_theme_stylebox(&"hover").duplicate() as StyleBoxFlat
		focused.border_width_left = 10
		button.set_meta(&"focused", focused)
		button.set_meta(&"normal", button.get_theme_stylebox(&"normal"))
		button.focus_entered.connect(_style_button.bind(button, &"focused"))
		button.focus_exited.connect(_style_button.bind(button, &"normal"))
		button.mouse_entered.connect(_on_button_mouse_entered.bind(button))
	add_to_group(GROUP_END_CARD)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_root.visible = false
	UiSfx.hook(self)


func _exit_tree() -> void:
	if not _is_open:
		return
	_is_open = false
	get_tree().paused = false
	if _has_saved_mouse_mode:
		Input.mouse_mode = _previous_mouse_mode


func _input(event: InputEvent) -> void:
	# The Upgrades screen over the card moves its own focus and handles its own buttons.
	if not _is_open or is_instance_valid(_upgrades):
		return
	# The pause menu must not open over the card.
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	# Any confirm shows the whole strip at once; the event still reaches the buttons.
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_select") or (event is InputEventJoypadButton and event.pressed):
		skip_strip()
	var focused: Control = get_viewport().gui_get_focus_owner()
	var ours: bool = focused is Button and _buttons().has(focused)
	var up: bool = event.is_action_pressed(&"ui_up") or (event is InputEventKey and event.is_action_pressed(&"move_forward"))
	var down: bool = event.is_action_pressed(&"ui_down") or (event is InputEventKey and event.is_action_pressed(&"move_back"))
	# A stick reports all the way along its travel: one push is one step.
	if event is InputEventJoypadMotion:
		up = up and Input.is_action_just_pressed(&"ui_up")
		down = down and Input.is_action_just_pressed(&"ui_down")
	# Controller mappings without A / D-pad on the ui_* actions still work (as on the death screen).
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed:
		up = up or pad.button_index == JOY_BUTTON_DPAD_UP
		down = down or pad.button_index == JOY_BUTTON_DPAD_DOWN
		if pad.button_index == JOY_BUTTON_A and ours and not InputMap.event_is_action(event, &"ui_accept"):
			get_viewport().set_input_as_handled()
			(focused as Button).pressed.emit()
			return
	if up or down:
		if not ours:
			_focus_first()
		else:
			_focus_step(focused as Button, 1 if down else -1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept") and not ours:
		_focus_first()
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _is_open


func open(level_id: StringName, time_sec: float) -> void:
	if _is_open or level_id == ENDING_LEVEL or _death_screen_up():
		return
	_is_open = true
	UiSfx.play(&"level_clear_sting")
	_previous_mouse_mode = Input.mouse_mode
	_has_saved_mouse_mode = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var best: float = Progress.shared().best_time(level_id)
	_level_name.text = String(LEVEL_NAMES.get(level_id, String(level_id).capitalize())).to_upper()
	_time.text = format_time(time_sec)
	_best.text = format_time(best)
	_new_best.visible = time_sec > 0.0 and best != Progress.NO_TIME and time_sec <= best

	_next_scene = NEXT_LEVEL_SCENES.get(level_id, "")
	# Only offered once its scene file exists, so Levels 4 and 5 light up when they merge.
	if not _next_scene.is_empty() and not bool(scene_exists.call(_next_scene)):
		_next_scene = ""
	_next_button.disabled = _next_scene.is_empty()
	_next_button.focus_mode = Control.FOCUS_NONE if _next_button.disabled else Control.FOCUS_ALL
	_next_button.text = COMING_SOON_TEXT if _next_button.disabled else "NEXT LEVEL"
	_upgrades_button.disabled = not ResourceLoader.exists(upgrades_scene_path)
	_upgrades_button.focus_mode = Control.FOCUS_NONE if _upgrades_button.disabled else Control.FOCUS_ALL

	_show_strip(level_id)
	_skill_points_label.visible = _fresh_skill_points > 0
	_skill_points_label.text = points_text(_fresh_skill_points)
	_fresh_skill_points = 0
	_root.visible = true
	_focus_first()
	_play_slam()
	if _new_best.visible:
		var stamp: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		stamp.tween_callback(UiSfx.play.bind(&"new_best")).set_delay(NEW_BEST_DELAY_S)
	opened.emit()


## Shows the whole Ledger strip now (confirm / skip).
func skip_strip() -> void:
	if _strip_tween != null and _strip_tween.is_valid():
		_strip_tween.kill()
	_strip_tween = null
	if _tally_tween != null and _tally_tween.is_valid():
		_tally_tween.kill()
	_tally_tween = null
	_marks_label.visible_ratio = 1.0
	_point_label.visible_ratio = 1.0


## `Salvage 10/12 ✓ · Remnants 2/5 · Secrets 1/2 ✓`
static func strip_text(info: Dictionary) -> String:
	var marks: Dictionary = info.get("marks", {})
	return "Salvage %d/%d%s · Remnants %d/%d%s · Secrets %d/%d%s" % [
		info["salvage"], info["salvage_total"], _tick(marks.get("salvage", false)),
		info["remnants"], info["remnants_total"], _tick(marks.get("remnants", false)),
		info["secrets"], info["secrets_total"], _tick(marks.get("secret", false)),
	]


## `+2 skill points: Upgrades`
static func points_text(amount: int) -> String:
	return "+%d skill point%s: Upgrades" % [amount, "" if amount == 1 else "s"]


static func _tick(done: bool) -> String:
	return " " + TICK if done else ""


func go_to_next_level() -> void:
	if not _is_open or _next_scene.is_empty():
		return
	next_level_requested.emit(_next_scene)
	_leave(_next_scene)


## Opens the Upgrades screen over the card (once `ui/skills/upgrades_screen.tscn` exists).
func open_upgrades() -> Node:
	if not _is_open or not ResourceLoader.exists(upgrades_scene_path):
		return null
	var packed := load(upgrades_scene_path) as PackedScene
	if packed == null:
		return null
	var screen: Node = packed.instantiate()
	add_child(screen)
	# Its own layer (21) is under this card's.
	if screen is CanvasLayer:
		(screen as CanvasLayer).layer = layer + 1
	# The Upgrades screen builds itself hidden and only shows on open().
	if screen.has_method(&"open"):
		screen.call(&"open")
	if screen.has_signal(&"closed"):
		_upgrades = screen
		screen.connect(&"closed", func() -> void:
			_upgrades = null
			screen.queue_free()
			_upgrades_button.grab_focus())
	return screen


func go_to_main_menu() -> void:
	if not _is_open:
		return
	main_menu_requested.emit()
	_leave(MAIN_MENU_SCENE_PATH)


## `m:ss`, or dashes when there is no time.
static func format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--:--"
	var whole: int = int(seconds)
	return "%d:%02d" % [floori(whole / 60.0), whole % 60]


func apply_viewport_size(view: Vector2) -> void:
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor


func _show_strip(level_id: StringName) -> void:
	skip_strip()
	var source := StringName("fun:" + String(level_id))
	var earned_now: bool = _fresh_points.has(source)
	_fresh_points.erase(source)
	var source_ledger: Node = ledger if ledger != null else get_node_or_null(^"/root/Ledger")
	var info: Dictionary = source_ledger.call(&"get_level", level_id) if source_ledger != null else {}
	var any_mark: bool = bool(info.get("mark_done", false))
	# Nothing found and no point: nothing extra, never nag.
	_strip.visible = any_mark or earned_now
	if not _strip.visible:
		return
	_marks_label.text = strip_text(info) if not info.is_empty() else ""
	_marks_label.visible = not info.is_empty()
	# The first Mark pays the point; a Mark with no payment just now means an earlier run paid it.
	_point_label.text = "● Point earned" if earned_now else ("Point already earned" if any_mark else "")
	_point_label.visible = _point_label.text != ""
	_marks_label.visible_ratio = 0.0
	_point_label.visible_ratio = 0.0
	_strip_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_strip_tween.tween_property(_marks_label, ^"visible_ratio", 1.0, STRIP_ANIM_S * 0.7)
	_strip_tween.tween_property(_point_label, ^"visible_ratio", 1.0, STRIP_ANIM_S * 0.3)
	_tally_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_loops(floori(STRIP_ANIM_S / TALLY_TICK_S))
	_tally_tween.tween_callback(UiSfx.play.bind(&"tally_tick")).set_delay(TALLY_TICK_S)


func _on_skill_point_awarded(source_id: StringName, amount: int) -> void:
	var source: String = String(source_id)
	if source.begins_with("fun:"):
		_fresh_points[source_id] = true
	elif source.begins_with("level:") or source.begins_with("feat:"):
		_fresh_skill_points += amount


func _fit_to_viewport() -> void:
	apply_viewport_size(get_viewport().get_visible_rect().size)


func _leave(scene_path: String) -> void:
	_is_open = false
	# Do not restore a captured mouse when the old level is torn down.
	_has_saved_mouse_mode = false
	_root.visible = false
	get_tree().paused = false
	closed.emit()
	if not allow_scene_change:
		return
	SceneLoader.go(scene_path)


func _death_screen_up() -> bool:
	for node: Node in get_tree().get_nodes_in_group(GROUP_DEATH_SCREEN):
		if node.has_method(&"is_open") and node.call(&"is_open"):
			return true
	return false


func _buttons() -> Array[Button]:
	return [_next_button, _upgrades_button, _menu_button]


## Moves focus to the next (or previous) button that can be pressed, wrapping round.
func _focus_step(from: Button, dir: int) -> void:
	var list: Array[Button] = _buttons()
	var at: int = list.find(from)
	for step in range(1, list.size()):
		var candidate: Button = list[posmod(at + dir * step, list.size())]
		if not candidate.disabled:
			candidate.grab_focus()
			return


func _focus_first() -> void:
	(_menu_button if _next_button.disabled else _next_button).grab_focus()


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
	if _is_open and not button.disabled:
		button.grab_focus()


func _on_level_completed(level_id: StringName, time_sec: float) -> void:
	# Deferred so Progress has saved this run whichever of us connected first.
	open.call_deferred(level_id, time_sec)


func refresh_hint() -> void:
	var tree: SceneTree = get_tree()
	_hint_label.text = InputGlyphs.menu_hint(InputGlyphs.using_gamepad(tree), InputGlyphs.active_joy_name())
