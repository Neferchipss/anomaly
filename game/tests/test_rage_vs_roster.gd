extends RefCounted
## Rage counters on the real roster (#1189): the Rage shot (200, x2.5 on a weakpoint = 500) breaks a
## Brute's drum, detonates its rear tank and kills a Kite through its lift core; the Rage Burst
## leaves a full-health Claw alive and staggered, and snaps a Herald's cables for 4 s.

const PLAYER := preload("res://player/player.tscn")
const BRUTE := preload("res://enemies/brute/brute.tscn")
const KITE := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const HERALD := preload("res://enemies/herald/herald.tscn")
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")

var _failed: Array[String] = []
var _world: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_rage_shot_breaks_the_brute_drum_and_detonates_the_tank() -> void:
	await _setup()
	var drum_brute: Node3D = _add(BRUTE, Vector3(0.0, 0.0, -10.0))
	var tank_brute: Node3D = _add(BRUTE, Vector3(10.0, 0.0, -10.0))
	drum_brute.set("ai_enabled", false)
	tank_brute.set("ai_enabled", false)
	await _frames(2)
	var shot: float = Tune.data.rage_shot_damage
	var dealt: float = float((drum_brute.call(&"get_drum_hitbox") as Node).call(&"hit", shot, null))
	await _real_seconds(0.1)
	if not is_equal_approx(dealt, shot * Tune.data.weakpoint_multiplier):
		fail("a Rage shot on the drum dealt %s, expected %s" % [dealt, shot * Tune.data.weakpoint_multiplier])
	if not bool(drum_brute.call(&"is_drum_broken")):
		fail("one Rage shot did not break the Brute's drum")
	(tank_brute.call(&"get_tank_hitbox") as Node).call(&"hit", shot, null)
	await _real_seconds(0.1)
	if not bool(tank_brute.call(&"is_tank_detonated")):
		fail("one Rage shot did not detonate the Brute's rear tank")
	_teardown()


func test_rage_shot_kills_a_kite_through_its_core() -> void:
	await _setup()
	var kite: Node3D = _add(KITE, Vector3(0.0, 8.0, -10.0))
	kite.set("ai_enabled", false)
	await _frames(3)
	var core: Node = kite.find_child("LiftCore", true, false)
	if core == null:
		fail("the Kite has no LiftCore")
	else:
		core.call(&"hit", Tune.data.rage_shot_damage, null)
		await _real_seconds(0.1)
		if is_instance_valid(kite) and not bool(kite.get("is_dead")) and float(kite.get("health")) > 0.0:
			fail("a Rage shot on the lift core left the Kite alive at %s" % kite.get("health"))
	_teardown()


func test_burst_leaves_a_full_health_claw_alive_and_staggered() -> void:
	await _setup()
	var player: Node3D = PLAYER.instantiate()
	_world.add_child(player)
	var claw: Node3D = _add(CLAW, Vector3(0.0, 0.0, -3.0))
	claw.set(&"ai_enabled", false)
	await _frames(3)
	Events.rage_activated.emit()
	await _frames(2)
	if not player.get_node(^"Abilities/RageBurst").call(&"try_burst"):
		fail("the Rage Burst did not fire")
	await _frames(2)
	if absf(float(claw.get("health")) - 20.0) > 0.01 or float(claw.get("max_health")) != 60.0:
		fail("a full-health Claw should be at 20 HP after the Burst, is %s/%s" % [claw.get("health"), claw.get("max_health")])
	if bool(claw.get("is_dead")):
		fail("the Burst killed the Claw")
	if not bool(claw.call(&"is_staggered")) or absf(float(claw.call(&"get_stagger_remaining_s")) - 1.5) > 0.2:
		fail("the Claw should be staggered ~1.5 s, has %s" % claw.call(&"get_stagger_remaining_s"))
	_teardown()


func test_burst_snaps_herald_cables_for_four_seconds_then_they_recable() -> void:
	await _setup()
	var player: Node3D = PLAYER.instantiate()
	_world.add_child(player)
	var herald: Node3D = HERALD.instantiate()
	herald.position = Vector3(0.0, 0.0, -12.0)
	herald.set(&"ai_enabled", true)
	herald.set(&"apply_gravity", false)
	_world.add_child(herald)
	herald.call(&"set_target", player)
	for i: int in 2:
		# Inside the Burst's 8 m from the player, so the shockwave reaches them (#1583).
		var ally: Node3D = _add(CLAW, Vector3(-3.0 + 6.0 * i, 0.0, -6.0))
		ally.set(&"ai_enabled", false)
	await _frames(3)
	var waited: float = 0.0
	while waited < 4.0 and int(herald.call(&"get_cable_count")) < 1:
		await _real_seconds(0.1)
		waited += 0.1
	if int(herald.call(&"get_cable_count")) < 1:
		fail("test setup: the Herald never cabled anyone")
	Events.rage_activated.emit()
	await _frames(2)
	if not player.get_node(^"Abilities/RageBurst").call(&"try_burst"):
		fail("the Rage Burst did not fire")
	await _frames(2)
	if int(herald.call(&"get_cable_count")) != 0 or not bool(herald.call(&"is_burst_snapped")):
		fail("the Burst should snap every Herald cable")
	if not is_equal_approx(Tune.data.herald_burst_snap_s, 4.0):
		fail("herald_burst_snap_s should be 4, is %s" % Tune.data.herald_burst_snap_s)
	await _real_seconds(Tune.data.herald_burst_snap_s + 2.5)
	if bool(herald.call(&"is_burst_snapped")):
		fail("the cables stayed snapped past herald_burst_snap_s")
	if int(herald.call(&"get_cable_count")) < 1:
		fail("the Herald did not recable after the snap window")
	_teardown()


func _add(scene: PackedScene, at: Vector3) -> Node3D:
	var node: Node3D = scene.instantiate()
	node.position = at
	_world.add_child(node)
	return node


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100.0, 1.0, 100.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	tree.root.add_child(_world)


func _teardown() -> void:
	Events.rage_ended.emit()
	_world.get_parent().remove_child(_world)
	_world.free()


func _frames(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
		await tree.process_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout
