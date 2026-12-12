extends RefCounted

const PLAYER := "res://player/player.tscn"
const HEALTH_SMALL := "res://pickups/health_small.tscn"
const HEALTH_LARGE := "res://pickups/health_large.tscn"
const AMMO_RIFLE := "res://pickups/ammo_rifle_pickup.tscn"
const AMMO_VOLLEY := "res://pickups/ammo_volley_pickup.tscn"
const SATCHEL := "res://pickups/satchel_pickup.tscn"
const DEMO_SCENE := "res://pickups/dev/pickups_demo.tscn"


class MockSatchelCarrier:
	extends Node
	var count: int = 3
	var max_count: int = 3

	func add_satchel(amount: int) -> bool:
		if amount <= 0 or count >= max_count:
			return false
		count = mini(count + amount, max_count)
		return true


var _failed: Array[String] = []
var _collected: Array = [] # [kind, amount]
var _ammo_events: Array = [] # [mode, in_mag, reserve]
var _world: Node3D
var _player: CharacterBody3D
var _gun: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_tuning_defines_all_pickup_amounts() -> void:
	for field: StringName in [&"health_small_heal", &"health_large_heal",
			&"pickup_rifle_ammo", &"pickup_volley_ammo", &"pickup_satchel_amount"]:
		var val: Variant = Tune.data.get(field)
		if val == null or float(val) <= 0.0:
			fail("Tune.data.%s missing or non-positive (got %s)" % [str(field), str(val)])


func test_rifle_ammo_pickup_not_wasted_at_max_and_refills_when_spent() -> void:
	await _setup()
	var pickup: Node3D = _spawn_pickup(AMMO_RIFLE)
	await _ticks(10)
	if not is_instance_valid(pickup):
		fail("rifle ammo pickup was consumed at max reserve")
	if not _collected.is_empty():
		fail("pickup_collected emitted at max rifle reserve: %s" % [_collected])

	var max_res: int = Tune.data.rifle_reserve_max
	var gain: int = Tune.data.pickup_rifle_ammo
	var start_res: int = maxi(max_res - gain - 20, 0)
	_set_reserve(&"rifle", start_res)
	_ammo_events.clear()
	await _ticks(5)

	if is_instance_valid(pickup):
		fail("rifle ammo pickup was not consumed when below max reserve")
	var got_res: int = int(_gun.call(&"reserve", &"rifle"))
	var expected_res: int = mini(start_res + gain, max_res)
	if got_res != expected_res:
		fail("rifle reserve %d after pickup, expected %d" % [got_res, expected_res])
	if _collected != [[&"ammo_rifle", float(gain)]]:
		fail("expected pickup_collected [&'ammo_rifle', %.1f], got %s" % [float(gain), _collected])
	if _ammo_events.is_empty() or _ammo_events[-1][0] != &"rifle" or _ammo_events[-1][2] != expected_res:
		fail("expected ammo_changed for rifle reserve %d, got %s" % [expected_res, _ammo_events])
	_done()


func test_rifle_ammo_pickup_clamps_at_max_reserve() -> void:
	await _setup()
	var max_res: int = Tune.data.rifle_reserve_max
	var gain: int = Tune.data.pickup_rifle_ammo
	_set_reserve(&"rifle", max_res - 5)
	var pickup: Node3D = _spawn_pickup(AMMO_RIFLE)
	await _ticks(5)
	if is_instance_valid(pickup):
		fail("rifle ammo pickup was not consumed when 5 rounds below max")
	var got_res: int = int(_gun.call(&"reserve", &"rifle"))
	if got_res != max_res:
		fail("rifle reserve %d after near-full pickup, expected clamp to %d" % [got_res, max_res])
	if _collected != [[&"ammo_rifle", float(gain)]]:
		fail("expected pickup_collected [&'ammo_rifle', %.1f], got %s" % [float(gain), _collected])
	_done()


func test_volley_ammo_pickup_not_wasted_at_max_and_refills_when_spent() -> void:
	await _setup()
	var pickup: Node3D = _spawn_pickup(AMMO_VOLLEY)
	await _ticks(10)
	if not is_instance_valid(pickup):
		fail("volley ammo pickup was consumed at max reserve")
	if not _collected.is_empty():
		fail("pickup_collected emitted at max volley reserve: %s" % [_collected])

	var max_res: int = Tune.data.volley_reserve_max
	var gain: int = Tune.data.pickup_volley_ammo
	var start_res: int = maxi(max_res - gain - 6, 0)
	_set_reserve(&"volley", start_res)
	_ammo_events.clear()
	await _ticks(5)

	if is_instance_valid(pickup):
		fail("volley ammo pickup was not consumed when below max reserve")
	var got_res: int = int(_gun.call(&"reserve", &"volley"))
	var expected_res: int = mini(start_res + gain, max_res)
	if got_res != expected_res:
		fail("volley reserve %d after pickup, expected %d" % [got_res, expected_res])
	if _collected != [[&"ammo_volley", float(gain)]]:
		fail("expected pickup_collected [&'ammo_volley', %.1f], got %s" % [float(gain), _collected])
	if _ammo_events.is_empty() or _ammo_events[-1][0] != &"volley" or _ammo_events[-1][2] != expected_res:
		fail("expected ammo_changed for volley reserve %d, got %s" % [expected_res, _ammo_events])
	_done()


