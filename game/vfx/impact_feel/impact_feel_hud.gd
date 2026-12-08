class_name ImpactFeelHud
extends CanvasLayer
## Live HUD telemetry overlay for `CameraFeel` (trauma, recoil kick, shake deltas, hit-stop).
## Draws a crisp center-screen reference crosshair + level ticks so pitch/roll shifts read immediately
## against the 3D horizon, while keeping HUD panels outside the center third per `kb/art-bible.md`.

const CameraFeelScript := preload("res://vfx/impact_feel/camera_feel.gd")

const INK_COLOR := Color("#141012")
const PANEL_BG := Color(0.11, 0.09, 0.10, 0.90)
const TEXT_MAIN := Color("#f4ecd8")
const TEXT_MUTED := Color("#b8ab96")
const COLOR_AMBER := Color("#ffb21f")
const COLOR_RAGE := Color("#ff2d3a")
const COLOR_CYAN := Color("#36f0ff")
const COLOR_TRACK := Color(0.22, 0.19, 0.20, 1.0)

@export var camera_feel: CameraFeelScript = null

var _event_label: Label = null
var _trauma_value: Label = null
var _trauma_track: ColorRect = null
var _trauma_bar_fill: ColorRect = null
var _recoil_label: Label = null
var _pitch_track: ColorRect = null
var _recoil_pitch_bar: ColorRect = null
var _roll_track: ColorRect = null
var _roll_center_tick: ColorRect = null
var _recoil_roll_bar: ColorRect = null
var _shake_label: Label = null
var _offset_label: Label = null
var _total_label: Label = null
var _hitstop_label: Label = null
var _controls_label: Label = null

var _bar_width_px: float = 330.0


func _ready() -> void:
	layer = 20
	_build_ui()


func _process(_delta: float) -> void:
	if not is_instance_valid(camera_feel):
		return
	_refresh_telemetry()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "TelemetryRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_crosshair(root)
	_build_telemetry_panel(root)
	_build_controls_bar(root)


func _build_crosshair(parent: Control) -> void:
	var center := Control.new()
	center.name = "CenterReference"
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)

	# Screen-center reticle + faint level horizon ticks (fixed to screen so world tilt reads immediately).
	_add_rect(center, Rect2(-22, -2, 14, 4), INK_COLOR)
	_add_rect(center, Rect2(8, -2, 14, 4), INK_COLOR)
	_add_rect(center, Rect2(-2, -22, 4, 14), INK_COLOR)
	_add_rect(center, Rect2(-2, 8, 4, 14), INK_COLOR)

	_add_rect(center, Rect2(-20, -1, 12, 2), TEXT_MAIN)
	_add_rect(center, Rect2(8, -1, 12, 2), TEXT_MAIN)
	_add_rect(center, Rect2(-1, -20, 2, 12), TEXT_MAIN)
	_add_rect(center, Rect2(-1, 8, 2, 12), TEXT_MAIN)

	# Wide subtle horizon level markers at +/- 110..170 px
	_add_rect(center, Rect2(-172, -2, 62, 4), Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, 0.75))
	_add_rect(center, Rect2(110, -2, 62, 4), Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, 0.75))
	_add_rect(center, Rect2(-170, -1, 58, 2), Color(COLOR_CYAN.r, COLOR_CYAN.g, COLOR_CYAN.b, 0.85))
	_add_rect(center, Rect2(112, -1, 58, 2), Color(COLOR_CYAN.r, COLOR_CYAN.g, COLOR_CYAN.b, 0.85))


