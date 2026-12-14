extends RefCounted
## #2253: the Drayman is a threat. With a whole drum he opens with a charge, walks in instead of holding
## range, enrages at half health (a charge chains into a stomp) and sheds armour as he is hurt.
## The Killing Yard case starts him in the bunker (his real marker) with the player in the middle.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")
const YARD := "res://levels/level4/l4_a2_killing_yard.tscn"

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var hits: int = 0

	func apply_damage(_amount: float, _source: Node = null) -> void:
		hits += 1

	func launch(_v: Vector3) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


func test_numbers() -> void:
	var t := Tune.data
	if not is_equal_approx(t.brute_max_health, 900.0):
		fail("about a quarter less than 1200 health, got %s" % t.brute_max_health)
	if t.brute_walk_speed < 3.5 or t.brute_turn_speed_rad <= 1.75:
		fail("walk %s / turn %s should be clearly faster than 2.2 / 1.75" % [t.brute_walk_speed, t.brute_turn_speed_rad])
	if t.brute_gatling_track_deg_s <= 30.0:
		fail("the gun should track harder than 30 deg/s")


func test_opens_with_a_charge_while_the_drum_is_whole() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, -14.0))
	var brute: Node3D = BruteScene.instantiate()
	root.add_child(brute)
	brute.call(&"set_target", target)
	var order: Array[String] = []
	brute.connect(&"charge_windup_started", func(_d: float) -> void: order.append("charge"))
	brute.connect(&"gatling_spinup_started", func(_d: float) -> void: order.append("gun"))
	await _physics_frames(60 * 3)
	if order.is_empty() or order[0] != "charge":
		fail("the first attack should be a charge, got %s" % str(order))
	if bool(brute.call(&"is_drum_broken")):
		fail("test setup: the drum should still be whole")
	_cleanup(root)


func test_closes_in_from_15m() -> void:
	var root := _make_arena_root()
	# A wall just ahead blocks the charge line, so only the walk is measured.
	var target := _add_target(root, Vector3(0.0, 0.0, -15.0))
	var brute: Node3D = BruteScene.instantiate()
	root.add_child(brute)
	brute.call(&"set_target", target)
	brute.set("_charge_cooldown_left", 100.0)
	brute.set("_cooldown_left", 100.0)
	await _physics_frames(60 * 2)
	var dist: float = brute.position.distance_to(target.position)
	if dist > 9.0:
		fail("he should walk in on a player 15 m away, still %.1f m off after 2 s" % dist)
	_cleanup(root)


func test_enrages_at_half_health_and_chains_a_stomp() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, -12.0))
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _physics_frames(2)
	var roars: Array[int] = [0]
	brute.connect(&"enraged", func() -> void: roars[0] += 1)
	var body: Node = brute.get_node("BodyHurtbox")
	body.call(&"hit", 440.0, null)
	if bool(brute.call(&"is_enraged")):
		fail("not enraged above half health")
	body.call(&"hit", 20.0, null)
	if not bool(brute.call(&"is_enraged")) or roars[0] != 1:
		fail("should enrage once at half health (roars %d)" % roars[0])
	var order: Array[String] = []
	brute.connect(&"charge_ended", func(_w: bool, _d: float) -> void: order.append("charge_end"))
	brute.connect(&"stomp_tell_started", func(_d: float) -> void: order.append("stomp"))
	brute.connect(&"charge_started", func(_d: Vector3) -> void: target.position = Vector3(30.0, 0.0, -5.0))
	brute.set("ai_enabled", true)
	await _physics_frames(60 * 6)
	var at: int = order.find("charge_end")
	if at < 0 or order.size() <= at + 1 or order[at + 1] != "stomp":
		fail("an enraged charge should chain into a stomp, got %s" % str(order))
	_cleanup(root)


