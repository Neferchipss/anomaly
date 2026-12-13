extends RefCounted
## #1980: the Furnace Foundry holds the player. The real player walks, jumps and is blasted at every boundary and
## never leaves the hall; the faults found in the playtest sweep stay fixed: the 1 m lips at both ends of the entry
## alcove, Breach Intake props drawn through the hall, props and exit lamps standing in spawn chute mouths, and
## exit lamps the player could walk through. Coordinates are Foundry-local unless said otherwise.

const ASSEMBLED := "res://levels/level5/level_5.tscn"
const ALONE := "res://levels/level5/l5_a1_furnace_foundry.tscn"
const OFF := Vector3(0.0, -22.0, -258.4)  # the Foundry inside level_5
## Inside of the hall and its entry alcove, down to just under the pit floor.
const HALL := AABB(Vector3(-21.0, -3.9, -18.0), Vector3(42.0, 18.9, 48.35))

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_entry_alcove_walks_into_the_hall_and_back_without_a_jump() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree, ASSEMBLED)
	var player := level.get_node("Player") as Player
	var p: Vector3 = await _drive(tree, player, OFF + Vector3(0.0, 5.05, 24.0), Vector3(0, 0, -1), 49, false)
	p -= OFF
	if p.z > 16.8 or p.y < 5.9:
		fail("walking from the alcove stops at %s, the south ring lip is in the way" % str(p))
	p = await _drive(tree, player, OFF + Vector3(0.0, 5.05, 25.0), Vector3(0, 0, 1), 80, false)
	p -= OFF
	if p.z < 31.0 or p.y < 5.9:
		fail("walking back to the Intake deck stops at %s" % str(p))
	_free(tree, level)


func test_no_intake_geometry_inside_the_hall() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree, ASSEMBLED)
	var bad: Array[String] = []
	for n: Node in level.get_node("C5AIntake").find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		box.position -= OFF
		if box.intersects(HALL):
			bad.append("%s %s" % [level.get_path_to(mi), str(box)])
	if not bad.is_empty():
		fail("%d Intake meshes poke into the Foundry, e.g. %s" % [bad.size(), bad.slice(0, 3)])
	_free(tree, level)


func test_props_and_lamps_clear_of_the_spawn_chutes_and_lamps_solid() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree, ASSEMBLED)
	var chutes: Array = []
	for chute: Node in level.get_node("A1Foundry/Arena/SpawnPoints").get_children():
		var box := AABB()
		var first := true
		for n: Node in chute.find_children("*", "CollisionShape3D", true, false):
			var cs := n as CollisionShape3D
			var b: AABB = cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
			box = b if first else box.merge(b)
			first = false
		# the mouth: what comes out needs a metre of floor in front of the casing
		var forward: Vector3 = -(chute as Node3D).global_basis.z.normalized()
		chutes.append([chute.name, box.merge(AABB(box.position + forward, box.size))])
	for vent: String in ["Vent_NorthWest", "Vent_NorthEast"]:
		var at: Vector3 = (level.get_node("A1Foundry/" + vent) as Node3D).global_position
		chutes.append([vent, AABB(at - Vector3(1.5, 0.0, 1.5), Vector3(3.0, 1.0, 3.0))])
	var props: Array = []
	for name: String in ["M06_FoundryDrum", "M07_FoundryCrate"]:
		var at: Vector3 = (level.get_node("L5Ledger/Breakables/" + name) as Node3D).global_position
		props.append([name, AABB(at - Vector3(0.45, 0.0, 0.45), Vector3(0.9, 0.9, 0.9))])
	var lamps: Array = level.get_node("A1Foundry/ExitLamps").get_children()
	for lamp: Node in lamps:
		var at: Vector3 = (lamp as Node3D).global_position
		props.append([lamp.name, AABB(at - Vector3(0.12, 0.5, 0.12), Vector3(0.24, 1.0, 0.24))])
	for prop: Array in props:
		for chute: Array in chutes:
			if (prop[1] as AABB).intersects(chute[1] as AABB):
				fail("%s stands in the way of %s" % [prop[0], chute[0]])
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	# nothing but the floor and its own blocker where a lamp stands (a ramp, a chute, cover)
	var post := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.24, 0.9, 0.24)
	post.shape = box
	post.collision_mask = 1
	var own := level.get_node_or_null("A1Foundry/LampBlockers") as CollisionObject3D
	if own != null:
		post.exclude = [own.get_rid()]
	for lamp: Node in lamps:
		var at: Vector3 = (lamp as Node3D).global_position
		post.transform = Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.05, 0.0))
		if not space.intersect_shape(post, 1).is_empty():
			fail("%s stands inside something solid" % lamp.name)
	for lamp: Node in lamps:
		var at: Vector3 = (lamp as Node3D).global_position
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(1.0, 0.0, 0.0), at, 1)
		if space.intersect_ray(q).is_empty():
			fail("%s can be walked through" % lamp.name)
	_free(tree, level)


