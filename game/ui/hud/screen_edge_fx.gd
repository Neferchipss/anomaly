class_name ScreenEdgeFx
extends Control
## Peripheral comic-book screen-edge overlay for player damage flashes and active Rage.
## Draws strictly along the outer screen border so the crosshair and center third stay clear.

const SettingsScript := preload("res://ui/options/settings.gd")

const INK := Color("141012")
const RAGE_RED := Color("ff2d3a")
## Damage flash colour while Rage is up: red on the red Rage frame would vanish (#1292).
const RAGE_DAMAGE_CREAM := Color("f4ecd8")
const RAGE_DAMAGE_EXTRA_PX := 22.0  ## the damage band reaches past the Rage band
const DAMAGE_FLASH_DURATION_S := 0.35
const REDUCED_FLASH_FADE_IN_S := 0.35
const REDUCED_FLASH_FADE_OUT_S := 0.35
const REDUCED_FLASH_MAX_ALPHA := 0.5
const DAMAGE_BORDER_PX := 26.0
const RAGE_BORDER_PX := 16.0
const CORNER_SIZE_PX := 46.0
const RAGE_PULSE_HZ := 1.5
const REDUCED_RAGE_PULSE_HZ := 1.0

var _damage_alpha: float = 0.0
var _damage_fading_in: bool = false
var _rage_active: bool = false
var _rage_time: float = 0.0
var _reduce_flashing: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := SettingsScript.shared()
	_reduce_flashing = s.get_value(&"reduce_flashing") == true
	if not s.settings_changed.is_connected(_on_settings_changed):
		s.settings_changed.connect(_on_settings_changed)
	set_process(false)


func _exit_tree() -> void:
	var s := SettingsScript._shared
	if s != null and s.settings_changed.is_connected(_on_settings_changed):
		s.settings_changed.disconnect(_on_settings_changed)


func _process(delta: float) -> void:
	var keep_running: bool = false
	if _damage_fading_in:
		_damage_alpha = minf(REDUCED_FLASH_MAX_ALPHA, _damage_alpha + delta * (REDUCED_FLASH_MAX_ALPHA / REDUCED_FLASH_FADE_IN_S))
		if _damage_alpha >= REDUCED_FLASH_MAX_ALPHA - 0.0001:
			_damage_alpha = REDUCED_FLASH_MAX_ALPHA
			_damage_fading_in = false
		keep_running = true
	elif _damage_alpha > 0.0:
		var fade_out_s: float = REDUCED_FLASH_FADE_OUT_S if _reduce_flashing else DAMAGE_FLASH_DURATION_S
		var peak: float = REDUCED_FLASH_MAX_ALPHA if _reduce_flashing else 1.0
		_damage_alpha = maxf(0.0, _damage_alpha - delta * (peak / fade_out_s))
		if _damage_alpha > 0.0:
			keep_running = true
	if _rage_active:
		_rage_time += delta
		keep_running = true
	queue_redraw()
	if not keep_running:
		set_process(false)


func _draw() -> void:
	if _rage_active:
		_draw_rage_frame()
	if _damage_alpha > 0.0:
		_draw_damage_frame()


func trigger_damage_flash() -> void:
	if _reduce_flashing:
		_damage_fading_in = true
		_damage_alpha = minf(_damage_alpha, REDUCED_FLASH_MAX_ALPHA)
	else:
		_damage_fading_in = false
		_damage_alpha = 1.0
	set_process(true)
	queue_redraw()


func set_rage_active(active: bool) -> void:
	if _rage_active == active:
		return
	_rage_active = active
	if _rage_active:
		_rage_time = 0.0
		set_process(true)
	elif _damage_alpha <= 0.0:
		set_process(false)
	queue_redraw()


func is_damage_flashing() -> bool:
	return _damage_alpha > 0.0 or _damage_fading_in


func get_damage_alpha() -> float:
	return _damage_alpha


