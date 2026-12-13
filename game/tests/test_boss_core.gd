extends RefCounted
## Headless tests for the boss Core (Task #555): a parried plasma bolt flies into the nearest live
## valve and damages it; the flame breath hurts a target inside the cone and not one behind a
## blocker; the iris takes no damage until `open_iris`, then dies to a 500 Rage-shot weakpoint hit;
## each valve emits `valve_destroyed` once; the petals fall to the floor ring and lie still.

const CoreScene := preload("res://enemies/boss/boss_core.tscn")

var _failed: Array[String] = []


## Solid like the real player: a capsule on layer 1, the same layer as the walls.
class DummyPlayer:
	extends CharacterBody3D
	var hits: int = 0
	var damage: float = 0.0

	func _init() -> void:
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		shape.shape = capsule
		shape.position = Vector3(0.0, 0.9, 0.0)
		add_child(shape)
		collision_layer = 1

	func apply_damage(amount: float, _source: Node = null) -> void:
		hits += 1
		damage = amount


func fail(msg: String) -> void:
	_failed.append(msg)


func test_parried_bolt_damages_nearest_valve() -> void:
	var root := await _make_arena_root()
	var core: BossCore = _add_core(root)
	var player := _add_player(root, Vector3(0.0, 0.0, 24.0))
	var bolts: Array[Node3D] = []
	core.bolt_fired.connect(func(b: Node3D) -> void: bolts.append(b))
	if not core.attack(&"plasma"):
		fail("plasma attack refused")
	if core.attack(&"breath"):
		fail("a second attack started while the first was running")
	# the tell is 0.9 s: no bolt before it ends
	await _frames(30)
	if not bolts.is_empty():
		fail("the bolt left before the 0.9 s tell was over")
	await _frames(40)
	if bolts.size() != 1:
		fail("expected one plasma bolt after the tell, got %d" % bolts.size())
		_cleanup(root)
		return
	var bolt: BossPlasmaBolt = bolts[0] as BossPlasmaBolt
	if not bolt.is_in_group(&"enemy_projectile"):
		fail("the bolt is not an enemy projectile")
	var expected: Node3D = core.nearest_live_valve_hitbox(bolt.global_position)
	var expected_index: int = -1
	for i: int in 3:
		if core.get_valve_hitbox(i) == expected:
			expected_index = i
	var before: float = core.get_valve_health(expected_index).health
	bolt.attack.parried.emit(null)
	await _frames(90)
	if not is_instance_valid(bolt) or not bolt.reflected:
		pass # it is freed on arrival, which is what we want
	var after: float = core.get_valve_health(expected_index).health
	if after >= before:
		fail("the parried bolt did not damage the nearest valve (%d): %s -> %s" % [expected_index, before, after])
	for i: int in 3:
		if i != expected_index and core.get_valve_health(i).health < Tune.data.boss_valve_hp:
			fail("valve %d was hurt but is not the nearest" % i)
	_cleanup(root)


func test_breath_hits_in_cone_and_not_behind_blocker() -> void:
	var root := await _make_arena_root()
	var core: BossCore = _add_core(root)
	var player := _add_player(root, Vector3(0.0, 0.0, 16.0))
	player.add_to_group(&"player")
	if not core.attack(&"breath"):
		fail("breath attack refused")
	await _frames(40)
	if player.hits != 0:
		fail("the flame hurt before its 1 s roar was over")
	await _frames(130)
	if player.hits < 1:
		fail("the breath never hurt a target standing in the cone")
	elif not is_equal_approx(player.damage, Tune.data.boss_core_breath_tick_damage):
		fail("a breath tick dealt %s, expected %s" % [player.damage, Tune.data.boss_core_breath_tick_damage])
	if core.is_busy():
		fail("the core is still busy after the flame ended")

	# the same breath, with a pillar between the iris and the player
	var pillar := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10.0, 20.0, 1.0)
	shape.shape = box
	pillar.add_child(shape)
	pillar.position = Vector3(0.0, 10.0, 8.0)
	root.add_child(pillar)
	player.hits = 0
	if not core.attack(&"breath"):
		fail("second breath refused")
	await _frames(190)
	if player.hits != 0:
		fail("the flame went through a pillar (%d hits)" % player.hits)
	_cleanup(root)


func test_iris_invulnerable_until_open_then_dies_to_rage_shot() -> void:
	var root := await _make_arena_root()
	var core: BossCore = _add_core(root)
	var killed: Array[int] = [0]
	core.iris_killed.connect(func() -> void: killed[0] += 1)
	var hitbox: Node = core.get_iris_hitbox()
	var health: BossPartDamageable = core.get_iris_health()
	if int(hitbox.get(&"collision_layer")) != 0:
		fail("a closed iris must not be hittable by rays")
	var dealt: float = hitbox.call(&"hit", 200.0, null)
	if dealt != 0.0 or health.health != health.max_health:
		fail("the closed iris took damage (%s)" % dealt)
	core.open_iris(6.0)
	if not core.is_iris_open() or int(hitbox.get(&"collision_layer")) != 4:
		fail("open_iris did not make the iris a weakpoint target")
	await _frames(2)
	hitbox.call(&"hit", 200.0, null) # a Rage shot: 200, x2.5 on a weakpoint = 500
	await _real_seconds(0.1)
	if health.health > 0.0:
		fail("a 500 Rage-shot weakpoint hit did not kill the iris (%s left)" % health.health)
	hitbox.call(&"hit", 200.0, null)
	if killed[0] != 1:
		fail("iris_killed emitted %d times, expected 1" % killed[0])
	_cleanup(root)


