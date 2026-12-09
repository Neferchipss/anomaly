extends RefCounted

const PLAYER := "res://player/player.tscn"
const Damageable := preload("res://combat/damageable.gd")

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _gun: Node
var _drops: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_pistol_weakpoint_kill_drops_rifle_when_rifle_is_emptier() -> void:
	await _setup()
	_set_reserves(0.1, 0.8)
	await _kill(Vector3(6, 0, 0), true)
	_expect_drop(&"ammo_rifle", &"ammo_drop_rifle_rounds", Vector3(6, 0, 0))
	_done()


func test_pistol_weakpoint_kill_drops_shells_when_volley_is_emptier() -> void:
	await _setup()
	_set_reserves(0.8, 0.1)
	await _kill(Vector3(6, 0, 0), true)
	_expect_drop(&"ammo_volley", &"ammo_drop_volley_shells", Vector3(6, 0, 0))
	_done()


func test_tie_goes_to_the_rifle() -> void:
	await _setup()
	_set_reserves(0.5, 0.5)
	await _kill(Vector3(6, 0, 0), true)
	_expect_drop(&"ammo_rifle", &"ammo_drop_rifle_rounds", Vector3(6, 0, 0))
	_done()


func test_both_full_drops_nothing() -> void:
	await _setup()
	_set_reserves(1.0, 1.0)
	await _kill(Vector3(6, 0, 0), true)
	_expect_none("with both guns full")
	_done()


func test_only_the_fuller_gun_missing_ammo_still_drops() -> void:
	await _setup()
	_set_reserves(1.0, 0.9)
	await _kill(Vector3(6, 0, 0), true)
	_expect_drop(&"ammo_volley", &"ammo_drop_volley_shells", Vector3(6, 0, 0))
	_done()


func test_rifle_and_volley_weakpoint_kills_drop_nothing() -> void:
	await _setup()
	_set_reserves(0.1, 0.1)
	for mode: StringName in [&"rifle", &"volley"]:
		_gun.call(&"set_mode", mode)
		await _kill(Vector3(6, 0, 0), true)
	_expect_none("from rifle or volley weakpoint kills")
	_done()


func test_body_kills_drop_nothing() -> void:
	await _setup()
	_set_reserves(0.1, 0.1)
	await _kill(Vector3(6, 0, 0), false)
	_expect_none("from a body kill")
	_done()


func test_locked_volley_never_gets_drops() -> void:
	await _setup()
	_set_reserves(0.8, 0.0)
	_player.get_node("ToolUnlocks").call(&"start_with", [] as Array[StringName])
	await _kill(Vector3(6, 0, 0), true)
	_expect_drop(&"ammo_rifle", &"ammo_drop_rifle_rounds", Vector3(6, 0, 0))
	_set_reserves(1.0, 0.0)
	await _kill(Vector3(6, 0, 0), true)
	if _drops.get_child_count() != 1:
		fail("a full rifle with volley locked dropped %d extra" % (_drops.get_child_count() - 1))
	_done()


func test_drop_refills_the_gun_and_goes_on_death() -> void:
	await _setup()
	_set_reserves(0.1, 0.8)
	var before: int = _gun.call(&"reserve", &"rifle")
	await _kill(_player.position, true)
	await _ticks(5)
	var after: int = _gun.call(&"reserve", &"rifle")
	if after - before != Tune.data.ammo_drop_rifle_rounds:
		fail("rifle reserve %d -> %d, expected +%d" % [before, after, Tune.data.ammo_drop_rifle_rounds])
	_set_reserves(0.1, 0.8)
	await _kill(Vector3(6, 0, 0), true)
	_player.call("apply_damage", 500.0, null)
	await _ticks(3)
	_expect_none("left after the player died")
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
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_gun = _player.get_node("Camera/MultiF")
	_drops = _player.get_node("AmmoDrops")
	await _ticks(10)


func _done() -> void:
	_world.get_parent().remove_child(_world)
	_world.free()


## Reserve as a fraction of max for each big gun; the pistol is held.
func _set_reserves(rifle: float, volley: float) -> void:
	_gun.call(&"set_mode", &"pistol")
	var snapshot: Dictionary = _gun.call(&"ammo_snapshot")
	snapshot[&"rifle"] = Vector2i(snapshot[&"rifle"].x, roundi(rifle * _gun.call(&"reserve_max", &"rifle")))
	snapshot[&"volley"] = Vector2i(snapshot[&"volley"].x, roundi(volley * _gun.call(&"reserve_max", &"volley")))
	_gun.call(&"restore_ammo", snapshot)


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


func _expect_drop(kind: StringName, field: StringName, at: Vector3) -> void:
	if _drops.get_child_count() != 1:
		fail("%d ammo drops, expected 1 (%s)" % [_drops.get_child_count(), kind])
		return
	var pickup: Node3D = _drops.get_child(0)
	if pickup.get(&"pickup_kind") != kind:
		fail("dropped %s, expected %s" % [pickup.get(&"pickup_kind"), kind])
	if pickup.get(&"amount_field") != field:
		fail("amount field %s, expected %s" % [pickup.get(&"amount_field"), field])
	if pickup.global_position.distance_to(at) > 0.02:
		fail("drop at %s, expected %s" % [pickup.global_position, at])


func _expect_none(why: String) -> void:
	if _drops.get_child_count() != 0:
		fail("%d ammo drops %s, expected none" % [_drops.get_child_count(), why])


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
