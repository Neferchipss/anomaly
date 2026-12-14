extends RefCounted
## D-008 (b) and (d): waves advance on threat (a living Brute or Herald holds the next one, Level 1 is unchanged),
## and in the last wave the last two enemies hunt the player.

const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const BRUTE := preload("res://enemies/brute/brute.tscn")
const HERALD := preload("res://enemies/herald/herald.tscn")
const KITE := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const POUNCER := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const L1_WAVES: Array[String] = [
	"res://levels/level1/l1_a1_wave_1.tres",
	"res://levels/level1/l1_a1_wave_2.tres",
	"res://levels/level1/l1_a2_wave_1.tres",
	"res://levels/level1/l1_a2_wave_2.tres",
	"res://levels/level1/l1_a2_wave_3.tres",
]
## Far spawn, behind the player (who looks down -Z).
const FAR_SPAWN := Vector3(0.0, 0.1, 30.0)
const HUNT_DEADLINE_TICKS := 1800

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_threat_weights_are_the_decided_ones() -> void:
	var want: Dictionary = {"claw": 1, "pouncer": 1, "kite": 2, "herald": 3, "brute": 6}
	for key: String in want:
		var got: Variant = Tune.data.get(StringName("threat_weight_" + key))
		if got == null or int(got) != int(want[key]):
			fail("threat_weight_%s should be %d, got %s" % [key, want[key], got])


func test_a_living_brute_holds_the_next_wave() -> void:
	# Brute 6 + 4 Claws = 10 threat: the next wave waits for 2 or less.
	await _expect_heavy_holds(BRUTE, "Brute")


func test_a_living_herald_holds_the_next_wave() -> void:
	# Herald 3 + 4 Claws = 7 threat: the next wave waits for 1.4 or less.
	await _expect_heavy_holds(HERALD, "Herald")