func test_satchel_pickup_emits_event_and_respects_carrier_capacity() -> void:
	# Case 1: no Abilities/Satchel attached yet -> consumed by living player, emits event.
	await _setup()
	var gain: int = Tune.data.pickup_satchel_amount
	var pickup: Node3D = _spawn_pickup(SATCHEL)
	await _ticks(5)
	if is_instance_valid(pickup) and pickup.visible:
		fail("satchel pickup was not consumed by player")
	if _collected != [[&"satchel", float(gain)]]:
		fail("expected pickup_collected [&'satchel', %.1f], got %s" % [float(gain), _collected])
	_done()

	# Case 2: Abilities/Satchel present -> no waste at max, collected when below max.
	await _setup()
	var abilities: Node = _player.get_node_or_null(^"Abilities")
	if abilities == null:
		abilities = Node.new()
		abilities.name = "Abilities"
		_player.add_child(abilities)
	var carrier := MockSatchelCarrier.new()
	carrier.name = "Satchel"
	carrier.count = 3
	carrier.max_count = 3
	abilities.add_child(carrier)

	var capped_pickup: Node3D = _spawn_pickup(SATCHEL)
	await _ticks(10)
	if not is_instance_valid(capped_pickup) or not capped_pickup.visible:
		fail("satchel pickup was wasted while carrier was at max capacity")
	if not _collected.is_empty():
		fail("pickup_collected emitted while satchel carrier was full: %s" % [_collected])

	carrier.count = 2
	await _ticks(5)
	if is_instance_valid(capped_pickup) and capped_pickup.visible:
		fail("satchel pickup was not consumed once satchel count dropped below max")
	if carrier.count != 3:
		fail("carrier satchel count %d, expected 3" % carrier.count)
	if _collected != [[&"satchel", float(gain)]]:
		fail("expected pickup_collected [&'satchel', %.1f], got %s" % [float(gain), _collected])
	_done()


func test_health_pickup_emits_pickup_collected_event() -> void:
	for entry: Array in [[HEALTH_SMALL, Tune.data.health_small_heal], [HEALTH_LARGE, Tune.data.health_large_heal]]:
		await _setup()
		var pickup: Node3D = _spawn_pickup(String(entry[0]))
		await _ticks(8)
		if not _collected.is_empty():
			fail("health pickup emitted pickup_collected at full health")
		_player.call(&"apply_damage", 60.0, null)
		await _ticks(5)
		if is_instance_valid(pickup):
			fail("%s stayed after hurt player overlapped" % entry[0])
		if _collected != [[&"health", float(entry[1])]]:
			fail("expected pickup_collected [&'health', %.1f], got %s" % [float(entry[1]), _collected])
		_done()


func test_dead_player_does_not_consume_ammo_or_satchel_pickups() -> void:
	await _setup()
	_set_reserve(&"rifle", 40)
	_player.call(&"apply_damage", 250.0, null)
	var rifle_pickup: Node3D = _spawn_pickup(AMMO_RIFLE)
	var satchel_pickup: Node3D = _spawn_pickup(SATCHEL)
	await _ticks(10)
	if not is_instance_valid(rifle_pickup) or not is_instance_valid(satchel_pickup):
		fail("dead player consumed ammo or satchel pickup")
	if not _collected.is_empty():
		fail("pickup_collected emitted while player dead: %s" % [_collected])
	_done()


func test_pickups_bob_spin_and_showcase_scene_loads() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var demo: Node3D = (load(DEMO_SCENE) as PackedScene).instantiate()
	tree.root.add_child(demo)
	var lineup: Node = demo.get_node_or_null(^"Lineup")
	if lineup == null or lineup.get_child_count() < 4:
		fail("pickups_demo.tscn missing Lineup with at least 4 pickups")
	else:
		var sample: Node3D = lineup.get_node_or_null(^"AmmoRiflePickup/Visual") as Node3D
		if sample == null:
			fail("AmmoRiflePickup missing Visual node")
		else:
			var y0: float = sample.position.y
			var rot0: float = sample.rotation.y
			for i: int in 10:
				await tree.process_frame
			if is_equal_approx(sample.rotation.y, rot0):
				fail("pickup Visual did not spin over process frames")
			if is_equal_approx(sample.position.y, y0):
				fail("pickup Visual did not bob over process frames")
	tree.root.remove_child(demo)
	demo.free()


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
	_gun = _player.get_node(^"Camera/MultiF")
	await _ticks(10)
	_collected.clear()
	_ammo_events.clear()
	Events.pickup_collected.connect(_on_pickup_collected)
	Events.ammo_changed.connect(_on_ammo_changed)


func _done() -> void:
	if Events.pickup_collected.is_connected(_on_pickup_collected):
		Events.pickup_collected.disconnect(_on_pickup_collected)
	if Events.ammo_changed.is_connected(_on_ammo_changed):
		Events.ammo_changed.disconnect(_on_ammo_changed)
	_world.get_parent().remove_child(_world)
	_world.free()


func _spawn_pickup(path: String) -> Node3D:
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	_world.add_child(inst)
	return inst


func _set_reserve(mode: StringName, reserve_amount: int) -> void:
	var snap: Dictionary = _gun.call(&"ammo_snapshot")
	var current: Vector2i = snap[mode]
	snap[mode] = Vector2i(current.x, reserve_amount)
	_gun.call(&"restore_ammo", snap)


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _on_pickup_collected(kind: StringName, amount: float) -> void:
	_collected.append([kind, amount])


func _on_ammo_changed(mode: StringName, in_mag: int, reserve: int) -> void:
	_ammo_events.append([mode, in_mag, reserve])
