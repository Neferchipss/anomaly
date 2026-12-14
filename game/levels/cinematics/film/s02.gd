extends "res://levels/cinematics/film/s02_film_shot.gd"
## s02 (5.5 s): the wreck at dawn, backlit, heart dark. From a dead car the camera rises until the machine fills
## the frame.

const LENGTH_S := 5.5
const WRECK_AT := Vector3(-24.0, -14.0, -420.0)
const WRECK_H := 325.0
const CAR_AT := Vector3(1.9, 0.0, -9.5)
const SUN := Vector3(0.22, 0.11, -1.0)
## Camera: [position, look target, vertical FOV] at the start and the end.
const FROM: Array = [Vector3(-1.2, 1.2, 0.0), Vector3(0.6, 1.9, -20.0), 40.0]
const TO: Array = [Vector3(0.0, 16.0, 14.0), Vector3(-8.0, 140.0, -400.0), 49.0]


func _build() -> void:
	build_stage(Color("b8766a"), Vector2(30.0, 380.0))
	_sky.set_shader_parameter(&"top", Color("1d2740"))
	_sky.set_shader_parameter(&"mid", Color("8a4a63"))
	_sky.set_shader_parameter(&"horizon", Color("f29a55"))
	_sky.set_shader_parameter(&"cloud", Color("4b2b45"))
	_sky.set_shader_parameter(&"cloud_amount", 0.4)
	_sky.set_shader_parameter(&"sun_dir", SUN.normalized())
	_sky.set_shader_parameter(&"sun_color", Color("ffd08a"))
	_sky.set_shader_parameter(&"sun_size", 0.05)
	add_sun(SUN, Color("ffb070"), 2.2, 160.0)
	add_ground(Rect2(-320.0, -400.0, 640.0, 440.0), 3.0, _height, comic(Color("9a6248"), Color("2e1f33")))
	# Dunes stepping away into the dawn, each paler than the one in front of it; the machine stands behind them.
	add_ridge(-395.0, -6.0, 34.0, Color("9c5349"), 4.1, 800.0)
	add_ridge(-330.0, -12.0, 30.0, Color("6e3840"), 1.3, 700.0)
	add_haze(Vector3(0.0, 26.0, -405.0), Vector2(1100.0, 76.0), Color("f0ab72"), 0.6)
	add_haze(Vector3(0.0, 8.0, -250.0), Vector2(800.0, 30.0), Color("d98a68"), 0.45)
	add_haze(Vector3(0.0, 3.0, -110.0), Vector2(400.0, 12.0), Color("c9826a"), 0.3)
	add_wreck(WRECK_AT, WRECK_H, Color("2a1620"), Color("1b0f18"), Color("ff9a55")).call(&"set_alive", false)
	# The dead cars: one close for scale, smaller ones walking the eye to the machine's feet.
	add_prop("res://art/props/sam3d/wreck_truck.tscn",
			Vector3(CAR_AT.x, _height(CAR_AT.x, CAR_AT.z) - 0.15, CAR_AT.z), 1.15, 1.0, 0.07)
	for spot: Array in [[-12.0, -34.0, 0.4], [8.0, -58.0, 2.3], [-6.0, -92.0, 1.9], [19.0, -130.0, 0.9]]:
		add_prop("res://art/props/sam3d/wreck_truck.tscn", Vector3(spot[0], _height(spot[0], spot[1]) - 0.3, spot[1]),
				spot[2])
	add_prop("res://art/props/sam3d/rubble_pile.tscn", Vector3(6.4, _height(6.4, -15.0) - 0.1, -15.0), 0.6, 0.8)
	add_prop("res://art/props/sam3d/tyre_stack.tscn", Vector3(-2.6, _height(-2.6, -12.0) - 0.15, -12.0), 0.3, 0.9)


func _height(x: float, z: float) -> float:
	# Flat where the near car lies, then long dunes.
	var far: float = smoothstep(18.0, 70.0, -z)
	return far * (3.2 * sin(x * 0.045 + z * 0.021) + 2.4 * sin(z * 0.055 - x * 0.018) - 2.0) \
			+ 0.18 * sin(x * 0.7) * sin(z * 0.45)


func _pose() -> void:
	# Held on the car for a moment, then one long rise that settles.
	var u: float = smoothstep(0.0, 1.0, clampf((t - 0.7) / 4.4, 0.0, 1.0))
	var push := Vector3(0.0, 0.0, -0.5 * minf(t, 0.7))
	camera.position = (FROM[0] as Vector3).lerp(TO[0], u) + push * (1.0 - u)
	# The tilt is turned by angle: lerping the far target would finish it in the first half of the rise.
	var low: Vector3 = ((FROM[1] as Vector3) - (FROM[0] as Vector3)).normalized()
	var high: Vector3 = ((TO[1] as Vector3) - (TO[0] as Vector3)).normalized()
	# Ahead of the rise, so the head of the machine is never cut off on the way.
	var ahead: float = 1.0 - (1.0 - u) * (1.0 - u)
	camera.look_at(camera.position + low.slerp(high, ahead))
	camera.fov = lerpf(FROM[2], TO[2], ahead)
	_sky.set_shader_parameter(&"drift", t * 0.03)
