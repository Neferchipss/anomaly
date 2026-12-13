extends "res://vfx/skills/skill_fx.gd"
## Comet ground-slam (#526): a heavy ring with dust spokes out to `radius_m` (4 m in the tree),
## a crack starburst where you land and a brief white flash. Gone in 0.6 s.


func play(at: Vector3, radius_m: float = 4.0) -> void:
	var main := Color("#e6d2a8")  # warm sand
	var core := WARM_WHITE
	var size: float = maxf(radius_m, 0.5) * 2.0
	_add_shape(SHAPE_RING, Vector2(size, size), _flat_at(at + Vector3(0.0, 0.06, 0.0)), main, core, 0.0, 0.6,
		{"ring_count": 1, "spokes": 18, "seed": 0.7})
	_add_shape(SHAPE_STARBURST, Vector2(3.2, 3.2), Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.7, 0.0)), main, core, 0.0, 0.24,
		{"spikes": 10, "seed": 0.2})
	_add_light(Color("#fff1d6"), 2.0, maxf(radius_m, 1.0), 0.18)
	_light.position = at + Vector3(0.0, 0.8, 0.0)
	_play_sound(&"sfx_skill_comet_slam", -3.0)
	_begin()
