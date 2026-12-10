extends RefCounted

const HUD := preload("res://ui/hud/hud.tscn")
const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")
const STANDIN := preload("res://levels/arena/arena_standin_enemy.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_counts_down_and_hides_on_cleared() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	var counter: EnemyCounter = hud.get_node("%EnemyCounter")
	var enemies: Array[Node] = []
	for i: int in 5:
		var enemy := Node.new()
		enemy.add_to_group(&"enemy" if i < 3 else &"enemies")
		tree.root.add_child(enemy)
		enemies.append(enemy)

	Events.enemy_killed.emit(null, false)
	if counter.visible:
		fail("must stay hidden when no arena is active")
	Events.arena_started.emit(&"counter_test")
	Events.wave_started.emit(&"counter_test", 1)
	if not counter.visible:
		fail("must show on arena_started")
	_expect(counter, "LEFT: 5", "WAVE 1")
	for i: int in 3:
		Events.enemy_killed.emit(enemies[i], false)
	_expect(counter, "LEFT: 2", "WAVE 1")
	Events.arena_cleared.emit(&"counter_test")
	if counter.visible:
		fail("must hide on arena_cleared")

	for enemy: Node in enemies:
		enemy.free()
	hud.free()


func test_reads_alive_count_and_wave_total_from_the_arena() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	var arena: ArenaScript = ArenaScript.new()
	arena.arena_id = &"counter_arena"
	var spawn := ArenaWaveSpawnScript.new()
	spawn.enemy_scene = STANDIN
	spawn.count = 5
	var wave := ArenaWaveScript.new()
	wave.spawns.append(spawn)
	arena.waves.append(wave)
	arena.waves.append(wave)
	tree.root.add_child(arena)
	await tree.process_frame
	var counter: EnemyCounter = hud.get_node("%EnemyCounter")

	arena.start_arena()
	_expect(counter, "LEFT: 5", "WAVE 1/2")
	var first: Node = arena.get_child(0)
	Events.enemy_killed.emit(first, false)
	await tree.process_frame
	await tree.process_frame
	_expect(counter, "LEFT: 4", "WAVE 1/2")

	Events.boss_started.emit([4, 3, 4] as Array[int])
	if counter.visible:
		fail("hidden during the boss fight")
	Events.boss_defeated.emit()
	Events.arena_cleared.emit(&"counter_arena")
	if counter.visible:
		fail("hidden after the arena clears")

	arena.free()
	hud.free()


func _expect(counter: EnemyCounter, left: String, wave: String) -> void:
	var got_left: String = (counter.get_node("%LeftLabel") as Label).text
	var got_wave: String = (counter.get_node("%WaveLabel") as Label).text
	if got_left != left or got_wave != wave:
		fail("expected '%s' / '%s', got '%s' / '%s'" % [left, wave, got_left, got_wave])
