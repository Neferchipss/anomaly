extends RefCounted
## Task #1984, point 3: from anywhere the player can stand in the sealed boss hall there is a wall, a roof
## and a floor in every direction (no way out of bounds), and no spot holds the player's capsule fast.
## Measured with physics queries on the assembled boss stage, entry shutter shut, as in the fight.

const BOSS_STAGE_PATH := "res://levels/boss/boss_stage.tscn"
## Inner radius of the hall's wall.
const WALL_RADIUS_M := 28.0
## Grid spacing of the standing spots checked.
const STEP_M := 0.5
const SCAN_RADIUS_M := 31.0
## Nothing of the hall is further away than this, so a ray that gets here has left it.
const RAY_M := 90.0
## A spot is left by a step this long in one of 8 directions, on the ground or at jump height.
const ESCAPE_M := 0.6
const JUMP_M := 1.1
const EYE_M := 1.6
const WORLD_MASK := 1

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_sealed_hall_has_no_way_out_and_no_spot_traps_the_player() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: Node3D = (load(BOSS_STAGE_PATH) as PackedScene).instantiate()
	tree.root.add_child(stage)
	(stage.get_node(^"BossHall") as BossHeartStage).seal_entry(true)
	for _i: int in 4:
		await tree.physics_frame
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	var player: CharacterBody3D = stage.get_node(^"BossHall/Player")
	var shape_node: CollisionShape3D = null
	for child: Node in player.get_children():
		if child is CollisionShape3D:
			shape_node = child as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape_node.shape
	query.collision_mask = WORLD_MASK
	query.exclude = [player.get_rid()]

	var spots: Array[Vector3] = []
	var trapped: Array[Vector3] = []
	var n: int = int(SCAN_RADIUS_M / STEP_M)
	for ix: int in range(-n, n + 1):
		for iz: int in range(-n, n + 1):
			var x: float = float(ix) * STEP_M
			var z: float = float(iz) * STEP_M
			if Vector2(x, z).length() > SCAN_RADIUS_M:
				continue
			# every floor under this spot, from the roof down
			var y: float = 21.0
			for _i: int in 12:
				var hit: Dictionary = _ray(space, Vector3(x, y, z), Vector3(x, -3.0, z))
				if hit.is_empty():
					break
				var at: Vector3 = hit["position"]
				y = at.y - 0.3
				if (hit["normal"] as Vector3).y < 0.7:
					continue
				var center: Vector3 = at + Vector3.UP * 0.08 + shape_node.position
				if not _fits(space, query, center):
					continue
				spots.append(at)
				if not _can_leave(space, query, center):
					trapped.append(at)
	print("[hall-reach] %d standing spots checked, %d trap the player" % [spots.size(), trapped.size()])
	if spots.size() < 1000:
		fail("only %d standing spots found: the scan did not see the hall" % spots.size())
	if not trapped.is_empty():
		fail("%d spots trap the player, first: %s" % [trapped.size(), str(trapped.slice(0, 8))])

	var dirs: Array[Vector3] = [Vector3.UP, Vector3.DOWN]
	for i: int in 24:
		dirs.append(Vector3(cos(TAU * float(i) / 24.0), 0.0, sin(TAU * float(i) / 24.0)))
	var leaks: Array[String] = []
	var rays: int = 0
	for s: int in range(0, spots.size(), 7):
		# the scan also finds the tops of the shell's outside; the wall is at 28 m and anything that could
		# get a player past it shows as a leak from a spot inside
		if Vector2(spots[s].x, spots[s].z).length() > WALL_RADIUS_M:
			continue
		for lift: float in [EYE_M, EYE_M + JUMP_M]:
			var eye: Vector3 = spots[s] + Vector3.UP * lift
			for dir: Vector3 in dirs:
				rays += 1
				if _ray(space, eye, eye + dir * RAY_M).is_empty():
					leaks.append("%s toward %s" % [str(eye), str(dir)])
	print("[hall-reach] %d rays from those spots, %d leave the hall" % [rays, leaks.size()])
	if not leaks.is_empty():
		fail("%d rays leave the hall, first: %s" % [leaks.size(), str(leaks.slice(0, 8))])
	tree.root.remove_child(stage)
	stage.free()


func _fits(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, center: Vector3) -> bool:
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.motion = Vector3.ZERO
	return space.intersect_shape(query, 1).is_empty()


func _can_leave(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, center: Vector3) -> bool:
	for lift: float in [0.0, 0.4, JUMP_M]:
		var from: Vector3 = center + Vector3.UP * lift
		if lift > 0.0 and not _fits(space, query, from):
			continue
		for i: int in 8:
			var a: float = TAU * float(i) / 8.0
			query.transform = Transform3D(Basis.IDENTITY, from)
			query.motion = Vector3(cos(a), 0.0, sin(a)) * ESCAPE_M
			if space.cast_motion(query)[0] >= 0.99:
				return true
	return false


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)
	query.hit_back_faces = true
	return space.intersect_ray(query)
