extends RefCounted
## One wind per level (#2079): a horizontal direction, a strength and gusts on top of it. Everything that moves
## in the level reads this one value.

var direction := Vector2(1.0, 0.0)
var strength := 1.0
## How much a gust adds, as a share of `strength`.
var gust_strength := 1.0
var gust_period_s := 7.0


func _init(dir: Vector2 = Vector2.RIGHT, base: float = 1.0, gusts: float = 1.0, period: float = 7.0) -> void:
	direction = dir.normalized()
	strength = base
	gust_strength = gusts
	gust_period_s = period


## 0..1: two waves that drift apart, so gusts do not tick like a clock.
func gust_at(t: float) -> float:
	var a: float = 0.5 + 0.5 * sin(TAU * t / gust_period_s)
	var b: float = 0.5 + 0.5 * sin(TAU * t / (gust_period_s * 0.37) + 1.7)
	return clampf(a * a * (0.7 + 0.3 * b), 0.0, 1.0)


func value_at(t: float) -> float:
	return strength * (1.0 + gust_strength * gust_at(t))
