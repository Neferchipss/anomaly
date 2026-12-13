extends RefCounted
## #628: marked props and cover crates break on hits or blasts, drop by kind, cap cover drops per
## arena and report each marked prop to the Ledger once.

const PLAYER := "res://player/player.tscn"
const BreakableScript := preload("res://systems/breakable/breakable.gd")
const LedgerScript := preload("res://autoload/ledger.gd")
const Damageable := preload("res://combat/damageable.gd")
const L1 := &"level_1"

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _gun: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_marked_prop_breaks_in_one_hit() -> void:
	await _setup(false)
	for kind: String in ["crate", "drum", "lamp", "jar", "junk"]:
		var prop: Node = _prop(kind)
		await _ticks(1)
		prop.call(&"apply_damage", 5.0, null)
		if not prop.get(&"is_broken"):
			fail("%s survived one hit" % kind)
	_done()


func test_marked_props_join_the_marked_prop_group() -> void:
	await _setup(false)
	var drum: Node = _prop("drum")
	var cover: Node = _prop("cover_crate", &"a")
	await _ticks(1)
	if not drum.is_in_group(&"marked_prop"):
		fail("marked drum is not in group marked_prop")
	if cover.is_in_group(&"marked_prop"):
		fail("cover crate must not be in group marked_prop")
	_done()


func test_cover_crate_takes_two_hits_not_one_per_frame() -> void:
	await _setup(false)
	var crate: Node = _prop("cover_crate", &"a")
	await _ticks(1)
	crate.call(&"apply_damage", 5.0, null)
	crate.call(&"apply_damage", 5.0, null) # same physics frame: pellets of one shot count once
	if crate.get(&"is_broken"):
		fail("cover crate broke on one shot")
	await _ticks(1)
	crate.call(&"apply_damage", 5.0, null)
	if not crate.get(&"is_broken"):
		fail("cover crate survived two shots")
	_done()


func test_a_blast_breaks_marked_and_cover_props_in_range_only() -> void:
	await _setup(false)
	var near: Node = _prop("drum", &"", Vector3(3, 0, 0))
	var cover: Node = _prop("cover_crate", &"a", Vector3(0, 0, 3))
	var far: Node = _prop("crate", &"", Vector3(30, 0, 0))
	Events.explosion.emit(Vector3.ZERO, 5.0, 10.0, null)
	if not near.get(&"is_broken") or not cover.get(&"is_broken"):
		fail("a blast left a prop in range standing")
	if far.get(&"is_broken"):
		fail("a blast broke a prop 30 m away")
	_done()


func test_broken_prop_goes_solid_free_and_hidden_when_no_art() -> void:
	await _setup(false)
	var prop: Node = _prop("crate")
	prop.set(&"is_broken", false)
	await _ticks(1)
	prop.call(&"apply_damage", 5.0, null)
	await _ticks(2)
	if (prop as StaticBody3D).collision_layer != 0:
		fail("a broken prop still blocks shots")
	if prop.call(&"apply_damage", 5.0, null) != 0.0:
		fail("a broken prop took another hit")
	_done()


func test_drop_choice_rules() -> void:
	await _setup(false)
	_set_reserves(0.1, 0.8)
	if BreakableScript.choose_supply(100.0, _gun, false) != &"ammo_rifle":
		fail("emptier rifle should drop rifle ammo")
	_set_reserves(0.8, 0.1)
	if BreakableScript.choose_supply(100.0, _gun, false) != &"ammo_volley":
		fail("emptier volley should drop volley shells")
	if BreakableScript.choose_supply(49.0, _gun, false) != &"health":
		fail("under 50 HP a crate should drop health")
	if BreakableScript.choose_supply(50.0, _gun, false) == &"health":
		fail("at 50 HP a crate should drop ammo")
	if BreakableScript.choose_supply(10.0, _gun, true) == &"health":
		fail("cover crate drops are ammo only")
	_set_reserves(1.0, 1.0)
	if BreakableScript.choose_supply(100.0, _gun, false) != &"":
		fail("full guns and health should drop nothing")
	for pair: Array in [["crate", &"supply"], ["jar", &"supply"], ["cover_crate", &"supply"],
			["drum", &"fire"], ["lamp", &"ink"], ["junk", &"none"]]:
		if BreakableScript.drop_type(pair[0]) != pair[1]:
			fail("%s drops %s, expected %s" % [pair[0], BreakableScript.drop_type(pair[0]), pair[1]])
	_done()


