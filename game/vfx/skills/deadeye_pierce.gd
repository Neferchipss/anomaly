extends "res://vfx/skills/skill_fx.gd"
## Deadeye piercing tracer (#526): a long ink-edged lance from `from` to `to`, with a punch
## starburst where it passes through each of 3 enemies (spaced along the line).

const LANCE_WIDTH_M := 0.4
const LIFE_S := 0.3
const PUNCH_FRACTIONS: Array[float] = [0.3, 0.58, 0.84]


func play(from: Vector3, to: Vector3) -> void:
	var dir: Vector3 = to - from
	var length: float = maxf(dir.length(), 0.05)
	var unit: Vector3 = dir / length if dir.length() > 0.001 else Vector3.FORWARD
	var up_ref: Vector3 = Vector3.UP if absf(unit.y) < 0.95 else Vector3.RIGHT
	var x_axis: Vector3 = up_ref.cross(unit).normalized()
	var z_axis: Vector3 = x_axis.cross(unit).normalized()
	# The quad's size carries the length, so the basis columns stay unit length.
	var basis := Basis(x_axis, unit, z_axis)
	var main := Color("#f2e6c9")
	_add_shape(SHAPE_LANCE, Vector2(LANCE_WIDTH_M, length), Transform3D(basis, from + dir * 0.5), main, WARM_WHITE, 0.0, LIFE_S)
	for i: int in range(PUNCH_FRACTIONS.size()):
		var at: Vector3 = from + dir * PUNCH_FRACTIONS[i]
		_add_shape(SHAPE_STARBURST, Vector2(1.5, 1.5), Transform3D(Basis.IDENTITY, at), main, WARM_WHITE,
			0.03 + 0.035 * float(i), 0.2, {"spikes": 8, "seed": 0.15 * float(i)})
	_play_sound(&"sfx_skill_deadeye_pierce", -5.0)
	_begin()
