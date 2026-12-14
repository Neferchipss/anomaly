extends RefCounted
## A free camera on a curve for flybys: Catmull-Rom through keys `{"t", "pos": [x,y,z], "look": [x,y,z]}`.


## `{"pos": Vector3, "look": Vector3}` at time `t` (held at the first and last key outside their range).
static func sample(keys: Array, t: float) -> Dictionary:
	var n: int = keys.size()
	var i: int = 0
	while i < n - 2 and t > float((keys[i + 1] as Dictionary)["t"]):
		i += 1
	var a: Dictionary = keys[i]
	var b: Dictionary = keys[mini(i + 1, n - 1)]
	var span: float = float(b["t"]) - float(a["t"])
	var u: float = clampf((t - float(a["t"])) / span, 0.0, 1.0) if span > 0.0 else 0.0
	var prev: Dictionary = keys[maxi(i - 1, 0)]
	var after: Dictionary = keys[mini(i + 2, n - 1)]
	var out: Dictionary = {}
	for field: String in ["pos", "look"]:
		out[field] = vec(a[field]).cubic_interpolate(vec(b[field]), vec(prev[field]), vec(after[field]), u)
	return out


static func vec(a: Variant) -> Vector3:
	var list: Array = a as Array
	return Vector3(float(list[0]), float(list[1]), float(list[2]))
