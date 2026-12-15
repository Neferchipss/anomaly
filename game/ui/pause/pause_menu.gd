class_name PauseMenu
extends CanvasLayer
## Comic-styled pause menu: toggles SceneTree pause on `pause` (Escape / Start),
## releases and restores mouse capture, updates live mouse sensitivity and FOV
## via `Tune.data` (and active Camera3D), and safely restarts the current scene.

const MouseOwnerScript := preload("res://ui/mouse/mouse_owner.gd")
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const ACTION_PAUSE := &"pause"
const SettingsScript := preload("res://ui/options/settings.gd")
const SkillFeatsScript := preload("res://ui/skills/skill_feats.gd")

const SENSITIVITY_MIN: float = 0.01
const SENSITIVITY_MAX: float = 1.0
const FOV_MIN: float = 40.0
const FOV_MAX: float = 100.0

const MAIN_MENU_SCENE_PATH := "res://ui/menu/main_menu.tscn"

const WeldSlider := preload("res://ui/options/weld_slider.gd")
const MODES: Array[StringName] = [&"pistol", &"rifle", &"volley"]
const MODE_ACTIONS: Array[StringName] = [&"mode_pistol", &"mode_rifle", &"mode_volley"]
const MODE_NAMES: Array[String] = ["PISTOL", "RIFLE", "VOLLEY"]

signal pause_changed(is_paused: bool)
signal resumed()
signal restarted()
signal main_menu_requested()
signal quit_requested()
signal sensitivity_changed(value: float)
signal fov_changed(value: float)

## The `Skills` the Upgrades entry reads; empty = the autoload. Tests and proofs set their own.
var skills: Node
## The `SaveSlots` SAVE GAME writes to; empty = the autoload. Tests and proofs set their own.
var save_slots: Node

var _is_open: bool = false
var _syncing_ui: bool = false
## Level whose feat is shown; empty means "work it out from the running scene".
var level_id: StringName = &""
## Tests set this false so YES on MAIN MENU / QUIT does not leave the test scene.
var allow_scene_change: bool = true
var _confirm_root: Control
var _confirm_label: Label
var _confirm_yes: Button
var _confirm_no: Button
var _confirm_action: StringName = &""
var _confirm_return_focus: Button
## Pad button pressed on the card and not yet released (`JOY_BUTTON_INVALID` = none).
var _pad_armed: JoyButton = JOY_BUTTON_INVALID
var _pad_armed_focus: Button
## What the bus last said about the gun and tools, for the plates under the gun.
var _mode: StringName = &"pistol"
var _ammo: Dictionary = {}  # mode -> rounds in the magazine
var _satchels: int = -1

@onready var _root: Control = %Root
@onready var _hint_label: Label = %HintLabel
@onready var _sensitivity_slider: HSlider = %SensitivitySlider
@onready var _sensitivity_value_label: Label = %SensitivityValueLabel
@onready var _fov_slider: HSlider = %FovSlider
@onready var _fov_value_label: Label = %FovValueLabel
var _fov_axes_label: Label
@onready var _resume_button: Button = %ResumeButton
@onready var _restart_button: Button = %RestartButton
@onready var _restart_level_button: Button = %RestartLevelButton
@onready var _main_menu_button: Button = %MainMenuButton
@onready var _quit_button: Button = %QuitButton
@onready var _options_button: Button = %OptionsButton
@onready var _options_menu: CanvasLayer = %OptionsMenu
@onready var _tutorials_button: Button = %TutorialsButton
@onready var _tutorials_screen: TutorialsScreen = %TutorialsScreen
@onready var _feat_label: Label = %FeatLabel
@onready var _upgrades_button: Button = %UpgradesButton
@onready var _upgrades_screen: CanvasLayer = %UpgradesScreen
@onready var _codex_button: Button = %CodexButton
@onready var _codex_screen: CodexScreen = %CodexScreen
@onready var _save_button: Button = %SaveGameButton
@onready var _save_panel: SaveSlotsPanel = %SaveSlotsPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"pause_menu")
	if skills == null:
		skills = Skills
	# The screen's own `_ready` ran first and took the autoload; hand it ours.
	_upgrades_screen.skills = skills
	if save_slots == null:
		save_slots = get_node_or_null(^"/root/SaveSlots")
	_save_panel.save_slots = save_slots
	SettingsScript.shared()  # loads and applies saved settings
	if not OS.has_feature("pc"):
		_quit_button.queue_free()
		_quit_button = null
	_configure_sliders()
	_build_confirm()
	Events.weapon_mode_changed.connect(_on_mode_changed)
	Events.ammo_changed.connect(_on_ammo_changed)
	Events.satchels_changed.connect(_on_satchels_changed)
	_connect_signals()
	_setup_focus_chain()
	# RESUME has no click of its own: closing the card is the sound.
	_resume_button.set_meta(UiSfx.META, &"")
	UiSfx.hook(self)
	InputGlyphs.watch(self, refresh_hint)
	refresh_hint()
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)

	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.size_changed.connect(_fit_to_viewport)
	var card: Control = _root.get_node_or_null("Center/Card") as Control
	if card != null:
		card.minimum_size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()

	sync_from_tuning()
	_root.visible = false
	_is_open = false