func test_crate_drops_a_pickup_collected_from_3_m() -> void:
	await _setup(true)
	_set_reserves(0.1, 0.8)
	var crate: Node = _prop("crate", &"", Vector3(6, 0, 0))
	await _ticks(1)
	crate.call(&"apply_damage", 5.0, _player)
	await _ticks(2)
	var pickup: Node = _pickups().front() if not _pickups().is_empty() else null
	if pickup == null:
		fail("a crate with an empty rifle dropped nothing")
	else:
		if pickup.get(&"pickup_kind") != &"ammo_rifle":
			fail("dropped %s, expected ammo_rifle" % pickup.get(&"pickup_kind"))
		var shape: SphereShape3D = (pickup.get_node("CollisionShape3D") as CollisionShape3D).shape
		if not is_equal_approx(shape.radius, Tune.data.fun_drop_collect_m):
			fail("collect radius %s, expected %s" % [shape.radius, Tune.data.fun_drop_collect_m])
	# walk to within 3 m: the drop refills the rifle
	var before: int = _gun.call(&"reserve", &"rifle")
	_player.position = Vector3(6, 0, 2.5)
	await _ticks(6)
	if int(_gun.call(&"reserve", &"rifle")) <= before:
		fail("standing 2.5 m from the drop did not collect it")
	_done()


## #1595: Level 1's crates sit under arena scenes placed far from the origin. The drop must land
## where the crate was, not with the arena's offset applied twice.
func test_crate_in_an_offset_rotated_arena_drops_where_it_stood() -> void:
	await _setup(true)
	_set_reserves(0.1, 0.8)
	var arena := Node3D.new()
	arena.name = "Arena"
	arena.position = Vector3(0, -6.5, -246.5)
	arena.rotation_degrees = Vector3(0, 90, 0)
	_world.add_child(arena)
	var crate: StaticBody3D = BreakableScript.new()
	crate.set(&"kind", "crate")
	crate.set(&"use_kit_art", false)
	crate.name = "crate_offset"
	crate.position = Vector3(2, 6.5, 1)
	arena.add_child(crate)
	await _ticks(1)
	var stood: Vector3 = crate.global_position
	crate.call(&"apply_damage", 5.0, _player)
	await _ticks(2)
	var drop: Node3D = null
	for child: Node in arena.get_children():
		if child is Area3D and child.get(&"pickup_kind") != null:
			drop = child
	if drop == null:
		fail("the crate in the offset arena dropped nothing")
	else:
		var flat := Vector2(drop.global_position.x - stood.x, drop.global_position.z - stood.z)
		if flat.length() > 0.1:
			fail("the drop landed %.1f m from the crate (crate %s, drop %s)" % [flat.length(), stood, drop.global_position])
	_done()


func test_low_health_crate_drops_health_and_junk_drops_nothing() -> void:
	await _setup(true)
	_player.call(&"apply_damage", 70.0, null)
	await _ticks(2)
	var crate: Node = _prop("crate", &"", Vector3(6, 0, 0))
	var junk: Node = _prop("junk", &"", Vector3(-6, 0, 0))
	await _ticks(1)
	crate.call(&"apply_damage", 5.0, _player)
	junk.call(&"apply_damage", 5.0, _player)
	await _ticks(2)
	var pickups: Array = _pickups()
	if pickups.size() != 1 or pickups[0].get(&"pickup_kind") != &"health":
		fail("expected one health drop, got %d" % pickups.size())
	_done()


func test_cover_crates_drop_ammo_only_two_per_arena() -> void:
	await _setup(true)
	BreakableScript.reset_arena_budget()
	_player.call(&"apply_damage", 70.0, null) # low HP: still ammo only
	_set_reserves(0.1, 0.1)
	for i: int in 3:
		var crate: Node = _prop("cover_crate", &"a2", Vector3(6 + i * 2, 0, 0))
		await _ticks(1)
		crate.call(&"apply_damage", 5.0, _player)
		await _ticks(1)
		crate.call(&"apply_damage", 5.0, _player)
	await _ticks(2)
	var pickups: Array = _pickups()
	if pickups.size() != 2:
		fail("3 cover crates left %d drops, expected 2" % pickups.size())
	for p: Node in pickups:
		if p.get(&"pickup_kind") == &"health":
			fail("a cover crate dropped health")
	# a fresh arena has a fresh budget
	var other: Node = _prop("cover_crate", &"a3", Vector3(0, 0, 6))
	await _ticks(1)
	other.call(&"apply_damage", 5.0, _player)
	await _ticks(1)
	other.call(&"apply_damage", 5.0, _player)
	await _ticks(2)
	if _pickups().size() != 3:
		fail("a second arena got no drop of its own")
	BreakableScript.reset_arena_budget()
	_done()