func _expect_heavy_holds(heavy: PackedScene, label: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := await _world(tree, [_wave([[heavy, 1], [CLAW, 4]]), _wave([[CLAW, 2]])])
	var arena: Arena = world.get_meta(&"arena")
	var big: EnemyBase = null
	for enemy: Node3D in arena.get_alive_enemies():
		if enemy.scene_file_path == heavy.resource_path:
			big = enemy as EnemyBase
	for enemy: Node3D in arena.get_alive_enemies():
		if enemy != big:
			_kill(enemy)
	await _ticks(tree, 3)
	if arena.get_current_wave() != 1:
		fail("a living %s must hold wave 2, wave is %d" % [label, arena.get_current_wave()])
	if big != null:
		_kill(big)
	await _ticks(tree, 3)
	if arena.get_current_wave() != 2:
		fail("wave 2 should start once the %s is dead, wave is %d" % [label, arena.get_current_wave()])
	await _free(tree, world)


## The override applies to threat: Brute + 3 Claws at 0.25 (L3 A2) advances at 2.25 threat.
func test_advance_override_applies_to_threat() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var first: ArenaWave = _wave([[BRUTE, 1], [CLAW, 3]])
	first.advance_ratio_override = 0.25
	var world := await _world(tree, [first, _wave([[CLAW, 2]])])
	var arena: Arena = world.get_meta(&"arena")
	var claws: Array[Node3D] = []
	for enemy: Node3D in arena.get_alive_enemies():
		if enemy.scene_file_path == BRUTE.resource_path:
			_kill(enemy)
		else:
			claws.append(enemy)
	await _ticks(tree, 3)
	if arena.get_current_wave() != 1:
		fail("3 Claws are 3 threat, above 2.25: wave 2 started early")
	_kill(claws[0])
	await _ticks(tree, 3)
	if arena.get_current_wave() != 2:
		fail("2 threat left is under 2.25: wave 2 should have started")
	await _free(tree, world)


## Survivors of an earlier wave count: the whole arena's live threat is compared.
func test_stragglers_of_an_earlier_wave_count() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := await _world(tree, [_wave([[CLAW, 5]]), _wave([[CLAW, 5]]), _wave([[CLAW, 2]])])
	var arena: Arena = world.get_meta(&"arena")
	var first: Array[Node3D] = arena.get_alive_enemies()
	for i: int in 4:
		_kill(first[i])
	await _ticks(tree, 3)
	var second: Array[Node3D] = arena.get_alive_enemies()
	second.erase(first[4])
	for i: int in 4:
		_kill(second[i])
	await _ticks(tree, 3)
	if arena.get_current_wave() != 2:
		fail("2 Claws alive in the arena (one old, one new) is 2 threat, above 1: wave 3 started early")
	_kill(first[4])
	await _ticks(tree, 3)
	if arena.get_current_wave() != 3:
		fail("1 threat left should start wave 3, wave is %d" % arena.get_current_wave())
	await _free(tree, world)


## Level 1 is Claws only (threat 1 each): every wave advances at the same head count as before.
func test_level_1_waves_advance_as_before() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in L1_WAVES:
		var wave := load(path) as ArenaWave
		var total: int = wave.total_count()
		var world := await _world(tree, [wave, _wave([[CLAW, 1]])])
		var arena: Arena = world.get_meta(&"arena")
		var enemies: Array[Node3D] = arena.get_alive_enemies()
		var expected_left: int = floori(float(total) * Tune.data.arena_wave_advance_ratio + 0.0001)
		var advanced_at: int = -1
		for i: int in enemies.size():
			_kill(enemies[i])
			await _ticks(tree, 3)
			if arena.get_current_wave() == 2:
				advanced_at = total - i - 1
				break
		if advanced_at != expected_left:
			fail("%s: %d Claws should advance with %d left, advanced at %d" % [path.get_file(), total, expected_left, advanced_at])
		await _free(tree, world)


func test_only_the_last_two_of_the_last_wave_hunt() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := await _world(tree, [_wave([[CLAW, 2]]), _wave([[CLAW, 3]])])
	var arena: Arena = world.get_meta(&"arena")
	if _hunting_count(arena) != 0:
		fail("2 enemies in the first wave must not hunt")
	for enemy: Node3D in arena.get_alive_enemies():
		_kill(enemy)
	await _ticks(tree, 3)
	if arena.get_alive_enemies().size() != 3 or _hunting_count(arena) != 0:
		fail("3 left in the last wave: nobody hunts yet (%d hunting)" % _hunting_count(arena))
	_kill(arena.get_alive_enemies()[0])
	await _ticks(tree, 3)
	if _hunting_count(arena) != 2:
		fail("the last 2 should hunt, %d do" % _hunting_count(arena))
	await _free(tree, world)


func test_a_hunting_brute_comes_from_the_farthest_spawn() -> void:
	await _expect_hunter_arrives(BRUTE, "Brute")


func test_a_hunting_herald_comes_from_the_farthest_spawn() -> void:
	await _expect_hunter_arrives(HERALD, "Herald")


func test_a_hunting_claw_comes_into_view() -> void:
	await _expect_hunter_arrives(CLAW, "Claw")


func test_a_hunting_pouncer_comes_into_view() -> void:
	await _expect_hunter_arrives(POUNCER, "Pouncer")


func test_a_hunting_kite_drops_low_and_comes_into_view() -> void:
	await _expect_hunter_arrives(KITE, "Kite")


func _expect_hunter_arrives(scene: PackedScene, label: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := await _world(tree, [_wave([[scene, 1]])])
	var arena: Arena = world.get_meta(&"arena")
	var player: Node3D = world.get_meta(&"player")
	var camera: Camera3D = player.get_node("Camera")
	var enemy: EnemyBase = arena.get_alive_enemies()[0] as EnemyBase
	var arrived: bool = false
	var closest: float = INF
	for i: int in HUNT_DEADLINE_TICKS:
		await tree.physics_frame
		var flat: Vector3 = enemy.global_position - player.global_position
		flat.y = 0.0
		closest = minf(closest, flat.length())
		var low: bool = label != "Kite" or enemy.global_position.y <= Tune.data.kite_altitude_min_m + 1.0
		if flat.length() <= 10.0 and low and camera.is_position_in_frustum(enemy.get_hit_center()):
			arrived = true
			break
	if not arrived:
		fail("the hunting %s never came within 10 m and into view (closest %.1f m, at %s)" % [label, closest, enemy.global_position])
	await _free(tree, world)


func _hunting_count(arena: Arena) -> int:
	var count: int = 0
	for enemy: Node3D in arena.get_alive_enemies():
		if enemy.get(&"hunting") == true:
			count += 1
	return count


func _wave(groups: Array) -> ArenaWave:
	var wave := ArenaWave.new()
	var spawns: Array[ArenaWaveSpawn] = []
	for group: Array in groups:
		var entry := ArenaWaveSpawn.new()
		entry.enemy_scene = group[0]
		entry.count = group[1]
		spawns.append(entry)
	wave.spawns = spawns
	return wave


## A floor, a player stand-in at the origin looking down -Z, and a started arena spawning behind them.
func _world(tree: SceneTree, waves: Array) -> Node3D:
	var world := Node3D.new()
	tree.root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var player := Node3D.new()
	player.add_to_group(&"player")
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.position.y = 1.7
	player.add_child(camera)
	world.add_child(player)
	camera.current = true
	EnemyBase.reset_hot_path_caches()
	var arena := Arena.new()
	arena.arena_id = &"threat_arena"
	arena.prewarm_enabled = false
	for i: int in 5:
		var gate := Marker3D.new()
		gate.name = "Gate%d" % i
		gate.position = FAR_SPAWN + Vector3(float(i - 2) * 3.0, 0.0, 0.0)
		arena.add_child(gate)
	var typed: Array[ArenaWave] = []
	typed.assign(waves)
	arena.waves = typed
	world.add_child(arena)
	world.set_meta(&"arena", arena)
	world.set_meta(&"player", player)
	arena.start_arena(player)
	for i: int in 120:
		await tree.physics_frame
		if not arena.get_alive_enemies().is_empty():
			break
	return world


func _kill(enemy: Node) -> void:
	(enemy as EnemyBase).apply_damage(99999.0, null, false)


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _free(tree: SceneTree, world: Node3D) -> void:
	world.queue_free()
	await tree.process_frame
	await tree.process_frame
	EnemyBase.reset_hot_path_caches()