func _build_telemetry_panel(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.name = "TelemetryPanel"
	panel.position = Vector2(28.0, 24.0)
	panel.custom_minimum_size = Vector2(360.0, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	parent.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var title := _make_label("IMPACT FEEL TELEMETRY", 14, TEXT_MUTED)
	vbox.add_child(title)

	_event_label = _make_label("STATE: NEUTRAL", 24, COLOR_CYAN)
	vbox.add_child(_event_label)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 2.0)
	sep.color = INK_COLOR
	vbox.add_child(sep)

	# Trauma bar
	var trauma_row := HBoxContainer.new()
	vbox.add_child(trauma_row)
	trauma_row.add_child(_make_label("TRAUMA", 15, TEXT_MAIN))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trauma_row.add_child(spacer)
	_trauma_value = _make_label("0.00 / 1.00", 15, COLOR_AMBER)
	trauma_row.add_child(_trauma_value)

	_trauma_track = _make_bar_track(_bar_width_px, 14.0)
	vbox.add_child(_trauma_track)
	_trauma_bar_fill = ColorRect.new()
	_trauma_bar_fill.color = COLOR_RAGE
	_trauma_bar_fill.position = Vector2(2.0, 2.0)
	_trauma_bar_fill.size = Vector2(0.0, 10.0)
	_trauma_track.add_child(_trauma_bar_fill)

	# Recoil readout + visual bars
	_recoil_label = _make_label("RECOIL  Pitch: +0.00 deg   Roll: +0.00 deg", 15, TEXT_MAIN)
	vbox.add_child(_recoil_label)

	_pitch_track = _make_bar_track(_bar_width_px, 10.0)
	vbox.add_child(_pitch_track)
	_recoil_pitch_bar = ColorRect.new()
	_recoil_pitch_bar.color = COLOR_AMBER
	_recoil_pitch_bar.position = Vector2(2.0, 2.0)
	_recoil_pitch_bar.size = Vector2(0.0, 6.0)
	_pitch_track.add_child(_recoil_pitch_bar)

	_roll_track = _make_bar_track(_bar_width_px, 10.0)
	vbox.add_child(_roll_track)
	# Center zero tick for roll
	_roll_center_tick = ColorRect.new()
	_roll_center_tick.color = TEXT_MAIN
	_roll_center_tick.position = Vector2(_bar_width_px * 0.5 - 1.0, 0.0)
	_roll_center_tick.size = Vector2(2.0, 10.0)
	_roll_track.add_child(_roll_center_tick)
	_recoil_roll_bar = ColorRect.new()
	_recoil_roll_bar.color = COLOR_CYAN
	_recoil_roll_bar.position = Vector2(_bar_width_px * 0.5, 2.0)
	_recoil_roll_bar.size = Vector2(0.0, 6.0)
	_roll_track.add_child(_recoil_roll_bar)

	_shake_label = _make_label("SHAKE   P:+0.00  Y:+0.00  R:+0.00 deg", 15, TEXT_MAIN)
	vbox.add_child(_shake_label)

	_offset_label = _make_label("OFFSET  X:+0.000  Y:+0.000 m", 14, TEXT_MUTED)
	vbox.add_child(_offset_label)

	_total_label = _make_label("TOTAL   Pitch:+0.00  Roll:+0.00 deg", 15, COLOR_AMBER)
	vbox.add_child(_total_label)

	_hitstop_label = _make_label("HIT-STOP: IDLE (scale 1.00) | INTENSITY 100%", 14, TEXT_MUTED)
	vbox.add_child(_hitstop_label)


func _build_controls_bar(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.name = "ControlsBar"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 28.0
	panel.offset_top = -68.0
	panel.offset_right = 680.0
	panel.offset_bottom = -24.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	parent.add_child(panel)

	_controls_label = _make_label(
		"[1] Pistol   [2] Rifle   [3] Volley Kick   [G / Space] Explosion Shake   [Q] Weakpoint Kill   [R] Reset",
		14,
		TEXT_MAIN,
	)
	panel.add_child(_controls_label)


func _refresh_telemetry() -> void:
	var cf: CameraFeelScript = camera_feel
	var label_text: String = cf.last_event_label
	_event_label.text = "STATE: %s" % label_text
	if label_text.begins_with("EXPLOSION") or label_text.begins_with("RAGE"):
		_event_label.add_theme_color_override("font_color", COLOR_RAGE)
	elif label_text.begins_with("VOLLEY") or label_text.begins_with("WEAKPOINT") or label_text.begins_with("PISTOL") or label_text.begins_with("RIFLE"):
		_event_label.add_theme_color_override("font_color", COLOR_AMBER)
	else:
		_event_label.add_theme_color_override("font_color", COLOR_CYAN)

	var trauma_w: float = maxf(_trauma_track.size.x, _bar_width_px)
	var pitch_w: float = maxf(_pitch_track.size.x, _bar_width_px)
	var roll_w: float = maxf(_roll_track.size.x, _bar_width_px)
	_roll_center_tick.position.x = roll_w * 0.5 - 1.0

	var trauma_val: float = cf.trauma
	_trauma_value.text = "%.2f / 1.00" % trauma_val
	_trauma_bar_fill.size.x = clampf(trauma_val, 0.0, 1.0) * (trauma_w - 4.0)
	_trauma_bar_fill.color = COLOR_RAGE if trauma_val >= 0.45 else COLOR_AMBER

	_recoil_label.text = "RECOIL  Pitch: %+.2f deg   Roll: %+.2f deg" % [cf.recoil_pitch_deg, cf.recoil_roll_deg]
	var max_pitch: float = maxf(Tune.data.recoil_max_pitch_deg, 1.0)
	var pitch_frac: float = clampf(absf(cf.recoil_pitch_deg) / max_pitch, 0.0, 1.0)
	_recoil_pitch_bar.size.x = pitch_frac * (pitch_w - 4.0)

	var max_roll: float = maxf(Tune.data.recoil_max_roll_deg, 1.0)
	var roll_frac: float = clampf(cf.recoil_roll_deg / max_roll, -1.0, 1.0)
	var half_w: float = (roll_w - 4.0) * 0.5
	var center_x: float = roll_w * 0.5
	if roll_frac >= 0.0:
		_recoil_roll_bar.position.x = center_x
		_recoil_roll_bar.size.x = roll_frac * half_w
	else:
		var bar_w: float = -roll_frac * half_w
		_recoil_roll_bar.position.x = center_x - bar_w
		_recoil_roll_bar.size.x = bar_w

	_shake_label.text = "SHAKE   P:%+.2f  Y:%+.2f  R:%+.2f deg" % [
		cf.shake_pitch_deg,
		cf.shake_yaw_deg,
		cf.shake_roll_deg,
	]
	_offset_label.text = "OFFSET  X:%+.3f  Y:%+.3f m" % [cf.shake_offset_m.x, cf.shake_offset_m.y]
	_total_label.text = "TOTAL   Pitch:%+.2f  Yaw:%+.2f  Roll:%+.2f deg" % [
		cf.total_pitch_deg,
		cf.total_yaw_deg,
		cf.total_roll_deg,
	]

	var intensity_pct: int = int(round(Tune.data.impact_feel_intensity * 100.0))
	if cf.is_hitstop_active:
		_hitstop_label.text = "HIT-STOP: ACTIVE (%.0f ms, scale %.2f) | INT %d%%" % [
			cf.hitstop_remaining_s * 1000.0,
			Engine.time_scale,
			intensity_pct,
		]
		_hitstop_label.add_theme_color_override("font_color", COLOR_RAGE)
	else:
		_hitstop_label.text = "HIT-STOP: IDLE (scale %.2f) | INTENSITY %d%%" % [
			Engine.time_scale,
			intensity_pct,
		]
		_hitstop_label.add_theme_color_override("font_color", TEXT_MUTED)


func _make_panel_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL_BG
	box.border_color = INK_COLOR
	box.set_border_width_all(3)
	box.set_content_margin_all(12)
	box.set_corner_radius_all(2)
	return box


func _make_bar_track(width_px: float, height_px: float) -> ColorRect:
	var track := ColorRect.new()
	track.custom_minimum_size = Vector2(width_px, height_px)
	track.size = Vector2(width_px, height_px)
	track.color = COLOR_TRACK
	return track


func _make_label(text_value: String, font_size: int, color_value: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text_value
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color_value)
	lbl.add_theme_color_override("font_outline_color", INK_COLOR)
	lbl.add_theme_constant_override("outline_size", 3)
	return lbl


func _add_rect(parent: Control, rect: Rect2, color_value: Color) -> void:
	var cr := ColorRect.new()
	cr.position = rect.position
	cr.size = rect.size
	cr.color = color_value
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cr)
