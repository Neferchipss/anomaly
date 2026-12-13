extends RefCounted
## A torn Piston Arm leaves a slag ramp up to the 6.5 m catwalk (#1547). The real boss hall with the
## four arms of the real boss scene seated in its wall sockets; rays find the walk surface and the
## real Player runs up it.

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")
const HEART := preload("res://enemies/boss/boss_heart.tscn")
const CATWALK_Y := 6.5
const FOOT_M := 13.3

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int) -> void:
	for _i: int in n:
		await _tree().physics_frame


## [hall, heart, arms, player]; the arms sit in the sockets the way the fight mounts them.
func _make() -> Array:
	var hall: BossHeartStage = HALL.instantiate()
	_tree().root.add_child(hall)
	await _frames(2)
	var heart: BossController = HEART.instantiate()
	heart.auto_advance = false
	hall.add_child(heart)
	await _frames(1)
	var sockets: Array[Marker3D] = hall.get_wall_sockets()
	var arms: Array[BossArm] = []
	for i: int in 4:
		var arm := heart.get_node("Arm%d" % i) as BossArm
		arm.global_transform = sockets[i].global_transform
		arms.append(arm)
	await _frames(3)
	return [hall, heart, arms, hall.get_node("Player") as Player]


func _free(parts: Array) -> void:
	Input.action_release(&"move_forward")
	var hall: Node = parts[0]
	hall.get_parent().remove_child(hall)
	hall.free()


## A point `dist` metres from the arm's socket toward the core, at floor level.
func _along(arm: BossArm, dist: float) -> Vector3:
	var p: Vector3 = arm.global_position - arm.global_basis.z * dist
	p.y = 0.0
	return p


## [height, normal] of the first static surface under the catwalk-and-a-bit at `p`.
func _ray(arm: BossArm, dist: float) -> Array:
	var p: Vector3 = _along(arm, dist)
	var query := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 7.5, p + Vector3.DOWN, 1)
	var hit: Dictionary = arm.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return [-1.0, Vector3.ZERO]
	return [(hit["position"] as Vector3).y, hit["normal"]]


func _fall(arm: BossArm) -> void:
	arm.kill_weakpoint()
	await _frames(int((Tune.data.boss_arm_tear_fall_s + 0.3) * 60.0))


func test_no_ramp_before_the_arm_dies() -> void:
	var parts: Array = await _make()
	for arm: BossArm in parts[2]:
		for dist: float in [2.0, 6.0, 10.0]:
			var h: float = _ray(arm, dist)[0]
			if h > 0.4:
				fail("%s: something %.2f m high %.0f m along an intact arm" % [arm.name, h, dist])
	_free(parts)


func test_fallen_arm_leaves_a_walkable_ramp_from_floor_to_catwalk() -> void:
	var parts: Array = await _make()
	for arm: BossArm in parts[2]:
		await _fall(arm)
		var low: float = 99.0
		var high: float = -99.0
		var prev: float = -99.0
		var dist: float = 12.4
		while dist >= 0.25:
			var hit: Array = _ray(arm, dist)
			var h: float = hit[0]
			var normal: Vector3 = hit[1]
			if normal.angle_to(Vector3.UP) > deg_to_rad(40.0):
				fail("%s: not walkable %.1f m along (normal %s, height %.2f)" % [arm.name, dist, normal, h])
				break
			if h < prev - 0.05 or (prev > -90.0 and h - prev > 0.45):
				fail("%s: the surface jumps from %.2f to %.2f at %.1f m" % [arm.name, prev, h, dist])
				break
			prev = h
			low = minf(low, h)
			high = maxf(high, h)
			dist -= 0.5
		if low > 0.5 or high < 6.0:
			fail("%s: ramp runs from %.2f to %.2f, want the floor to at least 6.0" % [arm.name, low, high])
	_free(parts)


func test_player_runs_up_all_four_ramps_to_the_catwalk() -> void:
	var parts: Array = await _make()
	var player: Player = parts[3]
	for arm: BossArm in parts[2]:
		await _fall(arm)
		player.velocity = Vector3.ZERO
		player.global_position = _along(arm, FOOT_M) + Vector3.UP * 0.1
		var out: Vector3 = arm.global_basis.z
		player.global_rotation = Vector3(0.0, atan2(-out.x, -out.z), 0.0)
		await _frames(10)
		Input.action_press(&"move_forward")
		var frames: int = 0
		var socket_r: float = Vector2(arm.global_position.x, arm.global_position.z).length()
		while frames < 240 and Vector2(player.global_position.x, player.global_position.z).length() < socket_r + 0.5:
			await _tree().physics_frame
			frames += 1
		Input.action_release(&"move_forward")
		await _frames(10)
		if player.global_position.y < CATWALK_Y - 0.1:
			fail("%s: the player only reached %s" % [arm.name, player.global_position])
	_free(parts)


func test_ramp_waits_until_nobody_stands_where_the_arm_lands() -> void:
	var parts: Array = await _make()
	var player: Player = parts[3]
	var arm: BossArm = parts[2][0]
	player.global_position = _along(arm, 6.0) + Vector3.UP * 0.1
	await _frames(5)
	await _fall(arm)
	if arm.slag_ramp != null:
		fail("the ramp appeared around a player standing under it")
	if player.global_position.y > 0.5:
		fail("the player was moved: %s" % player.global_position)
	player.global_position = _along(arm, FOOT_M + 2.0) + Vector3.UP * 0.1
	await _frames(5)
	if arm.slag_ramp == null:
		fail("no ramp after the player stepped out")
	_free(parts)


func test_fight_reset_removes_the_ramp() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[2][1]
	await _fall(arm)
	if arm.slag_ramp == null:
		fail("no ramp to remove")
	Events.player_respawned.emit()
	await _frames(5)
	if arm.slag_ramp != null or _ray(arm, 6.0)[0] > 0.4:
		fail("the ramp is still there after a fight reset (%.2f m)" % _ray(arm, 6.0)[0])
	_free(parts)


func test_checkpoint_restart_keeps_the_ramp() -> void:
	var parts: Array = await _make()
	var heart: BossController = parts[1]
	var arm: BossArm = parts[2][2]
	heart.start_phase(2) # Strip is over: every arm is torn off for the rest of the fight
	await _frames(int((Tune.data.boss_arm_tear_fall_s + 0.3) * 60.0))
	if arm.slag_ramp == null:
		fail("an arm retired by a later-phase start has no ramp")
	Events.player_respawned.emit()
	await _frames(5)
	if arm.slag_ramp == null:
		fail("a Phase 2 checkpoint restart removed the ramp of a torn arm")
	_free(parts)
