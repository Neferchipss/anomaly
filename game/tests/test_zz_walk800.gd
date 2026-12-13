extends RefCounted
## Temporary: walks one real enemy per ground spawn to a stand-in, with and without the navmesh. Never commit.

const Bake := preload("res://levels/nav/bake_navmesh.gd")
const Nav := preload("res://tests/test_level_navigation.gd")

var _failed: Array[String] = []


func test_walk() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for label: String in ["l4_a1_checkpoint_rampart"]:
		for with_nav: bool in [false, true]:
			await _walk(tree, label, with_nav)


func _walk(tree: SceneTree, label: String, with_nav: bool) -> void:
	var level: Node3D = (load("res://levels/level4/level_4.tscn") as PackedScene).instantiate() as Node3D
	for extra: String in ["Player", "HUD"]:
		var n: Node = level.get_node_or_null(NodePath(extra))
		if n != null:
			level.remove_child(n)
			n.free()
	var arena: Node3D = level.get_node(^"A1CheckpointRampart") as Node3D
	if not with_nav:
		for extra: String in ["NavRegion", "NavLinks"]:
			var n: Node = arena.get_node(NodePath(extra))
			arena.remove_child(n)
			n.free()
	for door: Node in arena.get_node(^"Arena/Doors").get_children():
		door.free()
	tree.root.add_child(level)
	var dummy := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	dummy.add_child(shape)
	dummy.collision_layer = 2
	dummy.add_to_group(&"player")
	arena.add_child(dummy)
	dummy.global_position = arena.to_global(Bake.FLOOR_GOALS[label])
	for i: int in 30:
		await tree.physics_frame
	var controller: Node = arena.get_node(^"Arena")
	var walkers: Dictionary = {}
	for wave: Resource in controller.get("waves"):
		for entry: Resource in wave.get("spawns"):
			var scene: PackedScene = entry.get("enemy_scene")
			if scene.resource_path.contains("kite"):
				continue
			for marker_name: StringName in entry.get("spawn_marker_names"):
				if walkers.has(marker_name):
					continue
				var marker: Node3D = controller.get_node("SpawnPoints/%s" % marker_name) as Node3D
				var enemy: Node3D = scene.instantiate() as Node3D
				arena.add_child(enemy)
				var from: Vector3 = (marker.call(&"get_spawn_transform") as Transform3D).origin if marker.has_method(&"get_spawn_transform") else marker.global_position
				enemy.global_position = from + Vector3.UP * 0.1
				enemy.call(&"set_target", dummy)
				walkers[marker_name] = enemy
	var best: Dictionary = {}
	for frame: int in 1800:
		await tree.physics_frame
		for key: StringName in walkers:
			if not is_instance_valid(walkers[key]):
				continue
			var d: float = (walkers[key] as Node3D).global_position.distance_to(dummy.global_position)
			best[key] = minf(d, best.get(key, INF))
	# Ranged Heralds hold their distance, so they count as arrived inside 18 m.
	var missed: Array[String] = []
	for key: StringName in walkers:
		var limit: float = 18.0 if String(key).begins_with("herald") else 4.0
		if float(best.get(key, INF)) > limit:
			var at: Vector3 = (walkers[key] as Node3D).global_position if is_instance_valid(walkers[key]) else Vector3.INF
			missed.append("%s best %.1f at %s" % [key, best.get(key, INF), arena.to_local(at)])
	print("WALK %s nav=%s arrived %d/%d missed %s" % [label, with_nav, walkers.size() - missed.size(), walkers.size(), missed])
	level.queue_free()
	for i: int in 3:
		await tree.physics_frame