func _exit_tree() -> void:
	if Events.weapon_mode_changed.is_connected(_on_mode_changed):
		Events.weapon_mode_changed.disconnect(_on_mode_changed)
		Events.ammo_changed.disconnect(_on_ammo_changed)
		Events.satchels_changed.disconnect(_on_satchels_changed)
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)
	if _is_open:
		_is_open = false
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false
		MouseOwnerScript.release(self, true)


## A presses the focused button, B backs out: the confirm box first, then Resume. Neither is on a
## `ui_*` action in this project. They act on release, so the press never reaches the game as a jump.
func _input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if pad == null or not (pad.button_index == JOY_BUTTON_A or pad.button_index == JOY_BUTTON_B):
		return
	# Options, Tutorials and Upgrades hide the card and handle their own buttons.
	if not _is_open or not _root.visible:
		_pad_armed = JOY_BUTTON_INVALID
		return
	var action: StringName = &"ui_accept" if pad.button_index == JOY_BUTTON_A else &"ui_cancel"
	if InputMap.event_is_action(event, action):
		return
	get_viewport().set_input_as_handled()
	var focused := get_viewport().gui_get_focus_owner() as Button
	if pad.pressed:
		_pad_armed = pad.button_index
		_pad_armed_focus = focused
		return
	if pad.button_index != _pad_armed:
		return
	_pad_armed = JOY_BUTTON_INVALID
	if pad.button_index == JOY_BUTTON_B:
		if is_confirm_open():
			close_confirm()
		else:
			resume()
	elif focused != null and focused == _pad_armed_focus and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_confirm_open():
		if event.is_action_pressed(&"ui_cancel", false) or event.is_action_pressed(ACTION_PAUSE, false):
			close_confirm()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(ACTION_PAUSE, false):
		# The death screen, the level-clear card, a terminal's Upgrades and the ending card own the
		# pause action while open.
		if not _is_open and _blocking_screen_up():
			return
		toggle_pause()
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


## A lost pad (battery, cable) pauses the fight instead of letting the player die
## unseen. Reconnecting never unpauses: the player resumes from the card.
func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if connected or _is_open or _pause_after_intro() or _blocking_screen_up():
		return
	pause()


## Alt-tab, Win key or a notification takes the window's focus: pause so the fight never runs on
## unseen. Regaining focus never resumes; the player presses Resume. Skipped headless, where the
## window never had focus (tests call `_on_window_focus_lost` directly).
func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_FOCUS_OUT and what != NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		return
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	_on_window_focus_lost()


func _on_window_focus_lost() -> void:
	if _is_open or _pause_after_intro() or _blocking_screen_up():
		return
	# Drop queued input so no key or click from before the alt-tab lands after Resume.
	Input.flush_buffered_events()
	pause()


## An enemy intro ends by itself, so with nobody at the controls the card opens once it has closed
## (#2336). True = one is up and the pause is waiting. An intro freed with its level never closes.
func _pause_after_intro() -> bool:
	if not is_inside_tree():
		return false
	for node: Node in get_tree().get_nodes_in_group(&"enemy_intro"):
		var intro := node as EnemyIntro
		if intro != null and intro.is_open():
			if not intro.closed.is_connected(_on_intro_closed):
				intro.closed.connect(_on_intro_closed, CONNECT_ONE_SHOT)
			return true
	return false


## `closed` comes after the intro's own unpause.
func _on_intro_closed(_id: StringName) -> void:
	if not _blocking_screen_up():
		pause()


