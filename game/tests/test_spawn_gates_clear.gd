extends RefCounted
## Playtest 2026-12-13: a wave could not be finished, because a Secret's shed had been built over a spawn gate and the
## Claw sat inside it. In the assembled levels nothing from outside an arena (Ledger finds, Secrets, dressing,
## connectors) may stand in a gate or on the first metres of the way from it to the player, and every gate has a way.

const LEVELS: Array[String] = [
	"res://levels/level1/level_1.tscn",
	"res://levels/level2/level_2.tscn",
	"res://levels/level3/level_3.tscn",
]
const WAY_OUT_M := 10.0
const ARENAS_EXPECTED := 9

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_nothing_stands_in_front_of_a_spawn_gate() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var arenas: int = 0
	for path: String in LEVELS:
		var level: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(level)
		for i: int in 40:
			await tree.physics_frame
		var player: Node3D = level.get_node(^"Player") as Node3D
		for node: Node in level.find_children("*", "Node3D", true, false):
			var arena: Arena = node as Arena
			if arena == null or arena.waves.is_empty():
				continue
			arenas += 1
			var goal: Vector3 = (arena.get_node(arena.checkpoint_spawn_path) as Node3D).global_position
			player.global_position = goal + Vector3.UP * 0.1 # the arena's navmesh is only on while the player is in it
			for i: int in 30:
				await tree.physics_frame
			_check_arena(level, arena, goal, player)
		level.queue_free()
		await tree.physics_frame
		await tree.physics_frame
	if arenas != ARENAS_EXPECTED:
		fail("checked %d arenas, expected %d" % [arenas, ARENAS_EXPECTED])


func _check_arena(level: Node3D, arena: Arena, goal: Vector3, player: Node3D) -> void:
	var piece: Node = arena
	while piece.get_parent() != level:
		piece = piece.get_parent()
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var map: RID = level.get_world_3d().navigation_map
	for marker: Node in arena.find_children("*", "Marker3D", true, false):
		if not marker.has_method(&"get_spawn_transform") or String(marker.name).begins_with("kite"):
			continue
		var label: String = "%s/%s" % [arena.resolved_arena_id(), marker.name]
		var out: Transform3D = marker.call(&"get_spawn_transform")
		if not out.basis.y.is_equal_approx(Vector3.UP) or not out.basis.get_scale().is_equal_approx(Vector3.ONE):
			fail("%s: enemies come out tilted or scaled (%s)" % [label, out.basis])
		var at: Vector3 = out.origin
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, at, goal, true)
		if path.size() < 2 or path[0].distance_to(at) > 1.5:
			fail("%s: no way to the player" % label)
			continue
		var shape := SphereShape3D.new()
		shape.radius = 0.4
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.collision_mask = 1
		query.exclude = [(player as CollisionObject3D).get_rid()]
		var from: Vector3 = at
		var walked: float = 0.0
		for point: Vector3 in path:
			var steps: int = ceili(from.distance_to(point) / 0.25)
			for i: int in range(0, steps + 1):
				if walked + from.distance_to(point) * i / maxi(steps, 1) > WAY_OUT_M:
					break
				query.transform = Transform3D(Basis.IDENTITY, from.lerp(point, float(i) / maxi(steps, 1)) + Vector3.UP * 0.75)
				for hit: Dictionary in space.intersect_shape(query, 8):
					var body: Node = hit["collider"] as Node
					if not piece.is_ancestor_of(body):
						var msg: String = "%s: blocked by %s" % [label, level.get_path_to(body)]
						if msg not in _failed:
							fail(msg)
			walked += from.distance_to(point)
			from = point
			if walked >= WAY_OUT_M:
				break


## Found with the real AI: every gate looked clear, but the Claw from the Bazaar's west alley ran on the spot.
func test_a_claw_leaves_the_bazaar_alley_gate() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var level: Node3D = (load(LEVELS[1]) as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	for i: int in 40:
		await tree.physics_frame
	var arena: Arena = level.get_node(^"A1SlantedBazaar/Arena") as Arena
	var player: Node3D = level.get_node(^"Player") as Node3D
	var gate: Node = arena.get_node(^"SpawnPoints/jackal_claw_w_alley_face")
	var claw: Node3D = (load("res://enemies/jackal_claw/jackal_claw.tscn") as PackedScene).instantiate() as Node3D
	arena.get_node(^"Enemies").add_child(claw)
	claw.global_transform = gate.call(&"get_spawn_transform")
	var from: Vector3 = claw.global_position
	player.global_position = (arena.get_node(arena.checkpoint_spawn_path) as Node3D).global_position + Vector3.UP * 0.1
	for i: int in 60:
		await tree.physics_frame
	var moved: float = claw.global_position.distance_to(from)
	if moved < 2.0:
		fail("the Claw moved %.2f m in a second" % moved)
	level.queue_free()
	await tree.physics_frame
