class_name MainMenu
extends Control
## Anomaly comic-book main menu: ANOMALY masthead over a live 3D wasteland backdrop,
## keyboard + mouse + gamepad navigable primary buttons, Level select (reads Progress),
## Dev arenas, Options synced live to Tune.data, and Quit.

const ComicButtonScript := preload("res://ui/menu/comic_button.gd")
const DemoEntryButtonScript := preload("res://ui/menu/demo_entry_button.gd")
const LevelRowScript := preload("res://ui/menu/level_row_button.gd")
const LedgerPageScene := preload("res://ui/ledger/ledger_page.tscn")
const CreditsScreenScene := preload("res://ui/menu/credits_screen.tscn")
const TuningScript := preload("res://core/tuning.gd")

enum Subpanel { NONE, DEMOS, OPTIONS, LEVELS, CREDITS }

## Level 1's entry scene. Swap this when the stitched Level 1 exists.
const LEVEL_1_SCENE := "res://levels/level1/level_1.tscn"
const LEVEL_3_SCENE := "res://levels/level3/level_3.tscn"

## In `Progress.LEVELS` order. An empty or missing scene shows as "Not built yet".
const LEVEL_CATALOG: Array[Dictionary] = [
	{"name": "Abandoned Outskirts", "path": LEVEL_1_SCENE},
	{"name": "Outpost 1", "path": "res://levels/level2/level_2.tscn"},
	{"name": "The Street", "path": LEVEL_3_SCENE},
	{"name": "Outpost 2", "path": "res://levels/level4/level_4.tscn"},
	{"name": "Inside the Factory", "path": "res://levels/level5/level_5.tscn"},
]

## Design resolution matching hud.gd (project has no stretch mode).
const DESIGN_SIZE := Vector2(1280.0, 720.0)

const COL_INK := Color("141012")
const COL_SUNSET := Color("d96743")
const COL_RAGE_RED := Color("ff2d3a")
const COL_CREAM := Color("f4ecdf")
const COL_CHARCOAL := Color("312b2d")

const PLAY_SCENE_CANDIDATES: Array[String] = [
	LEVEL_1_SCENE,
	"res://levels/test/arena_demo.tscn",
	"res://levels/arena_demo.tscn",
	"res://levels/test/test_arena.tscn",
]

const DEMO_CATALOG: Array[Dictionary] = [
	{
		"title": "ARENA DEMO",
		"tag": "COMBAT · FULL ARENA",
		"description": "Playable combat arena showcase with full weapons and enemies.",
		"path": "res://levels/test/arena_demo.tscn",
	},
	{
		"title": "TEST ARENA",
		"tag": "GREYBOX · 40×40M",
		"description": "40×40 m vertical movement & cover sandbox — 2 / 4 / 6 m platforms.",
		"path": "res://levels/test/test_arena.tscn",
	},
	{
		"title": "SHOOTING RANGE",
		"tag": "WEAPONS · MULTI-F",
		"description": "Test Pistol, Assault Rifle & Volley Gun modes on a live target dummy.",
		"path": "res://weapons/dev/range_demo.tscn",
	},
	{
		"title": "MOVEMENT & STEP DEMO",
		"tag": "LOCOMOTION · 1.6M",
		"description": "First-person run, air control & 1.6 m step clearance inside Test Arena.",
		"path": "res://player/dev/step_demo.tscn",
	},
	{
		"title": "HEALTH & PICKUPS DEMO",
		"tag": "SURVIVAL · HAZARD",
		"description": "Damage hazard zone, small/large health pickups & checkpoint respawn.",
		"path": "res://player/dev/health_demo.tscn",
	},
]

const CAPTION_BY_BUTTON: Dictionary[StringName, String] = {
	&"PlayButton": "DROP INTO THE PLAYABLE ARENA",
	&"LevelSelectButton": "PICK A LEVEL & SEE YOUR BEST TIMES",
	&"UpgradesButton": "SPEND SKILL POINTS ON THE SKILL TREE",
	&"DemosButton": "DEVELOPER TEST ROOMS & MECHANIC DEMOS",
	&"OptionsButton": "TUNE MOUSE SENSITIVITY, FOV & STICK SPEED",
	&"CreditsButton": "WHO MADE ANOMALY, WITH WHAT",
	&"QuitButton": "EXIT ANOMALY TO DESKTOP",
}

