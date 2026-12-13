extends Control
## Every piece of the UI kit on one page (`kit_sheet.tscn`). Laid out at 1280x720 and scaled to the
## window. `only_state` shows one plate state large; `text_scale` grows every font.

const STATES: Array[StringName] = [&"normal", &"hover", &"focus", &"pressed", &"disabled"]
const THEME := preload("res://ui/kit/deadpump_theme.tres")
const BACK := Color(0.235, 0.110, 0.153)
const BASE := Vector2(1280, 720)

var only_state: StringName = &"":
	set(v):
		only_state = v
		if is_node_ready():
			build()
var text_scale: float = 1.0:
	set(v):
		text_scale = v
		if is_node_ready():
			build()

var _page: Control


func _ready() -> void:
	theme = THEME
	get_viewport().size_changed.connect(_fit)
	build()


func build() -> void:
	if _page != null:
		_page.queue_free()
	_page = Control.new()
	_page.size = BASE
	add_child(_page)
	if only_state == &"":
		_build_sheet()
	else:
		_build_state(only_state)
	_fit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)


func _fit() -> void:
	var view: Vector2 = get_viewport_rect().size
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	size = view
	var k: float = minf(view.x / _page.size.x, view.y / _page.size.y)
	_page.scale = Vector2(k, k)
	_page.position = (view - _page.size * k) * 0.5
	queue_redraw()


func _build_sheet() -> void:
	# Bigger text makes taller plates: rows and everything below move down with them.
	var row: float = 62.0 + (text_scale - 1.0) * 44.0
	var column: float = 246.0 + (text_scale - 1.0) * 60.0
	for c: int in STATES.size():
		_text(String(STATES[c]).to_upper(), &"Body", Vector2(36 + c * column, 10), 16)
	for r: int in PlateArt.KINDS.size():
		for c: int in STATES.size():
			var at := Vector2(36 + c * column, 44 + r * row)
			_plate(PlateArt.KINDS[r], STATES[c], Rect2(at, Vector2(column - 24.0, row - 16.0)), r, 22)
	var y: float = 52.0 + PlateArt.KINDS.size() * row
	var x: float = 36.0
	var tallest: float = 66.0
	for spec: Array in [["DEADPUMP", "enamel", 320.0, 40, false], ["SIGN", "powered", 180.0, 34, true],
			["Name plate", "rust", 230.0, 24, false], ["", "steel", 398.0, 24, false]]:
		var sign_plate := _sign(spec[0], spec[1], Rect2(x, y, spec[2], 66), spec[3], spec[4])
		x += sign_plate.size.x + 28.0
		tallest = maxf(tallest, sign_plate.size.y)
	y += tallest + 30.0
	for i: int in 4:
		var bar := WeldBar.new()
		bar.position = Vector2(36, y + i * 30)
		bar.size = Vector2(440, 18)
		bar.color = [Color(0.835, 0.345, 0.475), Color(0.85, 0.16, 0.14), Color(0.25, 0.8, 0.45), Color(0.95, 0.7, 0.2)][i]
		_page.add_child(bar)
		bar.value = [0.18, 0.45, 0.72, 1.0][i]
		if i != 1:
			bar.set_process(false)
			bar.heat = 0.0
	var right: float = 520.0 + (text_scale - 1.0) * 90.0
	x = right
	for i: int in 3:
		var n := DotNumber.new()
		n.min_digits = [2, 3, 1][i]
		n.value = [7, 25, 1984][i]
		n.add_theme_font_size_override(&"font_size", int(44 * text_scale))
		n.position = Vector2(x, y - 12.0)
		_page.add_child(n)
		x += n.get_combined_minimum_size().x + 28.0
	var line: float = y - 12.0 + 56.0 * text_scale
	_text("Saira heading: Deadeye", &"Heading", Vector2(right, line), 30)
	line += 46.0 * text_scale
	var body := _text("Saira body: Hit three weak points in a row with the pistol\nand the next shot goes through three enemies.", &"Body", Vector2(right, line), 16)
	var stencil := _text("Stencil plate: WELD IT ON", &"StencilPlate", Vector2(36, y + 126.0), 28)
	var bottom: float = maxf(line + body.get_combined_minimum_size().y, stencil.position.y + stencil.get_combined_minimum_size().y)
	_page.size = Vector2(maxf(BASE.x, 36.0 + STATES.size() * column), maxf(BASE.y, bottom + 16.0))


func _build_state(state: StringName) -> void:
	_text(String(state).to_upper(), &"Heading", Vector2(60, 24), 36)
	for i: int in PlateArt.KINDS.size():
		var at := Vector2(60 + (i % 2) * 610, 110 + (i / 2) * 190)
		_plate(PlateArt.KINDS[i], state, Rect2(at, Vector2(540, 110)), i, 48)


func _plate(kind: StringName, state: StringName, rect: Rect2, plate_seed: int, font_size: int) -> void:
	var plate := MetalPlate.new()
	plate.kind = kind
	plate.seed = plate_seed
	plate.slant_deg = 8.0
	plate.text = String(kind).to_upper()
	plate.alignment = HORIZONTAL_ALIGNMENT_LEFT
	plate.disabled = state == &"disabled"
	plate.add_theme_font_size_override(&"font_size", int(font_size * text_scale))
	plate.position = rect.position
	plate.size = rect.size
	_page.add_child(plate)
	if state != &"normal" and state != &"disabled":
		plate.preview_state = state


func _sign(text: String, kind: String, rect: Rect2, font_size: int, lit: bool) -> PlateLabel:
	var sign_plate := PlateLabel.new()
	sign_plate.kind = kind
	sign_plate.seed = int(rect.position.x)
	sign_plate.slant_deg = 6.0
	sign_plate.glow = lit
	sign_plate.text = text
	sign_plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_plate.add_theme_font_size_override(&"font_size", int(font_size * text_scale))
	sign_plate.position = rect.position
	sign_plate.size = rect.size
	_page.add_child(sign_plate)
	return sign_plate


func _text(text: String, variation: StringName, at: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.position = at
	label.add_theme_font_size_override(&"font_size", int(font_size * text_scale))
	_page.add_child(label)
	return label