func _blocking_screen_up() -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	# Each of these already pauses the tree and owns the screen while open: a skill terminal's
	# Upgrades screen and the ending card sit above the pause layer, so a card opened under them
	# would stay behind once they close (#1549).
	for group: StringName in [&"enemy_intro", &"item_screen", &"death_screen", &"end_card", &"skill_terminal", &"ending_screen"]:
		for node: Node in tree.get_nodes_in_group(group):
			if node.has_method(&"is_open") and node.call(&"is_open"):
				return true
	return false


func is_menu_open() -> bool:
	return _is_open


func toggle_pause() -> void:
	set_paused(not _is_open)


func pause() -> void:
	set_paused(true)


func resume() -> void:
	set_paused(false)


func set_paused(paused: bool) -> void:
	if _is_open == paused:
		return

	_is_open = paused
	_pad_armed = JOY_BUTTON_INVALID
	UiSfx.play(&"pause_open" if paused else &"pause_close")
	var tree: SceneTree = get_tree()
	if _is_open:
		sync_from_tuning()
		refresh_feat()
		refresh_loadout()
		_refresh_upgrades_entry()
		_refresh_save_entry()
		if _root != null:
			_root.visible = true
		if tree != null:
			tree.paused = true
		MouseOwnerScript.hold(self)
		if _resume_button != null and is_inside_tree():
			_resume_button.grab_focus()
	else:
		close_confirm(false)
		_options_menu.close()
		_upgrades_screen.close()
		_codex_screen.close()
		_save_panel.close()
		_tutorials_screen.close()
		if _root != null:
			_root.visible = false
		if tree != null:
			tree.paused = false
		MouseOwnerScript.release(self)
		resumed.emit()

	pause_changed.emit(_is_open)


## The feat line: this level's feat and whether `Skills` has paid it.
func refresh_feat() -> void:
	var id: StringName = level_id
	if id == &"":
		var scene: Node = get_tree().current_scene if is_inside_tree() else null
		id = SkillFeatsScript.level_id_for_path(scene.scene_file_path if scene != null else "")
	var status: Dictionary = SkillFeatsScript.status(id)
	var text: String = str(status["text"])
	if bool(status["has_feat"]):
		var earned: bool = bool(status["done"])
		text = "FEAT: %s  ·  %s" % [text, "EARNED" if earned else "NOT YET"]
		_feat_label.add_theme_color_override(&"font_color", Color("8fc46a") if earned else PlateArt.CREAM)
	else:
		text = "FEAT: " + text
	_feat_label.text = text


func open_options() -> void:
	pause()
	_root.visible = false
	_options_menu.open()


func _on_options_closed() -> void:
	if not _is_open:
		return
	sync_from_tuning()
	_root.visible = true
	_options_button.grab_focus()


func open_tutorials() -> void:
	pause()
	_root.visible = false
	_tutorials_screen.open()


func _on_tutorials_closed() -> void:
	if not _is_open:
		return
	_root.visible = true
	_tutorials_button.grab_focus()


## Opens the skill tree over the pause menu. Does nothing while `Skills` is closed (in a fight).
func open_upgrades() -> void:
	if not skills.is_open():
		return
	pause()
	_root.visible = false
	_upgrades_screen.open()


func _on_upgrades_closed() -> void:
	if not _is_open:
		return
	_root.visible = true
	_upgrades_button.grab_focus()


func open_codex() -> void:
	pause()
	_root.visible = false
	_codex_screen.open()


func _on_codex_closed() -> void:
	if not _is_open:
		return
	_root.visible = true
	_codex_button.grab_focus()


## SAVE GAME: the slot list, saving the last checkpoint (#1952).
func open_save_slots() -> void:
	if save_slots == null or not save_slots.call(&"can_save"):
		return
	pause()
	_root.visible = false
	_save_panel.open(SaveSlotsPanel.Mode.SAVE)


func _on_save_panel_closed() -> void:
	if not _is_open:
		return
	_root.visible = true
	_save_button.grab_focus()


## Greyed outside a level: there is no checkpoint to save.
func _refresh_save_entry() -> void:
	_save_button.disabled = save_slots == null or not save_slots.call(&"can_save")


## Greyed in a fight, with the reason on the button itself.
func _refresh_upgrades_entry() -> void:
	var open: bool = skills.is_open()
	_upgrades_button.disabled = not open
	_upgrades_button.text = "UPGRADES" if open else "UPGRADES · LOCKED IN A FIGHT"
	_restart_button.disabled = open  # the tree is closed exactly while an arena fight is on


