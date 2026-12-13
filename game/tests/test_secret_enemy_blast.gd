extends RefCounted
## #1833: a Jackal Pouncer's bursting bottle (damages enemies only) must not open a satchel secret.
## Player blasts (satchel, Rage Burst) and blasts with no source still do.

const PLAYER := "res://player/player.tscn"
const PocketScene := preload("res://systems/secret/secret_pocket.tscn")

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_an_enemy_blast_does_not_open_a_satchel_pocket() -> void:
	await _setup()
	var pocket: SecretPocket = await _satchel_pocket(Vector3.ZERO)
	var bottle := EnemyBase.new()
	_emit_next_to_vent(pocket, bottle)
	if pocket.is_open:
		fail("a Pouncer's bursting bottle opened a satchel secret")
	bottle.free()
	_done()


func test_player_and_sourceless_blasts_still_open_it() -> void:
	await _setup()
	var by_player: SecretPocket = await _satchel_pocket(Vector3.ZERO)
	_emit_next_to_vent(by_player, _player)
	if not by_player.is_open:
		fail("a player blast did not open the satchel secret")
	var by_null: SecretPocket = await _satchel_pocket(Vector3(20, 0, 0))
	_emit_next_to_vent(by_null, null)
	if not by_null.is_open:
		fail("a blast with no source did not open the satchel secret")
	_done()


# --- helpers -----------------------------------------------------------------

## The Pouncer's own blast (DESIGN: 3 m), 1 m in front of the vent plate.
func _emit_next_to_vent(pocket: SecretPocket, source: Node) -> void:
	var vent: Node3D = pocket.get_node("Door/VentPlate")
	Events.explosion.emit(vent.global_position + Vector3(0, 0, 1.0),
			Tune.data.pouncer_explosion_radius_m, Tune.data.pouncer_explosion_force, source)


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.name = "level_1"
	_player = (load(PLAYER) as PackedScene).instantiate()
	_player.position = Vector3(0, 0, 30)
	_player.add_to_group(&"player")
	_world.add_child(_player)
	tree.root.add_child(_world)
	await _ticks(3)
	(_player.get_node("ToolUnlocks") as ToolUnlocks).start_with([&"satchel"] as Array[StringName])


func _satchel_pocket(at: Vector3) -> SecretPocket:
	var pocket: SecretPocket = PocketScene.instantiate()
	pocket.level_id = &"level_1"
	pocket.secret_id = &"s"
	pocket.tool = &"satchel"
	pocket.position = at
	_world.add_child(pocket)
	await _ticks(3)
	return pocket


func _done() -> void:
	_player.remove_from_group(&"player")
	_world.get_parent().remove_child(_world)
	_world.free()
	_player = null


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
		await tree.process_frame