## [name, feet position, heading, jumping and blasting]
func test_thirteen_boundary_attempts_never_leave_the_hall() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree, ALONE)
	var player := level.get_node("Player") as Player
	var attempts: Array = [
		["floor west", Vector3(-19, 0.1, 8), Vector3(-1, 0, 0)],
		["floor east", Vector3(19, 0.1, -8), Vector3(1, 0, 0)],
		["outer ring north", Vector3(0, 6.1, -16.3), Vector3(0, 0, -1)],
		["outer ring south", Vector3(6, 6.1, 16.3), Vector3(0, 0, 1)],
		["outer ring west", Vector3(-19.3, 6.1, 0), Vector3(-1, 0, 0)],
		["ledge south-west", Vector3(-12.5, 6.6, 13.2), Vector3(0, 0, 1)],
		["chute roof", Vector3(-19.8, 3.2, -12), Vector3(-1, 0, 0)],
		["kite chute roof", Vector3(14, 12.1, -16.6), Vector3(1, 0, -1)],
		["truss top by the wall", Vector3(19.5, 14.3, 5), Vector3(1, 0, 0)],
		["east hook swing", Vector3(18, 10.0, 5), Vector3(1, 0, 0.3)],
		["exit shutter", Vector3(-15, 0.1, -15.5), Vector3(0, 0, -1)],
		["alcove back", Vector3(0, 5.1, 28), Vector3(0.4, 0, 1)],
		["alcove side slit", Vector3(0, 5.1, 25), Vector3(1, 0, 0)],
	]
	for a: Array in attempts:
		var p: Vector3 = await _drive(tree, player, a[1], (a[2] as Vector3).normalized(), 90, true)
		if not HALL.has_point(p + Vector3(0.0, 0.1, 0.0)):
			fail("%s: the player got out, to %s" % [a[0], str(p)])
	# No trap in the pit: the ramp leads out, and so does the space under it.
	var up: Vector3 = await _drive(tree, player, Vector3(-2, -2.9, 0.8), Vector3(-1, 0, 0), 90, false)
	if up.y < -0.1:
		fail("the pit's west ramp does not lead out, stopped at %s" % str(up))
	var under: Vector3 = await _drive(tree, player, Vector3(-8.3, -2.9, 0.0), Vector3(0, 0, 1), 60, false)
	if under.z < 2.0:
		fail("stuck under the pit ramp at %s" % str(under))
	_free(tree, level)


## Puts the player at `from` and holds forward along `heading` for `frames` physics frames. With `wild` it also jumps
## over and over and starts with a satchel-sized blast that way.
func _drive(tree: SceneTree, player: Player, from: Vector3, heading: Vector3, frames: int, wild: bool) -> Vector3:
	player.global_position = from
	player.velocity = Vector3.ZERO
	player.rotation.y = atan2(-heading.x, -heading.z)
	await tree.physics_frame
	if wild:
		var tune := Tune.data
		player.launch(heading * 8.0 + Vector3.UP * sqrt(2.0 * tune.player_gravity_mps2 * 8.0), &"blast")
	Input.action_press(&"move_forward")
	for i: int in frames:
		if wild and i % 20 == 10:
			Input.action_press(&"jump")
		elif wild and i % 20 == 12:
			Input.action_release(&"jump")
		await tree.physics_frame
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	return player.global_position


func _load(tree: SceneTree, path: String) -> Node3D:
	var level: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	# No waves: only the geometry is under test.
	var trigger: Node = level.find_child("TriggerVolume", true, false)
	if trigger != null:
		(trigger as Area3D).monitoring = false
	for i: int in 6:
		await tree.physics_frame
	return level


func _free(tree: SceneTree, level: Node3D) -> void:
	tree.root.remove_child(level)
	level.free()
