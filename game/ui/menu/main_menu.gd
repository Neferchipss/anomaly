class_name MainMenu
extends Control
## DEADPUMP title menu (#2029): metal plates hung on chains from the 3D sign in the live backdrop,
## keyboard + mouse + gamepad navigable primary buttons, Level select (reads Progress),
## Dev arenas, the full Options screen (OptionsMenu), and Quit.

const MouseOwnerScript := preload("res://ui/mouse/mouse_owner.gd")
const ComicButtonScript := preload("res://ui/menu/comic_button.gd")
const DemoEntryButtonScript := preload("res://ui/menu/demo_entry_button.gd")
const LevelRowScript := preload("res://ui/menu/level_row_button.gd")
const SettingsScript := preload("res://ui/options/settings.gd")
const LedgerPageScene := preload("res://ui/ledger/ledger_page.tscn")
const CreditsScreenScene := preload("res://ui/menu/credits_screen.tscn")
const CodexScreenScene := preload("res://ui/codex/codex_screen.tscn")
const TutorialsScene := preload("res://ui/tutorials/tutorials_screen.tscn")
const TuningScript := preload("res://core/tuning.gd")

enum Subpanel { NONE, DEMOS, OPTIONS, LEVELS, CREDITS }

## Level 1's entry scene. Swap this when the stitched Level 1 exists.
const LEVEL_1_SCENE := "res://levels/level1/level_1.tscn"
const LEVEL_3_SCENE := "res://levels/level3/level_3.tscn"
const BOSS_SCENE := "res://levels/boss/boss_stage.tscn"

## In `Progress.LEVELS` order. An empty or missing scene shows as "Not built yet".
const LEVEL_CATALOG: Array[Dictionary] = [
	{"name": "Outskirts to the Junkyard", "path": LEVEL_1_SCENE},
	{"name": "Junkyard to the Street", "path": "res://levels/level2/level_2.tscn"},
	{"name": "Outpost into the Factory", "path": LEVEL_3_SCENE},
	{"name": "The Deadpump", "path": BOSS_SCENE},
]

## Design resolution matching hud.gd (project has no stretch mode).
const DESIGN_SIZE := Vector2(1280.0, 720.0)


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
	&"PlayButton": "PICK UP WHERE YOU LEFT OFF",
	&"LevelSelectButton": "PICK A LEVEL & SEE YOUR BEST TIMES",
	&"CodexButton": "THE ENEMIES YOU HAVE MET",
	&"NewGameButton": "START OVER FROM LEVEL 1 · YOUR SAVE SLOTS STAY",
	&"LoadGameButton": "PICK A SAVE: THE AUTOSAVE OR ONE OF FIVE SLOTS",
	&"UpgradesButton": "SPEND SKILL POINTS ON THE SKILL TREE",
	&"DemosButton": "DEVELOPER TEST ROOMS & MECHANIC DEMOS",
	&"OptionsButton": "VOLUME, CONTROLS, KEY BINDINGS, GAMEPLAY & VIDEO",
	&"CreditsButton": "WHO MADE DEADPUMP, WITH WHAT",
	&"TutorialsButton": "EVERY MOVE, TOOL AND SKILL, SHOWN LIVE",
	&"QuitButton": "EXIT DEADPUMP TO DESKTOP",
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
## #2038: NEW GAME plays the opening comic first. Only when the title may change scene: with scene changes off
## (tests, tools) there is no level to hand over to.
@export var play_opening: bool = true

## What the level select reads. Left null it is `Progress.shared()`; tests and proofs set their own.
var progress: Progress
## What the level cards read. Left null it is the `Ledger` autoload; tests and proofs set their own.
var ledger: Node
## The `Skills` the Upgrades button reads; left null it is the autoload. Tests and proofs set their own
## before the menu enters the tree.
var skills: Node
## The `SaveSlots` CONTINUE, NEW GAME and LOAD GAME use; left null it is the autoload. Tests and proofs set
## their own before the menu enters the tree.
var save_slots: Node
## The pad events this menu put on `ui_accept` / `ui_cancel`, taken back when it leaves the tree.
var _added_pad_events: Array[Array] = []
var _level_rows: Array[LevelRowScript] = []
var _ledger_page: Control
var _ledger_return: Control

