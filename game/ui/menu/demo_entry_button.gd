class_name DemoEntryButton
extends Button
## Angled comic card button used inside the Demos / Arenas subpanel.
## Shows title, zone/mode badge, and 1-line summary with signal-red active focus.

const COL_INK := Color("141012")
const COL_BG_IDLE := Color("312b2df0")
const COL_BG_ACTIVE := Color("ff2d3aff")
const COL_BG_PRESSED := Color("a81523ff")
const COL_BORDER_IDLE := Color("956544ff")
const COL_CREAM := Color("f4ecdf")
const COL_DESC_IDLE := Color("d2bb8d")
const COL_BADGE_IDLE := Color("d96743")
const COL_BADGE_ACTIVE := Color("141012")

var scene_path: String = ""
var entry_title: String = ""
var entry_tag: String = ""
var entry_description: String = ""

var _style_idle: StyleBoxFlat
var _style_active: StyleBoxFlat
var _style_pressed: StyleBoxFlat
var _badge_style: StyleBoxFlat
var _title_label: Label
var _tag_label: Label
var _desc_label: Label
var _is_highlighted: bool = false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(0.0, 82.0)

	_build_styles()
	_build_contents()

	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	mouse_entered.connect(_on_mouse_entered)
	_apply_visual_state(has_focus())


func configure(title: String, tag: String, description: String, path: String) -> void:
	entry_title = title
	entry_tag = tag
	entry_description = description
	scene_path = path
	if _title_label != null:
		_title_label.text = entry_title
	if _tag_label != null:
		_tag_label.text = entry_tag
	if _desc_label != null:
		_desc_label.text = entry_description


func _build_styles() -> void:
	_style_idle = _make_box(COL_BG_IDLE, COL_BORDER_IDLE, 3, 20.0, 4)
	_style_active = _make_box(COL_BG_ACTIVE, COL_INK, 4, 28.0, 6)
	_style_pressed = _make_box(COL_BG_PRESSED, COL_INK, 4, 24.0, 2)

	add_theme_stylebox_override("normal", _style_idle)
	add_theme_stylebox_override("hover", _style_active)
	add_theme_stylebox_override("pressed", _style_pressed)
	add_theme_stylebox_override("hover_pressed", _style_pressed)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _build_contents() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 12)
	vbox.add_child(top_row)

	_title_label = Label.new()
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.text = entry_title
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_settings := LabelSettings.new()
	title_settings.font_size = 21
	title_settings.font_color = COL_CREAM
	title_settings.outline_size = 6
	title_settings.outline_color = COL_INK
	_title_label.label_settings = title_settings
	top_row.add_child(_title_label)

	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_style = StyleBoxFlat.new()
	_badge_style.bg_color = COL_BADGE_IDLE
	_badge_style.border_color = COL_INK
	_badge_style.set_border_width_all(2)
	_badge_style.content_margin_left = 10.0
	_badge_style.content_margin_right = 10.0
	_badge_style.content_margin_top = 2.0
	_badge_style.content_margin_bottom = 2.0
	_badge_style.skew = Vector2(0.16, 0.0)
	badge.add_theme_stylebox_override("panel", _badge_style)
	top_row.add_child(badge)

	_tag_label = Label.new()
	_tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag_label.text = entry_tag
	var tag_settings := LabelSettings.new()
	tag_settings.font_size = 13
	tag_settings.font_color = COL_CREAM
	tag_settings.outline_size = 4
	tag_settings.outline_color = COL_INK
	_tag_label.label_settings = tag_settings
	badge.add_child(_tag_label)

	_desc_label = Label.new()
	_desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_label.text = entry_description
	_desc_label.clip_text = true
	var desc_settings := LabelSettings.new()
	desc_settings.font_size = 14
	desc_settings.font_color = COL_DESC_IDLE
	desc_settings.outline_size = 4
	desc_settings.outline_color = COL_INK
	_desc_label.label_settings = desc_settings
	vbox.add_child(_desc_label)


func _make_box(bg: Color, border: Color, border_px: int, margin_left: float, shadow_px: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_px)
	box.content_margin_left = margin_left
	box.content_margin_top = 8.0
	box.content_margin_right = 18.0
	box.content_margin_bottom = 8.0
	box.skew = Vector2(0.12, 0.0)
	box.shadow_color = COL_INK
	box.shadow_size = shadow_px
	box.shadow_offset = Vector2(float(shadow_px), float(shadow_px))
	return box


func _apply_visual_state(highlighted: bool) -> void:
	_is_highlighted = highlighted
	add_theme_stylebox_override("normal", _style_active if highlighted else _style_idle)
	if _badge_style != null:
		_badge_style.bg_color = COL_BADGE_ACTIVE if highlighted else COL_BADGE_IDLE
	if _desc_label != null and _desc_label.label_settings != null:
		_desc_label.label_settings.font_color = COL_CREAM if highlighted else COL_DESC_IDLE
	queue_redraw()


func _on_focus_entered() -> void:
	_apply_visual_state(true)


func _on_focus_exited() -> void:
	_apply_visual_state(false)


func _on_mouse_entered() -> void:
	if focus_mode != Control.FOCUS_NONE:
		grab_focus()