## RESTART ARENA: the death screen's respawn path.
func restart_arena() -> void:
	set_paused(false)
	restarted.emit()
	Events.restart_requested.emit()
	# A dead player already respawned from the signal; a living one goes through the same path.
	var tree: SceneTree = get_tree()
	if tree != null:
		for h: Node in tree.get_nodes_in_group(&"player_health"):
			h.call(&"restart_alive")


func restart_scene() -> Error:
	set_paused(false)
	skills.restart_level()
	restarted.emit()
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return ERR_UNCONFIGURED
	# This run's progress is lost, CONTINUE included: the reloaded level writes a fresh start (#2399).
	if save_slots != null and save_slots.has_method(&"mark_restart"):
		save_slots.call(&"mark_restart")
	var path: String = tree.current_scene.scene_file_path
	if path.is_empty():
		return tree.reload_current_scene()
	return SceneLoader.go(path)


func go_to_main_menu() -> Error:
	var tree: SceneTree = get_tree()
	set_paused(false)
	if tree != null:
		tree.paused = false
	MouseOwnerScript.release(self, true)
	main_menu_requested.emit()
	if not ResourceLoader.exists(MAIN_MENU_SCENE_PATH):
		push_error("PauseMenu: main menu scene not found: %s" % MAIN_MENU_SCENE_PATH)
		return ERR_FILE_NOT_FOUND
	if not allow_scene_change or tree == null:
		return OK
	return SceneLoader.go(MAIN_MENU_SCENE_PATH)


func quit_to_desktop() -> void:
	quit_requested.emit()
	if allow_scene_change and get_tree() != null:
		get_tree().quit()


func is_confirm_open() -> bool:
	return _confirm_root != null and _confirm_root.visible


## Asks first. `action` is `restart_level`, `main_menu` or `quit`.
func open_confirm(action: StringName) -> void:
	var texts: Dictionary = {
		&"restart_level": "RESTART THE LEVEL?\nThis run's progress is lost.",
		&"main_menu": "BACK TO THE MAIN MENU?\nThis run's progress is lost.",
		&"quit": "QUIT TO DESKTOP?\nThis run's progress is lost.",
	}
	if not texts.has(action):
		return
	_confirm_action = action
	_confirm_return_focus = get_viewport().gui_get_focus_owner() as Button if is_inside_tree() else null
	_confirm_label.text = str(texts[action])
	_confirm_root.visible = true
	_confirm_no.grab_focus()


func close_confirm(restore_focus: bool = true) -> void:
	if _confirm_root == null or not _confirm_root.visible:
		return
	_confirm_root.visible = false
	_confirm_action = &""
	if restore_focus:
		UiSfx.play(&"back") # NO, Escape or B; YES goes on to its action
	if restore_focus and _confirm_return_focus != null and is_instance_valid(_confirm_return_focus) and _is_open:
		_confirm_return_focus.grab_focus()


func _on_confirm_yes() -> void:
	var action: StringName = _confirm_action
	close_confirm(false)
	match action:
		&"restart_level":
			restart_scene()
		&"main_menu":
			go_to_main_menu()
		&"quit":
			quit_to_desktop()


