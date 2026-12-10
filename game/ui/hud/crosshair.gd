extends Control
## Plain dot crosshair with an ink ring so it reads on bright and dark surfaces.
## Ink brackets snap around it while the grapple holds a target (#725).

const INK := Color("141012")
const DOT := Color("f4ecdf")

const BRACKET_HALF_PX := 14.0
const BRACKET_START_PX := 22.0
const BRACKET_ARM_PX := 6.0
const BRACKET_IN_S := 0.06
const BRACKET_OUT_S := 0.1

var _has_target := false
var _alpha := 0.0
var _half := BRACKET_START_PX


func set_grapple_target(point: Node3D) -> void:
	_has_target = point != null


func bracket_alpha() -> float:
	return _alpha


func bracket_half_px() -> float:
	return _half


func _process(delta: float) -> void:
	advance(delta)


## Moves the brackets `delta` seconds toward shown (snapping inward) or hidden (fading).
func advance(delta: float) -> void:
	var alpha: float = move_toward(_alpha, 1.0 if _has_target else 0.0,
			delta / (BRACKET_IN_S if _has_target else BRACKET_OUT_S))
	var half: float = _half
	if _has_target:
		half = move_toward(_half, BRACKET_HALF_PX,
				(BRACKET_START_PX - BRACKET_HALF_PX) * delta / BRACKET_IN_S)
	elif is_zero_approx(alpha):
		half = BRACKET_START_PX
	if alpha == _alpha and half == _half:
		return
	_alpha = alpha
	_half = half
	queue_redraw()


func _draw() -> void:
	if _alpha > 0.0:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var at: Vector2 = corner * _half
			var arms := PackedVector2Array([
				at - Vector2(corner.x * BRACKET_ARM_PX, 0.0),
				at,
				at - Vector2(0.0, corner.y * BRACKET_ARM_PX),
			])
			# thin chalk rim, so the ink still reads against dark walls
			draw_polyline(arms, Color(DOT, _alpha), 4.5, true)
			draw_polyline(arms, Color(INK, _alpha), 2.5, true)
	draw_circle(Vector2.ZERO, 3.5, INK, true, -1.0, true)
	draw_circle(Vector2.ZERO, 2.0, DOT, true, -1.0, true)
