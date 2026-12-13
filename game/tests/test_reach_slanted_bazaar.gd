extends RefCounted
## #1983: the Slanted Bazaar holds the player. The real player tries to get out with a jump and satchels thrown at
## its own feet (the piece alone and inside Level 2), what is drawn at walking height is solid (shanty stalls and
## awning posts, bridge rails, cart shafts, the torn bus panel, the wall stacks), and no prop stands inside another.
## Positions are in the street's own frame: the piece's space tilted with the street slab.

const ALONE := "res://levels/level3/l3_a1_slanted_bazaar.tscn"
const IN_LEVEL := "res://levels/level2/level_2.tscn"
## Nobody gets above this (piece space): the walls' tops.
const TOP_Y := 17.6
## [name, feet, direction to drift in once above the walls]
const ATTEMPTS: Array = [
	["west tower roof, up the street", Vector3(-9, 6.8, 19), Vector3(0, 0, 1)],
	["east tower roof, up the street", Vector3(9, 6.8, 19), Vector3(0, 0, 1)],
	["top of the street, west corner", Vector3(-3.2, 0.1, 20.5), Vector3(-0.4, 0, 1)],
	["entry alcove, west wall", Vector3(0, 3.6, 25), Vector3(-1, 0, 0.3)],
	["south-west roof, down the street", Vector3(-9.5, 4.6, -16), Vector3(0, 0, -1)],
	["south-east roof, down the street", Vector3(6.5, 4.6, -15), Vector3(0, 0, -1)],
	["south bridge, over the exit", Vector3(0, 4.6, -14), Vector3(0, 0, -1)],
	["bottom of the street, east corner", Vector3(2.6, 0.1, -19), Vector3(1, 0, -1)],
	["east perch, down the street", Vector3(10, 6.8, -18), Vector3(0, 0, -1)],
	["west perch, down the street", Vector3(-11, 6.8, -19), Vector3(0.3, 0, -1)],
	["east roof, east wall", Vector3(11, 4.6, 7), Vector3(1, 0, 0)],
	["west tower roof, west wall", Vector3(-11, 6.8, 16), Vector3(-1, 0, 0)],
]
## Drawn solid: [name, street-frame point inside it].
const DRAWN: Array = [
	["west wall stacks over the south perch", Vector3(-12.5, 7.8, -20)],
	["east wall stacks over the roofs", Vector3(12.5, 9.8, 12)],
	["end-wall stacks on the south-east roof", Vector3(10.5, 5.3, -21.5)],
]
## Shanty fronts: [facade path, [point in facade space: x along the wall, y up, z out from it]].
const STALL_B: Array = [Vector3(0.1, 0.8, 0.5), Vector3(-1.7, 1.0, 1.5), Vector3(1.7, 1.0, 1.5)]
const FRONT_A: Array = [Vector3(-1.6, 1.2, 1.1), Vector3(1.6, 1.2, 1.1), Vector3(-0.3, 0.8, 0.45)]
const FRONT_C: Array = [Vector3(1.2, 0.8, 0.4)]
const FACADES: Dictionary = {
	"Shanty_Wa/Facade0": FRONT_A, "Shanty_Wa/Facade1": FRONT_C, "Shanty_Wa/Facade2": FRONT_A,
	"Shanty_Wa/Facade3": FRONT_C, "Shanty_Wa/Facade4": FRONT_A, "Shanty_Wb/Facade0": FRONT_A,
	"Shanty_WT/Facade0": STALL_B, "Shanty_WT/Facade1": FRONT_C, "Shanty_WT/Facade2": STALL_B,
	"Shanty_Ea/Facade0": FRONT_A, "Shanty_Ea/Facade1": FRONT_C, "Shanty_Ea/Facade2": FRONT_A,
	"Shanty_Ea/Facade3": FRONT_A, "Shanty_Eb/Facade0": FRONT_C, "Shanty_Eb/Facade1": STALL_B,
	"Shanty_ET/Facade0": STALL_B, "Shanty_ET/Facade1": STALL_B, "Shanty_ET/Facade2": STALL_B,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_satchel_climb_leaves_the_bazaar_alone() -> void:
	await _try_all(ALONE, ".")


func test_no_satchel_climb_leaves_the_bazaar_in_level_2() -> void:
	await _try_all(IN_LEVEL, "A1SlantedBazaar")


## Satchels thrown from where each grapple point drops the player (outwards, then along the street), and from the
## open wall feet half way up it.
func test_no_satchel_climb_leaves_from_the_grapple_points_or_wall_feet() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, ALONE)
	var player := scene.get_node("Player") as Player
	_give_tools(player)
	var inv: Transform3D = _frame(scene).affine_inverse()
	var tries: Array = [
		["west wall foot", Vector3(-3.0, 0.1, 1.0), Vector3(-1, 0, 0)],
		["east wall foot", Vector3(3.0, 0.1, 1.0), Vector3(1, 0, 0)],
	]
	for point: Node in scene.get_node("GrapplePoints").get_children():
		var at: Vector3 = inv * (point as Node3D).global_position
		tries.append(["%s, outwards" % point.name, at, Vector3(signf(at.x), 0, 0)])
		tries.append(["%s, along the street" % point.name, at, Vector3(0, 0, signf(at.z))])
	for attempt: Array in tries:
		var found: String = await _climb(tree, player, scene, attempt[1], attempt[2])
		if not found.is_empty():
			fail("%s: %s" % [attempt[0], found])
	_free(tree, scene)


