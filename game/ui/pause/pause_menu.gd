class_name PauseMenu
extends CanvasLayer
## Comic-styled pause menu: toggles SceneTree pause on `pause` (Escape / Start),
## releases and restores mouse capture, updates live mouse sensitivity and FOV
## via `Tune.data` (and active Camera3D), and safely restarts the current scene.

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const ACTION_PAUSE := &"pause"
const SettingsScript := preload("res://ui/options/settings.gd")
const SkillFeatsScript := preload("res://ui/skills/skill_feats.gd")

const SENSITIVITY_MIN: float = 0.01
const SENSITIVITY_MAX: float = 1.0
const FOV_MIN: float = 40.0
const FOV_MAX: float = 100.0

const INK_COLOR := Color("141012")
const GRABBER_FILL := Color("f4ecdf")
const GRABBER_HOVER_FILL := Color("d2bb8d")

signal pause_changed(is_paused: bool)
signal resumed()
signal restarted()
signal sensitivity_changed(value: float)
signal fov_changed(value: float)

## The `Skills` the Upgrades entry reads; empty = the autoload. Tests and proofs set their own.
var skills: Node

var _is_open: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _has_saved_mouse_mode: bool = false
var _syncing_ui: bool = false
## Level whose feat is shown; empty means "work it out from the running scene".
var level_id: StringName = &""

@onready var _root: Control = %Root
@onready var _sensitivity_slider: HSlider = %SensitivitySlider
@onready var _sensitivity_value_label: Label = %SensitivityValueLabel
@onready var _fov_slider: HSlider = %FovSlider
@onready var _fov_value_label: Label = %FovValueLabel
@onready var _resume_button: Button = %ResumeButton
@onready var _restart_button: Button = %RestartButton
@onready var _options_button: Button = %OptionsButton
@onready var _options_menu: CanvasLayer = %OptionsMenu
@onready var _feat_label: Label = %FeatLabel
@onready var _upgrades_button: Button = %UpgradesButton
@onready var _upgrades_screen: CanvasLayer = %UpgradesScreen


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if skills == null:
		skills = Skills
	# The screen's own `_ready` ran first and took the autoload; hand it ours.
	_upgrades_screen.skills = skills
	SettingsScript.shared()  # loads and applies saved settings
	_configure_sliders()
	_connect_signals()
	_setup_focus_chain()

	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()

	sync_from_tuning()
	_root.visible = false
	_is_open = false


func _exit_tree() -> void:
	if _is_open:
		_is_open = false
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false
		if _has_saved_mouse_mode:
			Input.mouse_mode = _previous_mouse_mode
			_has_saved_mouse_mode = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_PAUSE, false):
		# The death screen and the level-clear card own the pause action while open.
		if not _is_open and _blocking_screen_up():
			return
		toggle_pause()
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func _blocking_screen_up() -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	for group: StringName in [&"death_screen", &"level_clear_screen"]:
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
	var tree: SceneTree = get_tree()
	if _is_open:
		_previous_mouse_mode = Input.mouse_mode
		_has_saved_mouse_mode = true
		sync_from_tuning()
		refresh_feat()
		_refresh_upgrades_entry()
		if _root != null:
			_root.visible = true
		if tree != null:
			tree.paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if _resume_button != null and is_inside_tree():
			_resume_button.grab_focus()
	else:
		_options_menu.close()
		_upgrades_screen.close()
		if _root != null:
			_root.visible = false
		if tree != null:
			tree.paused = false
		if _has_saved_mouse_mode:
			Input.mouse_mode = _previous_mouse_mode
			_has_saved_mouse_mode = false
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
		_feat_label.add_theme_color_override(&"font_color", Color("8fc46a") if earned else Color("d2bb8d"))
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


## Greyed in a fight, with the reason on the button itself.
func _refresh_upgrades_entry() -> void:
	var open: bool = skills.is_open()
	_upgrades_button.disabled = not open
	_upgrades_button.text = "UPGRADES" if open else "UPGRADES · LOCKED IN A FIGHT"


func restart_scene() -> Error:
	set_paused(false)
	restarted.emit()
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return ERR_UNCONFIGURED
	return tree.reload_current_scene()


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
	var grabber_normal: ImageTexture = _make_grabber_texture(GRABBER_FILL, INK_COLOR)
	var grabber_highlight: ImageTexture = _make_grabber_texture(GRABBER_HOVER_FILL, INK_COLOR)

	for slider: HSlider in [_sensitivity_slider, _fov_slider]:
		slider.add_theme_icon_override(&"grabber", grabber_normal)
		slider.add_theme_icon_override(&"grabber_highlight", grabber_highlight)

	_sensitivity_slider.min_value = SENSITIVITY_MIN
	_sensitivity_slider.max_value = SENSITIVITY_MAX
	_sensitivity_slider.step = 0.01

	_fov_slider.min_value = FOV_MIN
	_fov_slider.max_value = FOV_MAX
	_fov_slider.step = 1.0


func _connect_signals() -> void:
	_resume_button.pressed.connect(_on_resume_pressed)
	_restart_button.pressed.connect(_on_restart_pressed)
	_options_button.pressed.connect(open_options)
	_options_menu.closed.connect(_on_options_closed)
	_upgrades_button.pressed.connect(open_upgrades)
	_upgrades_screen.closed.connect(_on_upgrades_closed)
	_sensitivity_slider.value_changed.connect(_on_sensitivity_slider_changed)
	_fov_slider.value_changed.connect(_on_fov_slider_changed)


func _setup_focus_chain() -> void:
	_sensitivity_slider.focus_neighbor_top = _restart_button.get_path()
	_sensitivity_slider.focus_neighbor_bottom = _fov_slider.get_path()
	_fov_slider.focus_neighbor_top = _sensitivity_slider.get_path()
	_fov_slider.focus_neighbor_bottom = _resume_button.get_path()
	_resume_button.focus_neighbor_top = _fov_slider.get_path()
	_resume_button.focus_neighbor_bottom = _upgrades_button.get_path()
	_upgrades_button.focus_neighbor_top = _resume_button.get_path()
	_upgrades_button.focus_neighbor_bottom = _options_button.get_path()
	_options_button.focus_neighbor_top = _upgrades_button.get_path()
	_options_button.focus_neighbor_bottom = _restart_button.get_path()
	_restart_button.focus_neighbor_top = _options_button.get_path()
	_restart_button.focus_neighbor_bottom = _sensitivity_slider.get_path()


func _fit_to_viewport() -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null or _root == null:
		return
	var view: Vector2 = viewport.get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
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


func _make_grabber_texture(fill: Color, border: Color) -> ImageTexture:
	var width: int = 18
	var height: int = 26
	var border_px: int = 3
	var img: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y: int in range(height):
		for x: int in range(width):
			var is_edge: bool = x < border_px or x >= width - border_px or y < border_px or y >= height - border_px
			img.set_pixel(x, y, border if is_edge else fill)
	return ImageTexture.create_from_image(img)


func _on_resume_pressed() -> void:
	resume()


func _on_restart_pressed() -> void:
	restart_scene()


func _on_sensitivity_slider_changed(value: float) -> void:
	if _syncing_ui:
		return
	set_mouse_sensitivity(value)


func _on_fov_slider_changed(value: float) -> void:
	if _syncing_ui:
		return
	set_fov(value)
