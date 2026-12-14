extends "res://levels/cinematics/film/s05_shot.gd"
## s05a: a Jackal's back very close: bolts, rot, the glowing tank. Holds on the tank.

var _jackal: Node3D


func _build() -> void:
	Kit.environment(self, Color("0d0a12"), Color("5a2b30"), Color("6a4a66"), 0.22, Color("2a1620"), 0.012)
	Kit.ground(self, Color("5c3a33"))
	# Hard key from the side, a rim from the far one: the rest falls into shadow.
	Kit.sun(self, Vector3(-18.0, 72.0, 0.0), Color("ffd2a8"), 1.25)
	Kit.sun(self, Vector3(-30.0, -135.0, 0.0), Color("9a8cff"), 0.7, false)
	_jackal = Kit.jackal(self, 1.5)


func _show(time: float, step: float) -> void:
	_jackal.call(&"update_pose", step, 0.0)
	var k: float = time / 3.0
	var beat: float = 1.0 + 0.28 * pow(maxf(0.0, sin(time * TAU / 1.2)), 6.0)
	(_jackal.get_meta(&"tank_glow") as StandardMaterial3D).emission_energy_multiplier = 1.0 * beat
	(_jackal.get_meta(&"tank_light") as OmniLight3D).light_energy = 1.1 * beat
	# A slow push that ends square on the tank.
	var ease_k: float = 1.0 - pow(1.0 - k, 2.0)
	aim(Vector3(1.55, 1.75, 2.25).lerp(Vector3(0.85, 1.48, 1.8), ease_k),
			Vector3(-0.12, 1.24, 0.1).lerp(Vector3(0.0, 1.17, 0.3), ease_k), 44.0)