func test_what_is_drawn_at_walking_height_is_solid() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, ALONE)
	var frame: Transform3D = _frame(scene)
	var hollow: Array[String] = []
	for spot: Array in DRAWN:
		if not _solid(scene, frame * (spot[1] as Vector3)):
			hollow.append(spot[0])
	for path: String in FACADES:
		var facade: Node3D = scene.get_node("Geometry/Buildings/" + path) as Node3D
		for p: Vector3 in FACADES[path]:
			# the facade is stretched along the wall: x scales with it, height and depth do not
			if not _solid(scene, facade.global_transform * p):
				hollow.append("%s at %s" % [path, str(p)])
	for name: String in ["StallScreen_R1", "StallScreen_R2", "StallScreen_R3"]:
		var screen: Node3D = scene.get_node("Geometry/Cover/%s/Shell" % name) as Node3D
		for x: float in [-1.9, 1.9]:
			if not _solid(scene, screen.global_transform * Vector3(x, 0.8, -2.3)):
				hollow.append("%s back post x %.1f" % [name, x])
	var hull: Node3D = scene.get_node("Geometry/BusHulls/BusHull_1") as Node3D
	if not _solid(scene, hull.global_transform * Vector3(1.25, 0.2, -6.0)):
		hollow.append("torn panel behind BusHull_1")
	for i: int in range(1, 5):
		var cart: Node3D = scene.get_node("Props/MarketCarts/MarketCart_HalfPacked_%d" % i) as Node3D
		if not _solid(scene, cart.global_transform * Vector3(-1.35, 0.7, 0.0)):
			hollow.append("cart %d shafts" % i)
	if not hollow.is_empty():
		fail("%d drawn things can be walked through: %s" % [hollow.size(), ", ".join(hollow)])
	_free(tree, scene)