signal scene_launch_requested(scene_path: String)
signal subpanel_changed(panel: Subpanel)
signal quit_requested()

## Override the primary Play destination if set to a valid scene path.
@export var play_scene_override: String = ""
## Set false in headless tests to validate Quit without terminating the test runner.
@export var allow_quit: bool = true
## Set false in headless tests to validate scene loading without replacing the runner tree.
@export var allow_scene_change: bool = true

## What the level select reads. Left null it is `Progress.shared()`; tests and proofs set their own.
var progress: Progress
## What the level cards read. Left null it is the `Ledger` autoload; tests and proofs set their own.
var ledger: Node
## The `Skills` the Upgrades button reads; left null it is the autoload. Tests and proofs set their own
## before the menu enters the tree.
var skills: Node
var _level_rows: Array[LevelRowScript] = []
var _ledger_page: Control
var _ledger_return: Control

var _active_subpanel: Subpanel = Subpanel.NONE
var _demo_entries: Array[Dictionary] = []
var _demo_buttons: Array[DemoEntryButtonScript] = []
var _syncing_options: bool = false
var _last_launch_path: String = ""

@onready var _global_ledger_label: Label = %GlobalLedgerLabel
@onready var _menu_root: Control = %MenuRoot
@onready var _play_button: ComicButtonScript = %PlayButton
@onready var _level_select_button: ComicButtonScript = %LevelSelectButton
@onready var _levels_panel: PanelContainer = %LevelsPanel
@onready var _levels_list: VBoxContainer = %LevelsList
@onready var _levels_back_button: ComicButtonScript = %LevelsBackButton
@onready var _upgrades_button: ComicButtonScript = %UpgradesButton
@onready var _upgrades_screen: CanvasLayer = %UpgradesScreen
@onready var _demos_button: ComicButtonScript = %DemosButton
@onready var _options_button: ComicButtonScript = %OptionsButton
@onready var _quit_button: ComicButtonScript = %QuitButton
@onready var _credits_button: ComicButtonScript = %CreditsButton
var _credits_screen: CreditsScreen
@onready var _caption_label: Label = %ActionCaptionLabel
@onready var _demos_panel: PanelContainer = %DemosPanel
@onready var _demos_list: VBoxContainer = %DemosList
@onready var _demos_back_button: ComicButtonScript = %DemosBackButton
@onready var _options_panel: PanelContainer = %OptionsPanel
@onready var _sens_row: PanelContainer = %SensRow
@onready var _sens_slider: HSlider = %SensSlider
@onready var _sens_value_label: Label = %SensValueLabel
@onready var _fov_row: PanelContainer = %FovRow
@onready var _fov_slider: HSlider = %FovSlider
@onready var _fov_value_label: Label = %FovValueLabel
@onready var _stick_row: PanelContainer = %StickRow
@onready var _stick_slider: HSlider = %StickSlider
@onready var _stick_value_label: Label = %StickValueLabel
@onready var _reset_options_button: ComicButtonScript = %ResetOptionsButton
@onready var _options_back_button: ComicButtonScript = %OptionsBackButton


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(Control.PRESET_TOP_LEFT)

	_credits_screen = CreditsScreenScene.instantiate() as CreditsScreen
	_credits_screen.name = "CreditsScreen"
	add_child(_credits_screen)
	_credits_screen.closed.connect(_on_credits_closed)

	if skills == null:
		skills = Skills
	# The tree may have been left closed by a locked arena fight (death screen -> Main Menu).
	skills.call(&"reopen")
	# The screen's own `_ready` took the autoload; hand it ours.
	_upgrades_screen.set("skills", skills)

	_populate_demos()
	_populate_levels()
	_style_sliders()
	_connect_signals()
	Events.ledger_item_found.connect(_on_ledger_item_found)
	refresh_ledger()
	refresh_upgrades_entry()
	_wire_primary_focus()
	_wire_options_focus()
	_sync_options_from_tune()

	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()

	open_main()
	_play_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		if _active_subpanel != Subpanel.NONE:
			var return_target: Control = _options_button
			if _active_subpanel == Subpanel.DEMOS:
				return_target = _demos_button
			elif _active_subpanel == Subpanel.CREDITS:
				return_target = _credits_button
			elif _active_subpanel == Subpanel.LEVELS:
				return_target = _level_select_button
			open_main()
			return_target.grab_focus()
			get_viewport().set_input_as_handled()
			return

	# Allow WASD keyboard navigation in addition to Godot's ui_* actions (arrows / D-pad / stick).
	# Restricted to InputEventKey so gamepad sticks never double-step with ui_up/ui_down.
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		if event.is_action(&"move_forward"):
			_move_focus_direction(SIDE_TOP)
			get_viewport().set_input_as_handled()
		elif event.is_action(&"move_back"):
			_move_focus_direction(SIDE_BOTTOM)
			get_viewport().set_input_as_handled()
		elif event.is_action(&"move_left"):
			_handle_horizontal_key(-1)
			get_viewport().set_input_as_handled()
		elif event.is_action(&"move_right"):
			_handle_horizontal_key(1)
			get_viewport().set_input_as_handled()


