extends RefCounted
## #1997: the connecting stretches (Rigger's Gap in Level 1, Cable Catwalk on its own, Breach Intake and Spine
## Catwalk in Level 5). The real player tries to get out with a jump and three satchels thrown at its own feet,
## walks into the solid-looking props, falls off the spine bridge and walks out of the gap trench.
## All positions are feet positions in the piece's own space (the gap is rotated 45 degrees in Level 1).

const LEVEL_1 := "res://levels/level1/level_1.tscn"
const LEVEL_5 := "res://levels/level5/level_5.tscn"
const CABLE := "res://levels/level2/l2_c2b_cable_catwalk.tscn"
const GAP := "RiggersGap"
const INTAKE := "C5AIntake"
const SPINE := "C5BCatwalk"

## Inside faces of the walls [x min, x max, z min, z max] and the height the feet may not pass.
const GAP_BOX := Vector4(-15.2, 15.2, -158.4, -63.6)
const GAP_TOP := 20.2
const CABLE_BOX := Vector4(-12.2, 12.2, -214.5, 6.2)
const CABLE_TOP := 30.2
const INTAKE_BOX := Vector4(-15.2, 15.2, -227.8, 4.6)
const INTAKE_TOP := 40.2
## The Spine is a sealed hall: walls, and a ceiling with its underside at 41.
const SPINE_BOX := Vector4(-44.0, 44.0, -243.5, 7.0)
const SPINE_TOP := 41.0

## [name, feet, direction to drift in once high]
const GAP_CLIMBS: Array = [
	["start yard floor, west", Vector3(-13, 0, -90), Vector3(-1, 0, 0)],
	["start yard floor, east", Vector3(13, 0, -100), Vector3(1, 0, 0)],
	["rigger perch, back to the entry wall", Vector3(-6, 0.5, -74), Vector3(0, 0, 1)],
	["trench floor, west", Vector3(-12, -11, -130), Vector3(-1, 0, 0)],
	["landing, east", Vector3(12, 0, -153), Vector3(1, 0, 0)],
	["third hook, east", Vector3(13.5, 16.5, -139), Vector3(1, 0, 0)],
]
const CABLE_CLIMBS: Array = [
	["yard floor, west", Vector3(-10, 0, -30), Vector3(-1, 0, 0)],
	["yard floor, back", Vector3(0, 0, 0), Vector3(0, 0, 1)],
	["crane tower top, west", Vector3(-8, 14, -98), Vector3(-1, 0, 0)],
	["catwalk deck, east", Vector3(1.5, 15, -160), Vector3(1, 0, 0)],
	["exit landing, east", Vector3(10, 15, -196), Vector3(1, 0, 0)],
	["overlook, past the window", Vector3(0, 15, -207), Vector3(0, 0, -1)],
]
const INTAKE_CLIMBS: Array = [
	["yard floor, back over the start", Vector3(0, 0, 0), Vector3(0, 0, 1)],
	["yard floor, west", Vector3(-12, 0, -20), Vector3(-1, 0, 0)],
	["yard floor, over the breach header", Vector3(0, 0, -34), Vector3(0, 0, -1)],
	["yard floor, over the header at the west wall", Vector3(-12, 0, -34), Vector3(0, 0, -1)],
	["overlook deck, east", Vector3(12, -16, -215), Vector3(1, 0, 0)],
]

