extends RefCounted
## #697: a restart puts back at least the loadout the arena started with, never less.

const PLAYER := "res://player/player.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _gun: Node
var _satchel: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_dying_with_nothing_left_restarts_with_the_arena_loadout() -> void:
	await _setup()
	_set_loadout(12, 30, 2)
	Events.arena_started.emit(&"a1")
	_set_loadout(0, 0, 0)
	_player.call("apply_damage", 500.0, null)
	Events.restart_requested.emit()
	_expect(12, 30, 2, "after restart")
	_done()


func test_more_than_the_snapshot_is_kept() -> void:
	await _setup()
	_set_loadout(12, 30, 2)
	Events.arena_started.emit(&"a1")
	_set_loadout(12, 80, 3)
	_player.call("apply_damage", 500.0, null)
	Events.restart_requested.emit()
	_expect(12, 80, 3, "after restart with extra")
	_done()


func _set_loadout(pistol_mag: int, rifle_reserve: int, satchels: int) -> void:
	_gun.call("restore_ammo", {
		&"pistol": Vector2i(pistol_mag, -1),
		&"rifle": Vector2i(0, rifle_reserve),
	})
	_satchel.call("set_satchel_count", satchels)


func _expect(pistol: int, rifle: int, satchels: int, when: String) -> void:
	if _gun.call("in_mag", &"pistol") != pistol:
		fail("pistol %s %s, expected %s" % [_gun.call("in_mag", &"pistol"), when, pistol])
	if _gun.call("reserve", &"rifle") != rifle:
		fail("rifle %s %s, expected %s" % [_gun.call("reserve", &"rifle"), when, rifle])
	if _satchel.call("get_satchel_count") != satchels:
		fail("satchels %s %s, expected %s" % [_satchel.call("get_satchel_count"), when, satchels])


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
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	_world.add_child(screen)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_gun = _player.get_node("Camera/MultiF")
	_satchel = _player.get_node("Abilities/Satchel")
	for i: int in 10:
		await tree.physics_frame


func _done() -> void:
	_world.get_parent().remove_child(_world)
	_world.free()
