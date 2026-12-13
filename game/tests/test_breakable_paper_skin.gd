extends RefCounted
## #1849: Paper Skin caps health at 25, under `fun_drop_health_below_hp` (50). A crate must still drop
## ammo when that one segment is full, and health only when the player can pick it up.

const PLAYER := "res://player/player.tscn"
const BreakableScript := preload("res://systems/breakable/breakable.gd")

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_full_paper_skin_player_gets_ammo() -> void:
	await _check(true, 25.0, 25.0, &"ammo_rifle")


func test_hurt_paper_skin_player_gets_health() -> void:
	await _check(true, 10.0, 25.0, &"health")


func test_without_paper_skin_49_of_100_gets_health() -> void:
	await _check(false, 49.0, 100.0, &"health")


## Breaks a real crate for a real player at `hp` of `cap` with a gun low on rifle ammo.
func _check(paper_skin: bool, hp: float, cap: float, expected: StringName) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var ideas: Node = tree.root.get_node("BadIdeas")
	var was_override: bool = ideas.debug_override
	var was_autosave: bool = ideas.autosave
	var was_active: bool = ideas.is_active(&"paper_skin")
	ideas.autosave = false
	ideas.debug_override = true
	ideas.set_active(&"paper_skin", paper_skin)

	await _setup()
	var health: Node = _player.get_node("Health")
	if health.health > hp:
		_player.call(&"apply_damage", health.health - hp, null)
	await _ticks(2)
	if not is_equal_approx(health.health, hp) or not is_equal_approx(health.max_health(), cap):
		fail("setup: player at %s of %s, expected %s of %s" % [health.health, health.max_health(), hp, cap])
	var crate: StaticBody3D = BreakableScript.new()
	crate.set(&"kind", "crate")
	crate.set(&"use_kit_art", false)
	crate.position = Vector3(6, 0, 0)
	_world.add_child(crate)
	await _ticks(1)
	crate.call(&"apply_damage", 5.0, _player)
	await _ticks(2)
	var kinds: Array = []
	for child: Node in _world.get_children():
		if child is Area3D and child.get(&"pickup_kind") != null:
			kinds.append(child.get(&"pickup_kind"))
	if kinds != [expected]:
		fail("at %s of %s HP a crate dropped %s, expected %s" % [hp, cap, kinds, expected])
	_world.get_parent().remove_child(_world)
	_world.free()

	ideas.set_active(&"paper_skin", was_active)
	ideas.debug_override = was_override
	ideas.autosave = was_autosave


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.name = "level_1"
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_player.position = Vector3(0, 0, -8)
	_world.add_child(_player)
	tree.root.add_child(_world)
	await _ticks(10)
	var gun: Node = _player.get_node("Camera/MultiF")
	gun.call(&"set_mode", &"pistol")
	var snapshot: Dictionary = gun.call(&"ammo_snapshot")
	snapshot[&"rifle"] = Vector2i(snapshot[&"rifle"].x, roundi(0.1 * gun.call(&"reserve_max", &"rifle")))
	snapshot[&"volley"] = Vector2i(snapshot[&"volley"].x, roundi(0.8 * gun.call(&"reserve_max", &"volley")))
	gun.call(&"restore_ammo", snapshot)


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