const SPINE_CLIMBS: Array = [
	["exit landing, back over the start", Vector3(0, 0, 0), Vector3(0, 0, 1)],
	["exit landing, west rail", Vector3(-13.5, 0, -15), Vector3(-1, 0, 0)],
	["terminal landing, east rail", Vector3(9.5, 6, -106), Vector3(1, 0, 0)],
	["top deck, west rail", Vector3(-6.5, 14, -214), Vector3(-1, 0, 0)],
	["top deck, far end", Vector3(0, 14, -239), Vector3(0, 0, -1)],
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_satchel_climb_leaves_the_riggers_gap() -> void:
	await _try_all(LEVEL_1, GAP, GAP_CLIMBS, GAP_BOX, GAP_TOP)


func test_no_satchel_climb_leaves_the_cable_catwalk() -> void:
	await _try_all(CABLE, ".", CABLE_CLIMBS, CABLE_BOX, CABLE_TOP)


## The yard is open to the sky: the walls, the lid and the breach header must hold, and nobody may get onto the
## roof above the descent (z < -40 above the header's top).
func test_no_satchel_climb_leaves_the_breach_intake() -> void:
	await _try_all(LEVEL_5, INTAKE, INTAKE_CLIMBS, INTAKE_BOX, INTAKE_TOP, Vector2(-41.0, 24.0))


## Already sealed before #1997: walls and ceiling stay that way. A climb that ends falling is cut short,
## before the fall reset kills the player.
func test_no_satchel_climb_leaves_the_spine_catwalk() -> void:
	await _try_all(LEVEL_5, SPINE, SPINE_CLIMBS, SPINE_BOX, SPINE_TOP, Vector2(-INF, INF), -8.0)


## A drop off the spine bridge must reset the player: the core floor 34 m down is not a place to stand.
func test_falling_off_the_spine_resets_the_player() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for drop: Array in [["off the exit landing", Vector3(-20, 0, -15)], ["off the bridge foot", Vector3(8, 0, -40)],
			["off the first ramp", Vector3(-8, 3, -60)], ["off the terminal landing", Vector3(-15, 6, -106)],
			["off the top deck", Vector3(15, 14, -214)]]:
		var scene: Node3D = await _load(tree, LEVEL_5)
		var player: Player = scene.get_node(^"Player") as Player
		var piece: Node3D = scene.get_node(SPINE) as Node3D
		# stand on the exit landing first, so the fall is measured from the catwalk as it is in play
		await _place(tree, player, piece, Vector3(0, 0, -10), 30)
		await _place(tree, player, piece, drop[1], 1)
		var health: Node = player.get_node(^"Health")
		var died: bool = false
		for i: int in 360:
			await tree.physics_frame
			if health.is_dead:
				died = true
				break
		if not died:
			fail("%s: still alive after 6 s at piece %s" % [drop[0], str(piece.to_local(player.global_position).snappedf(0.1))])
		_free(tree, scene)


## The gap trench is not a kill drop: from its floor the player walks up the miss ramp and out.
func test_trench_floor_has_a_way_out() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, LEVEL_1)
	var player: Player = scene.get_node(^"Player") as Player
	var piece: Node3D = scene.get_node(GAP) as Node3D
	await _place(tree, player, piece, Vector3(7, -11, -116), 30)
	_face(player, piece, Vector3(0, 0, -1))
	Input.action_press(&"move_forward")
	for i: int in 360:
		await tree.physics_frame
		if piece.to_local(player.global_position).z < -151.0:
			break
	Input.action_release(&"move_forward")
	var at: Vector3 = piece.to_local(player.global_position)
	if at.z >= -148.0 or at.y < -0.5:
		fail("walking up the miss ramp ended at piece %s" % str(at.snappedf(0.1)))
	_free(tree, scene)


## The far wall is open above nothing behind the miss ramp: walking under the ramp led out below the landing.
func test_under_the_miss_ramp_does_not_lead_out_of_the_level() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, LEVEL_1)
	var player: Player = scene.get_node(^"Player") as Player
	var piece: Node3D = scene.get_node(GAP) as Node3D
	for x: float in [3.0, 7.0, 11.0]:
		await _place(tree, player, piece, Vector3(x, -11, -140), 30)
		_face(player, piece, Vector3(0, 0, -1))
		Input.action_press(&"move_forward")
		for i: int in 90:
			await tree.physics_frame
		Input.action_release(&"move_forward")
		var at: Vector3 = piece.to_local(player.global_position)
		if at.z < -148.0 or at.y < -12.0:
			fail("walking under the ramp at x %.0f ended at piece %s" % [x, at.snappedf(0.1)])
	_free(tree, scene)


## A missed swing anywhere over the trench: the player falls in alive, walks to the ramp's foot and up it.
func test_every_fall_into_the_gap_can_be_walked_out() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for from: Vector3 in [Vector3(-2, 2, -130), Vector3(-2, 2, -146), Vector3(-13.5, 2, -146),
			Vector3(13.5, 2, -134), Vector3(-9, 2, -140), Vector3(-7, 2, -118)]:
		var scene: Node3D = await _load(tree, LEVEL_1)
		var player: Player = scene.get_node(^"Player") as Player
		var piece: Node3D = scene.get_node(GAP) as Node3D
		await _place(tree, player, piece, from, 90)
		var down: Vector3 = piece.to_local(player.global_position)
		# along the floor to the near end, hop across onto the ramp, then up it to the landing
		for leg: Vector3 in [Vector3(down.x, -11, -117), Vector3(7, -11, -117), Vector3(7, 0, -152)]:
			for i: int in 420:
				var at: Vector3 = piece.to_local(player.global_position)
				var to: Vector3 = Vector3(leg.x - at.x, 0, leg.z - at.z)
				if to.length() < 0.5:
					break
				_face(player, piece, to.normalized())
				Input.action_press(&"move_forward")
				# hop: the ramp's side is a lip from the floor
				if i % 40 == 20:
					Input.action_press(&"jump")
				else:
					Input.action_release(&"jump")
				await tree.physics_frame
			Input.action_release(&"move_forward")
			Input.action_release(&"jump")
		var out: Vector3 = piece.to_local(player.global_position)
		if down.y > -10.0 or out.y < -0.5 or out.z > -148.0 or player.get_node(^"Health").is_dead:
			fail("fall from piece %s: landed %s, walk out ended %s" % [from, down.snappedf(0.1), out.snappedf(0.1)])
		_free(tree, scene)


