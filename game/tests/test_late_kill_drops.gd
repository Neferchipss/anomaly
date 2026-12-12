extends RefCounted
## Task #1582: a kill whose death lands later still pays out. A shot-down Kite slides down a wall
## to the floor instead of stopping on it; a pistol core kill drops ammo even if you switch to the
## rifle while the Kite falls; a Kite shot down during a Burst stagger drops small health even
## though the stagger runs out before it lands.

const PLAYER := "res://player/player.tscn"
const KITE := "res://enemies/scrap_kite/scrap_kite.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _chance: float
var _radius: float


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_kite_falling_against_a_wall_slides_down_and_lands_on_the_floor() -> void:
	await _setup()
	# A wall just past the Kite, which drifts into it as it falls.
	_world.add_child(_box(Vector3(0.5, 12.0, 10.0), Vector3(2.25, 6.0, 8.0)))
	var kite: CharacterBody3D = await _kite(Vector3(0.0, 8.0, 8.0))
	var crash := {}
	kite.crashed.connect(func(at: Vector3, _hurts: bool) -> void: crash["at"] = at)
	kite.velocity = Vector3(8.0, 0.0, 0.0) # 2 m/s of drift into the wall once the fall starts
	_core(kite).call(&"hit", 10000.0, _player)
	for _i: int in 600:
		await _ticks(1)
		if not crash.is_empty():
			break
	if crash.is_empty():
		fail("the Kite never landed")
	elif (crash["at"] as Vector3).y > 1.5:
		fail("the Kite stopped on the wall at height %.2f instead of reaching the floor" % (crash["at"] as Vector3).y)
	if kite.global_position.x > 2.0:
		fail("the Kite went through the wall (x %.2f)" % kite.global_position.x)
	_done()


func test_pistol_core_kill_then_switching_to_the_rifle_still_drops_ammo() -> void:
	await _setup()
	var gun: Node = _player.get_node("Camera/MultiF")
	var drops: Node = _player.get_node("AmmoDrops")
	gun.call(&"set_mode", &"pistol")
	var snapshot: Dictionary = gun.call(&"ammo_snapshot")
	snapshot[&"rifle"] = Vector2i(snapshot[&"rifle"].x, roundi(0.2 * gun.call(&"reserve_max", &"rifle")))
	snapshot[&"volley"] = Vector2i(snapshot[&"volley"].x, roundi(0.8 * gun.call(&"reserve_max", &"volley")))
	gun.call(&"restore_ammo", snapshot)
	var kite: CharacterBody3D = await _kite(Vector3(0.0, 8.0, 6.0))
	var dead := [false]
	kite.died.connect(func(_s: Node, _wp: bool) -> void: dead[0] = true)
	await _pistol_core_kill(kite)
	gun.call(&"set_mode", &"rifle") # switched while the Kite is still falling
	await _wait_dead(dead)
	await _ticks(3)
	if not dead[0]:
		fail("the Kite never died")
	if drops.get_child_count() != 1:
		fail("a pistol core kill should drop ammo even after switching guns, got %d drops" % drops.get_child_count())
	_done()


func test_burst_staggered_kite_shot_down_from_10_m_drops_small_health() -> void:
	await _setup()
	Tune.data.rage_burst_radius_m = 12.0 # the Kite hovers 10 m up, past the usual 8 m
	var drops: Node = _player.get_node("HealthDrops")
	var kite: CharacterBody3D = await _kite(Vector3(0.0, 10.0, 3.0))
	var dead := [false]
	kite.died.connect(func(_s: Node, _wp: bool) -> void: dead[0] = true)
	Events.rage_activated.emit()
	await _ticks(2)
	if not _player.get_node("Abilities/RageBurst").call(&"try_burst"):
		fail("the Burst did not fire")
	await _ticks(2)
	Engine.time_scale = 1.0
	if not kite.call(&"is_staggered"):
		fail("the Burst did not stagger the Kite")
	# Late in the stagger, so it runs out while the Kite is still falling.
	await _ticks(roundi((Tune.data.rage_burst_stagger_s - 0.5) * Engine.physics_ticks_per_second))
	Engine.time_scale = 1.0
	if not kite.call(&"is_staggered"):
		fail("setup: the Kite should still be staggered when the core is hit")
	_core(kite).call(&"hit", 10000.0, _player)
	await _wait_dead(dead)
	await _ticks(3)
	if not dead[0]:
		fail("the Kite never died")
	if drops.get_child_count() != 1:
		fail("a Burst-staggered Kite shot down from 10 m should drop small health, got %d" % drops.get_child_count())
	_done()


## The gun's order: `hit_landed` at the moment of the hit, then the hurtbox takes it.
func _pistol_core_kill(kite: Node3D) -> void:
	var core: Node = _core(kite)
	var damageable: Node = kite.get(&"damageable")
	var dealt: float = damageable.call(&"damage_for", 10000.0, true)
	Events.hit_landed.emit(kite, (core as Node3D).global_position, Vector3.BACK, dealt, true, false)
	core.call(&"hit", 10000.0, _player)
	await _ticks(1)


func _wait_dead(dead: Array) -> void:
	for _i: int in 600:
		if dead[0]:
			return
		await _ticks(1)


func _core(kite: Node) -> Node:
	return kite.find_child("LiftCore", true, false)


func _kite(at: Vector3) -> CharacterBody3D:
	var kite: CharacterBody3D = (load(KITE) as PackedScene).instantiate()
	kite.set(&"ai_enabled", false)
	kite.position = at
	_world.add_child(kite)
	await _ticks(5)
	return kite


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body


func _setup() -> void:
	_chance = Tune.data.health_drop_weakpoint_chance
	_radius = Tune.data.rage_burst_radius_m
	Tune.data.health_drop_weakpoint_chance = 0.0
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.add_child(_box(Vector3(100, 1, 100), Vector3(0, -0.5, 0)))
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	await _ticks(10)


func _done() -> void:
	Tune.data.health_drop_weakpoint_chance = _chance
	Tune.data.rage_burst_radius_m = _radius
	Events.rage_ended.emit()
	Engine.time_scale = 1.0
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
