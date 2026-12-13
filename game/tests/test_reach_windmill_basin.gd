extends RefCounted
## #1977: Windmill Basin (Level 1 A2) in the assembled level. The real player cannot leave it (chained satchel
## jumps cleared the 13 m walls), walkable-through props are solid, and no prop clips or hangs over geometry.
## Positions are the arena's own (local) space.

const LEVEL := "res://levels/level1/level_1.tscn"
## [name, start, way the player holds]: every side of the basin, the exit corridor, the highest perches.
const BOUNDARY: Array = [
	["west dune", Vector3(-13, 2.4, 2), Vector3(-1, 0, 0)],
	["east floor", Vector3(13, 0, 8), Vector3(1, 0, 0)],
	["east dune", Vector3(13, 2.4, -1), Vector3(1, 0, 0)],
	["north wall", Vector3(-7, 0, -11), Vector3(0, 0, -1)],
	["south wall", Vector3(7, 0, 11), Vector3(0, 0, 1)],
	["north-west chamfer", Vector3(-10, 0, -9), Vector3(-0.707, 0, -0.707)],
	["south-east chamfer", Vector3(10, 0, 9), Vector3(0.707, 0, 0.707)],
	["pylon base", Vector3(0, 2.2, 1.8), Vector3(1, 0, 0)],
	["west chute roof", Vector3(-15, 5.5, -1.2), Vector3(-1, 0, 0)],
	["exit corridor, south-west side", Vector3(16, 0, -14), Vector3(-0.707, 0, -0.707)],
	["exit corridor, north-east side", Vector3(16, 0, -14), Vector3(0.707, 0, 0.707)],
]
## [name, centre of the pile at its floor, clear spot to walk at it from] of the knee-high rubble that was walk-through.
const RUBBLE: Array = [
	["debris by the pylon", Vector3(2.8, 0, -1.7), Vector3(2.8, 0, -4.0)], ["debris west", Vector3(-13.3, 0, 8.5), Vector3(-13.6, 0, 6.2)],
	["debris east", Vector3(13.1, 0, 8.6), Vector3(13.6, 0, 6.4)], ["debris north", Vector3(4.6, 0, -13.0), Vector3(4.6, 0, -10.8)],
	["debris on the east deck", Vector3(15.0, 2.4, 4.1), Vector3(12.8, 2.4, 4.1)], ["rubble north-west", Vector3(-9.4, 0, -12.9), Vector3(-9.4, 0, -10.6)],
	["rubble south-west", Vector3(-8.6, 0, 13.0), Vector3(-6.4, 0, 11.5)], ["rubble south-east", Vector3(9.6, 0, 12.7), Vector3(9.6, 0, 10.6)],
]
## [name, pipe centre, where the player starts] of the walk-through pipe drops.
const PIPES: Array = [
	["north pipe drop", Vector3(-4.6, 0, -13.73), Vector3(-4.6, 0, -11.5)],
	["south-west pipe drop", Vector3(-13.85, 0, 8.75), Vector3(-12.3, 0, 7.2)],
	["south-east pipe drop", Vector3(13.85, 0, 8.75), Vector3(12.3, 0, 7.2)],
]

var _failed: Array[String] = []
var _origin: Vector3 = Vector3.ZERO
var _level: Node3D = null
var _player: CharacterBody3D = null


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_player_cannot_leave_the_basin() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await _open(tree)
	var satchel: Node = _player.get_node("Abilities/Satchel")
	# not unlock(): that opens the ITEM OBTAINED card (#1957), which pauses the tree until a key is pressed
	(_player.get_node("ToolUnlocks") as ToolUnlocks).start_with(ToolUnlocks.ALL)
	var camera: Camera3D = _player.get_node("Camera")
	for attempt: Array in BOUNDARY:
		await _place(tree, attempt[1])
		var way: Vector3 = attempt[2]
		_player.rotation.y = atan2(-way.x, -way.z)
		satchel.set_satchel_count(3)
		var apex: float = 0.0
		var lowest: float = 0.0
		Input.action_press(&"jump")
		for i: int in 3:
			await tree.physics_frame
		Input.action_release(&"jump")
		# every satchel the player can carry, one after another, holding towards the wall
		for shot: int in 3:
			camera.rotation.x = deg_to_rad(-89.0)
			satchel._cooldown_left = 0.0
			satchel.throw_charge()
			for i: int in 11:
				await tree.physics_frame
			satchel.detonate()
			Input.action_press(&"move_forward")
			for i: int in 45:
				await tree.physics_frame
				apex = maxf(apex, _local().y)
				if _player.velocity.y <= 0.0 and i > 10:
					break
		for i: int in 240:
			await tree.physics_frame
			lowest = minf(lowest, _local().y)
			if _local().y < -5.0:
				break
		Input.action_release(&"move_forward")
		var end: Vector3 = _local()
		if apex < 9.0 and attempt[0] != "pylon base":
			fail("%s: the satchel jumps did not lift the player (apex %.1f), the attempt proves nothing" % [attempt[0], apex])
		# Inside: the basin, its exit corridor, or back through the open entry gate (z up to 33, the Cistern's way out).
		if lowest < -1.0 or end.x < -16.5 or end.x > 22.0 or end.z < -21.0 or end.z > 33.0:
			fail("%s: got out of bounds, ended at %s (apex %.1f, lowest %.1f)" % [attempt[0], end.snappedf(0.1), apex, lowest])
	_close(tree)