func test_sheds_armour_as_he_is_hurt() -> void:
	var root := _make_arena_root()
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	await _physics_frames(2)
	var visual: Node = brute.call(&"get_visual")
	var torso: MeshInstance3D = visual.find_child("torso", true, false) as MeshInstance3D
	var plated: int = _verts(torso)
	var start: int = int(visual.call(&"get_armour_plates"))
	var body: Node = brute.get_node("BodyHurtbox")
	body.call(&"hit", 240.0, null)
	var after_one: int = int(visual.call(&"get_armour_plates"))
	body.call(&"hit", 480.0, null)
	var after_all: int = int(visual.call(&"get_armour_plates"))
	if start != 3 or after_one != 2 or after_all != 0:
		fail("plates should drop 3 -> 2 -> 0, got %d -> %d -> %d" % [start, after_one, after_all])
	# The plates are part of the torso mesh: it must still be there, and lose their vertices as they go.
	var bare: int = _verts(torso)
	if bare <= 0 or plated != bare + 3 * 24:
		fail("torso should be one whole surface with 3 plates on it: %d verts plated, %d bare" % [plated, bare])
	_cleanup(root)


func test_leaves_the_bunker_and_reaches_the_middle_of_the_yard() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var yard: Node3D = (load(YARD) as PackedScene).instantiate()
	tree.root.add_child(yard)
	var pool := AttackTokenPoolScript.new()
	pool.allow_when_no_camera = true
	yard.add_child(pool)
	yard.call(&"open_bunker", true)
	await _physics_frames(20)
	for marker_name: String in ["brute_bunker_north", "herald_bunker_south"]:
		var marker: Node3D = yard.get_node("Arena/SpawnPoints/" + marker_name)
		var target := _add_target(yard, Vector3(-4.0, 0.0, 0.0))
		var brute: Node3D = BruteScene.instantiate()
		yard.add_child(brute)
		brute.global_transform = marker.global_transform
		brute.call(&"set_target", target)
		# The walk alone: no charges or gun to stop for.
		brute.set("_charge_cooldown_left", 999.0)
		brute.set("_cooldown_left", 999.0)
		var closest: float = 1000.0
		for _i: int in 60 * 14:
			await tree.physics_frame
			closest = minf(closest, brute.global_position.distance_to(target.global_position))
		if closest > 6.0:
			fail("from %s he should reach the middle of the yard; closest %.1f m, ended %s" % [marker_name, closest, brute.position])
		brute.free()
		target.free()
	tree.root.remove_child(yard)
	yard.free()


## The Foundry's gantry markers sit against the furnace casing: he used to sink into the floor there.
func test_walks_off_the_foundry_spawn_markers() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Node3D = (load("res://levels/level5/l5_a1_furnace_foundry.tscn") as PackedScene).instantiate()
	tree.root.add_child(arena)
	await _physics_frames(20)
	for marker_name: String in ["brute_w", "brute_e"]:
		var target := _add_target(arena, Vector3(0.0, 0.0, 14.0))
		var brute: Node3D = BruteScene.instantiate()
		arena.add_child(brute)
		brute.global_transform = (arena.get_node("Arena/SpawnPoints/" + marker_name) as Node3D).global_transform
		brute.call(&"set_target", target)
		brute.set("_charge_cooldown_left", 999.0)
		brute.set("_cooldown_left", 999.0)
		var start: Vector3 = brute.global_position
		await _physics_frames(60 * 4)
		var moved: float = start.distance_to(brute.global_position)
		if moved < 3.0 or brute.global_position.y < start.y - 0.3:
			fail("%s: he should walk off the marker, moved %.1f m, now at %s" % [marker_name, moved, brute.global_position])
		brute.free()
		target.free()
	tree.root.remove_child(arena)
	arena.free()


func _verts(mi: MeshInstance3D) -> int:
	if mi == null or mi.mesh == null or mi.mesh.get_surface_count() != 1:
		return 0
	return (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()


func _add_target(root: Node3D, pos: Vector3) -> DummyTarget:
	var target := DummyTarget.new()
	target.position = pos
	root.add_child(target)
	return target


func _make_arena_root() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var pool := AttackTokenPoolScript.new()
	pool.name = "AttackTokenPool"
	pool.allow_when_no_camera = true
	root.add_child(pool)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 120.0)
	floor_shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	tree.root.add_child(root)
	return root


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()


func _physics_frames(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
