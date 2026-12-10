extends RefCounted
## D-005 Marksman nodes (#529): Quick Hands, Scavenger, Chain Feed and Cold Read, each with and
## without the node owned. Ownership is set straight on `Skills`, so nothing is saved.

const PLAYER := "res://player/player.tscn"
const Damageable := preload("res://combat/damageable.gd")
const AttackScript := preload("res://combat/parryable_attack.gd")

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _gun: Node
var _drops: Node
var _rage: Node
var _owned_before: Dictionary


func fail(msg: String) -> void:
	_failed.append(msg)


func test_quick_hands_speeds_switch_after_a_weakpoint_kill() -> void:
	await _setup([&"quick_hands"])
	await _kill(Vector3(6, 0, 0), true)
	await _expect_switch_s(0.20, "inside the window")
	_done()


func test_quick_hands_window_closes_after_1_5_s() -> void:
	await _setup([&"quick_hands"])
	await _kill(Vector3(6, 0, 0), true)
	await _ticks(roundi(1.6 * Engine.physics_ticks_per_second))
	await _expect_switch_s(0.35, "1.6 s after the kill")
	_done()


func test_quick_hands_ignores_body_kills_and_needs_the_node() -> void:
	await _setup([&"quick_hands"])
	await _kill(Vector3(6, 0, 0), false)
	await _expect_switch_s(0.35, "after a body kill")
	_done()
	await _setup([])
	await _kill(Vector3(6, 0, 0), true)
	await _expect_switch_s(0.35, "without the node")
	_done()


func test_chain_feed_refills_the_held_magazine_from_reserve() -> void:
	await _setup([&"chain_feed"])
	var size: int = _gun.call(&"in_mag", &"rifle")
	_set_ammo(&"rifle", 3, 100)
	await _kill(Vector3(6, 0, 0), true)
	_expect_ammo(&"rifle", size, 100 - (size - 3), "after a weakpoint kill")
	_set_ammo(&"rifle", 3, 4)
	await _kill(Vector3(6, 0, 0), true)
	_expect_ammo(&"rifle", 7, 0, "with a nearly empty reserve")
	_done()


func test_chain_feed_needs_a_weakpoint_kill_and_the_node() -> void:
	await _setup([&"chain_feed"])
	_set_ammo(&"rifle", 3, 100)
	await _kill(Vector3(6, 0, 0), false)
	_expect_ammo(&"rifle", 3, 100, "after a body kill")
	_done()
	await _setup([])
	_set_ammo(&"rifle", 3, 100)
	await _kill(Vector3(6, 0, 0), true)
	_expect_ammo(&"rifle", 3, 100, "without the node")
	_done()


func test_scavenger_drop_is_bigger_and_flies_to_the_player() -> void:
	await _setup([&"scavenger"])
	for case: Array in [[&"rifle", 25], [&"volley", 5]]:
		var mode: StringName = case[0]
		_empty_one(mode)
		var before: int = _gun.call(&"reserve", mode)
		await _kill(Vector3(0, 0, -9), true)
		if _drops.get_child_count() != 1:
			fail("%d %s drops, expected 1" % [_drops.get_child_count(), mode])
			break
		var pickup: Node3D = _drops.get_child(0)
		var start: float = pickup.global_position.distance_to(_player.global_position)
		await _ticks(10)
		if is_instance_valid(pickup) \
				and pickup.global_position.distance_to(_player.global_position) > start - 1.0:
			fail("%s drop did not fly toward the player" % mode)
		await _ticks(90)
		var gained: int = _gun.call(&"reserve", mode) - before
		if gained != case[1]:
			fail("%s reserve +%d from a Scavenger drop, expected +%d" % [mode, gained, case[1]])
	_done()


func test_without_scavenger_the_drop_stays_put() -> void:
	await _setup([])
	_empty_one(&"rifle")
	await _kill(Vector3(0, 0, -9), true)
	await _ticks(60)
	if _drops.get_child_count() != 1:
		fail("%d drops, expected the plain one still lying there" % _drops.get_child_count())
	else:
		var pickup: Node3D = _drops.get_child(0)
		if pickup.global_position.distance_to(Vector3(0, 0, -9)) > 0.02:
			fail("plain drop moved to %s" % pickup.global_position)
		if pickup.get(&"amount_field") != &"ammo_drop_rifle_rounds":
			fail("plain drop reads %s" % pickup.get(&"amount_field"))
	_done()


func test_cold_read_pays_50_percent_more_on_a_parry_staggered_enemy() -> void:
	await _setup([&"cold_read"])
	var enemy: EnemyBase = _enemy()
	_parry(enemy)
	_expect_gain(enemy, true, 1.5, "on a parry-staggered weakpoint")
	_expect_gain(enemy, false, 0.0, "on its body")
	enemy.end_stagger()
	_expect_gain(enemy, true, 1.0, "once the stagger is over")
	enemy.apply_stagger(2.0, 1.0)
	_expect_gain(enemy, true, 1.0, "on a later stagger from something else")
	_done()


func test_cold_read_pays_on_a_burst_staggered_enemy() -> void:
	await _setup([&"cold_read"])
	var enemy: EnemyBase = _enemy()
	await _ticks(2)
	Events.rage_activated.emit()
	await _ticks(1)
	if not _player.get_node("Abilities/RageBurst").call(&"try_burst"):
		fail("Burst did not fire")
	Events.rage_ended.emit()
	_expect_gain(enemy, true, 1.5, "on a Burst-staggered weakpoint")
	_done()


func test_cold_read_needs_the_node() -> void:
	await _setup([])
	var enemy: EnemyBase = _enemy()
	_parry(enemy)
	_expect_gain(enemy, true, 1.0, "without the node")
	_done()


func _setup(owned: Array) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	# a suite that ran before this one must not leave the world paused or in slow motion
	tree.paused = false
	Engine.time_scale = 1.0
	var skills: Node = tree.root.get_node(^"Skills")
	_owned_before = (skills.get(&"_owned") as Dictionary).duplicate()
	var picks: Dictionary = {}
	for id: StringName in owned:
		picks[id] = true
	skills.set(&"_owned", picks)
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_gun = _player.get_node("Camera/MultiF")
	_drops = _player.get_node("AmmoDrops")
	_rage = _player.get_node("Rage")
	await _ticks(10)


func _done() -> void:
	(Engine.get_main_loop() as SceneTree).root.get_node(^"Skills").set(&"_owned", _owned_before)
	Engine.time_scale = 1.0
	_world.get_parent().remove_child(_world)
	_world.free()


func _kill(at: Vector3, by_weakpoint: bool) -> void:
	var enemy := Node3D.new()
	enemy.position = at
	var damageable := Damageable.new()
	enemy.add_child(damageable)
	_world.add_child(enemy)
	damageable.apply_damage(10000.0, null, by_weakpoint)
	enemy.free()
	await _ticks(1)
	Engine.time_scale = 1.0


func _expect_switch_s(expected: float, why: String) -> void:
	_gun.call(&"set_mode", &"pistol")
	_gun.call(&"switch_mode", &"rifle")
	var ticks: int = 0
	while _gun.call(&"is_switching") and ticks < 200:
		await _ticks(1)
		ticks += 1
	var took: float = float(ticks) / Engine.physics_ticks_per_second
	if absf(took - expected) > 1.5 / Engine.physics_ticks_per_second:
		fail("switch took %.3f s %s, expected %.2f" % [took, why, expected])


func _set_ammo(mode: StringName, in_mag: int, reserve: int) -> void:
	_gun.call(&"set_mode", mode)
	var snapshot: Dictionary = _gun.call(&"ammo_snapshot")
	snapshot[mode] = Vector2i(in_mag, reserve)
	_gun.call(&"restore_ammo", snapshot)


func _expect_ammo(mode: StringName, in_mag: int, reserve: int, why: String) -> void:
	var got := Vector2i(_gun.call(&"in_mag", mode), _gun.call(&"reserve", mode))
	if got != Vector2i(in_mag, reserve):
		fail("%s mag/reserve %s %s, expected %s" % [mode, got, why, Vector2i(in_mag, reserve)])


## `mode` is the emptier big gun, the other one full; the pistol is held.
func _empty_one(mode: StringName) -> void:
	_gun.call(&"set_mode", &"pistol")
	var snapshot: Dictionary = _gun.call(&"ammo_snapshot")
	for other: StringName in [&"rifle", &"volley"]:
		var cap: int = _gun.call(&"reserve_max", other)
		snapshot[other] = Vector2i(snapshot[other].x, 1 if other == mode else cap)
	_gun.call(&"restore_ammo", snapshot)


## A plain enemy 2 m in front of the player.
func _enemy() -> EnemyBase:
	var enemy := EnemyBase.new()
	enemy.max_health = 5000.0
	enemy.apply_gravity = false
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position = Vector3(0, 1, 0)
	enemy.add_child(shape)
	enemy.position = Vector3(0, 0, -2)
	_world.add_child(enemy)
	return enemy


func _parry(enemy: EnemyBase) -> void:
	var attack := AttackScript.new()
	enemy.add_child(attack)
	var parry: Node = _player.get_node("Abilities/Parry")
	parry.call(&"press")
	parry.call(&"receive_attack", attack, _player, enemy.global_position)
	if not enemy.is_staggered():
		fail("the parry did not stagger the enemy")


## Rage gained by a 40-damage hit, as a multiple of the normal weakpoint gain.
func _expect_gain(enemy: Node, weakpoint: bool, mult: float, why: String) -> void:
	_rage.call(&"restore", 0.0)
	Events.hit_landed.emit(enemy, Vector3.ZERO, Vector3.UP, 40.0, weakpoint, false)
	var got: float = _rage.get(&"meter")
	var expected: float = 40.0 * Tune.data.rage_gain_per_weakpoint_damage * mult
	if absf(got - expected) > 0.001:
		fail("Rage +%.2f %s, expected +%.2f" % [got, why, expected])


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
