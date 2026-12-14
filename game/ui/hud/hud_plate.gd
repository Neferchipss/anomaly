class_name HudPlate
extends PlateArt
## The kit's scrap-metal plate as a backdrop for HUD containers. `inset` cuts a dark window into it
## for numbers and silhouettes (design/refs/deadpump-ui/hud.jpg). Nothing here glows unless `glow`
## is set, and only Rage sets it.

const INSET := Color(0.11, 0.055, 0.075, 0.97)
## Reading text (Saira); plates use the stencil, numbers use Doto.
const THEME := preload("res://ui/kit/deadpump_theme.tres")

var inset: bool = false:
	set(v):
		inset = v
		queue_redraw()
var inset_margin := Vector2(12.0, 8.0):
	set(v):
		inset_margin = v
		queue_redraw()


## Puts a plate behind `target`, sized with it. `margins` (left, top, right, bottom) keep the
## content of a PanelContainer off the bolts.
static func behind(target: Control, plate_kind: StringName, margins := Vector4(20, 8, 20, 8),
		with_inset := false, plate_seed_value := 0) -> HudPlate:
	if target is PanelContainer:
		var box := StyleBoxEmpty.new()
		box.content_margin_left = margins.x
		box.content_margin_top = margins.y
		box.content_margin_right = margins.z
		box.content_margin_bottom = margins.w
		target.add_theme_stylebox_override(&"panel", box)
	var plate := new()
	plate.kind = plate_kind
	plate.inset = with_inset
	plate.plate_seed = plate_seed_value
	target.add_child(plate, false, Node.INTERNAL_MODE_FRONT)
	# A container fits its internal children into the content area too: stretch the plate back
	# over the whole panel after every sort, or the margins pull the metal onto the text.
	if target is Container:
		# Placed by hand below, so no opposite anchors that would fight the size.
		plate.set_anchors_preset(Control.PRESET_TOP_LEFT)
		(target as Container).sort_children.connect(cover.bind(plate, target))
	return plate


static func cover(plate: HudPlate, target: Control) -> void:
	plate.position = Vector2.ZERO
	plate.size = target.size


## A stencil Label in the plate's text colour, without outline.
static func stencil(label: Label, font_size: int, color: Color) -> void:
	var settings := LabelSettings.new()
	settings.font = PlateArt.STENCIL
	settings.font_size = font_size
	settings.font_color = color
	label.label_settings = settings


static func reading_font() -> Font:
	return THEME.get_font(&"font", &"Heading")


## A dark plate behind a full-width centred Label (hints, lesson prompts), sized to its text.
static func behind_text(label: Label) -> void:
	var plate := behind(label, &"steel", Vector4.ZERO, true, 2)
	plate.inset_margin = Vector2(9.0, 5.0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", reading_font())
	label.add_theme_color_override(&"font_color", PlateArt.CREAM)
	label.draw.connect(hug.bind(plate, label), CONNECT_DEFERRED)


## A plate that hugs the text of a full-width Label (hints and lesson prompts). Call from the
## label's `draw` signal, connected deferred.
static func hug(plate: HudPlate, label: Label) -> void:
	var font: Font = label.get_theme_font(&"font")
	var font_size: int = label.get_theme_font_size(&"font_size")
	var width: float = minf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size).x + 72.0, label.size.x)
	var height: float = font_size + 18.0
	var rect := Rect2((label.size.x - width) * 0.5, (label.size.y - height) * 0.5, width, height)
	plate.visible = not label.text.is_empty()
	if plate.position.is_equal_approx(rect.position) and plate.size.is_equal_approx(rect.size):
		return
	plate.set_anchors_preset(Control.PRESET_TOP_LEFT)
	plate.position = rect.position
	plate.size = rect.size


func _draw() -> void:
	super()
	if not inset or size.x < 40.0 or size.y < 24.0:
		return
	var rect := Rect2(inset_margin, size - inset_margin * 2.0)
	draw_rect(rect, INSET)
	draw_rect(rect, PlateArt.INK, false, 2.0)
	draw_line(rect.position + Vector2(0, rect.size.y + 1.5), rect.end + Vector2(0, 1.5),
			Color(PlateArt.CREAM, 0.45), 1.0)