func test_drum_burst_hurts_enemies_only() -> void:
	await _setup(true)
	var drum: Node = _prop("drum", &"", Vector3(6, 0, 0))
	var near := _enemy(Vector3(7, 0, 0))
	var far := _enemy(Vector3(20, 0, 0))
	var hp_before: float = _player.get_node("Health").get(&"health")
	_player.position = Vector3(6.5, 0, 0)
	await _ticks(1)
	drum.call(&"apply_damage", 5.0, _player)
	await _ticks(1)
	var near_health: Node = Damageable.find_on(near)
	var far_health: Node = Damageable.find_on(far)
	if not is_equal_approx(near_health.get(&"health"), 100.0 - Tune.data.fun_burst_damage):
		fail("enemy beside the drum has %s HP" % near_health.get(&"health"))
	if far_health.get(&"health") != 100.0:
		fail("enemy 14 m away was hurt")
	if _player.get_node("Health").get(&"health") != hp_before:
		fail("the burst hurt the player")
	if not _pickups().is_empty():
		fail("a drum left a pickup")
	_done()


func test_marked_props_report_to_the_ledger_once() -> void:
	await _setup(false)
	var ledger: Node = LedgerScript.new()
	ledger.set(&"save_path", "user://test_breakable_ledger.json")
	ledger.set(&"autosave", false)
	var a: Node = _prop("crate", &"", Vector3.ZERO, &"crate_a", ledger)
	var b: Node = _prop("drum", &"", Vector3(3, 0, 0), &"crate_a", ledger) # same id as a
	var c: Node = _prop("lamp", &"", Vector3(6, 0, 0), &"lamp_c", ledger)
	var cover: Node = _prop("cover_crate", &"a", Vector3(9, 0, 0), &"cover_x", ledger)
	await _ticks(1)
	for prop: Node in [a, b, c]:
		prop.call(&"apply_damage", 5.0, null)
	await _ticks(1)
	a.call(&"apply_damage", 5.0, null) # broken: no second report
	cover.call(&"apply_damage", 5.0, null)
	await _ticks(1)
	cover.call(&"apply_damage", 5.0, null)
	var salvage: int = ledger.call(&"get_level", L1)["salvage"]
	if salvage != 2:
		fail("Ledger salvage %d, expected 2 (a and c; b repeats a's id; the cover crate is unmarked)" % salvage)
	# the same prop breaking on another run of the scene is still counted once
	var again: Node = _prop("crate", &"", Vector3.ZERO, &"lamp_c", ledger)
	await _ticks(1)
	again.call(&"apply_damage", 5.0, null)
	if ledger.call(&"get_level", L1)["salvage"] != 2:
		fail("the same prop id counted twice")
	ledger.free()
	_done()


# --- helpers -----------------------------------------------------------------

func _setup(with_player: bool) -> void:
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
	_gun = _player.get_node("Camera/MultiF")
	await _ticks(10)
	BreakableScript.reset_arena_budget()


func _prop(kind: String, arena: StringName = &"", at: Vector3 = Vector3.ZERO,
		id: StringName = &"", book: Node = null) -> Node:
	var prop: StaticBody3D = BreakableScript.new()
	prop.set(&"kind", kind)
	prop.set(&"arena_id", arena)
	prop.set(&"prop_id", id)
	prop.set(&"use_kit_art", false)
	prop.set(&"ledger", book)
	prop.name = "%s_%d" % [kind, _world.get_child_count()]
	prop.position = at
	_world.add_child(prop)
	return prop


func _enemy(at: Vector3) -> Node3D:
	var enemy := StaticBody3D.new()
	var body_shape := CollisionShape3D.new()
	body_shape.shape = SphereShape3D.new()
	enemy.add_child(body_shape)
	enemy.position = at
	enemy.add_to_group(&"enemy")
	var health := Damageable.new()
	health.max_health = 100.0
	enemy.add_child(health)
	_world.add_child(enemy)
	return enemy


func _pickups() -> Array:
	var found: Array = []
	for child: Node in _world.get_children():
		if child is Area3D and child.get(&"pickup_kind") != null:
			found.append(child)
	return found


func _set_reserves(rifle: float, volley: float) -> void:
	_gun.call(&"set_mode", &"pistol")
	var snapshot: Dictionary = _gun.call(&"ammo_snapshot")
	snapshot[&"rifle"] = Vector2i(snapshot[&"rifle"].x, roundi(rifle * _gun.call(&"reserve_max", &"rifle")))
	snapshot[&"volley"] = Vector2i(snapshot[&"volley"].x, roundi(volley * _gun.call(&"reserve_max", &"volley")))
	_gun.call(&"restore_ammo", snapshot)


func _done() -> void:
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
