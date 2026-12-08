class_name WaveformPlot
extends Control
## Compact comic-styled PCM waveform envelope plot for the combat audio test scene (#229).
## Renders normalized peak bins from `CombatSfxSynth.analyze_stream()` inside a `#141012` inked frame.

const INK_COLOR := Color("#141012")
const BG_COLOR := Color(0.14, 0.12, 0.13, 0.96)
const CENTER_LINE_COLOR := Color(0.32, 0.28, 0.30, 0.9)

var bins: PackedFloat32Array = PackedFloat32Array()
var accent_color: Color = Color("#36f0ff")
var highlight_flash: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(360.0, 50.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_waveform(envelope_bins: PackedFloat32Array, color: Color) -> void:
	bins = envelope_bins
	accent_color = color
	queue_redraw()


func pulse() -> void:
	highlight_flash = 1.0
	queue_redraw()


func decay_pulse(delta: float) -> void:
	if highlight_flash <= 0.0:
		return
	highlight_flash = maxf(highlight_flash - delta * 2.5, 0.0)
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, BG_COLOR, true)

	if highlight_flash > 0.01:
		var glow := Color(accent_color.r, accent_color.g, accent_color.b, 0.18 * highlight_flash)
		draw_rect(rect.grow(-3.0), glow, true)

	var mid_y: float = size.y * 0.5
	draw_line(Vector2(4.0, mid_y), Vector2(size.x - 4.0, mid_y), CENTER_LINE_COLOR, 1.0)

	var n: int = bins.size()
	if n > 0:
		var inner_w: float = maxf(size.x - 12.0, 1.0)
		var max_half_h: float = maxf(size.y * 0.5 - 6.0, 2.0)
		var step_x: float = inner_w / float(n)
		var bar_w: float = maxf(step_x - 1.5, 2.0)
		for i: int in n:
			var amp: float = clampf(bins[i], 0.0, 1.0)
			var half_h: float = maxf(amp * max_half_h, 1.5)
			var x: float = 6.0 + float(i) * step_x
			var bar_rect := Rect2(x, mid_y - half_h, bar_w, half_h * 2.0)
			draw_rect(bar_rect, accent_color, true)

	draw_rect(rect, INK_COLOR, false, 3.0)