func open_main() -> void:
	_active_subpanel = Subpanel.NONE
	_demos_panel.visible = false
	_options_panel.visible = false
	_levels_panel.visible = false
	if _credits_screen != null:
		_credits_screen.visible = false
	subpanel_changed.emit(_active_subpanel)


func open_demos() -> void:
	_active_subpanel = Subpanel.DEMOS
	_demos_panel.visible = true
	_options_panel.visible = false
	_levels_panel.visible = false
	if _caption_label != null:
		_caption_label.text = CAPTION_BY_BUTTON.get(&"DemosButton", "")
	_wire_demos_focus()
	if not _demo_buttons.is_empty():
		_demo_buttons[0].grab_focus()
	else:
		_demos_back_button.grab_focus()
	subpanel_changed.emit(_active_subpanel)


func open_options() -> void:
	_active_subpanel = Subpanel.OPTIONS
	_demos_panel.visible = false
	_options_panel.visible = true
	_levels_panel.visible = false
	if _caption_label != null:
		_caption_label.text = CAPTION_BY_BUTTON.get(&"OptionsButton", "")
	_sync_options_from_tune()
	_wire_options_focus()
	_sens_slider.grab_focus()
	subpanel_changed.emit(_active_subpanel)


func open_levels() -> void:
	_active_subpanel = Subpanel.LEVELS
	_demos_panel.visible = false
	_options_panel.visible = false
	_levels_panel.visible = true
	if _caption_label != null:
		_caption_label.text = CAPTION_BY_BUTTON.get(&"LevelSelectButton", "")
	_refresh_levels()
	refresh_ledger()
	_wire_levels_focus()
	var target: Control = _levels_back_button
	for row: LevelRowScript in _level_rows:
		if not row.disabled:
			target = row
			break
	target.grab_focus()
	subpanel_changed.emit(_active_subpanel)


func open_credits() -> void:
	open_main()
	_active_subpanel = Subpanel.CREDITS
	_credits_screen.open()
	subpanel_changed.emit(_active_subpanel)


func get_credits_screen() -> CreditsScreen:
	return _credits_screen


## Opens the skill tree over the menu; focus comes back to the button on `closed`.
func open_upgrades() -> void:
	_upgrades_screen.call(&"open")


## "UPGRADES", plus the count of unspent points when there are any.
func refresh_upgrades_entry() -> void:
	var free: int = int(skills.call(&"points_free"))
	_upgrades_button.text = "UPGRADES · %d" % free if free > 0 else "UPGRADES"


func _on_upgrades_closed() -> void:
	refresh_upgrades_entry()
	_upgrades_button.grab_focus()


func get_active_subpanel() -> Subpanel:
	return _active_subpanel


func get_play_scene_path() -> String:
	if play_scene_override != "" and ResourceLoader.exists(play_scene_override):
		return play_scene_override
	for candidate: String in PLAY_SCENE_CANDIDATES:
		if ResourceLoader.exists(candidate):
			return candidate
	return PLAY_SCENE_CANDIDATES[PLAY_SCENE_CANDIDATES.size() - 1]


func get_available_demos() -> Array[Dictionary]:
	return _demo_entries.duplicate(true)


func get_last_launch_path() -> String:
	return _last_launch_path