## [level, piece, name, start feet, walk direction, axis (0 x, 2 z), the face the player must stop at]
func test_solid_looking_props_stop_the_player() -> void:
	var walks: Array = [
		[LEVEL_1, GAP, "rigger scaffold post", Vector3(-10.5, 0.5, -73), Vector3(0, 0, -1), 2, -74.8],
		[LEVEL_1, GAP, "rigger spool", Vector3(-4, 0.5, -73), Vector3(0, 0, 1), 2, -70.1],
		[LEVEL_1, GAP, "first pylon foot", Vector3(0, -11, -126), Vector3(0, 0, -1), 2, -129.4],
		[LEVEL_1, GAP, "second pylon, from the landing", Vector3(0, 0, -152), Vector3(0, 0, 1), 2, -148.5],
		[LEVEL_1, GAP, "third pylon foot", Vector3(13.5, -11, -135.5), Vector3(0, 0, -1), 2, -138.4],
		[CABLE, ".", "crane pivot", Vector3(0, 0, -95), Vector3(0, 0, -1), 2, -98.8],
		[CABLE, ".", "third hook post", Vector3(11, 0, -125), Vector3(0, 0, -1), 2, -128.5],
		[CABLE, ".", "skill terminal", Vector3(-1.6, 15, -157), Vector3(0, 0, -1), 2, -159.6],
		[CABLE, ".", "altar plinth", Vector3(1.8, 15, -176.5), Vector3(0, 0, -1), 2, -179.4],
		[LEVEL_5, INTAKE, "west rib in the yard", Vector3(-11, 0, -46), Vector3(-1, 0, 0), 0, -13.8],
		[LEVEL_5, INTAKE, "east rib on the overlook", Vector3(11, -16, -214), Vector3(1, 0, 0), 0, 13.8],
	]
	var tree := Engine.get_main_loop() as SceneTree
	for walk: Array in walks:
		var scene: Node3D = await _load(tree, walk[0])
		var player: Player = scene.get_node(^"Player") as Player
		var piece: Node3D = scene.get_node(NodePath(walk[1])) as Node3D
		await _place(tree, player, piece, walk[3], 30)
		_face(player, piece, walk[4])
		Input.action_press(&"move_forward")
		for i: int in 60:
			await tree.physics_frame
		Input.action_release(&"move_forward")
		var along: float = piece.to_local(player.global_position)[walk[5]]
		var sign_of: float = walk[4][walk[5]]
		# the capsule's centre stays short of the face
		if (along - float(walk[6])) * sign_of > -0.2:
			fail("%s: walked into it, to %.2f (face at %.2f)" % [walk[2], along, walk[6]])
		_free(tree, scene)


## The perch grapple, the terminal landing cache and the gap hooks' landing are all walkable.
func test_connector_pickups_are_reached_on_foot() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for spot: Array in [[LEVEL_1, GAP, "grapple pickup", "GrapplePickup", Vector3(-6, 0.5, -69), Vector3(0, 0, -1)],
			[LEVEL_5, SPINE, "cache satchel", "SupplyCache/Cache_Satchel", Vector3(7.2, 6, -110), Vector3(0, 0, 1)],
			[LEVEL_5, SPINE, "cache health", "SupplyCache/Cache_HealthLarge", Vector3(6.2, 6, -102), Vector3(0, 0, -1)]]:
		var scene: Node3D = await _load(tree, spot[0])
		var player: Player = scene.get_node(^"Player") as Player
		var piece: Node3D = scene.get_node(NodePath(spot[1])) as Node3D
		var target: Vector3 = (piece.get_node(NodePath(spot[3])) as Node3D).position
		if spot[3].begins_with("SupplyCache/"):
			target += (piece.get_node(^"SupplyCache") as Node3D).position
		await _place(tree, player, piece, spot[4], 30)
		_face(player, piece, spot[5])
		Input.action_press(&"move_forward")
		var closest: float = INF
		for i: int in 60:
			await tree.physics_frame
			var at: Vector3 = piece.to_local(player.global_position)
			closest = minf(closest, Vector2(at.x - target.x, at.z - target.z).length())
		Input.action_release(&"move_forward")
		if closest > 0.8:
			fail("%s: walking to it stops %.2f m short" % [spot[2], closest])
		_free(tree, scene)


func _try_all(path: String, piece_path: String, climbs: Array, box: Vector4, top_y: float,
		roof: Vector2 = Vector2(-INF, INF), fell_y: float = -INF) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, path)
	var player: Player = scene.get_node(^"Player") as Player
	var piece: Node3D = scene.get_node(NodePath(piece_path)) as Node3D
	(player.get_node(^"ToolUnlocks") as ToolUnlocks).start_with([&"grapple", &"satchel"])
	for climb: Array in climbs:
		var found: String = await _climb(tree, player, piece, climb[1], climb[2], box, top_y, roof, fell_y)
		if not found.is_empty():
			fail("%s: %s" % [climb[0], found])
	_free(tree, scene)


func _load(tree: SceneTree, path: String) -> Node3D:
	var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	# the Cable Catwalk is in no level and has no player of its own
	if scene.get_node_or_null(^"Player") == null:
		var spare: Node = (load("res://player/player.tscn") as PackedScene).instantiate()
		spare.name = "Player"
		scene.add_child(spare)
	tree.root.add_child(scene)
	for i: int in 6:
		await tree.physics_frame
	return scene


func _face(player: Player, piece: Node3D, local_dir: Vector3) -> void:
	var dir: Vector3 = piece.global_basis * local_dir
	player.rotation.y = atan2(-dir.x, -dir.z)


func _place(tree: SceneTree, player: Player, piece: Node3D, feet: Vector3, settle: int) -> void:
	Input.action_release(&"move_forward")
	player.global_position = piece.to_global(feet + Vector3(0, 0.05, 0))
	player.velocity = Vector3.ZERO
	for i: int in settle:
		await tree.physics_frame


## Jump, then throw and set off every satchel underfoot, drifting along `drift` once high. Empty when the player
## stayed inside `box`, under `top_y` and off the roof, else where it got to.
func _climb(tree: SceneTree, player: Player, piece: Node3D, from: Vector3, drift: Vector3, box: Vector4,
		top_y: float, roof: Vector2, fell_y: float) -> String:
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	satchel.call(&"clear_live_charge")
	satchel.call(&"set_satchel_count", Tune.data.satchel_max)
	await _place(tree, player, piece, from, 30)
	_face(player, piece, drift)
	player.look(Vector2(0, -180))  # clamped: straight down
	Input.action_press(&"jump")
	await tree.physics_frame
	Input.action_release(&"jump")
	var start_y: float = from.y
	var top: float = from.y
	var out: Vector3 = Vector3.INF
	var fuse: int = -1
	for tick: int in 600:
		await tree.physics_frame
		var at: Vector3 = piece.to_local(player.global_position)
		top = maxf(top, at.y)
		# drift only once high, so overhanging lips are not what stops him
		if at.y > minf(start_y + 12.0, top_y - 4.0):
			Input.action_press(&"move_forward")
		if at.x < box.x or at.x > box.y or at.z < box.z or at.z > box.w or at.y > top_y \
				or (at.z < roof.x and at.y > roof.y):
			out = at
			break  # before a fall kills him: the next attempt teleports him back
		if at.y < fell_y:
			break
		if fuse < 0 and player.velocity.y < 6.0 and tick > 5:
			if satchel.call(&"throw_charge"):
				fuse = 9
		elif fuse > 0:
			fuse -= 1
		elif fuse == 0:
			satchel.call(&"detonate")
			fuse = -1
		if tick > 60 and player.is_on_floor() and satchel.call(&"get_satchel_count") == 0 and fuse < 0:
			break
	Input.action_release(&"move_forward")
	satchel.call(&"clear_live_charge")
	if out != Vector3.INF:
		return "got out at %s (top %.1f)" % [str(out.snappedf(0.1)), top]
	return ""


func _free(tree: SceneTree, scene: Node3D) -> void:
	tree.root.remove_child(scene)
	scene.free()
