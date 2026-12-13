class_name PlateArt
extends Control
## The drawn metal of a `MetalPlate` / `PlateLabel`: an angle-grinder polygon filled with a tiling
## texture at a fixed pixel scale, so no size smears a bolt or an edge. Sits behind its owner.

const KINDS: Array[StringName] = [&"enamel", &"rust", &"steel", &"shut", &"riveted", &"powered"]
const TEXTURES: Dictionary = {
	&"enamel": preload("res://ui/kit/textures/plate_enamel.png"),
	&"rust": preload("res://ui/kit/textures/plate_rust.png"),
	&"steel": preload("res://ui/kit/textures/plate_steel.png"),
	&"shut": preload("res://ui/kit/textures/plate_shut.png"),
	&"riveted": preload("res://ui/kit/textures/plate_riveted.png"),
	&"powered": preload("res://ui/kit/textures/plate_powered.png"),
}
const BOLT := preload("res://ui/kit/textures/bolt.png")
const STENCIL := preload("res://ui/kit/fonts/stencil.ttf")
const INK := Color(0.078, 0.063, 0.071)
const CREAM := Color(0.96, 0.90, 0.80)
const ARC := Color(0.835, 0.345, 0.475)
const HOT := Color(1.0, 0.894, 0.922)
## Text colour on each kind: ink on the light metals, pink-white on the dark ones.
const TEXT: Dictionary = {
	&"enamel": INK, &"rust": INK, &"steel": INK, &"riveted": INK,
	&"shut": Color(0.94, 0.78, 0.83), &"powered": HOT,
}
const SHADOW := Vector2(6, 7)

var kind: StringName = &"steel":
	set(v):
		kind = v
		queue_redraw()
var plate_seed: int = 0:
	set(v):
		plate_seed = v
		queue_redraw()
var slant_deg: float = 0.0:
	set(v):
		slant_deg = v
		queue_redraw()
## Full-strength halo: one thing per screen.
var glow: bool = false:
	set(v):
		glow = v
		queue_redraw()
var pressed: bool = false:
	set(v):
		pressed = v
		queue_redraw()
## 1 = just clamped on, eases to 0.
var clamp_amount: float = 0.0:
	set(v):
		clamp_amount = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Content margins for the owner's text, clear of the bolts and the lean.
static func text_box(slant: float) -> StyleBoxEmpty:
	var box := StyleBoxEmpty.new()
	var lean: float = absf(tan(deg_to_rad(slant))) * 48.0
	box.content_margin_left = 34.0 + lean
	box.content_margin_right = 34.0 + lean
	box.content_margin_top = 10.0
	box.content_margin_bottom = 10.0
	return box


## The plate's corners: top-left, top-right, bottom-right, bottom-left (lean applied).
func _corners() -> PackedVector2Array:
	var s: float = clampf(tan(deg_to_rad(slant_deg)) * size.y, -size.x * 0.2, size.x * 0.2)
	return PackedVector2Array([
		Vector2(maxf(s, 0.0), 0), Vector2(size.x + minf(s, 0.0), 0),
		Vector2(size.x - maxf(s, 0.0), size.y), Vector2(maxf(-s, 0.0), size.y)])


func outline() -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(plate_seed)
	var c: Array[float] = []
	for i: int in 4:
		c.append(minf(rng.randf_range(0.10, 0.30) * minf(size.y, 130.0), size.x * 0.12))
	var q: PackedVector2Array = _corners()
	var cut := PackedVector2Array([
		q[0] + Vector2(c[0], 0), q[1] - Vector2(c[1], 0), q[1] + (q[2] - q[1]).normalized() * c[1],
		q[2] - (q[2] - q[1]).normalized() * c[2], q[2] - Vector2(c[2] * 1.2, 0), q[3] + Vector2(c[3], 0),
		q[3] + (q[0] - q[3]).normalized() * c[3] * 0.8, q[0] - (q[0] - q[3]).normalized() * c[0]])
	var rough: float = minf(2.2, size.y * 0.03)
	var out := PackedVector2Array()
	for i: int in cut.size():
		var a: Vector2 = cut[i]
		var b: Vector2 = cut[(i + 1) % cut.size()]
		var n: int = maxi(1, int(a.distance_to(b) / 46.0))
		for k: int in n:
			var j: float = 0.0 if k == 0 else rough
			out.append(a.lerp(b, float(k) / n) + Vector2(rng.randf_range(-j, j), rng.randf_range(-j, j)))
	return out


