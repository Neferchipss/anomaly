extends RefCounted
## #1970: the player cannot walk into the boss heart. The real boss hall with the real player and
## the Core the stage mounts on the plinth.

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")
## Feet height of the plinth top, the Core's base.
const PLINTH_TOP_Y := 1.5
## The visible shell's base is 4.0 to 4.2 m round the axis (`core.glb`), and the capsule is 0.4 m.
const STOP_MIN_M := 4.35
## The plinth is 5 m round: being pushed past it would drop the player off.
const PLINTH_R_M := 5.0
const RAMP_BEARINGS_DEG: Array[float] = [45.0, 135.0, 225.0, 315.0]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int) -> void:
	for _i: int in n:
		await _tree().physics_frame


func _make() -> BossHeartStage:
	var hall: BossHeartStage = HALL.instantiate()
	_tree().root.add_child(hall)
	hall.set_process(false) # no fight: these tests pose the Core by hand on the floor (#2331 starts one there)
	await _frames(6)
	return hall


func _free(hall: Node) -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"fire")
	_tree().root.remove_child(hall)
	hall.free()


func _flat(p: Vector3) -> float:
	return Vector2(p.x, p.z).length()


func _place(player: Player, bearing_deg: float, radius: float, y: float) -> void:
	var a: float = deg_to_rad(bearing_deg)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(cos(a) * radius, y, sin(a) * radius)
	player.global_rotation = Vector3(0.0, atan2(cos(a), sin(a)), 0.0) # facing the centre


## Holds forward for `n` ticks; returns the closest the player came to the heart's axis.
func _walk(player: Player, n: int) -> float:
	var closest: float = INF
	Input.action_press(&"move_forward")
	for _i: int in n:
		await _tree().physics_frame
		closest = minf(closest, _flat(player.global_position))
	Input.action_release(&"move_forward")
	return closest


func _walk_at_the_heart_from_every_ramp(player: Player, state: String) -> void:
	for bearing: float in RAMP_BEARINGS_DEG:
		_place(player, bearing, 4.95, PLINTH_TOP_Y + 0.05)
		await _frames(5)
		var closest: float = await _walk(player, 90)
		if closest < STOP_MIN_M:
			fail("%s, %.0f deg: the player got to %.2f m from the heart's centre" % [state, bearing, closest])
		var end: Vector3 = player.global_position
		if _flat(end) > PLINTH_R_M or absf(end.y - PLINTH_TOP_Y) > 0.15:
			fail("%s, %.0f deg: the player was thrown off the plinth to %s" % [state, bearing, end])


func test_player_stops_at_the_shell_with_the_petals_up_and_down() -> void:
	var hall: BossHeartStage = await _make()
	var player := hall.get_node("Player") as Player
	await _walk_at_the_heart_from_every_ramp(player, "petals up")
	var core: BossCore = hall.get_heart().core
	core.drop_petals()
	await _frames(int((Tune.data.boss_core_petal_fall_s + 0.3) * 60.0))
	await _walk_at_the_heart_from_every_ramp(player, "petals down")
	_free(hall)


func test_player_walks_under_the_hanging_heart() -> void:
	var hall: BossHeartStage = await _make()
	var player := hall.get_node("Player") as Player
	var core: BossCore = hall.get_heart().core
	core.set_hang_height(4.0)
	await _frames(int(4.0 / Tune.data.boss_core_hang_speed_mps * 60.0) + 20)
	_place(player, 45.0, 4.95, PLINTH_TOP_Y + 0.05)
	await _frames(5)
	var closest: float = await _walk(player, 40)
	if closest > 2.0:
		fail("with 4 m of head room the player was held %.2f m out" % closest)
	_free(hall)


func test_swing_still_hits_a_player_at_the_shell() -> void:
	var hall: BossHeartStage = await _make()
	var player := hall.get_node("Player") as Player
	var core: BossCore = hall.get_heart().core
	core.set_target(player)
	_place(player, 90.0, 4.8, PLINTH_TOP_Y + 0.05)
	await _frames(5)
	var health: Node = player.get_node("Health")
	var before: float = float(health.get("health"))
	if not core.swing(Vector3(0.0, 0.0, 1.0), 8.0, 0.2, PLINTH_TOP_Y):
		fail("the core would not swing")
	for _i: int in int((0.4 + Tune.data.boss_swing_s) * 60.0):
		core.advance(1.0 / 60.0)
		await _tree().physics_frame
	if float(health.get("health")) >= before:
		fail("the swing missed a player standing at the shell in its path")
	_free(hall)


func test_shots_at_a_lit_valve_and_the_open_iris_still_land() -> void:
	var hall: BossHeartStage = await _make()
	var player := hall.get_node("Player") as Player
	var core: BossCore = hall.get_heart().core
	core.set_target(player)
	core.drop_petals()
	core.set_valves_enabled(true)
	_place(player, 90.0, 11.0, 0.1)
	await _frames(150) # the petals land and the heart turns its iris to the player
	var valve: BossPartDamageable = core.get_valve_health(0)
	var index: int = 0
	for i: int in 3: # the valve on the player's side of the heart
		if core.get_valve_hitbox(i).global_position.z > core.get_valve_hitbox(index).global_position.z:
			index = i
	valve = core.get_valve_health(index)
	var before: float = valve.health
	await _shoot(player, core.get_valve_hitbox(index).global_position)
	if valve.health >= before:
		fail("a shot at lit valve %d did not land" % index)
	core.open_iris(30.0)
	await _frames(60)
	var iris: BossPartDamageable = core.get_iris_health()
	before = iris.health
	await _shoot(player, core.get_iris_hitbox().global_position)
	if iris.health >= before:
		fail("a shot at the open iris did not land")
	_free(hall)


func _shoot(player: Player, at: Vector3) -> void:
	var cam := player.get_node("Camera") as Camera3D
	var to: Vector3 = at - cam.global_position
	var yaw: float = atan2(-to.x, -to.z)
	var pitch: float = atan2(to.y, Vector2(to.x, to.z).length())
	player.look(Vector2(rad_to_deg(wrapf(player.rotation.y - yaw, -PI, PI)),
			rad_to_deg(pitch - cam.rotation.x)))
	await _frames(30)
	Input.action_press(&"fire")
	await _frames(2)
	Input.action_release(&"fire")
	await _frames(20)