## A walker stops at a shanty stall, and at the rope rail of a bridge instead of walking off its side.
func test_the_player_stops_at_stalls_and_rails() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, ALONE)
	var player := scene.get_node("Player") as Player
	var frame: Transform3D = _frame(scene)
	for side: float in [-1.0, 1.0]:
		var z: float = 20.17 if side < 0 else 12.83
		var at: Vector3 = await _walk(tree, player, frame * Vector3(side * 2.0, 0.05, z), Vector3(side, 0, 0), 50)
		var x: float = absf((frame.affine_inverse() * at).x)
		if x > 4.0:
			fail("walked into the shanty stall at z %.1f: reached |x| %.2f" % [z, x])
	for bridge: Array in [[4.55, -14.1, -1.0], [4.55, 8.0, 1.0]]:
		var from := Vector3(1.0, bridge[0] + 0.05, bridge[1])
		var at: Vector3 = await _walk(tree, player, frame * from, Vector3(0, 0, bridge[2]), 45)
		if (frame.affine_inverse() * at).y < 4.0:
			fail("walked off the side of the bridge at z %.1f through its rail" % bridge[1])
	_free(tree, scene)


func test_no_prop_stands_inside_another() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, ALONE)
	var inv: Transform3D = _frame(scene).affine_inverse()
	# the drawn stalls, goods and posts, as boxes in the street frame
	var fronts: Array = []
	for path: String in FACADES:
		var facade: Node3D = scene.get_node("Geometry/Buildings/" + path) as Node3D
		var parts: Array = [AABB(Vector3(-1.5, 0.1, 0.0), Vector3(3.2, 1.6, 0.8))] if FACADES[path] == STALL_B else []
		for p: Vector3 in FACADES[path]:
			parts.append(AABB(Vector3(p.x - 0.08, 0.1, p.z - 0.08), Vector3(0.16, p.y, 0.16)))
		for part: AABB in parts:
			fronts.append([path, inv * facade.global_transform * part])
	var props: Array = scene.get_node("Props/MarketCarts").get_children()
	props.append_array(scene.get_node("Props/BazaarDressing").get_children())
	for prop: Node in props:
		var box: AABB = _drawn_box(prop, inv)
		for front: Array in fronts:
			if box.intersects(front[1]):
				fail("%s stands inside %s" % [prop.name, front[0]])
				break
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for cart: Node in scene.get_node("Props/MarketCarts").get_children():
		var bed := cart.get_node("Bed") as CSGBox3D
		var shape := BoxShape3D.new()
		shape.size = bed.size - Vector3(0.1, 0.3, 0.1)  # clear of the floor under it
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = bed.global_transform
		query.collision_mask = 1
		for hit: Dictionary in space.intersect_shape(query, 8):
			var other := hit["collider"] as Node
			if String(other.name).begins_with("BusHull"):
				fail("%s stands inside %s" % [cart.name, other.name])
	# nothing hung on a wall pokes into the mouth of a spawn gate
	var mouths: Array = []
	for chute: Node in scene.get_node("Arena/SpawnPoints").get_children():
		if String(chute.name).contains("roof"):
			var at: Vector3 = inv * (chute as Node3D).global_position
			mouths.append([chute.name, AABB(at + Vector3(-1.0, 0.1, -0.9), Vector3(2.0, 2.0, 1.8))])
	for wall: String in ["BottomEndWall_W", "BottomEndWall_E"]:
		for hung: Node in scene.get_node("Geometry/Walls/" + wall).get_children():
			if hung.get(&"glb_path") == null or String(hung.name).begins_with("WreckBillboard"):
				continue
			var box: AABB = _drawn_box(hung, inv)
			for mouth: Array in mouths:
				if box.intersects(mouth[1]):
					fail("%s/%s is inside the gate %s" % [wall, hung.name, mouth[0]])
	_free(tree, scene)


