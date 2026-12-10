extends CanvasLayer
## Combat HUD: health segments, segmented Rage bar, active Multi-F mode/ammo, satchel count,
## grapple/Rage prompts and dot crosshair.
## Fed only by the `Events` bus (contract `event-bus`, #5).

const HealthPanelScript := preload("res://ui/hud/health_panel.gd")
const RageBarScript := preload("res://ui/hud/rage_bar.gd")
const ScreenEdgeFxScript := preload("res://ui/hud/screen_edge_fx.gd")
const SatchelCounterScript := preload("res://ui/hud/satchel_counter.gd")
const GrapplePromptScript := preload("res://ui/hud/grapple_prompt.gd")
const CrosshairScript := preload("res://ui/hud/crosshair.gd")
const InputDeviceScript := preload("res://ui/hud/input_device.gd")
const SkillPointPromptScript := preload("res://ui/skills/skill_point_prompt.gd")

## The layout is authored at this size and scaled to the window.
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const MODE_NAMES: Dictionary[StringName, String] = {
	&"pistol": "PISTOL",
	&"rifle": "ASSAULT RIFLE",
	&"volley": "VOLLEY GUN",
}

var _mode: StringName = &""
## Last (in_mag, reserve) heard per mode, so a mode switch shows it at once.
var _ammo: Dictionary[StringName, Vector2i] = {}

@onready var _root: Control = %Root
@onready var _screen_edge_fx: ScreenEdgeFxScript = %ScreenEdgeFx
@onready var _health_panel: HealthPanelScript = %HealthPanel
@onready var _rage_bar: RageBarScript = %RageBar
@onready var _satchel_counter: SatchelCounterScript = %SatchelCounter
@onready var _grapple_prompt: GrapplePromptScript = %GrapplePrompt
@onready var _crosshair: CrosshairScript = %Root.get_node(^"Crosshair")
@onready var _input_device: InputDeviceScript = %InputDevice
@onready var _mode_label: Label = %ModeLabel
@onready var _mag_label: Label = %MagLabel
@onready var _reserve_label: Label = %ReserveLabel


func _ready() -> void:
	Events.ammo_changed.connect(_on_ammo_changed)
	Events.weapon_mode_changed.connect(_on_weapon_mode_changed)
	Events.player_health_changed.connect(_on_player_health_changed)
	Events.player_damaged.connect(_on_player_damaged)
	Events.rage_changed.connect(_on_rage_changed)
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)
	Events.satchels_changed.connect(_on_satchels_changed)
	Events.grapple_target_changed.connect(_on_grapple_target_changed)
	_input_device.changed.connect(_on_device_changed)
	add_child(SkillPointPromptScript.new())
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_refresh()


func _notification(what: int) -> void:
	# keys can be rebound in the pause menu while a prompt is on screen
	if what == NOTIFICATION_UNPAUSED and is_node_ready():
		_on_device_changed(_input_device.using_gamepad)


func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor


func _refresh() -> void:
	_mode_label.text = MODE_NAMES.get(_mode, "")
	if not _ammo.has(_mode):
		_mag_label.text = "--"
		_reserve_label.text = "/ --"
		return
	var ammo: Vector2i = _ammo[_mode]
	_mag_label.text = str(ammo.x)
	_reserve_label.text = "/ %s" % ("∞" if ammo.y < 0 else str(ammo.y))


func _on_ammo_changed(mode: StringName, in_mag: int, reserve: int) -> void:
	_ammo[mode] = Vector2i(in_mag, reserve)
	# Until a mode is announced, the first ammo report tells us which gun is out.
	if _mode == &"":
		_mode = mode
	if mode == _mode:
		_refresh()


func _on_weapon_mode_changed(mode: StringName) -> void:
	_mode = mode
	_refresh()


func _on_player_health_changed(health: float, max_health: float) -> void:
	_health_panel.set_health(health, max_health)


func _on_player_damaged(_amount: float, _health_left: float, _source: Node) -> void:
	_health_panel.trigger_damage_flash()
	_screen_edge_fx.trigger_damage_flash()


func _on_rage_changed(value: float) -> void:
	_rage_bar.set_rage(value)


func _on_rage_activated() -> void:
	_rage_bar.set_active(true)
	_screen_edge_fx.set_rage_active(true)


func _on_rage_ended() -> void:
	_rage_bar.set_active(false)
	_screen_edge_fx.set_rage_active(false)


func _on_satchels_changed(count: int) -> void:
	_satchel_counter.set_count(count)


func _on_grapple_target_changed(point: Node3D) -> void:
	_grapple_prompt.set_target(point)
	_crosshair.set_grapple_target(point)


func _on_device_changed(gamepad: bool) -> void:
	_grapple_prompt.set_gamepad(gamepad)
	_rage_bar.set_gamepad(gamepad)