var _active_subpanel: Subpanel = Subpanel.NONE
var _demo_entries: Array[Dictionary] = []
var _demo_buttons: Array[DemoEntryButtonScript] = []
var _last_launch_path: String = ""
## What PLAY does now: &"new", &"continue" or &"again", and the level index it starts.
var _play_mode: StringName = &"new"
var _play_level_index: int = 0
var _play_caption: String = "START THE CLIMB"
## Dev arenas are for developers: debug builds or the `--demos` flag.
var _demos_enabled: bool = false
## Tests only: 1 forces the DEMOS entry on, 0 forces it off, -1 uses `demos_visible()`.
var _force_demos: int = -1

@onready var _global_ledger_label: Label = %GlobalLedgerLabel
@onready var _menu_root: Control = %MenuRoot
@onready var _play_button: ComicButtonScript = %PlayButton
@onready var _level_select_button: ComicButtonScript = %LevelSelectButton
@onready var _levels_panel: PanelContainer = %LevelsPanel
@onready var _levels_list: VBoxContainer = %LevelsList
@onready var _levels_back_button: Button = %LevelsBackButton
@onready var _upgrades_button: ComicButtonScript = %UpgradesButton
@onready var _save_row: HBoxContainer = %SaveRow
@onready var _new_game_button: ComicButtonScript = %NewGameButton
@onready var _load_game_button: ComicButtonScript = %LoadGameButton
@onready var _load_panel: SaveSlotsPanel = %LoadGamePanel
@onready var _upgrades_screen: CanvasLayer = %UpgradesScreen
@onready var _demos_button: ComicButtonScript = %DemosButton
@onready var _options_button: ComicButtonScript = %OptionsButton
@onready var _quit_button: ComicButtonScript = %QuitButton
@onready var _credits_button: ComicButtonScript = %CreditsButton
var _credits_screen: CreditsScreen
## #2038: REPLAY OPENING, next to BACK in the credits.
var _replay_button: ComicButtonScript
var _opening: OpeningRun
## #2139: NEW GAME is waiting for the title theme to fade before the opening.
var _opening_pending: bool = false
@onready var _codex_button: ComicButtonScript = %CodexButton
var _codex_screen: CodexScreen
## The title button that opened the save panel, which takes focus back when it closes.
var _panel_return_focus: Control
@onready var _tutorials_button: ComicButtonScript = %TutorialsButton
var _tutorials_screen: TutorialsScreen
@onready var _caption_label: Label = %ActionCaptionLabel
@onready var _demos_panel: PanelContainer = %DemosPanel
@onready var _demos_list: VBoxContainer = %DemosList
@onready var _demos_back_button: ComicButtonScript = %DemosBackButton
@onready var _options_menu: OptionsMenu = %OptionsMenu
@onready var _controls_hint: Label = %ControlsHintLabel
## Left null it is `Settings.shared()`; tests set their own before adding the menu.
var settings: SettingsScript
var _hint_device: Node
@onready var _version_label: Label = %VersionLabel


