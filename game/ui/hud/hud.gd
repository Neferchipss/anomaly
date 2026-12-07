extends CanvasLayer
## Milestone-1 HUD: active Multi-F mode, its ammo, and a dot crosshair.
## Fed only by the `Events` bus (contract `event-bus`, #5).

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
@onready var _mode_label: Label = %ModeLabel
@onready var _mag_label: Label = %MagLabel
@onready var _reserve_label: Label = %ReserveLabel


func _ready() -> void:
	Events.ammo_changed.connect(_on_ammo_changed)
	Events.weapon_mode_changed.connect(_on_weapon_mode_changed)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	_refresh()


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