func launch_scene(scene_path: String) -> Error:
	if not ResourceLoader.exists(scene_path):
		push_error("MainMenu: scene not found: %s" % scene_path)
		return ERR_FILE_NOT_FOUND
	_last_launch_path = scene_path
	scene_launch_requested.emit(scene_path)
	if not allow_scene_change:
		var packed: Resource = ResourceLoader.load(scene_path)
		return OK if packed is PackedScene else ERR_CANT_OPEN
	return get_tree().change_scene_to_file(scene_path)


func set_mouse_sensitivity(deg_per_px: float) -> void:
	var clamped: float = clampf(deg_per_px, float(_sens_slider.min_value), float(_sens_slider.max_value))
	Tune.data.player_mouse_sensitivity_deg = snappedf(clamped, 0.01)
	_sync_options_from_tune()


func set_fov(fov_deg: float) -> void:
	var clamped: float = clampf(fov_deg, float(_fov_slider.min_value), float(_fov_slider.max_value))
	Tune.data.player_fov_deg = roundf(clamped)
	_sync_options_from_tune()


func set_stick_look_speed(deg_per_s: float) -> void:
	var clamped: float = clampf(deg_per_s, float(_stick_slider.min_value), float(_stick_slider.max_value))
	Tune.data.player_stick_look_speed_deg = snappedf(clamped, 5.0)
	_sync_options_from_tune()


func reset_options_to_defaults() -> void:
	var defaults := TuningScript.new()
	Tune.data.player_mouse_sensitivity_deg = defaults.player_mouse_sensitivity_deg
	Tune.data.player_fov_deg = defaults.player_fov_deg
	Tune.data.player_stick_look_speed_deg = defaults.player_stick_look_speed_deg
	_sync_options_from_tune()


func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	position = Vector2.ZERO
	size = view
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_menu_root.scale = Vector2(factor, factor)
	_menu_root.size = view / factor


func _populate_demos() -> void:
	_demo_entries.clear()
	_demo_buttons.clear()
	for child: Node in _demos_list.get_children():
		child.queue_free()

	for item: Dictionary in DEMO_CATALOG:
		var path: String = String(item["path"])
		if not ResourceLoader.exists(path):
			continue
		_demo_entries.append(item)
		var btn := DemoEntryButtonScript.new()
		btn.name = "DemoBtn_%d" % _demo_buttons.size()
		btn.configure(
			String(item["title"]),
			String(item["tag"]),
			String(item["description"]),
			path,
		)
		btn.pressed.connect(_on_demo_entry_pressed.bind(path))
		_demos_list.add_child(btn)
		_demo_buttons.append(btn)


func _populate_levels() -> void:
	for i: int in range(LEVEL_CATALOG.size()):
		var row := LevelRowScript.new()
		row.name = "LevelRow_%d" % (i + 1)
		row.level_id = Progress.LEVELS[i]
		var path: String = String(LEVEL_CATALOG[i]["path"])
		row.configure("%d %s" % [i + 1, LEVEL_CATALOG[i]["name"]], "", "", path)
		row.pressed.connect(launch_scene.bind(path))
		row.ledger_requested.connect(open_ledger_page.bind(row))
		_levels_list.add_child(row)
		_level_rows.append(row)


## Opens the Ledger page for a level row (its Ledger button). Back returns focus to that button.
func open_ledger_page(_level_id: StringName, row: LevelRowScript) -> void:
	if _ledger_page == null:
		_ledger_page = LedgerPageScene.instantiate()
		_ledger_page.set("ledger", ledger)
		_ledger_page.set("skills", skills)
		add_child(_ledger_page)
		_ledger_page.connect(&"closed", _on_ledger_page_closed)
	_ledger_return = row.ledger_button
	_ledger_page.call(&"open", row.level_id, row.entry_title)


func _on_ledger_page_closed() -> void:
	if _ledger_return != null and is_instance_valid(_ledger_return) and _ledger_return.is_visible_in_tree():
		_ledger_return.grab_focus()


func _refresh_levels() -> void:
	var save: Progress = progress if progress != null else Progress.shared()
	for i: int in range(_level_rows.size()):
		var row: LevelRowScript = _level_rows[i]
		var state := LevelRowScript.State.LOCKED
		if save.is_unlocked(row.level_id):
			if row.scene_path.is_empty() or not ResourceLoader.exists(row.scene_path):
				state = LevelRowScript.State.NOT_BUILT
			elif save.is_completed(row.level_id):
				state = LevelRowScript.State.FINISHED
			else:
				state = LevelRowScript.State.OPEN
		row.set_level_state(state, save.best_time(row.level_id), i)


