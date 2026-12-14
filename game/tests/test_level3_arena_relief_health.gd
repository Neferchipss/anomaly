extends RefCounted
## #2294, in the assembled Level 3: the three arena walls are broken up (not flat boxes), each arena has plenty
## of health on the floor and up high, taken health comes back with the next wave, and a nearly dead player
## gets one extra drop per wave that they have to step to.

const LEVEL := "res://levels/level3/level_3.tscn"
const ARENAS: Array[String] = ["A1CheckpointRampart", "A2KillingYard", "A1Foundry"]
const SHAPES: Array[String] = ["RampartShapes", "YardShapes", "FoundryShapes"]
const MIN_HEALTH := 7
const UPPER_M := 2.5
const MIN_SHAPE_TRIS := 1500

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_walls_and_health() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var events: Node = tree.root.get_node(^"Events")
	var level: Node3D = (load(LEVEL) as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	for _i: int in range(5):
		await tree.physics_frame
	for i: int in range(ARENAS.size()):
		_check_shapes(level, SHAPES[i])
		await _check_health(tree, events, level, ARENAS[i])
	tree.root.remove_child(level)
	level.free()


func _check_shapes(level: Node3D, shapes_name: String) -> void:
	var shapes: Node3D = level.get_node_or_null(NodePath(shapes_name)) as Node3D
	if shapes == null:
		fail("%s: the arena walls are still plain boxes (no shape layer)" % shapes_name)
		return
	var tris := 0
	for mesh: Node in shapes.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		if mi.material_override == null:
			fail("%s/%s has no painted material" % [shapes_name, mi.name])
		tris += mi.mesh.get_faces().size() / 3
	if tris < MIN_SHAPE_TRIS or tris > 16000:
		fail("%s: %d triangles, expected %d..16000" % [shapes_name, tris, MIN_SHAPE_TRIS])


func _check_health(tree: SceneTree, events: Node, level: Node3D, arena_name: String) -> void:
	var piece: Node3D = level.get_node(NodePath(arena_name)) as Node3D
	var arena: Node = piece.get_node(^"Arena")
	var all: Array[Node3D] = []
	var upper := 0
	for p: Node in piece.get_node(^"PickupSpots").get_children():
		if p.get("pickup_kind") == &"health" and (p as Node3D).visible and not String(p.name).contains("Annex"):
			all.append(p as Node3D)
			if (p as Node3D).position.y > UPPER_M:
				upper += 1
	if all.size() < MIN_HEALTH or upper < 2 or all.size() - upper < 3:
		fail("%s: %d health pickups, %d upstairs; expected >= %d, >= 2 up and >= 3 on the floor"
				% [arena_name, all.size(), upper, MIN_HEALTH])
		return
	var taken: Node3D = all[0]
	taken.call(&"_hide_for_respawn", taken.call(&"respawn_delay_s")) if taken.has_method(&"_hide_for_respawn") else null
	if taken.call(&"respawn_delay_s") <= 0.0:
		fail("%s: %s is gone for good once taken" % [arena_name, taken.name])
		return
	events.emit_signal(&"wave_started", arena.call(&"resolved_arena_id"), 2)
	if not taken.visible:
		fail("%s: %s did not come back with the next wave" % [arena_name, taken.name])
	await _check_emergency(tree, events, level, piece, arena_name)


func _check_emergency(tree: SceneTree, events: Node, level: Node3D, piece: Node3D, arena_name: String) -> void:
	var helper: Node3D = piece.get_node_or_null(^"EmergencyHealth") as Node3D
	if helper == null:
		fail("%s: nothing drops for a nearly dead player" % arena_name)
		return
	var player: CharacterBody3D = level.get_node(^"Player") as CharacterBody3D
	var arena: Node = piece.get_node(^"Arena")
	# stand on the arena floor, a quarter of the way in from a corner, with the arena running
	var at: Vector3 = piece.global_position + Vector3(-5.0, 0.1, 7.0)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = at
	await tree.physics_frame
	await tree.physics_frame
	var spot: Variant = helper.call(&"find_spot", player, [])
	if spot == null:
		fail("%s: no place to drop health beside the player at %s" % [arena_name, str(at)])
		return
	var away: float = (spot as Vector3).distance_to(at)
	if away < 2.5 or away > 7.5 or absf((spot as Vector3).y - at.y) > 0.7:
		fail("%s: emergency health lands %.1f m away at %s" % [arena_name, away, str(spot)])
	arena.set("_state", 1) # Arena.State.ACTIVE
	events.emit_signal(&"player_damaged", 10.0, 60.0, null)
	await tree.process_frame
	if helper.get_child_count() != 0:
		fail("%s: a drop at 60 health" % arena_name)
	events.emit_signal(&"player_damaged", 10.0, 20.0, null)
	events.emit_signal(&"player_damaged", 10.0, 10.0, null)
	await tree.process_frame
	await tree.process_frame
	if helper.get_child_count() != 1:
		fail("%s: expected exactly one emergency drop, got %d" % [arena_name, helper.get_child_count()])
	events.emit_signal(&"player_respawned")
	arena.set("_state", 0)
	await tree.process_frame