## Godot 4.6's built-in `ui_accept` / `ui_cancel` have no gamepad button, so A and B go on them for
## every screen under this menu. Only while it is in the tree: the in-level screens read A / B
## themselves and break if these stay mapped.
func _enter_tree() -> void:
	# The level select is its own scene: hand the two names the menu and its tests use (%LevelsList,
	# %LevelsBackButton) to this scene, as they were when the panel was part of it.
	var level_select: Node = get_node_or_null(^"MenuRoot/LevelsPanel")
	if level_select != null and level_select.has_method(&"publish_names"):
		level_select.call(&"publish_names", self)
	for pair: Array in [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = pair[1]
		if not InputMap.action_has_event(pair[0], pad):
			InputMap.action_add_event(pair[0], pad)
			_added_pad_events.append([pair[0], pad])


func _ready() -> void:
	MouseOwnerScript.hold(self)
	# Load saved volumes, rebinds and camera settings before the first screen is shown.
	if settings == null:
		settings = SettingsScript.shared()
	_hint_device = MenuHints.track(self, settings, _refresh_hint)
	_refresh_hint(false)
	set_anchors_preset(Control.PRESET_TOP_LEFT)

	_credits_screen = CreditsScreenScene.instantiate() as CreditsScreen
	_credits_screen.name = "CreditsScreen"
	add_child(_credits_screen)
	_credits_screen.closed.connect(_on_credits_closed)
	_add_replay_button()
	_codex_screen = CodexScreenScene.instantiate() as CodexScreen
	_codex_screen.name = "CodexScreen"
	add_child(_codex_screen)
	_codex_screen.closed.connect(_codex_button.grab_focus)
	_tutorials_screen = TutorialsScene.instantiate() as TutorialsScreen
	_tutorials_screen.name = "TutorialsScreen"
	add_child(_tutorials_screen)
	_tutorials_screen.closed.connect(_tutorials_button.grab_focus)

	if skills == null:
		skills = Skills
	# The tree may have been left closed by a locked arena fight (death screen -> Main Menu).
	skills.call(&"reopen")
	# The screen's own `_ready` took the autoload; hand it ours.
	_upgrades_screen.set("skills", skills)
	if save_slots == null:
		save_slots = get_node_or_null(^"/root/SaveSlots")
	_load_panel.save_slots = save_slots

	_version_label.text = version_text()
	_version_label.focus_mode = Control.FOCUS_NONE
	_version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_demos_enabled = demos_visible() if _force_demos < 0 else _force_demos == 1
	if not _demos_enabled:
		_remove_demos_entry()

	_populate_demos()
	_populate_levels()
	_connect_signals()
	Events.ledger_item_found.connect(_on_ledger_item_found)
	refresh_ledger()
	refresh_upgrades_entry()
	refresh_play_entry()
	_wire_primary_focus()

	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	var chains := %Chains as MenuChains
	chains.backdrop = get_node(^"BackdropContainer/BackdropViewport/WastelandBackdrop") as Node3D
	chains.first_plate = _play_button
	chains.last_plate = _quit_button

	open_main()
	_hook_sounds()
	_play_button.grab_focus()


## Level starts stamp harder than other buttons; the two BACKs tick lower.
func _hook_sounds() -> void:
	for button: Button in [_play_button as Button] + _level_rows + _demo_buttons:
		button.set_meta(UiSfx.META, &"start_game")
	for row: LevelRowScript in _level_rows:
		row.ledger_button.set_meta(UiSfx.META, &"") # the page has its own sound
	_levels_back_button.set_meta(UiSfx.META, &"back")
	if _demos_enabled:
		_demos_back_button.set_meta(UiSfx.META, &"back")
	UiSfx.hook(self)
	UiSfx.hush()


## Nothing else is pressed while New Game waits for the fade.
func _input(_event: InputEvent) -> void:
	if _opening_pending:
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	# Pad B is not on `ui_cancel`; the hint line promises it, so it backs out of a panel too.
	var pad_b: bool = event is InputEventJoypadButton and event.is_pressed() \
			and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or pad_b:
		if _active_subpanel == Subpanel.OPTIONS:
			return  # OptionsMenu handles its own cancel and emits `closed`.
		if _active_subpanel != Subpanel.NONE:
			var return_target: Control = _options_button
			if _active_subpanel == Subpanel.DEMOS and _demos_enabled:
				return_target = _demos_button
			elif _active_subpanel == Subpanel.CREDITS:
				return_target = _credits_button
			elif _active_subpanel == Subpanel.LEVELS:
				return_target = _level_select_button
			open_main()
			UiSfx.play(&"back")
			return_target.grab_focus()
			get_viewport().set_input_as_handled()
			return

	# Allow WASD keyboard navigation in addition to Godot's ui_* actions (arrows / D-pad / stick).
	# Restricted to InputEventKey so gamepad sticks never double-step with ui_up/ui_down.
	if _active_subpanel != Subpanel.OPTIONS and event is InputEventKey and event.is_pressed() and not event.is_echo():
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


func _refresh_hint(gamepad: bool) -> void:
	_controls_hint.text = MenuHints.line([
		[[&"ui_up", &"ui_down"], "NAVIGATE"], [&"ui_accept", "SELECT"], [&"ui_cancel", "BACK"],
	], gamepad)


## "v<version>" from `application/config/version`, or "v?" until that setting exists.
static func version_text() -> String:
	var version: String = str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	return "v" + (version if version != "" else "?")


func open_main() -> void:
	_active_subpanel = Subpanel.NONE
	if _demos_enabled:
		_demos_panel.visible = false
	_levels_panel.visible = false
	if _credits_screen != null:
		_credits_screen.visible = false
	MenuMusic.title()
	subpanel_changed.emit(_active_subpanel)


func open_demos() -> void:
	if not _demos_enabled:
		return
	_active_subpanel = Subpanel.DEMOS
	_demos_panel.visible = true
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
	if _demos_enabled:
		_demos_panel.visible = false
	_levels_panel.visible = false
	if _caption_label != null:
		_caption_label.text = CAPTION_BY_BUTTON.get(&"OptionsButton", "")
	_options_menu.open()
	subpanel_changed.emit(_active_subpanel)


func open_levels() -> void:
	_active_subpanel = Subpanel.LEVELS
	if _demos_enabled:
		_demos_panel.visible = false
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


func open_codex() -> void:
	_codex_screen.open()


func get_codex_screen() -> CodexScreen:
	return _codex_screen


func get_credits_screen() -> CreditsScreen:
	return _credits_screen


func get_replay_button() -> Button:
	return _replay_button


## Puts REPLAY OPENING on a row with the credits' BACK button; left and right move between the two.
func _add_replay_button() -> void:
	var back: Button = _credits_screen.get_back_button()
	var body: Node = back.get_parent()
	var row := HBoxContainer.new()
	row.name = "BottomRow"
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	body.move_child(row, back.get_index())
	back.reparent(row, false)
	_replay_button = ComicButtonScript.new()
	_replay_button.name = "ReplayOpeningButton"
	_replay_button.text = "REPLAY OPENING"
	_replay_button.secondary_style = true
	_replay_button.font_size_px = 21
	_replay_button.custom_minimum_size = Vector2(270, 48)
	row.add_child(_replay_button)
	row.move_child(_replay_button, 0)
	_replay_button.pressed.connect(replay_opening)
	UiSfx.hook(_replay_button)
	for side: String in ["focus_neighbor_top", "focus_neighbor_bottom", "focus_neighbor_left"]:
		_replay_button.set(side, NodePath("."))
	_replay_button.focus_neighbor_right = _replay_button.get_path_to(back)
	back.focus_neighbor_left = back.get_path_to(_replay_button)


func open_tutorials() -> void:
	open_main()
	_tutorials_screen.open()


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


## True in debug builds or with the `--demos` command-line flag.
static func demos_visible() -> bool:
	return OS.is_debug_build() or "--demos" in OS.get_cmdline_args() or "--demos" in OS.get_cmdline_user_args()


func has_demos_entry() -> bool:
	return _demos_enabled


## Reads the save and sets the PLAY label, caption and target level. With a save slot to load PLAY is
## CONTINUE (the newest save), and NEW GAME and LOAD GAME show under it (#1952).
func refresh_play_entry() -> void:
	var has_save: bool = save_slots != null and bool(save_slots.call(&"has_any_save"))
	if _save_row != null:
		_save_row.visible = has_save
	if has_save:
		_play_mode = &"save"
		_play_level_index = 0
		_play_button.text = "CONTINUE"
		_play_caption = "PICK UP AT YOUR LAST SAVE"
		if _caption_label != null and _play_button.has_focus():
			_caption_label.text = _play_caption
		if is_node_ready():
			_wire_primary_focus()
		return
	var save: Progress = progress if progress != null else Progress.shared()
	var first_open: int = -1
	var any_done: bool = false
	for i: int in range(Progress.LEVELS.size()):
		var id: StringName = Progress.LEVELS[i]
		if save.is_completed(id):
			any_done = true
		elif first_open < 0 and save.is_unlocked(id):
			first_open = i
	if first_open >= 0 and any_done:
		_play_mode = &"continue"
		_play_level_index = first_open
		_play_button.text = "CONTINUE · BOSS" if Progress.LEVELS[first_open] == &"boss" else "CONTINUE · LEVEL %d" % (first_open + 1)
	elif first_open >= 0:
		_play_mode = &"new"
		_play_level_index = 0
		_play_button.text = "NEW GAME"
	else:
		_play_mode = &"again"
		_play_level_index = 0
		_play_button.text = "PLAY AGAIN"
	_play_caption = "START THE CLIMB" if _play_mode == &"new" else "PICK UP WHERE YOU LEFT OFF"
	if _caption_label != null and _play_button.has_focus():
		_caption_label.text = _play_caption
	if is_node_ready():
		_wire_primary_focus()


## What PLAY does now: &"save" (CONTINUE from the newest save slot), &"new", &"continue" or &"again".
func get_play_mode() -> StringName:
	return _play_mode


## Loads a save slot (CONTINUE, LOAD GAME). With `allow_scene_change` off the slot is only checked, unless the
## save slots were given their own `change_scene` (tests).
func load_save(slot: int) -> Error:
	if save_slots == null:
		return ERR_UNAVAILABLE
	var data: Dictionary = save_slots.call(&"read_slot", slot)
	if data.is_empty() or data.get("damaged", false):
		return ERR_FILE_CORRUPT if data.get("damaged", false) else ERR_FILE_NOT_FOUND
	var level: String = String(data["level"])
	_last_launch_path = level
	scene_launch_requested.emit(level)
	MenuMusic.fade_out()
	if not allow_scene_change and not (save_slots.get(&"change_scene") as Callable).is_valid():
		return OK
	return save_slots.call(&"load_slot", slot)


## NEW GAME next to CONTINUE: a clean campaign from Level 1. Manual save slots stay.
func start_new_game() -> Error:
	if save_slots == null:
		return launch_scene(LEVEL_1_SCENE)
	_last_launch_path = LEVEL_1_SCENE
	scene_launch_requested.emit(LEVEL_1_SCENE)
	MenuMusic.fade_out()
	if not allow_scene_change and not (save_slots.get(&"change_scene") as Callable).is_valid():
		return OK
	return save_slots.call(&"start_new_game")


## NEW GAME button: with an autosave on disk it asks first (focus on NO), since starting over replaces it.
func ask_new_game() -> void:
	if save_slots != null and not bool(save_slots.call(&"is_empty", 0)):
		_panel_return_focus = _new_game_button
		_load_panel.open(SaveSlotsPanel.Mode.NEW_GAME)
		return
	begin_new_game()


## #2038: the opening comic, then (from panel 10 on, loading behind it) `start_new_game` and the flyover.
## Without the opening: `start_new_game` straight away.
func begin_new_game() -> void:
	if get_opening() != null or _opening_pending:
		return
	if not play_opening or not allow_scene_change or not ResourceLoader.exists(OpeningRun.OPENING_PATH):
		start_new_game()
		return
	# The opening has its own sound: the title theme is gone before it starts.
	if MenuMusic.is_audible():
		MenuMusic.fade_out()
		_opening_pending = true
		await get_tree().create_timer(MenuMusic.FADE_S, true, false, true).timeout
		_opening_pending = false
		if not is_inside_tree():
			return
	_opening = OpeningRun.new_game(get_tree(), start_new_game, LEVEL_1_SCENE)


## The opening playing over the title (NEW GAME or a replay), else null.
func get_opening() -> OpeningRun:
	return _opening if is_instance_valid(_opening) else null


## REPLAY OPENING in the credits: the comic over the title, then back to the credits.
func replay_opening() -> void:
	if get_opening() != null or not ResourceLoader.exists(OpeningRun.OPENING_PATH):
		return
	_credits_screen.visible = false
	_opening = OpeningRun.replay(get_tree())
	_opening.done.connect(_on_replay_done)


func _on_replay_done() -> void:
	_opening = null
	if is_inside_tree():
		_credits_screen.open()
		_replay_button.grab_focus()


func open_load_game() -> void:
	_panel_return_focus = _load_game_button
	_load_panel.open(SaveSlotsPanel.Mode.LOAD)


func get_load_panel() -> SaveSlotsPanel:
	return _load_panel


func _on_load_panel_closed() -> void:
	refresh_play_entry()
	var target: Control = _panel_return_focus if _save_row.visible and is_instance_valid(_panel_return_focus) \
			else _play_button
	target.grab_focus()


func get_play_scene_path() -> String:
	if play_scene_override != "" and ResourceLoader.exists(play_scene_override):
		return play_scene_override
	if _play_level_index > 0 and _play_level_index < LEVEL_CATALOG.size():
		var level_path: String = String(LEVEL_CATALOG[_play_level_index]["path"])
		if ResourceLoader.exists(level_path):
			return level_path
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
	MenuMusic.fade_out()
	if not allow_scene_change:
		var packed: Resource = ResourceLoader.load(scene_path)
		return OK if packed is PackedScene else ERR_CANT_OPEN
	return SceneLoader.go(scene_path)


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


## Takes the DEMOS button and panel out of the tree (and so out of the focus chain).
func _remove_demos_entry() -> void:
	for node: Node in [_demos_button, _demos_panel]:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)