## Re-reads the Ledger into every row card and the global line.
func refresh_ledger() -> void:
	var source: Node = ledger if ledger != null else Ledger
	if source == null:
		return
	for row: LevelRowScript in _level_rows:
		row.set_ledger(source.get_level(row.level_id))
	_global_ledger_label.text = LevelRowScript.format_global(source)


func _on_skill_points_changed(_earned: int, _free: int) -> void:
	refresh_upgrades_entry()


func _on_ledger_item_found(_level_id: StringName, _kind: StringName, _item_id: StringName) -> void:
	refresh_ledger()


func _connect_signals() -> void:
	_level_select_button.pressed.connect(_on_level_select_pressed)
	_levels_back_button.pressed.connect(_on_levels_back_pressed)
	_play_button.pressed.connect(_on_play_pressed)
	_upgrades_button.pressed.connect(open_upgrades)
	_upgrades_screen.connect(&"closed", _on_upgrades_closed)
	Events.skill_points_changed.connect(_on_skill_points_changed)
	_demos_button.pressed.connect(_on_demos_pressed)
	_options_button.pressed.connect(_on_options_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_credits_button.pressed.connect(open_credits)
	_demos_back_button.pressed.connect(_on_demos_back_pressed)
	_options_back_button.pressed.connect(_on_options_back_pressed)
	_reset_options_button.pressed.connect(_on_reset_options_pressed)

	_sens_slider.value_changed.connect(_on_sens_slider_changed)
	_fov_slider.value_changed.connect(_on_fov_slider_changed)
	_stick_slider.value_changed.connect(_on_stick_slider_changed)

	for btn: ComicButtonScript in [_play_button, _level_select_button, _upgrades_button, _demos_button, _options_button, _quit_button, _credits_button]:
		btn.focus_entered.connect(_on_primary_focus_entered.bind(StringName(btn.name)))


func _wire_primary_focus() -> void:
	var stack: Array[Control] = [_play_button, _demos_button, _options_button, _quit_button]
	for i: int in range(stack.size()):
		var prev_ctrl: Control = stack[(i - 1 + stack.size()) % stack.size()]
		var next_ctrl: Control = stack[(i + 1) % stack.size()]
		stack[i].focus_neighbor_top = stack[i].get_path_to(prev_ctrl)
		stack[i].focus_neighbor_bottom = stack[i].get_path_to(next_ctrl)

	# Level select shares Play's row: left/right between them, up/down as Play.
	_play_button.focus_neighbor_right = _play_button.get_path_to(_level_select_button)
	_level_select_button.focus_neighbor_left = _level_select_button.get_path_to(_play_button)
	_level_select_button.focus_neighbor_top = _level_select_button.get_path_to(_quit_button)
	# Upgrades sits under Level select; Play still steps straight to Dev arenas.
	_level_select_button.focus_neighbor_bottom = _level_select_button.get_path_to(_upgrades_button)
	_upgrades_button.focus_neighbor_top = _upgrades_button.get_path_to(_level_select_button)
	_upgrades_button.focus_neighbor_bottom = _upgrades_button.get_path_to(_demos_button)

	# Credits shares Quit's row: left/right between them, up/down as Quit.
	_quit_button.focus_neighbor_right = _quit_button.get_path_to(_credits_button)
	_credits_button.focus_neighbor_left = _credits_button.get_path_to(_quit_button)
	_credits_button.focus_neighbor_top = _credits_button.get_path_to(_options_button)
	_credits_button.focus_neighbor_bottom = _credits_button.get_path_to(_play_button)


func _wire_levels_focus() -> void:
	var items: Array[Control] = []
	for row: LevelRowScript in _level_rows:
		items.append(row)
	items.append(_levels_back_button)
	for i: int in range(items.size()):
		var prev_ctrl: Control = items[(i - 1 + items.size()) % items.size()]
		var next_ctrl: Control = items[(i + 1) % items.size()]
		items[i].focus_neighbor_top = items[i].get_path_to(prev_ctrl)
		items[i].focus_neighbor_bottom = items[i].get_path_to(next_ctrl)
		items[i].focus_neighbor_left = items[i].get_path_to(_level_select_button)
		if items[i] is LevelRowScript and not (items[i] as LevelRowScript).disabled:
			var lb: Button = (items[i] as LevelRowScript).ledger_button
			items[i].focus_neighbor_right = items[i].get_path_to(lb)
			lb.focus_neighbor_left = lb.get_path_to(items[i])
			lb.focus_neighbor_top = lb.get_path_to(prev_ctrl)
			lb.focus_neighbor_bottom = lb.get_path_to(next_ctrl)
	_level_select_button.focus_neighbor_right = _level_select_button.get_path_to(items[0])


func _wire_demos_focus() -> void:
	var items: Array[Control] = []
	for btn: DemoEntryButtonScript in _demo_buttons:
		items.append(btn)
	items.append(_demos_back_button)
	for i: int in range(items.size()):
		var prev_ctrl: Control = items[(i - 1 + items.size()) % items.size()]
		var next_ctrl: Control = items[(i + 1) % items.size()]
		items[i].focus_neighbor_top = items[i].get_path_to(prev_ctrl)
		items[i].focus_neighbor_bottom = items[i].get_path_to(next_ctrl)
		items[i].focus_neighbor_left = items[i].get_path_to(_demos_button)
	if not items.is_empty():
		_demos_button.focus_neighbor_right = _demos_button.get_path_to(items[0])


func _wire_options_focus() -> void:
	var rows: Array[Control] = [
		_sens_slider,
		_fov_slider,
		_stick_slider,
		_reset_options_button,
		_options_back_button,
	]
	for i: int in range(rows.size()):
		var prev_ctrl: Control = rows[(i - 1 + rows.size()) % rows.size()]
		var next_ctrl: Control = rows[(i + 1) % rows.size()]
		rows[i].focus_neighbor_top = rows[i].get_path_to(prev_ctrl)
		rows[i].focus_neighbor_bottom = rows[i].get_path_to(next_ctrl)
	_reset_options_button.focus_neighbor_left = _reset_options_button.get_path_to(_options_button)
	_options_back_button.focus_neighbor_left = _options_back_button.get_path_to(_options_button)
	_options_button.focus_neighbor_right = _options_button.get_path_to(_sens_slider)


func _style_sliders() -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = COL_CHARCOAL
	track.border_color = COL_INK
	track.set_border_width_all(3)
	track.content_margin_top = 7.0
	track.content_margin_bottom = 7.0

	var fill_idle := StyleBoxFlat.new()
	fill_idle.bg_color = COL_SUNSET
	fill_idle.border_color = COL_INK
	fill_idle.set_border_width_all(2)

	var fill_hi := StyleBoxFlat.new()
	fill_hi.bg_color = COL_RAGE_RED
	fill_hi.border_color = COL_INK
	fill_hi.set_border_width_all(2)

	var grabber_idle: ImageTexture = _make_grabber_texture(COL_CREAM, COL_INK)
	var grabber_hi: ImageTexture = _make_grabber_texture(COL_RAGE_RED, COL_INK)

	var slider_rows: Array[Array] = [
		[_sens_slider, _sens_row, _sens_value_label],
		[_fov_slider, _fov_row, _fov_value_label],
		[_stick_slider, _stick_row, _stick_value_label],
	]
	for pair: Array in slider_rows:
		var slider: HSlider = pair[0] as HSlider
		var row: PanelContainer = pair[1] as PanelContainer
		var val_label: Label = pair[2] as Label
		slider.add_theme_stylebox_override("slider", track)
		slider.add_theme_stylebox_override("grabber_area", fill_idle)
		slider.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
		slider.add_theme_icon_override("grabber", grabber_idle)
		slider.add_theme_icon_override("grabber_highlight", grabber_hi)
		slider.mouse_entered.connect(slider.grab_focus)
		var val_settings: LabelSettings = val_label.label_settings.duplicate() as LabelSettings
		val_label.label_settings = val_settings
		var base_style: StyleBox = row.get_theme_stylebox("panel")
		if base_style is StyleBoxFlat:
			var row_style: StyleBoxFlat = (base_style as StyleBoxFlat).duplicate() as StyleBoxFlat
			row.add_theme_stylebox_override("panel", row_style)
			slider.focus_entered.connect(_on_option_row_focus.bind(row_style, val_settings, true))
			slider.focus_exited.connect(_on_option_row_focus.bind(row_style, val_settings, false))


func _make_grabber_texture(fill: Color, border: Color) -> ImageTexture:
	var img := Image.create(18, 24, false, Image.FORMAT_RGBA8)
	for y: int in range(24):
		for x: int in range(18):
			var is_edge: bool = x < 3 or x >= 15 or y < 3 or y >= 21
			img.set_pixel(x, y, border if is_edge else fill)
	return ImageTexture.create_from_image(img)


func _sync_options_from_tune() -> void:
	if Tune == null or Tune.data == null:
		return
	_syncing_options = true
	_sens_slider.value = Tune.data.player_mouse_sensitivity_deg
	_fov_slider.value = Tune.data.player_fov_deg
	_stick_slider.value = Tune.data.player_stick_look_speed_deg
	_syncing_options = false

	_sens_value_label.text = "%.2f °/px" % Tune.data.player_mouse_sensitivity_deg
	var vfov_rad: float = deg_to_rad(Tune.data.player_fov_deg)
	var hfov_deg: float = rad_to_deg(2.0 * atan(tan(vfov_rad * 0.5) * (16.0 / 9.0)))
	_fov_value_label.text = "%d° V  (%d° H)" % [int(roundf(Tune.data.player_fov_deg)), int(roundf(hfov_deg))]
	_stick_value_label.text = "%d °/s" % int(roundf(Tune.data.player_stick_look_speed_deg))


func _move_focus_direction(side: Side) -> void:
	var owner_ctrl: Control = get_viewport().gui_get_focus_owner()
	if owner_ctrl == null:
		_play_button.grab_focus()
		return
	var next_ctrl: Control = owner_ctrl.find_valid_focus_neighbor(side)
	if next_ctrl != null:
		next_ctrl.grab_focus()


func _handle_horizontal_key(dir: int) -> void:
	var owner_ctrl: Control = get_viewport().gui_get_focus_owner()
	if owner_ctrl is HSlider:
		var slider: HSlider = owner_ctrl as HSlider
		slider.value = clampf(slider.value + float(dir) * slider.step, slider.min_value, slider.max_value)
		return
	_move_focus_direction(SIDE_RIGHT if dir > 0 else SIDE_LEFT)


func _on_primary_focus_entered(button_name: StringName) -> void:
	if _caption_label != null:
		_caption_label.text = CAPTION_BY_BUTTON.get(button_name, "")


func _on_play_pressed() -> void:
	launch_scene(get_play_scene_path())


func _on_level_select_pressed() -> void:
	if _active_subpanel == Subpanel.LEVELS:
		_on_levels_back_pressed()
	else:
		open_levels()


func _on_levels_back_pressed() -> void:
	open_main()
	_level_select_button.grab_focus()


func _on_demos_pressed() -> void:
	if _active_subpanel == Subpanel.DEMOS:
		open_main()
		_demos_button.grab_focus()
	else:
		open_demos()


func _on_options_pressed() -> void:
	if _active_subpanel == Subpanel.OPTIONS:
		open_main()
		_options_button.grab_focus()
	else:
		open_options()


func _on_quit_pressed() -> void:
	quit_requested.emit()
	if allow_quit:
		get_tree().quit()


func _on_demo_entry_pressed(path: String) -> void:
	launch_scene(path)


func _on_credits_closed() -> void:
	open_main()
	_credits_button.grab_focus()


func _on_demos_back_pressed() -> void:
	open_main()
	_demos_button.grab_focus()


func _on_options_back_pressed() -> void:
	open_main()
	_options_button.grab_focus()


func _on_reset_options_pressed() -> void:
	reset_options_to_defaults()


func _on_sens_slider_changed(value: float) -> void:
	if _syncing_options:
		return
	set_mouse_sensitivity(value)


func _on_fov_slider_changed(value: float) -> void:
	if _syncing_options:
		return
	set_fov(value)


func _on_stick_slider_changed(value: float) -> void:
	if _syncing_options:
		return
	set_stick_look_speed(value)


func _on_option_row_focus(row_style: StyleBoxFlat, val_settings: LabelSettings, focused: bool) -> void:
	row_style.border_color = COL_RAGE_RED if focused else COL_INK
	row_style.set_border_width_all(4 if focused else 3)
	row_style.bg_color = Color("3a161ff5") if focused else Color("312b2deb")
	val_settings.font_color = COL_CREAM if focused else COL_SUNSET
