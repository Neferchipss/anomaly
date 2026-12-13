extends RefCounted
## #1724: DESIGN "Death: Restart at the start of the current arena". A retry (death, or Restart Arena
## while alive) puts the player on the arena's `CheckpointSpawn` marker with its yaw and a level camera,
## not where they crossed the trigger.

const M2_SCENE_PATH := "res://levels/m2/m2_arena.tscn"
const ARENAS: Array[String] = [
	M2_SCENE_PATH,
	"res://levels/level1/l1_a1_dry_cistern.tscn",
	"res://levels/level1/l1_a2_windmill_basin.tscn",
	"res://levels/level2/l2_a1_crusher_pit.tscn",
	"res://levels/level2/l2_a2_hanging_derrick.tscn",
	"res://levels/level3/l3_a1_slanted_bazaar.tscn",
	"res://levels/level3/l3_a2_overpass_plaza.tscn",
	"res://levels/level4/l4_a1_checkpoint_rampart.tscn",
	"res://levels/level4/l4_a2_killing_yard.tscn",
	"res://levels/level5/l5_a1_furnace_foundry.tscn",
]
const TOLERANCE_M := 0.1
const MARKER_YAW := 1.2
const FLOOR_REACH_M := 1.5

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_death_retry_puts_player_on_checkpoint_spawn() -> void:
	await _retry_and_check(false)


func test_restart_alive_puts_player_on_checkpoint_spawn() -> void:
	await _retry_and_check(true)


func test_every_checkpoint_spawn_is_clear_floored_and_inside_the_entrance() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in ARENAS:
		var scene := (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(scene)
		await _ticks(tree, 4)
		_check_marker(path.get_file().get_basename(), scene)
		scene.free()
		await _ticks(tree, 1)


func _retry_and_check(alive: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene := (load(M2_SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	scene.add_child(screen)
	await _ticks(tree, 4)

	var arena: Node3D = scene.get_node("Arena")
	var marker: Marker3D = scene.get_node("Arena/CheckpointSpawn")
	var player: CharacterBody3D = scene.get_node("Player")
	var camera: Camera3D = player.get_node("Camera")
	marker.rotation.y = MARKER_YAW

	# Cross the trigger away from the marker, facing another way and looking up.
	player.global_position = Vector3(0.0, 0.05, 14.5)
	player.rotation.y = -0.7
	camera.rotation.x = 0.5
	await _ticks(tree, 4)
	if not arena.call("is_active"):
		fail("setup: the arena did not start")
	if player.global_position.distance_to(marker.global_position) < 1.0:
		fail("setup: the player entered on top of the marker, so this proves nothing")

	player.global_position = Vector3(3.0, 2.0, 0.0)
	var health: Node = player.get_node("Health")
	if alive:
		health.call(&"restart_alive")
	else:
		player.call(&"apply_damage", 500.0, null)
		Events.restart_requested.emit()

	var how: String = "restart_alive" if alive else "death retry"
	var off: float = player.global_position.distance_to(marker.global_position)
	if off > TOLERANCE_M:
		fail("%s: player is %.2f m from CheckpointSpawn (at %s, marker %s)" % [
				how, off, player.global_position, marker.global_position])
	var yaw_off: float = absf(angle_difference(player.global_rotation.y, marker.global_rotation.y))
	if yaw_off > 0.01:
		fail("%s: yaw is %.2f, marker yaw is %.2f" % [how, player.global_rotation.y, marker.global_rotation.y])
	if not is_zero_approx(camera.rotation.x):
		fail("%s: camera pitch is %.2f, expected 0" % [how, camera.rotation.x])

	scene.free()
	await _ticks(tree, 1)


func _check_marker(label: String, scene: Node3D) -> void:
	var marker := scene.get_node_or_null("Arena/CheckpointSpawn") as Marker3D
	if marker == null:
		fail("%s: no Arena/CheckpointSpawn" % label)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var at: Vector3 = marker.global_position
	# Bodies that move are not level geometry.
	var movers: Array[RID] = []
	for body: Node in scene.find_children("*", "CharacterBody3D", true, false):
		movers.append((body as CharacterBody3D).get_rid())

	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var overlap := PhysicsShapeQueryParameters3D.new()
	overlap.shape = capsule
	# Lifted 5 cm so a marker authored flush with the floor does not count as inside it.
	overlap.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
	overlap.exclude = movers
	for hit: Dictionary in space.intersect_shape(overlap, 8):
		fail("%s: CheckpointSpawn %s is inside %s" % [label, at, scene.get_path_to(hit["collider"] as Node)])

	var down := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.1, at + Vector3.DOWN * FLOOR_REACH_M)
	down.exclude = movers
	if space.intersect_ray(down).is_empty():
		fail("%s: no floor within %.1f m below CheckpointSpawn %s" % [label, FLOOR_REACH_M, at])

	# The entrance locks behind the player, so a marker outside it would strand the retry.
	var entrance := scene.get_node_or_null("Arena/Doors/EntranceDoor") as Node3D
	var spawns: Node = scene.get_node_or_null("Arena/SpawnPoints")
	if entrance == null or spawns == null:
		return
	var centre := Vector3.ZERO
	for spawn: Node in spawns.get_children():
		centre += (spawn as Node3D).global_position / spawns.get_child_count()
	var inward: Vector3 = (centre - entrance.global_position) * Vector3(1, 0, 1)
	var to_marker: Vector3 = (at - entrance.global_position) * Vector3(1, 0, 1)
	if inward.dot(to_marker) <= 0.0:
		fail("%s: CheckpointSpawn %s is outside the entrance door at %s" % [label, at, entrance.global_position])


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame
