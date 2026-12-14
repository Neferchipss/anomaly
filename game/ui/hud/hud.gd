extends CanvasLayer
## Combat HUD: health segments, segmented Rage bar, active Multi-F mode/ammo, satchel count,
## grapple/Rage prompts, mode crosshair and weapon audio.
## Fed only by the `Events` bus (contract `event-bus`, #5).

const HealthPanelScript := preload("res://ui/hud/health_panel.gd")
const RageBarScript := preload("res://ui/hud/rage_bar.gd")
const ScreenEdgeFxScript := preload("res://ui/hud/screen_edge_fx.gd")
const SatchelCounterScript := preload("res://ui/hud/satchel_counter.gd")
const GrapplePromptScript := preload("res://ui/hud/grapple_prompt.gd")
const InputDeviceScript := preload("res://ui/hud/input_device.gd")
const FirstUseHintsScript := preload("res://ui/hud/first_use_hints.gd")
const LessonPromptScript := preload("res://ui/hud/lesson_prompt.gd")
const SkillPointPromptScript := preload("res://ui/skills/skill_point_prompt.gd")

## Where the release hint under the player finds this HUD (#2187).
const GROUP := &"hud"
## The layout is authored at this size and scaled to the window.
const DESIGN_SIZE := Vector2(1280.0, 720.0)
## Child layers drawn apart from the HUD root, hidden with it under a menu (#1834).
const OVERLAY_PATHS: Array[NodePath] = [
	^"DamageNumbers", ^"StoryCaptions", ^"LedgerToast", ^"ToolGetCard", ^"ParryFeedback",
	^"Root/Crosshair", ^"ItemObtainedScreen",
]
const MODE_NAMES: Dictionary[StringName, String] = {
	&"pistol": "PISTOL",
	&"rifle": "ASSAULT RIFLE",
	&"volley": "VOLLEY GUN",
}

var _mode: StringName = &""
## Last (in_mag, reserve) heard per mode, so a mode switch shows it at once.
var _ammo: Dictionary[StringName, Vector2i] = {}
## Bone-white, not amber: amber is reserved for weakpoints (#739).
const LOW_AMMO_COLOR := Color("f4ecdf")
const MAG_SIZE_KEYS: Dictionary[StringName, StringName] = {
	&"pistol": &"pistol_mag_size",
	&"rifle": &"rifle_mag_size",
	&"volley": &"volley_mag_size",
}
var _reloading: bool = false
var _pulse_time: float = 0.0
var _mag_base_color: Color = Color.WHITE
var _status_label: Label
var _hints: FirstUseHintsScript
var _lessons: LessonPromptScript
var _skill_point_prompt: SkillPointPromptScript
## The pause menu (a child of this HUD) is open.
var _pause_open: bool = false

@onready var _root: Control = %Root
@onready var _screen_edge_fx: ScreenEdgeFxScript = %ScreenEdgeFx
@onready var _health_panel: HealthPanelScript = %HealthPanel
@onready var _rage_bar: RageBarScript = %RageBar
@onready var _satchel_counter: SatchelCounterScript = %SatchelCounter
@onready var _grapple_prompt: GrapplePromptScript = %GrapplePrompt
@onready var _input_device: InputDeviceScript = %InputDevice
@onready var _tool_get_card: ToolGetCard = %ToolGetCard
@onready var _item_screen: ItemObtainedScreen = %ItemObtainedScreen
@onready var _ammo_panel: AmmoPanel = %AmmoPanel
@onready var _mode_label: Label = %ModeLabel
@onready var _mag_label: Label = %MagLabel
@onready var _reserve_label: Label = %ReserveLabel


func _ready() -> void:
	add_to_group(GROUP)
	_status_label = Label.new()
	_status_label.name = "AmmoStatus"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.add_theme_font_override(&"font", PlateArt.STENCIL)
	_status_label.add_theme_font_size_override(&"font_size", 13)
	_status_label.add_theme_color_override(&"font_color", LOW_AMMO_COLOR)
	%Lines.add_child(_status_label)
	if _mag_label.label_settings != null:
		_mag_base_color = _mag_label.label_settings.font_color
	Events.reload_started.connect(_on_reload_started)
	Events.reload_finished.connect(_on_reload_ended)
	Events.reload_cancelled.connect(_on_reload_ended)
	Events.ammo_changed.connect(_on_ammo_changed)
	Events.weapon_mode_changed.connect(_on_weapon_mode_changed)
	Events.player_health_changed.connect(_on_player_health_changed)
	Events.player_damaged.connect(_on_player_damaged)
	Events.rage_changed.connect(_on_rage_changed)
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)
	Events.tool_unlocked.connect(_on_tool_unlocked)
	_refresh_rage_visibility()
	# the player may be built after the HUD
	_refresh_rage_visibility.call_deferred()
	Events.satchels_changed.connect(_on_satchels_changed)
	Events.grapple_target_changed.connect(_on_grapple_target_changed)
	Events.player_died.connect(_on_player_died_or_respawned)
	Events.player_respawned.connect(_on_player_died_or_respawned)
	var pause_menu: Node = get_node_or_null(^"PauseMenu")
	if pause_menu != null and pause_menu.has_signal(&"pause_changed"):
		pause_menu.connect(&"pause_changed", _on_pause_changed)
	_input_device.changed.connect(_on_device_changed)
	# An enemy's entrance is a cut away from the player's eyes: no HUD over it (#2019).
	var intro: EnemyIntro = get_node_or_null(^"EnemyIntro") as EnemyIntro
	if intro != null:
		intro.shown.connect(_update_menu_cover.unbind(1))
		intro.closed.connect(_update_menu_cover.unbind(1))
	_skill_point_prompt = SkillPointPromptScript.new()
	add_child(_skill_point_prompt)
	_hints = FirstUseHintsScript.new()
	_hints.flash_source = _screen_edge_fx
	_root.add_child(_hints)
	_lessons = LessonPromptScript.new()
	# Tool lessons wait while a new-tool plate is up (#2299); the Rage bar is its own prompt.
	_lessons.card = _item_screen
	_item_screen.lessons = _lessons
	_root.add_child(_lessons)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_refresh()
	# The end cards are instanced in levels and may not be in the tree yet (#1600).
	_connect_end_cards.call_deferred()


func _notification(what: int) -> void:
	# keys can be rebound in the pause menu while a prompt is on screen
	if what == NOTIFICATION_UNPAUSED and is_node_ready():
		_on_device_changed(_input_device.using_gamepad)


## True while the pause menu, the death screen or a Level Clear / ending card covers the HUD. Their
## backdrops are translucent, so the HUD parts are hidden rather than left showing through (#1398, #1600).
func is_covered_by_menu() -> bool:
	return _pause_open or _death_screen_open() or _end_card_open() or _any_open(&"item_screen") \
			or _any_open(&"enemy_intro")


func _death_screen_open() -> bool:
	return _any_open(&"death_screen")


func _end_card_open() -> bool:
	return _any_open(&"end_card")


func _any_open(group: StringName) -> bool:
	if not is_inside_tree():
		return false
	for screen: Node in get_tree().get_nodes_in_group(group):
		if screen.has_method(&"is_open") and bool(screen.call(&"is_open")):
			return true
	return false


## Hears each end card open and close, so the HUD hides under it and comes back after.
func _connect_end_cards() -> void:
	if not is_inside_tree():
		return
	for card: Node in get_tree().get_nodes_in_group(&"end_card"):
		for sig: StringName in [&"opened", &"closed"]:
			if card.has_signal(sig) and not card.is_connected(sig, _update_menu_cover):
				card.connect(sig, _update_menu_cover)


func _on_pause_changed(is_paused: bool) -> void:
	_pause_open = is_paused
	_update_menu_cover()


func _on_player_died_or_respawned() -> void:
	# The death screen opens and closes on these same signals; look once its handler has run.
	_update_menu_cover.call_deferred()


## Hides the combat HUD (Rage bar, health, ammo, satchels, prompts, crosshair) and the other
## overlays (damage numbers, captions, Ledger notes, pick-up card, parry burst, skill-point prompt)
## while a menu covers them, and shows them again when it closes. The pause menu stays.
## Runs from signals, so it works while the tree is paused.
func _update_menu_cover() -> void:
	if not is_inside_tree():
		return
	var shown: bool = not is_covered_by_menu()
	_root.visible = shown
	for path: NodePath in OVERLAY_PATHS:
		var overlay: CanvasLayer = get_node_or_null(path) as CanvasLayer
		if overlay != null:
			overlay.visible = shown
	if _skill_point_prompt != null:
		_skill_point_prompt.visible = shown
	# The release hint lives under the player, outside this layer (#2187).
	get_tree().call_group(FirstUseHintsScript.RELEASE_GROUP, &"set_covered", not shown)


func _fit_to_viewport() -> void:
	fit_to_design(_root, get_viewport().get_visible_rect().size)


## Scales a full-screen `root` authored at `DESIGN_SIZE` to a window of size `view`.
static func fit_to_design(root: Control, view: Vector2) -> void:
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	root.scale = Vector2(factor, factor)
	root.size = view / factor


func _refresh() -> void:
	_mode_label.text = MODE_NAMES.get(_mode, "")
	_ammo_panel.set_mode(_mode)
	if not _ammo.has(_mode):
		_mag_label.text = "--"
		_reserve_label.text = "/ --"
		_status_label.text = ""
		return
	var ammo: Vector2i = _ammo[_mode]
	_mag_label.text = str(ammo.x)
	_reserve_label.text = "/ %s" % ("∞" if ammo.y < 0 else str(ammo.y))
	_status_label.text = status_text()
	if not is_mag_pulsing():
		_set_mag_color(_mag_base_color)


## "RELOADING", "EMPTY - SWAP" (no rounds anywhere), "R RELOAD" (empty magazine), or "".
func status_text() -> String:
	if not _ammo.has(_mode):
		return ""
	var ammo: Vector2i = _ammo[_mode]
	if _reloading:
		return "RELOADING"
	if ammo.x <= 0 and ammo.y == 0:
		return "EMPTY - SWAP"
	if ammo.x <= 0:
		return "%s RELOAD" % InputGlyphs.get_action_label(&"reload", _input_device.using_gamepad)
	return ""


## True while the ammo count pulses: at or below `low_ammo_fraction` of the magazine.
func is_mag_pulsing() -> bool:
	if not _ammo.has(_mode) or not MAG_SIZE_KEYS.has(_mode):
		return false
	return _ammo[_mode].x <= _low_ammo_count(_mode)


func _process(delta: float) -> void:
	if not is_mag_pulsing():
		return
	_pulse_time += delta
	var wave: float = 0.5 + 0.5 * sin(TAU * Tune.data.low_ammo_pulse_hz * _pulse_time)
	_set_mag_color(LOW_AMMO_COLOR.darkened(0.55).lerp(LOW_AMMO_COLOR, wave))


func _set_mag_color(color: Color) -> void:
	_mag_label.add_theme_color_override(&"font_color", color)


func _on_reload_started(mode: StringName, _seconds: float) -> void:
	if mode == _mode:
		_reloading = true
		_refresh()


func _on_reload_ended(_mode_id: StringName) -> void:
	_reloading = false
	_refresh()


func _on_ammo_changed(mode: StringName, in_mag: int, reserve: int) -> void:
	var had: Variant = _ammo.get(mode)
	_ammo[mode] = Vector2i(in_mag, reserve)
	# Until a mode is announced, the first ammo report tells us which gun is out.
	if _mode == &"":
		_mode = mode
	if mode == _mode:
		_refresh()
		# one warning tick as the magazine drops into the low (pulsing) band
		if had != null and in_mag < had.x and is_mag_pulsing() and had.x > _low_ammo_count(mode):
			UiSfx.play(&"hud_ammo_low")


func _low_ammo_count(mode: StringName) -> int:
	return int(floor(int(Tune.data.get(MAG_SIZE_KEYS[mode])) * Tune.data.low_ammo_fraction))


func _on_weapon_mode_changed(mode: StringName) -> void:
	_mode = mode
	_reloading = false
	_refresh()


func _on_player_health_changed(health: float, max_health: float) -> void:
	_health_panel.set_health(health, max_health)
	_screen_edge_fx.set_low_health(_health_panel.is_low())


func _on_player_damaged(_amount: float, _health_left: float, _source: Node) -> void:
	_health_panel.trigger_damage_flash()
	_screen_edge_fx.trigger_damage_flash()


## The Rage bar stays hidden while the player's Rage is locked (Level 1 before the Windmill Basin).
func _refresh_rage_visibility() -> void:
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player == null and get_tree().current_scene != null:
		var found: Array[Node] = get_tree().current_scene.find_children("*", "Player", true, false)
		player = found[0] if not found.is_empty() else null
	var rage: Node = player.get_node_or_null(^"Rage") if player != null else null
	_rage_bar.visible = rage == null or not rage.has_method(&"is_unlocked") or bool(rage.call(&"is_unlocked"))


func _on_tool_unlocked(tool: StringName) -> void:
	if tool == &"rage":
		_rage_bar.visible = true


func _on_rage_changed(value: float) -> void:
	_rage_bar.set_rage(value)


func _on_rage_activated() -> void:
	_rage_bar.set_active(true)
	_health_panel.set_rage_active(true)
	_screen_edge_fx.set_rage_active(true)


func _on_rage_ended() -> void:
	_rage_bar.set_active(false)
	_health_panel.set_rage_active(false)
	_screen_edge_fx.set_rage_active(false)


func _on_satchels_changed(count: int) -> void:
	_satchel_counter.set_count(count)


func _on_grapple_target_changed(point: Node3D) -> void:
	_grapple_prompt.set_target(point)


func _on_device_changed(gamepad: bool) -> void:
	_grapple_prompt.set_gamepad(gamepad)
	_ammo_panel.set_gamepad(gamepad)
	_satchel_counter.set_gamepad(gamepad)
	_rage_bar.set_gamepad(gamepad)
	_tool_get_card.set_gamepad(gamepad)
	_item_screen.set_gamepad(gamepad)
	_hints.set_gamepad(gamepad)
	_lessons.set_gamepad(gamepad)
	_refresh()