func _exit_tree() -> void:
	for added: Array in _added_pad_events:
		InputMap.action_erase_event(added[0], added[1])
	_added_pad_events.clear()
	if not _demos_enabled:
		for node: Node in [_demos_button, _demos_panel]:
			if is_instance_valid(node) and node.get_parent() == null:
				node.free()


func _populate_demos() -> void:
	_demo_entries.clear()
	_demo_buttons.clear()
	if not _demos_enabled:
		return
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
		row.pressed.connect(_on_level_row_pressed.bind(path))
		row.ledger_requested.connect(open_ledger_page.bind(row))
		_levels_list.add_child(row)
		_level_rows.append(row)


## A level from LEVEL SELECT. The save slots hear it first: an earlier level is a replay (#2346).
func _on_level_row_pressed(path: String) -> void:
	if save_slots != null:
		save_slots.call(&"choose_level", path)
	launch_scene(path)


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
	_new_game_button.pressed.connect(ask_new_game)
	_load_game_button.pressed.connect(open_load_game)
	_load_panel.closed.connect(_on_load_panel_closed)
	_load_panel.load_chosen.connect(load_save)
	_load_panel.new_game_chosen.connect(begin_new_game)
	_upgrades_button.pressed.connect(open_upgrades)
	_upgrades_screen.connect(&"closed", _on_upgrades_closed)
	Events.skill_points_changed.connect(_on_skill_points_changed)
	if _demos_enabled:
		_demos_button.pressed.connect(_on_demos_pressed)
		_demos_back_button.pressed.connect(_on_demos_back_pressed)
	_options_button.pressed.connect(_on_options_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_credits_button.pressed.connect(open_credits)
	_codex_button.pressed.connect(open_codex)
	_tutorials_button.pressed.connect(open_tutorials)
	_options_menu.closed.connect(_on_options_closed)

	var primaries: Array[ComicButtonScript] = [_play_button, _new_game_button, _load_game_button, _level_select_button, _upgrades_button, _options_button, _quit_button, _credits_button, _codex_button, _tutorials_button]
	if _demos_enabled:
		primaries.append(_demos_button)
	for btn: ComicButtonScript in primaries:
		btn.focus_entered.connect(_on_primary_focus_entered.bind(StringName(btn.name)))


func _wire_primary_focus() -> void:
	var stack: Array[Control] = [_play_button]
	if _save_row.visible:
		stack.append(_new_game_button)
	stack.append_array([_level_select_button, _upgrades_button])
	if _demos_enabled:
		stack.append(_demos_button)
	stack.append_array([_options_button, _quit_button])
	for i: int in range(stack.size()):
		var prev_ctrl: Control = stack[(i - 1 + stack.size()) % stack.size()]
		var next_ctrl: Control = stack[(i + 1) % stack.size()]
		stack[i].focus_neighbor_top = stack[i].get_path_to(prev_ctrl)
		stack[i].focus_neighbor_bottom = stack[i].get_path_to(next_ctrl)

	# Play and Level select also answer left/right (they used to share a row).
	_play_button.focus_neighbor_right = _play_button.get_path_to(_level_select_button)
	_level_select_button.focus_neighbor_left = _level_select_button.get_path_to(_play_button)

	# LOAD GAME shares NEW GAME's row: left/right between them, up/down as NEW GAME.
	_new_game_button.focus_neighbor_right = _new_game_button.get_path_to(_load_game_button)
	_load_game_button.focus_neighbor_left = _load_game_button.get_path_to(_new_game_button)
	_load_game_button.focus_neighbor_top = _load_game_button.get_path_to(_play_button)
	_load_game_button.focus_neighbor_bottom = _load_game_button.get_path_to(_level_select_button)
	# Tutorials shares Upgrades' row: left/right between them, up/down as Upgrades.
	_upgrades_button.focus_neighbor_right = _upgrades_button.get_path_to(_tutorials_button)
	_tutorials_button.focus_neighbor_left = _tutorials_button.get_path_to(_upgrades_button)
	_tutorials_button.focus_neighbor_top = _tutorials_button.get_path_to(_level_select_button)
	_tutorials_button.focus_neighbor_bottom = _tutorials_button.get_path_to(
			_demos_button if _demos_enabled else _options_button)

	# Credits shares Quit's row: left/right between them, up/down as Quit.
	_quit_button.focus_neighbor_right = _quit_button.get_path_to(_credits_button)
	_credits_button.focus_neighbor_left = _credits_button.get_path_to(_quit_button)
	_credits_button.focus_neighbor_top = _credits_button.get_path_to(_options_button)
	_credits_button.focus_neighbor_bottom = _credits_button.get_path_to(_play_button)
	# CODEX sits beside OPTIONS, outside the pinned up/down column.
	_options_button.focus_neighbor_right = _options_button.get_path_to(_codex_button)
	_codex_button.focus_neighbor_left = _codex_button.get_path_to(_options_button)
	_codex_button.focus_neighbor_top = _codex_button.get_path_to(_upgrades_button)
	_codex_button.focus_neighbor_bottom = _codex_button.get_path_to(_quit_button)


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
			var row := items[i] as LevelRowScript
			# The boss row has no Ledger button: "right" goes to Bad Ideas, when that shows.
			if not row.has_ledger_page():
				if row.bad_ideas_button.visible:
					row.focus_neighbor_right = row.get_path_to(row.bad_ideas_button)
					row.bad_ideas_button.focus_neighbor_left = row.bad_ideas_button.get_path_to(row)
				else:
					row.focus_neighbor_right = row.get_path_to(row)
				continue
			var lb: Button = row.ledger_button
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
	if button_name == &"PlayButton" and _caption_label != null:
		_caption_label.text = _play_caption
		return
	if _caption_label != null:
		_caption_label.text = CAPTION_BY_BUTTON.get(button_name, "")


func _on_play_pressed() -> void:
	if _play_mode == &"save":
		load_save(int(save_slots.call(&"newest_slot")))
		return
	# The first NEW GAME plays the opening film, like the NEW GAME button next to CONTINUE (#2239).
	if _play_mode == &"new" and play_scene_override == "":
		begin_new_game()
		return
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
		_options_menu.close()
	else:
		open_options()


func _on_options_closed() -> void:
	open_main()
	_options_button.grab_focus()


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
