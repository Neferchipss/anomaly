class_name DeathScreen
extends CanvasLayer
## Comic-styled defeat overlay wired to contract `restart` (#5):
## opens on `Events.player_died`, releases mouse capture and pauses the tree,
## emits `Events.restart_requested` on Restart arena, closes cleanly on
## `Events.player_respawned`, or returns to `res://ui/menu/main_menu.tscn`.

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const MAIN_MENU_SCENE_PATH := "res://ui/menu/main_menu.tscn"
const GROUP_DEATH_SCREEN := &"death_screen"
const ACTION_PAUSE := &"pause"

const OPEN_ANIM_S: float = 0.12
const OPEN_START_SCALE := Vector2(0.92, 0.92)

signal opened()
signal closed()
signal restart_triggered()
signal main_menu_requested()

## Set false in headless tests to validate Main menu without replacing the runner tree.
@export var allow_scene_change: bool = true

var _is_open: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _has_saved_mouse_mode: bool = false
var _open_tween: Tween = null

var _primary_normal: StyleBoxFlat
var _primary_focused: StyleBoxFlat
var _secondary_normal: StyleBoxFlat
var _secondary_focused: StyleBoxFlat

@onready var _root: Control = %Root
@onready var _hint_label: Label = %HintLabel
@onready var _backdrop: ColorRect = %Backdrop
@onready var _card: PanelContainer = %Card
@onready var _restart_button: Button = %RestartButton
@onready var _main_menu_button: Button = %MainMenuButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not is_in_group(GROUP_DEATH_SCREEN):
		add_to_group(GROUP_DEATH_SCREEN)

	_cache_button_styles()
	InputGlyphs.watch(self, refresh_hint)
	refresh_hint()
	_connect_signals()
	_setup_focus_chain()
	UiSfx.hook(self)

	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()

	_root.visible = false
	_is_open = false


func _exit_tree() -> void:
	_kill_open_tween()
	if Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)
	if Events.player_respawned.is_connected(_on_player_respawned):
		Events.player_respawned.disconnect(_on_player_respawned)
	if _is_open:
		_is_open = false
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false
		if _has_saved_mouse_mode:
			Input.mouse_mode = _previous_mouse_mode
			_has_saved_mouse_mode = false