## Width of the damage border strip at the current flash strength (px).
func damage_band_px() -> float:
	var base: float = DAMAGE_BORDER_PX + (RAGE_DAMAGE_EXTRA_PX + 4.0 if _rage_active else 0.0)
	return base * (0.65 + 0.35 * _damage_alpha)


## Fill colour of the damage border: Rage red normally, cream with ink while Rage is up.
func damage_color() -> Color:
	var base: Color = RAGE_DAMAGE_CREAM if _rage_active else RAGE_RED
	return Color(base.r, base.g, base.b, (0.8 if _rage_active else 0.58) * _damage_alpha)


func is_rage_active() -> bool:
	return _rage_active


func get_rage_pulse_hz() -> float:
	return REDUCED_RAGE_PULSE_HZ if _reduce_flashing else RAGE_PULSE_HZ


func _on_settings_changed(key: StringName) -> void:
	if key != &"reduce_flashing":
		return
	_reduce_flashing = SettingsScript.shared().get_value(&"reduce_flashing") == true
	if _reduce_flashing and _damage_alpha > REDUCED_FLASH_MAX_ALPHA:
		_damage_alpha = REDUCED_FLASH_MAX_ALPHA
		_damage_fading_in = false
	elif not _reduce_flashing and _damage_fading_in:
		_damage_fading_in = false
		_damage_alpha = 1.0
	queue_redraw()


func _draw_damage_frame() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	var band: float = damage_band_px()
	var red_col: Color = damage_color()
	var ink_col := Color(INK.r, INK.g, INK.b, 0.72 * _damage_alpha)
	# Four outer border strips only — center stays completely unobstructed.
	draw_rect(Rect2(0.0, 0.0, w, band), red_col)
	draw_rect(Rect2(0.0, h - band, w, band), red_col)
	draw_rect(Rect2(0.0, band, band, h - band * 2.0), red_col)
	draw_rect(Rect2(w - band, band, band, h - band * 2.0), red_col)
	# Comic ink inner hairline around the damage border.
	draw_rect(Rect2(band, band, w - band * 2.0, h - band * 2.0), ink_col, false, 3.0)


func _draw_rage_frame() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	var hz: float = get_rage_pulse_hz()
	var pulse: float = 0.5 + 0.5 * sin(_rage_time * TAU * hz)
	var band: float = RAGE_BORDER_PX + 4.0 * pulse
	var opacity_scale: float = REDUCED_FLASH_MAX_ALPHA if _reduce_flashing else 1.0
	var outer_ink := Color(INK.r, INK.g, INK.b, 0.9 * opacity_scale)
	var rage_col := Color(RAGE_RED.r, RAGE_RED.g, RAGE_RED.b, (0.55 + 0.25 * pulse) * opacity_scale)
	# Outer ink border + inner Rage red comic strip.
	draw_rect(Rect2(0.0, 0.0, w, band), rage_col)
	draw_rect(Rect2(0.0, h - band, w, band), rage_col)
	draw_rect(Rect2(0.0, band, band, h - band * 2.0), rage_col)
	draw_rect(Rect2(w - band, band, band, h - band * 2.0), rage_col)
	draw_rect(Rect2(0.0, 0.0, w, h), outer_ink, false, 6.0)
	draw_rect(Rect2(band, band, w - band * 2.0, h - band * 2.0), outer_ink, false, 3.0)
	# Comic diagonal ink corner wedges (outer corners only).
	var c: float = CORNER_SIZE_PX
	draw_colored_polygon(PackedVector2Array([Vector2(0.0, 0.0), Vector2(c, 0.0), Vector2(0.0, c)]), outer_ink)
	draw_colored_polygon(PackedVector2Array([Vector2(w, 0.0), Vector2(w - c, 0.0), Vector2(w, c)]), outer_ink)
	draw_colored_polygon(PackedVector2Array([Vector2(0.0, h), Vector2(c, h), Vector2(0.0, h - c)]), outer_ink)
	draw_colored_polygon(PackedVector2Array([Vector2(w, h), Vector2(w - c, h), Vector2(w, h - c)]), outer_ink)
