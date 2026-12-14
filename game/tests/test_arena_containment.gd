extends RefCounted
## #2260: an enemy outside the arena's playable area for 2 s is brought back through a hatch, whatever it is doing;
## out again after two returns it dies and counts as killed. The last enemies never hold the door.
## Also: the Killing Yard's waves are 6 / 7 / 4 / 9 (the last in two groups) and it has a health pickup after wave 3.

const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")

var _failed: Array[String] = []
var _world: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_enemy_outside_is_brought_back_then_killed() -> void:
	var arena: ArenaScript = await _start_arena(2)
	var claws: Array[EnemyBase] = _claws(arena)
	if claws.size() != 2:
		fail("arena should spawn 2 claws, got %d" % claws.size())
		_cleanup()
		return
	var runaway: EnemyBase = claws[0]
	await _ticks(3)
	var home: Vector3 = runaway.spawn_position
	# 1st and 2nd time out: brought back to its hatch.
	for round_i: int in 2:
		runaway.global_position = Vector3(110.0, 0.0, 0.0)
		var back: bool = false
		for i: int in 400:
			await _ticks(1)
			if runaway.global_position.x < 30.0 and not runaway.is_recovering():
				back = true
				break
		if not back:
			fail("return %d: enemy 110 m outside was not brought back (at %s)" % [round_i + 1, runaway.global_position])
			_cleanup()
			return
		if runaway.global_position.distance_to(home) > 12.0:
			fail("return %d: brought back to %s, not to a hatch near %s" % [round_i + 1, runaway.global_position, home])
	# 3rd time out: it dies and counts as killed.
	runaway.global_position = Vector3(110.0, 0.0, 0.0)
	for i: int in 400:
		await _ticks(1)
		if runaway.is_dead:
			break
	if not runaway.is_dead:
		fail("an enemy out again after two returns should die")
	if arena.get_alive_enemy_count() != 1:
		fail("the contained enemy should count as killed: %d alive" % arena.get_alive_enemy_count())
	_cleanup()


func test_airborne_moving_enemy_outside_is_still_brought_back() -> void:
	var arena: ArenaScript = await _start_arena(1)
	var claws: Array[EnemyBase] = _claws(arena)
	if claws.is_empty():
		fail("no claw spawned")
		_cleanup()
		return
	var e: EnemyBase = claws[0]
	await _ticks(3)
	e.global_position = Vector3(0.0, 30.0, 110.0)
	for i: int in 400:
		e.global_position.y = maxf(e.global_position.y, 2.0) # keeps it airborne and moving, as a leaping pouncer would
		e.knockback_velocity = Vector3(0.0, 0.0, 6.0) # still moving away
		await _ticks(1)
		if e.is_recovering() or e.global_position.z < 40.0:
			break
	if not (e.is_recovering() or e.global_position.z < 40.0):
		fail("an airborne, moving enemy outside was never brought back")
	_cleanup()


## An arena with doors has a tight box, but whoever stands next to the player is in the fight, not outside.
func test_an_enemy_beside_the_player_is_not_outside() -> void:
	var arena: ArenaScript = await _start_arena(1)
	arena.set("_bounds_cache", AABB(Vector3(-5.0, -12.0, -5.0), Vector3(10.0, 52.0, 10.0)))
	arena.set("_bounds_ready", true)
	var player := arena.get("_entering_body") as Node3D
	if player == null:
		fail("setup: no player")
		_cleanup()
		return
	player.global_position = Vector3(18.0, 0.0, 0.0)
	if arena.is_outside_playable_area(Vector3(24.0, 0.0, 0.0)):
		fail("6 m from the player should count as inside")
	if not arena.is_outside_playable_area(Vector3(40.0, 0.0, 0.0)):
		fail("22 m from the player and past the box should count as outside")
	if not arena.is_outside_playable_area(Vector3(20.0, -30.0, 0.0)):
		fail("30 m under the player should count as outside")
	_cleanup()


## The Bazaar's alley: the nearest walkable floor is the roof above, but the street is below. Under the street is lost.
func test_an_alley_beside_a_roof_is_inside_and_under_the_street_is_not() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = (load("res://levels/level3/l3_a1_slanted_bazaar.tscn") as PackedScene).instantiate()
	tree.root.add_child(_world)
	await _ticks(10)
	var arena := _world.get_node("Arena") as ArenaScript
	if arena.is_outside_playable_area(Vector3(7.62, 2.86, -3.81)):
		fail("an enemy in the alley, over the street, is inside")
	if not arena.is_outside_playable_area(Vector3(0.0, -2.5, -3.8)):
		fail("an enemy 2.5 m under the street is outside")
	_cleanup()
	await _ticks(4) # the Bazaar's walkable floor leaves the map before the next test