func test_rubble_is_solid_and_walkable() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await _open(tree)
	for pile: Array in RUBBLE:
		var centre: Vector3 = pile[1]
		await _place(tree, centre + Vector3(0, 0.5, 0))
		var stood: float = _local().y - centre.y
		if stood < 0.2:
			fail("%s at %s: the player stands %.2f m over its floor, walking through the rubble" % [pile[0], centre, stood])
		# up and over: a mound is never a lip that stops a walking player
		await _place(tree, pile[2])
		var closest: float = await _walk_at(tree, centre, 90)
		if closest > 0.35:
			fail("%s at %s: a walking player stops %.2f m short of it" % [pile[0], centre, closest])
	_close(tree)


func test_pipe_drops_are_solid() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await _open(tree)
	for pipe: Array in PIPES:
		await _place(tree, pipe[2])
		var closest: float = await _walk_at(tree, pipe[1], 90)
		if closest < 0.55:
			fail("%s: the player walks into the pipe, %.2f m from its middle" % [pipe[0], closest])
	_close(tree)


func test_props_stand_clear_of_the_ramp_and_on_the_deck() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await _open(tree)
	var arena: Node3D = _level.get_node("A2WindmillBasin")
	var crate: CollisionShape3D = arena.get_node("Geometry/CoverCrates/Stack2").find_children("*", "CollisionShape3D", true, false)[0]
	var box := BoxShape3D.new()
	box.size = (crate.shape as BoxShape3D).size - Vector3.ONE * 0.08
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = crate.global_transform
	query.exclude = [(crate.get_parent() as CollisionObject3D).get_rid()]
	for hit: Dictionary in _level.get_world_3d().direct_space_state.intersect_shape(query, 8):
		fail("cover crate Stack2 is inside %s" % (hit["collider"] as Node).name)
	for mesh: Node in arena.get_node("Dressing/Debris/Pile9").find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		if mi.mesh == null or str(mi.get_path()).contains("InkHull"):
			continue
		var bounds: AABB = mi.global_transform * mi.mesh.get_aabb()
		var edge: float = bounds.end.z - _origin.z
		if edge > 5.25:
			fail("debris Pile9 hangs %.2f m over the east deck's edge (z 5.2)" % (edge - 5.2))
	_close(tree)


func _open(tree: SceneTree) -> void:
	_level = (load(LEVEL) as PackedScene).instantiate() as Node3D
	tree.root.add_child(_level)
	for i: int in 8:
		await tree.physics_frame
	var arena: Node3D = _level.get_node("A2WindmillBasin")
	_origin = arena.global_position
	(arena.get_node("Arena/TriggerVolume") as Area3D).monitoring = false
	_player = _level.get_node("Player")
	await _place(tree, Vector3(0, 0, 5))
	# the state after the fight: both inner doors open
	(arena.get_node("NorthBreachShutter") as ArenaDoor).unlock()
	(arena.get_node("Arena/Doors/ExitDoor") as ArenaDoor).unlock()
	for i: int in 150:
		await tree.physics_frame


func _close(tree: SceneTree) -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	tree.root.remove_child(_level)
	_level.free()


func _local() -> Vector3:
	return _player.global_position - _origin


func _place(tree: SceneTree, at: Vector3) -> void:
	_player.get_node("Health").set("is_dead", false)
	_player.input_enabled = true
	_player.motion_locked = false
	_player.global_position = _origin + at + Vector3(0, 0.1, 0)
	_player.velocity = Vector3.ZERO
	for i: int in 30:
		await tree.physics_frame


## Holds forward towards `target` and returns how close (flat) the player got to it.
func _walk_at(tree: SceneTree, target: Vector3, frames: int) -> float:
	var to: Vector3 = target - _local()
	_player.rotation.y = atan2(-to.x, -to.z)
	Input.action_press(&"move_forward")
	var closest: float = INF
	for i: int in frames:
		await tree.physics_frame
		closest = minf(closest, Vector2(target.x - _local().x, target.z - _local().z).length())
	Input.action_release(&"move_forward")
	return closest
