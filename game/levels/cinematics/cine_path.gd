extends RefCounted
## Camera paths for the cinematics: keyframes `[time_s, position, look_target]`, a smooth curve through them that
## starts and ends at rest.


## The camera transform at `t` seconds along `keys`.
static func sample(keys: Array, t: float) -> Transform3D:
	var pos: Vector3 = _curve(keys, 1, t)
	var target: Vector3 = _curve(keys, 2, t)
	return Transform3D(Basis.IDENTITY, pos).looking_at(target, Vector3.UP)


static func _curve(keys: Array, column: int, t: float) -> Vector3:
	var last: int = keys.size() - 1
	if t <= keys[0][0]:
		return keys[0][column]
	if t >= keys[last][0]:
		return keys[last][column]
	var i: int = 0
	while t > keys[i + 1][0]:
		i += 1
	var t0: float = keys[i][0]
	var span: float = keys[i + 1][0] - t0
	var u: float = (t - t0) / span
	var a: Vector3 = keys[i][column]
	var b: Vector3 = keys[i + 1][column]
	var ma: Vector3 = _tangent(keys, column, i) * span
	var mb: Vector3 = _tangent(keys, column, i + 1) * span
	var u2: float = u * u
	var u3: float = u2 * u
	return a * (2.0 * u3 - 3.0 * u2 + 1.0) + ma * (u3 - 2.0 * u2 + u) \
			+ b * (-2.0 * u3 + 3.0 * u2) + mb * (u3 - u2)


## Velocity through key `i`: zero at both ends (the ease in and out), else along its neighbours, never faster
## than twice the slower side so the curve does not swing past a key into the scenery.
static func _tangent(keys: Array, column: int, i: int) -> Vector3:
	if i <= 0 or i >= keys.size() - 1:
		return Vector3.ZERO
	var before: Vector3 = (keys[i][column] - keys[i - 1][column]) / (keys[i][0] - keys[i - 1][0])
	var after: Vector3 = (keys[i + 1][column] - keys[i][column]) / (keys[i + 1][0] - keys[i][0])
	var mean: Vector3 = (keys[i + 1][column] - keys[i - 1][column]) / (keys[i + 1][0] - keys[i - 1][0])
	return mean.limit_length(2.0 * minf(before.length(), after.length()))