func test_iris_closes_again_after_its_time() -> void:
	var root := await _make_arena_root()
	var core: BossCore = _add_core(root)
	core.open_iris(0.5)
	await _frames(45)
	if core.is_iris_open():
		fail("the iris stayed open past open_iris(0.5)")
	var dealt: float = core.get_iris_hitbox().call(&"hit", 200.0, null)
	if dealt != 0.0:
		fail("the iris took damage after closing")
	_cleanup(root)


func test_each_valve_emits_destroyed_once() -> void:
	var root := await _make_arena_root()
	var core: BossCore = _add_core(root)
	var seen: Array[int] = []
	core.valve_destroyed.connect(func(i: int) -> void: seen.append(i))
	for i: int in 3:
		var hitbox: Node = core.get_valve_hitbox(i)
		for _n: int in 4:
			hitbox.call(&"hit", 200.0, null)
		await _real_seconds(0.1)
	seen.sort()
	if seen != [0, 1, 2]:
		fail("valve_destroyed emitted %s, expected [0, 1, 2] once each" % [seen])
	if core.valves_alive() != 0:
		fail("valves_alive is %d after all three died" % core.valves_alive())
	for i: int in 3:
		if int(core.get_valve_hitbox(i).get(&"collision_layer")) != 0:
			fail("a destroyed valve can still be hit")
	if core.nearest_live_valve_hitbox(Vector3.ZERO) != null:
		fail("a dead valve was returned as the nearest live one")
	_cleanup(root)


func test_valves_sit_9_to_11_m_up_and_hang_height_lifts_the_core() -> void:
	var root := await _make_arena_root()
	var core: BossCore = _add_core(root)
	for i: int in 3:
		var y: float = core.get_valve_hitbox(i).global_position.y
		if y < 9.0 or y > 11.0:
			fail("valve %d is %s m up, outside 9-11 m" % [i, y])
	core.set_hang_height(8.0)
	await _frames(150)
	if absf(core.get_hang_height() - 8.0) > 0.01:
		fail("hang height is %s, expected 8" % core.get_hang_height())
	_cleanup(root)


func test_petals_fall_to_the_floor_ring_and_lie_still() -> void:
	var root := await _make_arena_root()
	var core: BossCore = _add_core(root)
	if core.get_petals().size() != 4:
		fail("expected 4 petals, got %d" % core.get_petals().size())
	core.drop_petals()
	await _frames(int(Tune.data.boss_core_petal_fall_s * 60.0) + 20)
	if not core.is_petals_dropped():
		fail("petals not marked dropped")
	var seen: Array[Vector3] = []
	for petal: Node3D in core.get_petals():
		var flat := Vector2(petal.global_position.x, petal.global_position.z)
		if absf(flat.length() - Tune.data.boss_core_petal_ring_radius_m) > 0.2:
			fail("%s lies %s m out, not on the floor ring" % [petal.name, flat.length()])
		if petal.global_position.y > 0.5:
			fail("%s is still in the air (y=%s)" % [petal.name, petal.global_position.y])
		if petal.get_parent() != core:
			fail("%s is still attached to the core body" % petal.name)
		seen.append(petal.global_position)
	await _frames(30)
	for i: int in 4:
		if core.get_petals()[i].global_position.distance_to(seen[i]) > 0.001:
			fail("petal %d moved after it landed" % i)
	core.drop_petals() # idempotent
	_cleanup(root)


# ---- helpers --------------------------------------------------------------------------------

func _add_core(root: Node3D) -> BossCore:
	var core: BossCore = CoreScene.instantiate()
	root.add_child(core)
	return core


func _add_player(root: Node3D, pos: Vector3) -> DummyPlayer:
	var player := DummyPlayer.new()
	player.position = pos
	root.add_child(player)
	player.add_to_group(&"player")
	return player


func test_controller_api_reset_retire_and_enable() -> void:
	var root := await _make_arena_root()
	var core: BossCore = _add_core(root)
	core.set_valves_enabled(false)
	if core.get_valve_health(0).damage_for(100.0, true) != 0.0:
		fail("a disabled valve took damage")
	core.set_valves_enabled(true)
	if core.get_valve_health(0).damage_for(100.0, true) <= 0.0:
		fail("an enabled valve took no damage")
	core.drop_petals()
	await _frames(60)
	core.reset()
	if core.petals_down() or core.valves_alive() != 3 or core.get_petals()[0].get_parent() == null:
		fail("reset did not restore petals and valves")
	core.retire_valves()
	if core.valves_alive() != 0 or not core.petals_down():
		fail("retire_valves left valves alive or petals on")
	core.advance(0.016)
	if core.is_attacking():
		fail("core attacking while idle")
	_cleanup(root)


func _make_arena_root() -> Node3D:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 120.0)
	floor_shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	tree.root.add_child(root)
	await tree.process_frame # the first test runs before the tree's first frame
	return root


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.free()


func _frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout
