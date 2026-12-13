extends "res://vfx/skills/skill_fx.gd"
## Deadeye streak glint (#526): a small pistol-side starburst plus one ink pip per weakpoint hit in a
## row (1..3). The third pip is the "armed" flash: bigger, brighter, with a chime. No HUD.
## Place it at the pistol muzzle; the pips line up along the node's local X.

const PIP_SPACING_M := 0.1
## The glass tick climbs with the streak.
const TICK_PITCH: Array[float] = [1.0, 1.12, 1.26]


func show_streak(count: int) -> void:
	var c: int = clampi(count, 1, 3)
	var armed: bool = c >= 3
	var main := Color("#f2e6c9")
	var core := WARM_WHITE
	var glint: float = 0.22 if armed else 0.13
	_add_shape(SHAPE_STARBURST, Vector2(glint, glint), Transform3D.IDENTITY, main, core, 0.0, 0.26 if armed else 0.18,
		{"spikes": 8 if armed else 6, "seed": 0.1 * float(c)})
	for i: int in range(c):
		var x: float = (float(i) - float(c - 1) * 0.5) * PIP_SPACING_M
		var pip: float = 0.08 if i == c - 1 else 0.06
		_add_shape(SHAPE_STARBURST, Vector2(pip, pip), Transform3D(Basis.IDENTITY, Vector3(x, -0.11, 0.0)),
			main, core, 0.02 * float(i), 0.34 if armed else 0.26, {"spikes": 4, "seed": 0.0})
	if armed:
		_add_light(Color("#fff1d0"), 1.2, 3.0, 0.2)
	_play_sound(&"sfx_skill_deadeye_tick", -9.0, TICK_PITCH[c - 1])
	if armed:
		_play_sound(&"sfx_skill_deadeye_ready", -8.0)
	_begin()