func _drawn_box(node: Node, inv: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	for n: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or String(mi.name).contains("Ink"):
			continue
		var box: AABB = inv * mi.global_transform * mi.mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


## Street frame -> world.
func _frame(piece: Node3D) -> Transform3D:
	var slab := piece.get_node("Geometry/Street/StreetSlab") as Node3D
	return Transform3D(slab.global_basis, piece.global_position)


func _solid(scene: Node3D, at: Vector3) -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = at
	query.collision_mask = 1
	return not scene.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()


func _walk(tree: SceneTree, player: Player, from: Vector3, heading: Vector3, frames: int) -> Vector3:
	await _place(tree, player, from)
	player.rotation.y = atan2(-heading.x, -heading.z)
	Input.action_press(&"move_forward")
	for i: int in frames:
		await tree.physics_frame
	Input.action_release(&"move_forward")
	return player.global_position


func _try_all(path: String, piece_path: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, path)
	var piece := scene.get_node(piece_path) as Node3D
	var player := scene.get_node("Player") as Player
	_give_tools(player)
	for attempt: Array in ATTEMPTS:
		var found: String = await _climb(tree, player, piece, attempt[1], attempt[2])
		if not found.is_empty():
			fail("%s: %s" % [attempt[0], found])
	_free(tree, scene)


func _give_tools(player: Player) -> void:
	var unlocks: Node = player.get_node_or_null("ToolUnlocks")
	if unlocks != null:
		var tools: Array[StringName] = [&"grapple", &"satchel"]
		unlocks.call(&"start_with", tools)


## Jump, then throw and set off every satchel underfoot, drifting along `drift` once high. Empty when the player
## stayed inside, else where (street frame) it got to.
func _climb(tree: SceneTree, player: Player, piece: Node3D, from: Vector3, drift: Vector3) -> String:
	var frame: Transform3D = _frame(piece)
	var satchel: Node = player.get_node("Abilities/Satchel")
	satchel.call(&"clear_live_charge")
	satchel.call(&"set_satchel_count", Tune.data.satchel_max)
	await _place(tree, player, frame * from)
	player.rotation.y = atan2(-drift.x, -drift.z)
	player.look(Vector2(0, -180))  # clamped: straight down
	Input.action_press(&"jump")
	await tree.physics_frame
	Input.action_release(&"jump")
	var top: float = from.y
	var out := ""
	var fuse: int = -1
	var thrown: int = 0
	for tick: int in 600:
		await tree.physics_frame
		var at: Vector3 = frame.affine_inverse() * player.global_position
		top = maxf(top, at.y)
		# drift only once high, so the walls below are not what stops the climb
		if at.y > 9.0 or (from.y > 3.0 and tick > 25):
			Input.action_press(&"move_forward")
		var behind_top: bool = at.z > 23.0 and (absf(at.x) > 2.8 or at.z > 28.6)
		var behind_bottom: bool = at.z < -23.0 and (absf(at.x) > 2.2 or at.y > 5.0)
		if absf(at.x) > 13.2 or behind_top or behind_bottom or at.y < -3.0 or player.global_position.y - piece.global_position.y > TOP_Y:
			out = "got out to %s (highest %.1f)" % [str(at.snappedf(0.1)), top]
			break  # before the fall kills the player: the next attempt teleports it back
		if fuse < 0 and player.velocity.y < 6.0 and tick > 5:
			if satchel.call(&"throw_charge"):
				fuse = 9
				thrown += 1
		elif fuse > 0:
			fuse -= 1
		elif fuse == 0:
			satchel.call(&"detonate")
			fuse = -1
		if tick > 60 and player.is_on_floor() and satchel.call(&"get_satchel_count") == 0 and fuse < 0:
			break
	Input.action_release(&"move_forward")
	satchel.call(&"clear_live_charge")
	if thrown == 0 and out.is_empty():
		return "threw no satchel, the climb was not tried"
	return out


func _place(tree: SceneTree, player: Player, feet: Vector3) -> void:
	Input.action_release(&"move_forward")
	player.global_position = feet + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	for i: int in 30:
		await tree.physics_frame


func _load(tree: SceneTree, path: String) -> Node3D:
	var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	# No waves: only the geometry is under test.
	var none: Array[ArenaWave] = []
	for n: Node in scene.find_children("*", "Node", true, false):
		if n is Arena:
			(n as Arena).waves = none
	tree.root.add_child(scene)
	for i: int in 10:
		await tree.physics_frame
	return scene


func _free(tree: SceneTree, scene: Node3D) -> void:
	tree.root.remove_child(scene)
	scene.free()