func test_last_enemies_that_cannot_be_hit_are_moved() -> void:
	var arena: ArenaScript = await _start_arena(2)
	arena.last_enemy_hold_limit_s = 1.0
	var claws: Array[EnemyBase] = _claws(arena)
	if claws.size() != 2:
		fail("arena should spawn 2 claws, got %d" % claws.size())
		_cleanup()
		return
	var moved: Array[int] = [0]
	for c: EnemyBase in claws:
		c.recovered_to_spawn.connect(func(_p: Vector3) -> void: moved[0] += 1)
	for i: int in 400:
		await _ticks(1)
		if moved[0] > 0:
			break
	if moved[0] == 0:
		fail("last enemies nobody hit for the hold limit were not moved")
	_cleanup()


## The Killing Yard's wave 3 sent its Kite out of a gate on the ground: it was pushed through the floor and flew on
## under the yard, out of reach, so the wave never ended. Every Kite out of a chute stays over the floor.
func test_kite_from_a_floor_chute_stays_over_the_floor() -> void:
	var arena: ArenaScript = await _start_arena(1)
	var chute := (load("res://levels/props/spawn_chute.tscn") as PackedScene).instantiate() as SpawnChute
	_world.add_child(chute)
	var kite := await chute.spawn(load("res://enemies/scrap_kite/scrap_kite.tscn") as PackedScene, arena) as EnemyBase
	if kite == null:
		fail("no kite came out")
		_cleanup()
		return
	var lowest: float = INF
	for i: int in 120:
		await _ticks(1)
		lowest = minf(lowest, kite.global_position.y)
	if lowest < 1.0:
		fail("a Kite out of a floor-level chute went down to y = %.2f" % lowest)
	if kite.global_position.y < 2.0:
		fail("the Kite never climbed: y = %.2f" % kite.global_position.y)
	_cleanup()


func test_killing_yard_waves() -> void:
	var counts: Array[int] = []
	var specs: Array[Array] = []
	for i: int in range(1, 5):
		var wave := load("res://levels/level4/l4_a2_wave_%d.tres" % i) as ArenaWaveScript
		counts.append(wave.total_count())
		var late: int = 0
		for entry: ArenaWaveSpawnScript in wave.spawns:
			if entry.start_delay_s > 0.0:
				late += entry.count
		specs.append([wave.total_count(), late])
	if counts != [6, 7, 4, 9]:
		fail("Killing Yard waves should be 6/7/4/9, got %s" % [counts])
	if specs[3][1] == 0 or specs[3][1] == 9:
		fail("wave 4 should arrive in two groups, got %d in the late group" % specs[3][1])
	var yard := (load("res://levels/level4/l4_a2_killing_yard.tscn") as PackedScene).instantiate()
	var pickup: Node = yard.get_node_or_null(^"PickupSpots/HealthSmall_AfterWave3")
	if pickup == null or pickup.get(&"pickup_kind") != &"health":
		fail("the Killing Yard needs a health pickup for after wave 3")
	elif (pickup as Node3D).visible:
		fail("the after-wave-3 pickup must start hidden")
	yard.free()


func _start_arena(count: int) -> ArenaScript:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	tree.root.add_child(_world)
	var floor_body := StaticBody3D.new()
	var fcol := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400.0, 1.0, 400.0)
	fcol.shape = box
	floor_body.add_child(fcol)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)
	var player := Node3D.new()
	player.add_to_group(&"player")
	player.position = Vector3(2.0, 0.0, 2.0)
	_world.add_child(player)
	var arena: ArenaScript = ArenaScript.new()
	arena.arena_id = &"containment_arena"
	for i: int in 3:
		var marker := Marker3D.new()
		marker.position = Vector3(float(i) * 3.0, 0.0, 0.0)
		arena.add_child(marker)
	var entry := ArenaWaveSpawnScript.new()
	entry.enemy_scene = CLAW
	entry.count = count
	var wave := ArenaWaveScript.new()
	wave.spawns.append(entry)
	arena.waves.append(wave)
	_world.add_child(arena)
	arena.start_arena(player)
	for i: int in 120:
		await _ticks(1)
		if _claws(arena).size() == count:
			break
	return arena


func _claws(arena: ArenaScript) -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	for child: Node in arena.get_children():
		if child is EnemyBase:
			out.append(child as EnemyBase)
	return out


func _cleanup() -> void:
	if _world != null and is_instance_valid(_world):
		_world.get_parent().remove_child(_world)
		_world.free()
	_world = null


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
