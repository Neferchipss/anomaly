extends "res://vfx/skills/skill_fx.gd"
## Domino ripple (#526): two quick ink rings over the floor out to `radius_m` (3 m in the tree),
## plus a small pop at the dead fodder. Short: gone in 0.45 s.


func play(at: Vector3, radius_m: float = 3.0) -> void:
	var main := Color("#d2bb8d")  # Outpost 1 warm cream
	var core := WARM_WHITE
	var size: float = maxf(radius_m, 0.5) * 2.0
	_add_shape(SHAPE_RING, Vector2(size, size), _flat_at(at + Vector3(0.0, 0.06, 0.0)), main, core, 0.0, 0.45,
		{"ring_count": 2, "spokes": 0, "seed": 1.3})
	_add_shape(SHAPE_STARBURST, Vector2(1.5, 1.5), Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.5, 0.0)), main, core, 0.0, 0.18,
		{"spikes": 6, "seed": 0.4})
	_play_sound(&"sfx_skill_domino_ripple", -7.0)
	_begin()
