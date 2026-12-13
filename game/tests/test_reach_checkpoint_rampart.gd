extends RefCounted
## #1979: Checkpoint Rampart and the way to it (Level 3's entry alcove; Level 4's perimeter trench). The real
## player tries to get out with a jump and three satchels thrown at its own feet, from every perch; the roof
## floodlights stop a walker; the east rim pickup is not shut inside the tool secret.

const LEVEL := "res://levels/level3/level_3.tscn"
const TRENCH := "res://levels/level4/level_4.tscn"
## [x min, x max, z min, z max] and the height nobody may get above: the walls' inside faces and tops.
const RAMPART_BOX := Vector4(-16.3, 16.3, -40.2, 1.0)
const RAMPART_TOP_Y := 26.2
const TRENCH_BOX := Vector4(-15.8, 15.8, -232.5, 4.8)
const TRENCH_TOP_Y := 17.1
## [name, feet position, direction to drift in once above the walls]
const ATTEMPTS: Array = [
	["west roof, west", Vector3(-11, 14.5, -20), Vector3(-1, 0, 0)],
	["east roof, east", Vector3(11, 14.5, -20), Vector3(1, 0, 0)],
	["north-west ledge, north", Vector3(-12.5, 14.7, -31.6), Vector3(0, 0, -1)],
	["north-east ledge, north", Vector3(11, 14.7, -31.6), Vector3(0, 0, -1)],
	["north-east ledge, east", Vector3(13.5, 14.7, -31.6), Vector3(1, 0, 0)],
	["watch-bridge, south", Vector3(0, 14.5, -19.6), Vector3(0, 0, 1)],
	["herald hutch top, east", Vector3(12.3, 17.5, -22.6), Vector3(1, 0, 0)],
	["yard floor south-west, south", Vector3(-13, 8.5, -9), Vector3(0, 0, 1)],
	["yard floor, west", Vector3(0, 8.5, -20), Vector3(-1, 0, 0)],
	["entry alcove, back", Vector3(0, 12.0, -3), Vector3(0, 0, 1)],
	["exit stub, east", Vector3(0, 8.5, -37), Vector3(1, 0, 0)],
]
const TRENCH_ATTEMPTS: Array = [
	["street, west", Vector3(-9, 0, -6), Vector3(-1, 0, 0)],
	["street, back over the start", Vector3(0, 0, -3), Vector3(0, 0, 1)],
	["rim, west", Vector3(-9, 3.84, -75), Vector3(-1, 0, 0)],
	["rim, east", Vector3(9, 3.84, -90), Vector3(1, 0, 0)],
	["gate plateau, east", Vector3(12, 3.84, -215), Vector3(1, 0, 0)],
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_satchel_climb_leaves_the_rampart() -> void:
	await _try_all(LEVEL, ATTEMPTS, RAMPART_BOX, RAMPART_TOP_Y)


func test_no_satchel_climb_leaves_the_trench() -> void:
	await _try_all(TRENCH, TRENCH_ATTEMPTS, TRENCH_BOX, TRENCH_TOP_Y)


## The floodlight poles on the bunker roofs are drawn 0.7 m square: a walker stops at them.
func test_roof_floodlights_are_solid() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, LEVEL)
	var player: Player = scene.get_node(^"Player") as Player
	for x: float in [-12.2, 12.2]:
		await _place(tree, player, Vector3(x, 14.5, -15.5))
		player.rotation.y = PI  # facing +Z, at the pole (z -13.3)
		Input.action_press(&"move_forward")
		for i: int in 40:
			await tree.physics_frame
		Input.action_release(&"move_forward")
		if player.global_position.z > -13.8:
			fail("walked through the floodlight at x %.1f: reached z %.2f" % [x, player.global_position.z])
	_free(tree, scene)


## The Level 3 tool secret is a closed box: the pickup may not stand inside it. The player walks to it from the north.
func test_east_rim_pickup_can_be_walked_to() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, LEVEL)
	var player: Player = scene.get_node(^"Player") as Player
	var spot: Vector3 = (scene.get_node(^"A1CheckpointRampart/PickupSpots/HealthSmall_EastRim") as Node3D).global_position
	await _place(tree, player, spot + Vector3(0, 0, -3))
	player.rotation.y = PI  # facing +Z
	Input.action_press(&"move_forward")
	var closest: float = INF
	for i: int in 40:
		await tree.physics_frame
		closest = minf(closest, Vector2(player.global_position.x - spot.x, player.global_position.z - spot.z).length())
	Input.action_release(&"move_forward")
	if closest > 0.5:
		fail("HealthSmall_EastRim at %s: walking to it stops %.2f m short" % [str(spot), closest])
	_free(tree, scene)


func _try_all(path: String, attempts: Array, box: Vector4, wall_top: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, path)
	var player: Player = scene.get_node(^"Player") as Player
	for attempt: Array in attempts:
		var found: String = await _climb(tree, player, attempt[1], attempt[2], box, wall_top)
		if not found.is_empty():
			fail("%s: %s" % [attempt[0], found])
	_free(tree, scene)


func _load(tree: SceneTree, path: String) -> Node3D:
	var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	# no waves: the walls are what is tested, not the fight
	var none: Array[ArenaWave] = []
	var arena: Arena = scene.get_node_or_null(^"A1CheckpointRampart/Arena") as Arena
	arena.waves = none
	tree.root.add_child(scene)
	for i: int in 6:
		await tree.physics_frame
	return scene


func _place(tree: SceneTree, player: Player, feet: Vector3) -> void:
	Input.action_release(&"move_forward")
	player.global_position = feet + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	for i: int in 30:
		await tree.physics_frame


## Jump, then throw and set off every satchel underfoot, drifting along `drift` once high. Empty when the player
## never got out of `box` or above `wall_top`, else where it got to.
func _climb(tree: SceneTree, player: Player, from: Vector3, drift: Vector3, box: Vector4, wall_top: float) -> String:
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	satchel.call(&"clear_live_charge")
	satchel.call(&"set_satchel_count", Tune.data.satchel_max)
	await _place(tree, player, from)
	player.rotation.y = atan2(-drift.x, -drift.z)
	player.look(Vector2(0, -180))  # clamped: straight down
	Input.action_press(&"jump")
	await tree.physics_frame
	Input.action_release(&"jump")
	var top: float = player.global_position.y
	var out: Vector3 = Vector3.INF
	var fuse: int = -1
	for tick: int in 600:
		await tree.physics_frame
		var at: Vector3 = player.global_position
		top = maxf(top, at.y)
		# drift only once high, so the overhanging lips are not what stops him
		if at.y > wall_top - 1.7:
			Input.action_press(&"move_forward")
		if at.x < box.x or at.x > box.y or at.z < box.z or at.z > box.w or at.y > wall_top:
			out = at
			break  # before the fall kills him: the next attempt teleports him back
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
