extends RefCounted
## #2331: the boss fight starts however the player walks into the hall (round 3: "the first enemy wave spawn is
## uncertain if player misses the certain trigger area"). The real player body walks in from the entry tunnel,
## along the gallery's outer wall on either side of the fight trigger, then jumps down to the hall floor.

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_walking_past_the_left_of_the_trigger_starts_the_fight() -> void:
	await _walk_past(-1.0)


func test_walking_past_the_right_of_the_trigger_starts_the_fight() -> void:
	await _walk_past(1.0)


func _walk_past(side: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var hall: BossHeartStage = await _load_hall(tree)
	var player := hall.get_node("Player") as Player
	var touched: Array[Node3D] = []
	(hall.get_node("FightTrigger") as Area3D).body_entered.connect(func(body: Node3D) -> void:
		if body == player: touched.append(body))
	var starts: Array[Node3D] = []
	hall.fight_started.connect(func(body: Node3D) -> void: starts.append(body))

	await _walk(tree, player, Vector3(0.0, 0.0, 27.8), 120)
	if hall.is_fight_active():
		fail("side %d: the fight started in the doorway, at %s" % [side, player.global_position])
	# aim beyond the wall: collision keeps the body as close to it as it can get
	await _walk(tree, player, Vector3(side * 12.0, 0.0, 28.0), 150)
	if absf(player.global_position.x) < 5.0:
		fail("side %d: the walk did not get past the trigger (%s)" % [side, player.global_position])
	if not touched.is_empty():
		fail("side %d: the walk touched the trigger box (now at %s), so it proves nothing" % [side, player.global_position])
	if not hall.is_fight_active():
		fail("side %d: walking along the wall to %s did not start the fight" % [side, player.global_position])
	# and down onto the hall floor from there
	Input.action_press(&"jump")
	await _walk(tree, player, Vector3(side * 3.0, 0.0, 8.0), 150)
	Input.action_release(&"jump")
	if player.global_position.y > 3.0:
		fail("side %d: did not get down to the floor (%s)" % [side, player.global_position])
	if not hall.is_fight_active() or starts.size() != 1:
		fail("side %d: expected one fight start, got %d (active %s)" % [side, starts.size(), hall.is_fight_active()])
	await _free_hall(tree, hall)


func test_a_drop_to_the_floor_saves_a_checkpoint_on_the_gallery() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var hall: BossHeartStage = await _load_hall(tree)
	var player := hall.get_node("Player") as Player
	player.global_position = Vector3(12.0, 0.1, 12.0)
	await _ticks(tree, 30)
	if not hall.is_fight_active():
		fail("standing on the hall floor did not start the fight")
	else:
		var at: Transform3D = player.get_node("Health").get(&"_checkpoint_transform")
		if not at.origin.is_equal_approx(Vector3(0.0, 6.5, 25.0)):
			fail("a retry must come back just inside the entry, not at %s" % at.origin)
	await _free_hall(tree, hall)


func test_the_entry_tunnel_and_the_doorway_do_not_start_the_fight() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var hall: BossHeartStage = await _load_hall(tree)
	var player := hall.get_node("Player") as Player
	player.motion_locked = true
	for at: Vector3 in [Vector3(0.0, 6.5, 31.2), Vector3(1.8, 6.5, 29.0), Vector3(-1.8, 6.5, 27.6)]:
		player.global_position = at
		await _ticks(tree, 30)
		if hall.is_fight_active():
			fail("standing at %s started the fight" % at)
			break
	await _free_hall(tree, hall)


func test_a_dead_player_or_a_dead_heart_does_not_start_the_fight() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var hall: BossHeartStage = await _load_hall(tree)
	var player := hall.get_node("Player") as Player
	player.motion_locked = true
	var health: Node = player.get_node("Health")
	health.set(&"is_dead", true)
	player.global_position = Vector3(8.0, 6.5, 25.0)
	await _ticks(tree, 30)
	if hall.is_fight_active():
		fail("a dead player started the fight")
	health.set(&"is_dead", false)
	await _ticks(tree, 30)
	hall.start_phase(4) # the Heart is dead
	var starts: Array[Node3D] = []
	hall.fight_started.connect(func(body: Node3D) -> void: starts.append(body))
	await _ticks(tree, 30)
	if hall.is_fight_active() or not starts.is_empty():
		fail("the fight came back after the Heart died")
	await _free_hall(tree, hall)


func _load_hall(tree: SceneTree) -> BossHeartStage:
	var hall := (load(SCENE_PATH) as PackedScene).instantiate() as BossHeartStage
	tree.root.add_child(hall)
	await _ticks(tree, 4)
	return hall


func _free_hall(tree: SceneTree, hall: BossHeartStage) -> void:
	Input.action_release(&"move_forward")
	tree.paused = false
	tree.root.remove_child(hall)
	hall.free()
	for pool: Node in tree.get_nodes_in_group(AttackTokenPool.POOL_GROUP):
		pool.free()
	await _ticks(tree, 2)


## Holds "move forward" toward `to` (flat) with the real player body, for at most `ticks`.
func _walk(tree: SceneTree, player: Player, to: Vector3, ticks: int) -> void:
	Input.action_press(&"move_forward")
	for i: int in ticks:
		var way: Vector3 = to - player.global_position
		way.y = 0.0
		if way.length() < 0.3:
			break
		player.rotation.y = atan2(-way.x, -way.z)
		await tree.physics_frame
	Input.action_release(&"move_forward")
	await _ticks(tree, 20)


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame
