extends RefCounted
## Level 3 (Final day rule) arenas: every spawn marker a wave uses is clear of static collision with floor
## under it, and a Claw from the Killing Yard's `chute_e2` stands on the yard floor and comes at the player
## (#1942: the chute stood inside the solid south-east terrace and the last wave could not be cleared).

const ARENAS: Array[String] = [
	"res://levels/level4/l4_a1_checkpoint_rampart.tscn",
	"res://levels/level4/l4_a2_killing_yard.tscn",
	"res://levels/level5/l5_a1_furnace_foundry.tscn",
]
const KILLING_YARD := "res://levels/level4/l4_a2_killing_yard.tscn"
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_wave_spawn_is_clear_of_collision_and_has_floor() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in ARENAS:
		var scene: Node3D = await _load(tree, path)
		var arena: Arena = scene.get_node("Arena") as Arena
		var names: Dictionary = {}
		for wave: Resource in arena.waves:
			for entry: Resource in wave.get("spawns"):
				for n: StringName in entry.get("spawn_marker_names"):
					names[n] = true
		if names.is_empty():
			fail("%s: no wave spawn markers found; the probe is broken" % path.get_file())
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		for n: StringName in names:
			var marker: Node3D = arena.get_node_or_null("SpawnPoints/%s" % n) as Node3D
			if marker == null:
				fail("%s: missing marker %s" % [path.get_file(), n])
				continue
			var exclude: Array[RID] = []
			var casing := marker.get_node_or_null("Casing") as StaticBody3D
			if casing != null:
				exclude.append(casing.get_rid())
			# A Claw-sized body just out of the mouth (local -Z, so a flush back wall does not count),
			# lifted so the floor itself does not count.
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.8, 1.4, 0.8)
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = shape
			query.transform = Transform3D(Basis(), marker.global_position - marker.global_basis.z * 0.45 + Vector3(0.0, 1.0, 0.0))
			query.exclude = exclude
			query.collision_mask = 1
			var hits: Array[String] = []
			for hit: Dictionary in space.intersect_shape(query, 8):
				hits.append(str(scene.get_path_to(hit["collider"])))
			if not hits.is_empty():
				fail("%s: spawn %s at %s is inside %s" % [path.get_file(), n, marker.global_position, hits])
			var down := PhysicsRayQueryParameters3D.create(
				marker.global_position + Vector3(0.0, 0.3, 0.0), marker.global_position + Vector3(0.0, -0.5, 0.0), 1)
			down.exclude = exclude
			if space.intersect_ray(down).is_empty():
				fail("%s: spawn %s at %s has no floor under it" % [path.get_file(), n, marker.global_position])
		_cleanup(tree, scene)
	_assert_ok()


func test_claws_from_the_side_chutes_stand_on_the_yard_floor_and_walk_to_the_player() -> void:
	for chute_name: String in ["chute_e2", "chute_w2"]:
		await _check_claw_walks_out(chute_name)
	_assert_ok()


func _check_claw_walks_out(chute_name: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, KILLING_YARD)
	var chute: SpawnChute = scene.get_node("Arena/SpawnPoints/%s" % chute_name) as SpawnChute
	var player: Node3D = scene.get_node("Player") as Node3D
	player.global_position = (scene.get_node("Arena/CheckpointSpawn") as Node3D).global_position
	var start: Vector3 = chute.global_position
	chute.spawn(CLAW, scene.get_node("Arena/Enemies"))
	for _i: int in int(ceil(Tune.data.spawn_chute_tell_s * Engine.physics_ticks_per_second)) + 2:
		await tree.physics_frame
	var enemies: Node = scene.get_node("Arena/Enemies")
	if enemies.get_child_count() != 1:
		fail("%s did not deliver one Claw" % chute_name)
	else:
		var claw: Node3D = enemies.get_child(0) as Node3D
		for _i: int in 3 * Engine.physics_ticks_per_second:
			await tree.physics_frame
		var to_player: float = _flat_distance(claw.global_position, player.global_position)
		if absf(claw.global_position.y) > 0.3:
			fail("Claw from %s is not on the yard floor after 3 s: %s" % [chute_name, claw.global_position])
		if _flat_distance(start, player.global_position) - to_player < 3.0:
			fail("Claw from %s did not walk toward the player: %s -> %s, player %s" % [
				chute_name, start, claw.global_position, player.global_position])
	_cleanup(tree, scene)


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _assert_ok() -> void:
	assert(_failed.is_empty(), "\n".join(_failed))


func _load(tree: SceneTree, path: String) -> Node3D:
	var inst: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	tree.root.add_child(inst)
	for _i: int in 4:
		await tree.physics_frame
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	tree.root.remove_child(node)
	node.free()