func _draw() -> void:
	if size.x < 16.0 or size.y < 12.0:
		return
	var pts: PackedVector2Array = outline()
	if clamp_amount > 0.0:
		pts = _grown(pts, clamp_amount * 5.0)
	if pressed:
		pts = _moved(pts, Vector2(2, 3))
	var powered: bool = kind == &"powered"
	if glow:
		for ring: Array in [[18.0, 0.05], [13.0, 0.08], [9.0, 0.14], [6.0, 0.24], [4.0, 0.45]]:
			draw_colored_polygon(_grown(pts, ring[0]), Color(ARC, ring[1]))
	else:
		draw_colored_polygon(_moved(pts, SHADOW * (0.4 if pressed else 1.0)), Color(INK, 0.6))
	draw_colored_polygon(_grown(pts, 4.0), INK)
	var texture: Texture2D = TEXTURES.get(kind, TEXTURES[&"steel"])
	var uvs := PackedVector2Array()
	var shift := Vector2(float(posmod(plate_seed * 137, 512)), float(posmod(plate_seed * 71, 256)))
	for p: Vector2 in pts:
		uvs.append((p + shift) / texture.get_size())
	draw_colored_polygon(pts, Color.WHITE, uvs, texture)
	_draw_bevel(_grown(pts, -3.0))
	if powered:
		_draw_loop(_grown(pts, 1.5), HOT, 3.0)
	else:
		_draw_loop(_grown(pts, 2.0), Color(CREAM, 0.8), 1.5)
	_draw_bolts()
	if clamp_amount > 0.0:
		_draw_jaws()


func _draw_bevel(inner: PackedVector2Array) -> void:
	for i: int in inner.size():
		var a: Vector2 = inner[i]
		var b: Vector2 = inner[(i + 1) % inner.size()]
		var top: bool = (a.y + b.y) * 0.5 < size.y * 0.5
		draw_line(a, b, Color(1, 0.94, 0.92, 0.32) if top else Color(0.1, 0.05, 0.07, 0.4), 2.5, true)


func _draw_loop(pts: PackedVector2Array, color: Color, width: float) -> void:
	# Offsetting leaves points a fraction of a pixel apart, which fold the line's joints over.
	var loop := PackedVector2Array([pts[0]])
	for p: Vector2 in pts:
		if p.distance_to(loop[loop.size() - 1]) > 3.0:
			loop.append(p)
	loop.append(pts[0])
	draw_polyline(loop, color, width, true)


func _draw_bolts() -> void:
	if size.y < 34.0 or size.x < 80.0:
		return
	var r: float = clampf(size.y * 0.075, 4.0, 8.0) * 1.15
	var ins: float = 15.0 if size.y > 60.0 else 12.0
	var q: PackedVector2Array = _corners()
	var spots: Array[Vector2] = [
		q[0] + Vector2(ins + 2, ins), q[1] + Vector2(-ins - 2, ins),
		q[2] + Vector2(-ins - 2, -ins), q[3] + Vector2(ins + 2, -ins)]
	if kind == &"riveted":
		var run: float = q[1].x - q[0].x - (ins + 2) * 2.0
		var n: int = int(run / 46.0)
		for i: int in range(1, n):
			var x: float = run * i / n + ins + 2
			spots.append(Vector2(q[0].x + x, ins - 3))
			spots.append(Vector2(q[3].x + x, size.y - ins + 3))
		r *= 0.85
	var offset := Vector2(2, 3) if pressed else Vector2.ZERO
	for p: Vector2 in spots:
		draw_texture_rect(BOLT, Rect2(p + offset - Vector2(r, r), Vector2(r, r) * 2.0), false)


func _draw_jaws() -> void:
	var h: float = size.y * 0.5
	var out: float = clamp_amount * 18.0
	for x: float in [-10.0 - out, size.x + out]:
		var jaw := Rect2(x, (size.y - h) * 0.5, 10.0, h)
		draw_rect(jaw, Color(INK, clamp_amount))
		draw_rect(jaw, Color(CREAM, clamp_amount), false, 1.5)


static func _moved(pts: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(p + by)
	return out


## `pts` pushed out (or in, when negative); falls back to `pts` if the plate is too small for it.
static func _grown(pts: PackedVector2Array, by: float) -> PackedVector2Array:
	var grown: Array[PackedVector2Array] = Geometry2D.offset_polygon(pts, by, Geometry2D.JOIN_MITER)
	for poly: PackedVector2Array in grown:
		if not Geometry2D.triangulate_polygon(poly).is_empty():
			return poly
	return pts