func _input(event: InputEvent) -> void:
	if not _is_open:
		return

	var viewport: Viewport = get_viewport()
	if viewport == null:
		return

	# Block PauseMenu and cancel actions while dead so menus never overlap.
	if event.is_action_pressed(ACTION_PAUSE, false) or event.is_action_pressed(&"ui_cancel", false):
		viewport.set_input_as_handled()
		return

	# Support WASD vertical navigation on keyboard without double-stepping gamepad sticks.
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		if event.is_action(&"move_forward"):
			_move_focus(SIDE_TOP)
			viewport.set_input_as_handled()
			return
		if event.is_action(&"move_back"):
			_move_focus(SIDE_BOTTOM)
			viewport.set_input_as_handled()
			return

	# Ensure gamepad A / D-pad / B behave consistently across controller mappings.
	if event is InputEventJoypadButton and event.is_pressed():
		var pad: InputEventJoypadButton = event as InputEventJoypadButton
		if pad.button_index == JOY_BUTTON_B:
			viewport.set_input_as_handled()
			return
		if pad.button_index == JOY_BUTTON_DPAD_UP and not InputMap.event_is_action(event, &"ui_up"):
			_move_focus(SIDE_TOP)
			viewport.set_input_as_handled()
			return
		if pad.button_index == JOY_BUTTON_DPAD_DOWN and not InputMap.event_is_action(event, &"ui_down"):
			_move_focus(SIDE_BOTTOM)
			viewport.set_input_as_handled()
			return
		if pad.button_index == JOY_BUTTON_A and not InputMap.event_is_action(event, &"ui_accept"):
			_activate_focused_button()
			viewport.set_input_as_handled()
			return

	# Recover focus onto Restart arena if a UI nav/accept input arrives with no focus owner.
	if (event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_accept")) \
			and not _is_our_button(viewport.gui_get_focus_owner()):
		_restart_button.grab_focus()
		if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down"):
			viewport.set_input_as_handled()


func is_open() -> bool:
	return _is_open


func open() -> void:
	if _is_open:
		return

	_is_open = true
	UiSfx.play(&"death_screen")
	_previous_mouse_mode = Input.mouse_mode
	_has_saved_mouse_mode = true

	_root.visible = true
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_play_open_animation()
	if _restart_button != null and is_inside_tree():
		_restart_button.grab_focus()
	_refresh_button_styles()

	opened.emit()


func close() -> void:
	if not _is_open:
		return

	_kill_open_tween()
	_reset_visual_transform()
	_is_open = false
	_root.visible = false

	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false
	if _has_saved_mouse_mode:
		Input.mouse_mode = _previous_mouse_mode
		_has_saved_mouse_mode = false

	closed.emit()


func request_restart() -> void:
	if not _is_open:
		return
	restart_triggered.emit()
	Events.restart_requested.emit()


func go_to_main_menu() -> Error:
	_kill_open_tween()
	_reset_visual_transform()
	_is_open = false
	_has_saved_mouse_mode = false
	if _root != null:
		_root.visible = false

	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	main_menu_requested.emit()

	if not ResourceLoader.exists(MAIN_MENU_SCENE_PATH):
		push_error("DeathScreen: main menu scene not found: %s" % MAIN_MENU_SCENE_PATH)
		return ERR_FILE_NOT_FOUND
	if not allow_scene_change:
		var packed: Resource = ResourceLoader.load(MAIN_MENU_SCENE_PATH)
		return OK if packed is PackedScene else ERR_CANT_OPEN
	if tree == null:
		return ERR_UNCONFIGURED
	return SceneLoader.go(MAIN_MENU_SCENE_PATH)


func _connect_signals() -> void:
	Events.player_died.connect(_on_player_died)
	Events.player_respawned.connect(_on_player_respawned)

	_restart_button.pressed.connect(_on_restart_pressed)
	_main_menu_button.pressed.connect(_on_main_menu_pressed)

	for btn: Button in [_restart_button, _main_menu_button]:
		btn.focus_entered.connect(_on_button_focus_changed)
		btn.focus_exited.connect(_on_button_focus_changed)
		btn.mouse_entered.connect(_on_button_mouse_entered.bind(btn))


func _setup_focus_chain() -> void:
	var to_menu: NodePath = _restart_button.get_path_to(_main_menu_button)
	var to_restart: NodePath = _main_menu_button.get_path_to(_restart_button)

	_restart_button.focus_neighbor_top = to_menu
	_restart_button.focus_neighbor_bottom = to_menu
	_restart_button.focus_neighbor_left = NodePath(".")
	_restart_button.focus_neighbor_right = NodePath(".")
	_restart_button.focus_next = to_menu
	_restart_button.focus_previous = to_menu

	_main_menu_button.focus_neighbor_top = to_restart
	_main_menu_button.focus_neighbor_bottom = to_restart
	_main_menu_button.focus_neighbor_left = NodePath(".")
	_main_menu_button.focus_neighbor_right = NodePath(".")
	_main_menu_button.focus_next = to_restart
	_main_menu_button.focus_previous = to_restart


func _cache_button_styles() -> void:
	_primary_normal = (_restart_button.get_theme_stylebox(&"normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
	_primary_focused = (_restart_button.get_theme_stylebox(&"hover") as StyleBoxFlat).duplicate() as StyleBoxFlat
	_primary_focused.border_width_left = 10

	_secondary_normal = (_main_menu_button.get_theme_stylebox(&"normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
	_secondary_focused = (_main_menu_button.get_theme_stylebox(&"hover") as StyleBoxFlat).duplicate() as StyleBoxFlat
	_secondary_focused.border_width_left = 10

	# Godot 4 draws the "focus" stylebox on top of button text; keep it empty and swap "normal".
	_restart_button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	_main_menu_button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	_refresh_button_styles()


func _refresh_button_styles() -> void:
	if _restart_button != null and _primary_normal != null and _primary_focused != null:
		_restart_button.add_theme_stylebox_override(
			&"normal",
			_primary_focused if _restart_button.has_focus() else _primary_normal,
		)
	if _main_menu_button != null and _secondary_normal != null and _secondary_focused != null:
		_main_menu_button.add_theme_stylebox_override(
			&"normal",
			_secondary_focused if _main_menu_button.has_focus() else _secondary_normal,
		)


func apply_viewport_size(view: Vector2) -> void:
	if _root == null:
		return
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor


func _fit_to_viewport() -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	apply_viewport_size(viewport.get_visible_rect().size)


func _play_open_animation() -> void:
	_kill_open_tween()
	if _card == null or _backdrop == null:
		return
	var card_size: Vector2 = _card.size
	if card_size.x <= 0.0 or card_size.y <= 0.0:
		card_size = _card.get_combined_minimum_size()
	_card.pivot_offset = card_size * 0.5
	_card.scale = OPEN_START_SCALE
	_backdrop.modulate.a = 0.65

	_open_tween = create_tween()
	_open_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_open_tween.set_parallel(true)
	_open_tween.tween_property(_card, ^"scale", Vector2.ONE, OPEN_ANIM_S) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_backdrop, ^"modulate:a", 1.0, OPEN_ANIM_S * 0.85) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _kill_open_tween() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = null


func _reset_visual_transform() -> void:
	if _card != null:
		_card.scale = Vector2.ONE
	if _backdrop != null:
		_backdrop.modulate.a = 1.0


func _move_focus(side: Side) -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var owner_ctrl: Control = viewport.gui_get_focus_owner()
	if not _is_our_button(owner_ctrl):
		_restart_button.grab_focus()
		return
	var next_ctrl: Control = owner_ctrl.find_valid_focus_neighbor(side)
	if next_ctrl != null:
		next_ctrl.grab_focus()


func _activate_focused_button() -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var focused: Control = viewport.gui_get_focus_owner()
	if focused == _restart_button:
		_restart_button.pressed.emit()
	elif focused == _main_menu_button:
		_main_menu_button.pressed.emit()
	else:
		_restart_button.grab_focus()


func _is_our_button(ctrl: Control) -> bool:
	return ctrl != null and (ctrl == _restart_button or ctrl == _main_menu_button)


func _on_player_died() -> void:
	open()


func _on_player_respawned() -> void:
	close()


func _on_restart_pressed() -> void:
	request_restart()


func _on_main_menu_pressed() -> void:
	go_to_main_menu()


func _on_button_focus_changed() -> void:
	_refresh_button_styles()


func _on_button_mouse_entered(btn: Button) -> void:
	if _is_open and btn != null and btn.focus_mode != Control.FOCUS_NONE:
		btn.grab_focus()


func refresh_hint() -> void:
	var tree: SceneTree = get_tree()
	_hint_label.text = InputGlyphs.menu_hint(InputGlyphs.using_gamepad(tree), InputGlyphs.active_joy_name())
