extends RefCounted
## Rage across arenas, levels, death and restart (D-002), and the damage that must not count in full.
## The gain, parry, decay and active rules are in `test_rage.gd`.

const PLAYER := "res://player/player.tscn"
const DUMMY := "res://weapons/dev/target_dummy.tscn"
const ENEMY_SCRIPT := preload("res://enemies/base/enemy_base.gd")
const DamageableScript := preload("res://combat/damageable.gd")
## Drops the dummy so its head weakpoint sits at eye height.
const HEAD_AT_EYE_Y := -0.7
## The satchel blast in D-002; the ability itself has no damage field yet.
const BLAST_DAMAGE := 80.0

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _dummy: Node3D
var _rage: Node
var _health: Node
var _endings: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_value_carries_between_arenas() -> void:
	await _setup()
	_weak(300.0)
	Events.arena_started.emit(&"one")
	Events.arena_cleared.emit(&"one")
	Events.arena_started.emit(&"two")
	_expect_meter(30.0, "in the second arena")
	_done()


func test_a_new_level_starts_at_0() -> void:
	await _setup()
	_weak(700.0)
	_done()
	await _setup()
	_expect_meter(0.0, "on a freshly loaded player")
	_done()


func test_restart_restores_the_value_held_at_arena_entry() -> void:
	await _setup()
	_weak(600.0)
	Events.arena_started.emit(&"one")
	_weak(400.0)
	_die()
	Events.arena_started.emit(&"two")
	await _respawn()
	_expect_meter(60.0, "after a restart (dying must not move the checkpoint)")
	_rage.call("step", 20.0)
	_expect_meter(50.0, "the 50 floor still applies to a restored value")
	_done()


func test_restart_restores_a_lower_value_without_the_floor() -> void:
	await _setup()
	_weak(300.0)
	Events.arena_started.emit(&"one")
	_weak(500.0)
	_die()
	await _respawn()
	_expect_meter(30.0, "after a restart")
	_rage.call("step", 5.9)
	_expect_meter(30.0, "inside a fresh drain delay")
	_rage.call("step", 20.0)
	_expect_meter(0.0, "a floor reached after arena entry must not survive the restart")
	_done()


func test_restart_before_any_arena_goes_back_to_0() -> void:
	await _setup()
	_weak(400.0)
	_die()
	await _respawn()
	_expect_meter(0.0, "after a restart at the spawn checkpoint")
	_done()


func test_active_rage_ends_on_death() -> void:
	await _setup()
	_weak(200.0)
	Events.arena_started.emit(&"one")
	_weak(800.0)
	_rage.call("try_activate")
	_die()
	if _endings != 1 or bool(_rage.get("is_active")):
		fail("Rage still running after death (rage_ended x%d)" % _endings)
	await _respawn()
	_expect_meter(20.0, "after dying during Rage")
	_done()


func test_a_dead_player_cannot_activate() -> void:
	await _setup()
	_weak(1000.0)
	_die()
	Input.action_press(&"rage")
	await _ticks(2)
	Input.action_release(&"rage")
	if bool(_rage.get("is_active")):
		fail("activated while dead")
	await _respawn()
	_done()


func test_overkill_does_not_count() -> void:
	await _setup(HEAD_AT_EYE_Y)
	var damageable: Node = _dummy.get_children().filter(
			func(c: Node) -> bool: return c is DamageableScript)[0]
	damageable.set("max_health", 20.0)
	Input.action_press(&"fire")
	await _ticks(1)
	Input.action_release(&"fire")
	await _ticks(1)
	_expect_meter(6.0, "after a pistol headshot kill on 20 health (2 damage + 4 kill)")
	await _settle()
	_done()


func test_blast_damage_gives_nothing() -> void:
	await _setup()
	var enemy: Node3D = ENEMY_SCRIPT.new()
	enemy.position = Vector3(20.0, 0.0, 0.0)
	_world.add_child(enemy)
	enemy.set_physics_process(false)
	var dealt: float = enemy.call("apply_damage", BLAST_DAMAGE, _player)
	if dealt <= 0.0:
		fail("the blast dealt no damage")
	_expect_meter(0.0, "after blast damage")
	_done()


func _setup(dummy_y: float = 0.0) -> void:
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
	_dummy = (load(DUMMY) as PackedScene).instantiate()
	_dummy.position = Vector3(0, dummy_y, -6)
	_world.add_child(_dummy)
	tree.root.add_child(_world)
	_rage = _player.get_node("Rage")
	_health = _player.get_node("Health")
	await _ticks(4)
	_endings = 0
	Events.rage_ended.connect(_on_rage_ended)


func _done() -> void:
	Input.action_release(&"fire")
	Input.action_release(&"rage")
	Events.rage_ended.disconnect(_on_rage_ended)
	_world.free()


func _die() -> void:
	_player.call("apply_damage", 100000.0, null)


## No death screen here, so `Player/Health` restarts by itself after its delay.
func _respawn() -> void:
	await _ticks(ceili(Tune.data.player_death_delay_s * Engine.physics_ticks_per_second) + 5)
	if bool(_health.get("is_dead")):
		fail("the player never respawned")


## Waits out a weakpoint hit-stop on a real-time timer.
func _settle() -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(0.2, true, false, true).timeout


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _weak(damage: float) -> void:
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, damage, true, false)


func _expect_meter(expected: float, when: String) -> void:
	var got: float = _rage.get("meter")
	if absf(got - expected) > 0.05:
		fail("meter %.3f %s, expected %.3f" % [got, when, expected])


func _on_rage_ended() -> void:
	_endings += 1
