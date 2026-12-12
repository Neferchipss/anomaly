extends RefCounted
## DESIGN.md -> Arena rules: "at least one [grapple hook] visible from the entry" (Task #1449).
## For each of the seven grapple arenas (the ARENAS list of test_arena_hook_rules.gd): stand at the centre of
## the drop-in trigger (eye 1.6 m above the floor there) and require an enabled hook within grapple range
## whose line of sight is not blocked by level collision.

const ARENAS_SOURCE := preload("res://tests/test_arena_hook_rules.gd")
const EYE_HEIGHT := 1.6
const RAY_STOP_SHORT := 0.4  # the hook's own mount may touch the ray's end

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_grapple_arena_shows_a_hook_from_the_entry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var range_m: float = Tune.data.grapple_range_m
	var arenas: Array[Dictionary] = ARENAS_SOURCE.ARENAS
	if arenas.size() != 7:
		fail("expected 7 arenas, got %d" % arenas.size())
	for a: Dictionary in arenas:
		var path: String = a["path"]
		var label: String = path.get_file().get_basename()
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			fail("failed to load %s" % path)
			continue
		var scene: Node3D = packed.instantiate() as Node3D
		tree.root.add_child(scene)
		for _i in 4:
			await tree.physics_frame
		var trig := scene.get_node_or_null("Arena/TriggerVolume") as Area3D
		if trig == null:
			fail("%s: no Arena/TriggerVolume" % label)
			tree.root.remove_child(scene)
			scene.free()
			continue
		var shape := trig.get_node_or_null("CollisionShape3D") as Node3D
		var centre: Vector3 = (shape if shape != null else trig).global_position
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		var floor_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
				centre + Vector3(0, 0.5, 0), centre + Vector3(0, -30, 0)))
		var floor_y: float = floor_hit["position"].y if not floor_hit.is_empty() else centre.y
		var eye := Vector3(centre.x, floor_y + EYE_HEIGHT, centre.z)
		var nearest: float = INF
		var seen := false
		var nearest_blocker := ""
		for n: Node in tree.get_nodes_in_group(&"grapple_point"):
			if not scene.is_ancestor_of(n) or n.get("enabled") != true:
				continue
			var tgt: Vector3 = (n as Node3D).global_position
			var d: float = eye.distance_to(tgt)
			nearest = minf(nearest, d)
			if d > range_m:
				continue
			var dir: Vector3 = (tgt - eye).normalized()
			var q := PhysicsRayQueryParameters3D.create(eye, tgt - dir * RAY_STOP_SHORT)
			var blocked: Dictionary = space.intersect_ray(q)
			if blocked.is_empty():
				seen = true
			elif d < nearest + 0.01:
				nearest_blocker = "%s blocked by %s at %s" % [n.name, (blocked["collider"] as Node).get_path(), str(blocked["position"])]
		if not seen:
			fail("%s: no hook visible within %.0f m of the entry (eye %s); nearest hook is %.1f m away (%s)" % [
				label, range_m, str(eye), nearest, nearest_blocker])
		tree.root.remove_child(scene)
		scene.free()
		await tree.process_frame
