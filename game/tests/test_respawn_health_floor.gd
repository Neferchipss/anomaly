extends RefCounted
## Design (2026-12-11): after a death, the arena retry and the boss checkpoint start the player
## at no less than `Tune.data.respawn_health_floor_frac` (50%) of max health. Health above the floor
## is restored unchanged. Ammo and satchels are not part of this test.

const PLAYER := "res://player/player.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _health: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_entering_at_10_hp_then_dying_retries_at_the_50_percent_floor() -> void:
	await _setup()
	_health.call("apply_damage", 90.0, null)
	Events.arena_started.emit(&"test_arena") # arena entry snapshots the player's health
	await _ticks(2)
	_die_and_restart()
	await _ticks(4)
	_expect_health(50.0, "arena retry after entering at 10 HP")
	_done()


func test_entering_at_80_hp_then_dying_retries_at_80() -> void:
	await _setup()
	_health.call("apply_damage", 20.0, null)
	Events.arena_started.emit(&"test_arena")
	await _ticks(2)
	_die_and_restart()
	await _ticks(4)
	_expect_health(80.0, "arena retry after entering at 80 HP")
	_done()


func test_boss_checkpoint_at_20_hp_restores_50() -> void:
	await _setup()
	_health.call("apply_damage", 80.0, null)
	# a boss phase checkpoint saves the same snapshot the player keeps for restarts
	_health.call("save_checkpoint")
	await _ticks(2)
	_die_and_restart()
	await _ticks(4)
	_expect_health(50.0, "boss checkpoint at 20 HP")
	_done()


## #1564: the floor never lifts respawn health above the current cap. With Paper Skin on (cap 25),
## a death restarts the player at `max_health()`, not at 50.
func test_paper_skin_respawns_within_its_cap() -> void:
	await _setup()
	var ideas: Node = (Engine.get_main_loop() as SceneTree).root.get_node(^"BadIdeas")
	var saved_override: bool = ideas.get(&"debug_override")
	var saved_active: Array[StringName] = ideas.call(&"active")
	var on: Array[StringName] = [&"paper_skin"]
	ideas.set(&"debug_override", true)
	ideas.set(&"_active", on)
	var cap: float = float(_health.call(&"max_health"))
	if cap >= Tune.data.player_max_health * Tune.data.respawn_health_floor_frac:
		fail("setup: Paper Skin should cap health below the 50%% floor, cap is %.1f" % cap)
	Events.arena_started.emit(&"test_arena")
	await _ticks(2)
	_die_and_restart()
	await _ticks(4)
	_expect_health(cap, "arena retry with Paper Skin on")
	ideas.set(&"_active", saved_active)
	ideas.set(&"debug_override", saved_override)
	_done()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_health = _player.get_node("Health")
	# a death screen makes the respawn wait for restart_requested, so the test controls the timing
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	_world.add_child(screen)
	await _ticks(10)


func _die_and_restart() -> void:
	_player.call("apply_damage", 500.0, null)
	Events.restart_requested.emit()


func _done() -> void:
	if _world != null and _world.get_parent() != null:
		_world.get_parent().remove_child(_world)
	if _world != null:
		_world.free()
	_world = null


func _expect_health(expected: float, when: String) -> void:
	var got: float = float(_health.get("health"))
	if not is_equal_approx(got, expected):
		fail("%s: expected health %.1f, got %.1f" % [when, expected, got])


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