func _build_confirm() -> void:
	_confirm_root = Control.new()
	_confirm_root.name = "Confirm"
	_confirm_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_root.visible = false
	_root.add_child(_confirm_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(PlateArt.INK, 0.82)
	_confirm_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm_root.add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(600, 0)
	box.add_theme_constant_override(&"separation", 22)
	center.add_child(box)
	var question := PlateLabel.new()
	question.name = "ConfirmLabel"
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.custom_minimum_size = Vector2(0, 120)
	question.seed = 50
	_confirm_label = question
	box.add_child(_confirm_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 24)
	box.add_child(row)
	_confirm_yes = _make_confirm_button("YES", &"ConfirmYes")
	_confirm_no = _make_confirm_button("NO", &"ConfirmNo")
	row.add_child(_confirm_yes)
	row.add_child(_confirm_no)
	_confirm_yes.focus_neighbor_right = _confirm_yes.get_path_to(_confirm_no)
	_confirm_no.focus_neighbor_left = _confirm_no.get_path_to(_confirm_yes)
	_confirm_yes.focus_neighbor_left = NodePath(".")
	_confirm_no.focus_neighbor_right = NodePath(".")
	_confirm_yes.focus_neighbor_top = NodePath(".")
	_confirm_yes.focus_neighbor_bottom = NodePath(".")
	_confirm_no.focus_neighbor_top = NodePath(".")
	_confirm_no.focus_neighbor_bottom = NodePath(".")
	_confirm_yes.pressed.connect(_on_confirm_yes)
	_confirm_no.pressed.connect(close_confirm)
	_confirm_no.set_meta(UiSfx.META, &"")


func _make_confirm_button(text: String, node_name: StringName) -> Button:
	var b := MetalPlate.new()
	b.name = node_name
	b.text = text
	b.seed = hash(node_name) % 100
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func set_mouse_sensitivity(value: float) -> void:
	var clamped: float = clampf(value, SENSITIVITY_MIN, SENSITIVITY_MAX)
	SettingsScript.shared().set_value(&"mouse_sensitivity", clamped)
	if _sensitivity_slider != null and not is_equal_approx(_sensitivity_slider.value, clamped):
		_syncing_ui = true
		_sensitivity_slider.set_value_no_signal(clamped)
		_syncing_ui = false
	_update_sensitivity_label(clamped)
	sensitivity_changed.emit(clamped)


func set_fov(value: float) -> void:
	var clamped: float = clampf(value, FOV_MIN, FOV_MAX)
	SettingsScript.shared().set_value(&"fov", clamped)
	if _fov_slider != null and not is_equal_approx(_fov_slider.value, clamped):
		_syncing_ui = true
		_fov_slider.set_value_no_signal(clamped)
		_syncing_ui = false
	_update_fov_label(clamped)
	fov_changed.emit(clamped)


func sync_from_tuning() -> void:
	var sens: float = 0.12
	var fov: float = 68.0
	if Tune != null and Tune.data != null:
		sens = clampf(Tune.data.player_mouse_sensitivity_deg, SENSITIVITY_MIN, SENSITIVITY_MAX)
		fov = clampf(Tune.data.player_fov_deg, FOV_MIN, FOV_MAX)

	_syncing_ui = true
	if _sensitivity_slider != null:
		_sensitivity_slider.set_value_no_signal(sens)
	if _fov_slider != null:
		_fov_slider.set_value_no_signal(fov)
	_syncing_ui = false

	_update_sensitivity_label(sens)
	_update_fov_label(fov)


func _configure_sliders() -> void:
	# Same "68° V (103° H)" text as Options, under the slider (the value label keeps the bare number).
	_fov_axes_label = Label.new()
	_fov_axes_label.add_theme_font_size_override(&"font_size", 14)
	_fov_axes_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fov_slider.get_parent().add_child(_fov_axes_label)
	for slider: HSlider in [_sensitivity_slider, _fov_slider]:
		WeldSlider.attach(slider)

	_sensitivity_slider.min_value = SENSITIVITY_MIN
	_sensitivity_slider.max_value = SENSITIVITY_MAX
	_sensitivity_slider.step = 0.01

	_fov_slider.min_value = FOV_MIN
	_fov_slider.max_value = FOV_MAX
	_fov_slider.step = 1.0


func _connect_signals() -> void:
	_resume_button.pressed.connect(_on_resume_pressed)
	_restart_button.pressed.connect(restart_arena)
	_restart_level_button.pressed.connect(open_confirm.bind(&"restart_level"))
	_main_menu_button.pressed.connect(open_confirm.bind(&"main_menu"))
	if _quit_button != null:
		_quit_button.pressed.connect(open_confirm.bind(&"quit"))
	_options_button.pressed.connect(open_options)
	_options_menu.closed.connect(_on_options_closed)
	_upgrades_button.pressed.connect(open_upgrades)
	_tutorials_button.pressed.connect(open_tutorials)
	_tutorials_screen.closed.connect(_on_tutorials_closed)
	_upgrades_screen.closed.connect(_on_upgrades_closed)
	_codex_button.pressed.connect(open_codex)
	_codex_screen.closed.connect(_on_codex_closed)
	_save_button.pressed.connect(open_save_slots)
	_save_panel.closed.connect(_on_save_panel_closed)
	_sensitivity_slider.value_changed.connect(_on_sensitivity_slider_changed)
	_fov_slider.value_changed.connect(_on_fov_slider_changed)


func _setup_focus_chain() -> void:
	_sensitivity_slider.focus_neighbor_bottom = _fov_slider.get_path()
	_fov_slider.focus_neighbor_top = _sensitivity_slider.get_path()
	var order: Array[Button] = [_resume_button, _upgrades_button, _save_button, _options_button, _restart_button, _restart_level_button, _main_menu_button]
	if _quit_button != null:
		order.append(_quit_button)
	order.append(_codex_button)  # under the column
	_fov_slider.focus_neighbor_bottom = order[0].get_path()
	_sensitivity_slider.focus_neighbor_top = order[order.size() - 1].get_path()
	for i: int in range(order.size()):
		order[i].focus_neighbor_top = order[i - 1].get_path() if i > 0 else _fov_slider.get_path()
		order[i].focus_neighbor_bottom = order[i + 1].get_path() if i < order.size() - 1 else _sensitivity_slider.get_path()
	# Tutorials sits in the header: left/right reaches it from the buttons above the arena ones.
	for button: Button in [_resume_button, _upgrades_button, _options_button]:
		button.focus_neighbor_left = _tutorials_button.get_path()
		button.focus_neighbor_right = _tutorials_button.get_path()
	_tutorials_button.focus_neighbor_left = _resume_button.get_path()
	_tutorials_button.focus_neighbor_right = _resume_button.get_path()
	_tutorials_button.focus_neighbor_bottom = _resume_button.get_path()
	_tutorials_button.focus_neighbor_top = NodePath(".")


func _fit_to_viewport() -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null or _root == null:
		return
	var view: Vector2 = viewport.get_visible_rect().size
	# The card is taller than 720 design px: shrink until its last button (Quit) is on screen (#1273).
	var card: Control = _root.get_node_or_null("Center/Card") as Control
	var design: Vector2 = DESIGN_SIZE
	if card != null:
		design = DESIGN_SIZE.max(card.get_combined_minimum_size())
	var factor: float = minf(view.x / design.x, view.y / design.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor


func _update_sensitivity_label(value: float) -> void:
	if _sensitivity_value_label != null:
		_sensitivity_value_label.text = "%.2f" % value


func _update_fov_label(value: float) -> void:
	if _fov_value_label != null:
		_fov_value_label.text = "%d°" % roundi(value)
	if _fov_axes_label != null:
		_fov_axes_label.text = SettingsScript.fov_text(value)


## The three gun modes and the two tools under the gun. The bus has no "current state" query, so a
## mode that has not reported yet reads `--`.
func refresh_loadout() -> void:
	var gamepad: bool = InputGlyphs.using_gamepad(get_tree())
	var plates: Array[PlateLabel] = [%PistolPlate, %RiflePlate, %VolleyPlate]
	for i: int in MODES.size():
		var plate: PlateLabel = plates[i]
		var have: bool = MODES[i] != &"volley" or skills.is_tool_available(&"volley")
		plate.kind = "shut" if not have else ("powered" if MODES[i] == _mode else "steel")
		plate.text = "%s  %s" % [InputGlyphs.get_action_label(MODE_ACTIONS[i], gamepad,
				InputGlyphs.active_joy_name()), MODE_NAMES[i]]
		var ammo: Label = plate.get_node(^"Ammo")
		ammo.text = str(_ammo[MODES[i]]) if have and _ammo.has(MODES[i]) else "--"
		ammo.add_theme_color_override(&"font_color", PlateArt.TEXT[StringName(plate.kind)])
	var grapple: bool = skills.is_tool_available(&"grapple")
	%GrapplePlate.kind = "steel" if grapple else "shut"
	%GrapplePlate.text = "GRAPPLE" if grapple else "GRAPPLE · LOCKED"
	%GunView.set_mode(_mode)
	var satchel: bool = skills.is_tool_available(&"satchel")
	%SatchelPlate.kind = "steel" if satchel else "shut"
	if not satchel:
		%SatchelPlate.text = "SATCHEL · LOCKED"
	else:
		%SatchelPlate.text = "SATCHEL %d" % _satchels if _satchels >= 0 else "SATCHEL"


func _on_mode_changed(mode: StringName) -> void:
	_mode = mode
	if _is_open:
		refresh_loadout()


func _on_ammo_changed(mode: StringName, in_mag: int, _reserve: int) -> void:
	_ammo[mode] = in_mag
	if _is_open:
		refresh_loadout()


func _on_satchels_changed(count: int) -> void:
	_satchels = count
	if _is_open:
		refresh_loadout()


func _on_resume_pressed() -> void:
	resume()


func _on_sensitivity_slider_changed(value: float) -> void:
	if _syncing_ui:
		return
	set_mouse_sensitivity(value)


func _on_fov_slider_changed(value: float) -> void:
	if _syncing_ui:
		return
	set_fov(value)


func refresh_hint() -> void:
	var gamepad: bool = InputGlyphs.using_gamepad(get_tree())
	_hint_label.text = InputGlyphs.get_action_label(&"pause", gamepad, InputGlyphs.active_joy_name())
