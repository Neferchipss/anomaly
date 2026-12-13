extends RefCounted
## Task #1732: enemies burning in a furnace vent show damage numbers. The vent sends
## `Events.hit_landed` with the damage actually dealt: once for a burn-up, and in a few chunks (never
## once per frame) for damage over time. The player in the column sends none.

const VentScene := preload("res://levels/props/furnace_vent.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PlayerScene := preload("res://player/player.tscn")
const DT: float = 1.0 / 60.0

var _failed: Array[String] = []
var _hits: Array[Dictionary] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _on_hit(target: Node, point: Vector3, _normal: Vector3, damage: float, is_weakpoint: bool, is_rage: bool) -> void:
	_hits.append({"target": target, "point": point, "damage": damage, "weak": is_weakpoint or is_rage})


func _setup() -> Array:
	var root := Node3D.new()
	_tree().root.add_child(root)
	await _tree().physics_frame
	var vent: FurnaceVent = VentScene.instantiate()
	root.add_child(vent)
	vent.set_physics_process(false)
	vent.auto_cycle = false
	_hits.clear()
	Events.hit_landed.connect(_on_hit)
	return [root, vent]


func _teardown(root: Node) -> void:
	Events.hit_landed.disconnect(_on_hit)
	root.queue_free()


func _spawn_claw(root: Node3D, pos: Vector3) -> Node3D:
	var claw: Node3D = ClawScene.instantiate()
	root.add_child(claw)
	claw.global_position = pos
	claw.set_physics_process(false)
	return claw


func _steps(vent: FurnaceVent, count: int) -> void:
	for i: int in count:
		vent.step(DT)


func _total() -> float:
	var sum: float = 0.0
	for h: Dictionary in _hits:
		sum += float(h["damage"])
	return sum


func _check_hits(claw: Node3D) -> void:
	for h: Dictionary in _hits:
		if h["target"] != claw or h["weak"] or float(h["damage"]) <= 0.0:
			fail("every number must be a plain hit on the claw with damage > 0: %s" % h)
		if (h["point"] as Vector3).distance_to(claw.global_position) > 2.0:
			fail("the number must pop on the enemy, point %s" % h["point"])


func test_burn_up_shows_the_health_that_was_left_once() -> void:
	var made: Array = await _setup()
	var vent: FurnaceVent = made[1]
	var claw := _spawn_claw(made[0], Vector3(0.0, 0.5, 0.0))
	await _tree().physics_frame
	claw.apply_damage(10.0)
	var left: float = claw.health
	claw.apply_knockback(Vector3(0.0, 6.0, -8.0), null)
	vent.set_phase(FurnaceVent.Phase.ACTIVE, 0.2)
	_steps(vent, 10)
	if _hits.size() != 1:
		fail("a burn-up must show one number, got %d" % _hits.size())
	elif not is_equal_approx(float(_hits[0]["damage"]), left):
		fail("the number must be the health left (%s), got %s" % [left, _hits[0]["damage"]])
	_check_hits(claw)
	_teardown(made[0])


func test_walker_held_one_second_shows_a_few_numbers_that_add_up() -> void:
	var made: Array = await _setup()
	var vent: FurnaceVent = made[1]
	var claw := _spawn_claw(made[0], Vector3(0.2, 0.5, 0.0))
	await _tree().physics_frame
	var full: float = claw.health
	vent.set_phase(FurnaceVent.Phase.ACTIVE, 0.2)
	_steps(vent, 60)
	if _hits.size() < 2 or _hits.size() > 5:
		fail("1 s of steam must show a few numbers (at most one per 0.25 s), got %d" % _hits.size())
	vent.set_phase(FurnaceVent.Phase.COOLDOWN, 0.0)
	_steps(vent, 1)
	var lost: float = full - float(claw.health)
	if lost <= 0.0 or absf(_total() - lost) > 0.01:
		fail("the numbers must add up to the health lost (%s), got %s" % [lost, _total()])
	_check_hits(claw)
	_teardown(made[0])


func test_leaving_the_column_shows_the_rest_at_once() -> void:
	var made: Array = await _setup()
	var vent: FurnaceVent = made[1]
	var claw := _spawn_claw(made[0], Vector3(0.2, 0.5, 0.0))
	await _tree().physics_frame
	var full: float = claw.health
	vent.set_phase(FurnaceVent.Phase.ACTIVE, 0.2)
	_steps(vent, 6) # 0.1 s: less than one tick
	claw.global_position = Vector3(5.0, 0.5, 0.0)
	_steps(vent, 2)
	if _hits.size() != 1 or absf(_total() - (full - float(claw.health))) > 0.01:
		fail("leaving the column must show what is left once: %s, lost %s" % [_hits, full - float(claw.health)])
	_teardown(made[0])


func test_burning_to_death_adds_up_to_the_health_it_had() -> void:
	var made: Array = await _setup()
	var vent: FurnaceVent = made[1]
	var claw := _spawn_claw(made[0], Vector3(0.2, 0.5, 0.0))
	await _tree().physics_frame
	claw.apply_damage(claw.health - 7.0) # dies inside the first tick
	vent.set_phase(FurnaceVent.Phase.ACTIVE, 0.2)
	_steps(vent, 30)
	if claw.is_alive():
		fail("the claw must be dead")
	if _hits.size() != 1 or absf(_total() - 7.0) > 0.01:
		fail("a death must show the rest at once, 7 in total, got %s" % [_hits])
	_teardown(made[0])


func test_player_in_the_column_shows_none() -> void:
	var made: Array = await _setup()
	var vent: FurnaceVent = made[1]
	var player: Player = PlayerScene.instantiate()
	made[0].add_child(player)
	player.set_physics_process(false)
	player.add_to_group(&"player")
	await _tree().physics_frame
	player.global_position = Vector3(0.0, 0.1, 0.0)
	vent.set_phase(FurnaceVent.Phase.ACTIVE, 0.2)
	_steps(vent, 60)
	vent.set_phase(FurnaceVent.Phase.COOLDOWN, 0.0)
	_steps(vent, 1)
	if not _hits.is_empty():
		fail("the player burning must show no damage numbers: %s" % [_hits])
	_teardown(made[0])
