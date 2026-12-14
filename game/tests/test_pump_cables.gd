extends RefCounted
## #2138: the pump's black cables lead the way. Every level has a cable within 15 m of each 40 m of its route;
## the piece is 0.5-0.9 m thick, never over 0.3 m above its floor line, has no collision, beats every 2.4 s on a
## shared clock and thumps only within 12 m and outside fights.

const NEAR_M := 15.0
const EACH_M := 40.0
const HEIGHT_M := 12.0

## The main walking line of each level: scene nodes (or level-space points) in the order they are reached.
## Level 2 starts past the Hanging Derrick, which gets nothing added (its far wall is 45 m from the start).
const ROUTES: Dictionary = {
	"res://levels/level1/level_1.tscn": ["PlayerSpawn", "A1DryCistern", "A2WindmillBasin", "CrusherPit", "LevelExit"],
	"res://levels/level2/level_2.tscn": ["PlayerSpawn", "A1SlantedBazaar", "A2OverpassPlaza", "LevelExit"],
	"res://levels/level3/level_3.tscn": ["PlayerSpawn", "A1CheckpointRampart", "A2KillingYard", "A1Foundry", "LevelExit"],
	"res://levels/boss/boss_stage.tscn": ["BossHall/Player", Vector3(0.0, 0.0, 6.0)],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_level_has_a_cable_within_15_m_of_each_40_m_of_route() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in ROUTES:
		var level: Node3D = (load(path) as PackedScene).instantiate()
		tree.root.add_child(level)
		await tree.process_frame
		var cables: Array[Node] = level.find_children("*", "MeshInstance3D", true, false).filter(
				func(n: Node) -> bool: return n.is_in_group(&"pump_cable"))
		if cables.is_empty():
			fail("%s: no cable at all" % path)
			_free(level)
			continue
		var route := PackedVector3Array()
		for mark: Variant in ROUTES[path]:
			var spot: Vector3 = mark if mark is Vector3 else (level.get_node(mark as String) as Node3D).global_position
			if not route.is_empty():
				var from: Vector3 = route[route.size() - 1]
				for i: int in range(1, ceili(from.distance_to(spot))):
					route.append(from.move_toward(spot, i))
			route.append(spot)
		var near: Array[bool] = []
		for spot: Vector3 in route:
			var hit := false
			for cable: Node in cables:
				var at: Vector3 = cable.call(&"nearest_point", spot)
				if Vector2(at.x - spot.x, at.z - spot.z).length() <= NEAR_M and absf(at.y - spot.y) <= HEIGHT_M:
					hit = true
					break
			near.append(hit)
		var gap := 0
		var worst := 0
		var worst_at := Vector3.ZERO
		for i: int in near.size():
			gap = 0 if near[i] else gap + 1
			if gap > worst:
				worst = gap
				worst_at = route[i]
		if worst >= int(EACH_M):
			fail("%s: %d m of route with no cable within 15 m (ending %s)" % [path, worst, worst_at])
		for cable: Node in cables:
			if not cable.find_children("*", "CollisionObject3D", true, false).is_empty():
				fail("%s: %s has collision" % [path, cable.name])
			for point: Vector3 in cable.get(&"points"):
				# The Derrick arena spans z -24..24 of Level 2.
				if path.ends_with("level_2.tscn") and (cable as Node3D).to_global(point).z > -24.4:
					fail("%s: %s runs inside the Hanging Derrick" % [path, cable.name])
					break
		_free(level)


func test_the_piece_is_thick_low_and_one_mesh() -> void:
	var spots := PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.0, -10.0), Vector3(4.0, 0.0, -18.0)])
	var mesh: ArrayMesh = PumpCable.build_mesh(spots, 0.0)
	if mesh.get_surface_count() != 1:
		fail("expected one surface, got %d" % mesh.get_surface_count())
	var box: AABB = mesh.get_aabb()
	var swell_up: float = 0.2 * 0.1
	if box.end.y + swell_up > 0.3:
		fail("cable tops out %.2f m above the floor, over 0.3" % (box.end.y + swell_up))
	if box.end.y < 0.15:
		fail("cable is buried: top %.2f" % box.end.y)
	if PumpCable.RADIUS_M * 2.0 < 0.5 or PumpCable.RADIUS_M * 2.0 > 0.9:
		fail("cable is %.2f m thick, want 0.5-0.9" % (PumpCable.RADIUS_M * 2.0))


func test_one_shared_beat_thumps_near_and_not_in_a_fight() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var camera := Camera3D.new()
	world.add_child(camera)
	var cables: Array[PumpCable] = []
	for x: float in [3.0, 40.0]:
		var cable := PumpCable.new()
		cable.points = PackedVector3Array([Vector3(x, -1.6, 5.0), Vector3(x, -1.6, -5.0)])
		world.add_child(cable)
		cables.append(cable)
	tree.root.add_child(world)
	camera.make_current()
	await tree.process_frame
	if cables[0].material_override != cables[1].material_override:
		fail("cables do not share one material")
	PumpCable.sync_beat()
	cables[0].advance(2.3)
	if absf(PumpCable.beat_time() - 2.3) > 0.001:
		fail("clock at %.3f after 2.3 s" % PumpCable.beat_time())
	cables[1].advance(0.2)
	if absf(PumpCable.beat_time() - 0.1) > 0.001:
		fail("the beat should come round at 2.4 s, clock %.3f" % PumpCable.beat_time())
	if not cables[0].thump():
		fail("no thump 3 m from a cable")
	Events.arena_started.emit(&"test")
	if cables[0].thump():
		fail("thump during an arena fight")
	Events.arena_cleared.emit(&"test")
	camera.position = Vector3(20.0, 0.0, 0.0)
	await tree.process_frame
	if cables[0].thump():
		fail("thump 17 m from any cable, range is 12")
	_free(world)


func _free(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()
