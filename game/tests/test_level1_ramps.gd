extends RefCounted
## #1946: the real player walks up and down every ramp of the assembled Level 1 (onboarding, Dry Cistern,
## Windmill Basin, Crusher Pit). The Rigger's Gap `MissRamp` is a fall catcher and is walked like the rest.

## Path of each ramp box in level_1. A missing path fails, so a rename cannot silently skip a ramp.
const RAMPS: Array[String] = [
	"Onboarding/Geometry/RampDown/CollisionShape3D",
	"A1DryCistern/BakedCollision/NWRampSouth", "A1DryCistern/BakedCollision/NWRampEast",
	"A1DryCistern/BakedCollision/NERampSouth", "A1DryCistern/BakedCollision/NERampWest",
	"A1DryCistern/BakedCollision/SWRampNorth", "A1DryCistern/BakedCollision/SWRampEast",
	"A1DryCistern/BakedCollision/SERampNorth", "A1DryCistern/BakedCollision/SERampWest",
	"A2WindmillBasin/BakedCollision/WestDuneRampSouth", "A2WindmillBasin/BakedCollision/WestDuneRampNorth",
	"A2WindmillBasin/BakedCollision/EastDuneRampSouth", "A2WindmillBasin/BakedCollision/EastDuneRampNorth",
	"CrusherPit/BakedCollision/RampDown_NW", "CrusherPit/BakedCollision/RampDown_NE",
	"CrusherPit/BakedCollision/RampDown_SW", "CrusherPit/BakedCollision/RampDown_SE",
	"CrusherPit/BakedCollision/RampUp_NW", "CrusherPit/BakedCollision/RampUp_SE",
	"RiggersGap/Geometry/Floors/MissRamp",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_player_walks_every_ramp_both_ways() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	# Arenas would lock doors and spawn enemies on the walker.
	for path: String in ["A1DryCistern/Arena", "A2WindmillBasin/Arena", "CrusherPit/Arena"]:
		var arena: Node = level.get_node(path)
		arena.get_parent().remove_child(arena)
		arena.free()
	tree.root.add_child(level)
	await _frames(tree, 6)
	level.set_process(false)
	for piece_name: String in Level1.PIECE_ORDER:
		var piece: Node3D = level.get_node(piece_name)
		piece.visible = true
		piece.process_mode = Node.PROCESS_MODE_INHERIT
	await _frames(tree, 4)
	var player: Player = level.get_node("Player")
	for path: String in RAMPS:
		var node: Node3D = level.get_node_or_null(path)
		if node == null:
			fail("%s is missing" % path)
			continue
		var size: Vector3 = (node as CSGBox3D).size if node is CSGBox3D else ((node as CollisionShape3D).shape as BoxShape3D).size
		var basis: Basis = node.global_basis
		var along_x: bool = absf(basis.x.y) > absf(basis.z.y)
		var up_dir: Vector3 = basis.x if along_x else basis.z
		if up_dir.y < 0.0:
			up_dir = -up_dir
		var top_mid: Vector3 = node.global_position + basis.y * size.y * 0.5
		var half: float = (size.x if along_x else size.z) * 0.5
		var flat := Vector3(up_dir.x, 0.0, up_dir.z).normalized()
		var foot: Vector3 = top_mid - up_dir * half
		var head: Vector3 = top_mid + up_dir * half
		# Start and end a capsule's width up from the foot: the trench ramp's foot meets a wall.
		var low: Vector3 = foot + up_dir * 1.2
		await _walk(tree, player, path + " up", low, head - up_dir * 0.1, flat)
		await _walk(tree, player, path + " down", head - up_dir * 0.3, low, -flat)
	tree.root.remove_child(level)
	level.free()


## The arena ramps are 0.4 m slabs: under each one there must be a solid, drawn wedge, not open air.
func test_nothing_but_wedge_under_the_arena_ramps() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	for path: String in ["Player", "A1DryCistern/Arena", "A2WindmillBasin/Arena", "CrusherPit/Arena"]:
		var victim: Node = level.get_node(path)
		victim.get_parent().remove_child(victim)
		victim.free()
	tree.root.add_child(level)
	await _frames(tree, 4)
	level.set_process(false)
	for piece_name: String in Level1.PIECE_ORDER:
		var piece: Node3D = level.get_node(piece_name)
		piece.visible = true
		piece.process_mode = Node.PROCESS_MODE_INHERIT
	await _frames(tree, 4)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var checked: int = 0
	for path: String in RAMPS:
		var node := level.get_node_or_null(path) as CollisionShape3D
		if node == null or path.begins_with("Onboarding"):
			continue
		checked += 1
		var parts: PackedStringArray = path.split("/")
		var fill: Node = level.get_node_or_null("%s/RampFills/%s" % [parts[0], parts[2]])
		if fill == null or fill.get_node_or_null("Mesh") == null:
			fail("%s has no drawn fill" % path)
			continue
		var size: Vector3 = (node.shape as BoxShape3D).size
		var floor_y: float = (fill as RampFill).floor_y + (level.get_node(parts[0]) as Node3D).global_position.y
		var under: float = node.global_position.y - size.y * 0.5 - 0.15
		var query := PhysicsPointQueryParameters3D.new()
		query.position = Vector3(node.global_position.x, (floor_y + under) * 0.5, node.global_position.z)
		if space.intersect_point(query).is_empty():
			fail("%s: open air under the ramp at %s" % [path, query.position])
	if checked != 18:
		fail("checked %d arena ramps, want 18" % checked)
	tree.root.remove_child(level)
	level.free()


func _walk(tree: SceneTree, player: Player, what: String, from: Vector3, to: Vector3, facing: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = from + Vector3.UP * 0.15
	player.global_rotation = Vector3(0.0, atan2(-facing.x, -facing.z), 0.0)
	await _frames(tree, 10)
	Input.action_press(&"move_forward")
	var best: float = INF
	for i: int in 600:
		await tree.physics_frame
		var left: float = Vector2(to.x - player.global_position.x, to.z - player.global_position.z).dot(Vector2(facing.x, facing.z))
		best = minf(best, left)
		if left <= 0.0:
			break
	Input.action_release(&"move_forward")
	await _frames(tree, 6)
	var at: Vector3 = player.global_position
	if best > 0.0:
		fail("%s: stopped %.2f m short at %s (from %s to %s)" % [what, best, at, from, to])
	elif absf(at.y - to.y) > 0.7:
		fail("%s: arrived at height %.2f, ramp end is %.2f (at %s)" % [what, at.y, to.y, at])


func _frames(tree: SceneTree, n: int) -> void:
	for i: int in n:
		await tree.physics_frame
