extends "res://vfx/skills/skill_fx.gd"
## Second Round reload glint (#526): a hot Rage-red starburst at the gun as the bonus half-strength
## shot loads, with two smaller clack sparks. Rage red is allowed here: this is a Rage effect.
## Attach it to the gun (the node's origin is the muzzle / ejection port).

const RAGE_RED := Color("#ff2d3a")


func play() -> void:
	_add_shape(SHAPE_STARBURST, Vector2(0.26, 0.26), Transform3D.IDENTITY, RAGE_RED, WARM_WHITE, 0.0, 0.3,
		{"spikes": 8, "seed": 0.3, "boost": 1.3})
	_add_shape(SHAPE_STARBURST, Vector2(0.1, 0.1), Transform3D(Basis.IDENTITY, Vector3(-0.09, 0.07, 0.0)), RAGE_RED, WARM_WHITE, 0.05, 0.2,
		{"spikes": 4})
	_add_shape(SHAPE_STARBURST, Vector2(0.08, 0.08), Transform3D(Basis.IDENTITY, Vector3(0.1, -0.05, 0.0)), RAGE_RED, WARM_WHITE, 0.11, 0.2,
		{"spikes": 4, "seed": 0.5})
	_add_light(RAGE_RED, 1.6, 3.0, 0.3)
	_play_sound(&"sfx_skill_second_round_load", -7.0)
	_begin()
