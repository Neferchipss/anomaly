class_name ComicWord
extends Label
## A hand-lettered comic word (#2076), used by every in-world word. It stays a `Label` (text, size,
## `label_settings` and theme overrides work as usual) but draws its own letters: thick ink outline,
## offset hard shadow, each letter turned and scaled from a fixed per-word seed, an optional jagged
## balloon behind the big ones. Letters overshoot on frame 2 and then shake off.
## Drop a comic font at `FONT_PATH` to replace the stand-in; nothing else changes.

const FONT_PATH := "res://ui/kit/fonts/comic.ttf"
## Stand-in until `FONT_PATH` exists (OFL, already credited).
const FALLBACK_FONT_PATH := "res://ui/kit/fonts/stencil.ttf"
const INK := Color("141012")
const POP_PEAK_S := 2.0 / 60.0
const POP_END_S := 0.09
const SHAKE_END_S := 0.28
const SPIKES := 18

## Balloon behind the word; a clear `burst_fill` draws none.
var burst_fill := Color(0, 0, 0, 0)
var burst_rim := Color(0, 0, 0, 0)
var age_s: float = 0.0


static func comic_font() -> Font:
	return load(FONT_PATH if ResourceLoader.exists(FONT_PATH) else FALLBACK_FONT_PATH) as Font


## One `Vector3(turn_rad, scale, rise_em)` per letter, the same every time for the same word.
static func letter_jitter(word: String) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(word)
	var out: Array[Vector3] = []
	for i: int in word.length():
		# neighbours lean opposite ways, so the line reads uneven rather than tilted
		var turn: float = deg_to_rad(rng.randf_range(2.0, 8.0)) * (1.0 if i % 2 == 0 else -1.0)
		out.append(Vector3(turn, rng.randf_range(0.9, 1.14), rng.randf_range(-0.05, 0.05)))
	return out


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_override(&"font", comic_font())
	# the word is still shaped (so the Label keeps its size), only the plain glyphs are not drawn
	visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	visible_characters = 0


## Replays the pop and shake.
func restart() -> void:
	age_s = 0.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	age_s += delta / maxf(Engine.time_scale, 0.001)
	queue_redraw()
	if age_s >= SHAKE_END_S:
		set_process(false)


func _pop_scale() -> float:
	if age_s < POP_PEAK_S:
		return lerpf(0.6, 1.3, age_s / POP_PEAK_S)
	if age_s < POP_END_S:
		return lerpf(1.3, 1.0, (age_s - POP_PEAK_S) / (POP_END_S - POP_PEAK_S))
	return 1.0


func _shake(index: int, font_size: int) -> Vector2:
	if age_s < POP_PEAK_S or age_s >= SHAKE_END_S:
		return Vector2.ZERO
	var amp: float = font_size * 0.07 * (1.0 - (age_s - POP_PEAK_S) / (SHAKE_END_S - POP_PEAK_S))
	return Vector2(sin(age_s * 95.0 + index * 2.1), cos(age_s * 80.0 + index * 3.7)) * amp


func _draw() -> void:
	if text.is_empty():
		return
	var settings: LabelSettings = label_settings
	var font: Font = get_theme_font(&"font")
	var font_size: int = settings.font_size if settings != null else get_theme_font_size(&"font_size")
	var fill: Color = settings.font_color if settings != null else get_theme_color(&"font_color")
	var ink: Color = settings.outline_color if settings != null else get_theme_color(&"font_outline_color")
	var outline: int = settings.outline_size if settings != null else get_theme_constant(&"outline_size")
	outline = maxi(outline, roundi(font_size * 0.2))
	var drop: Vector2 = settings.shadow_offset if settings != null else Vector2(
			get_theme_constant(&"shadow_offset_x"), get_theme_constant(&"shadow_offset_y"))
	if drop.length() < font_size * 0.07:
		drop = Vector2.ONE * font_size * 0.08

	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var left: float = (size.x - width) * 0.5
	if horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		left = size.x - width
	var ascent: float = font.get_ascent(font_size)
	var baseline: float = (size.y - ascent - font.get_descent(font_size)) * 0.5 + ascent
	var middle := Vector2(left + width * 0.5, baseline - ascent * 0.35)
	if burst_fill.a > 0.0:
		_draw_burst(middle, Vector2(width * 0.5 + font_size * 0.6, font_size * 0.9), font_size)

	var jitter: Array[Vector3] = letter_jitter(text)
	var letters: Array[Dictionary] = []
	for i: int in text.length():
		var glyph: String = text.substr(i, 1)
		var x: float = font.get_string_size(text.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var glyph_w: float = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at := Vector2(left + x + glyph_w * 0.5, middle.y + jitter[i].z * font_size)
		letters.append({"glyph": glyph, "at": at + _shake(i, font_size),
				"turn": jitter[i].x, "scale": jitter[i].y * _pop_scale(),
				"pen": Vector2(-glyph_w * 0.5, ascent * 0.35)})

	# pass by pass, so one letter's outline never covers its neighbour's face
	for pass_index: int in 3:
		for letter: Dictionary in letters:
			var offset: Vector2 = drop if pass_index == 0 else Vector2.ZERO
			draw_set_transform(letter["at"] + offset, letter["turn"], Vector2.ONE * float(letter["scale"]))
			if pass_index == 0:
				draw_char_outline(font, letter["pen"], letter["glyph"], font_size, outline, INK)
				draw_char(font, letter["pen"], letter["glyph"], font_size, INK)
			elif pass_index == 1:
				draw_char_outline(font, letter["pen"], letter["glyph"], font_size, outline, ink)
			else:
				draw_char(font, letter["pen"], letter["glyph"], font_size, fill)
	draw_set_transform(Vector2.ZERO)


## A jagged balloon: ink hard shadow, rim, fill.
func _draw_burst(middle: Vector2, radius: Vector2, font_size: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(text) + 1
	var points := PackedVector2Array()
	for i: int in SPIKES * 2:
		var angle: float = TAU * i / (SPIKES * 2)
		var reach: float = rng.randf_range(1.0, 1.3) if i % 2 == 0 else rng.randf_range(0.76, 0.86)
		points.append(Vector2(cos(angle), sin(angle)) * radius * reach)
	var grow: float = _pop_scale()
	var rim: float = 1.0 + font_size * 0.1 / radius.y
	for layer: Array in [[Vector2.ONE * font_size * 0.09, rim, INK], [Vector2.ZERO, rim, burst_rim],
			[Vector2.ZERO, 1.0, burst_fill]]:
		draw_set_transform(middle + layer[0], 0.0, Vector2.ONE * float(layer[1]) * grow)
		draw_colored_polygon(points, layer[2])
	draw_set_transform(Vector2.ZERO)
