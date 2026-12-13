extends RefCounted
## #1982: the Hanging Derrick in the assembled Level 2. The real player tries to get out with a jump and three
## satchels thrown at its own feet from every perch, walks into every solid-looking prop, and walks out of
## every corner it could be trapped in. All spots are level space (the arena sits at the level's origin).

const LEVEL := "res://levels/level2/level_2.tscn"
## [x min, x max, z min, z max] and the height nobody may get above: the walls' inside faces and tops. North of
## z -24.3 is the Slanted Bazaar, the next arena.
const BOX := Vector4(-19.0, 19.0, -24.3, 24.0)
const WALL_TOP_Y := 16.6
## [name, feet position, direction to drift in once above the walls]
const ATTEMPTS: Array = [
	["mast head, west", Vector3(-0.95, 9.0, 0.0), Vector3(-1, 0, 0)],
	["jib landing, west", Vector3(-9.0, 6.0, -5.0), Vector3(-1, 0, 0)],
	["north-west berm, west", Vector3(-15.0, 2.4, -6.5), Vector3(-1, 0, 0)],
	["south-east berm, east", Vector3(15.0, 2.4, 6.5), Vector3(1, 0, 0)],
	["south-west berm, south", Vector3(-15.0, 2.4, 11.0), Vector3(0, 0, 1)],
	["north-east pouncer chute roof, east", Vector3(17.6, 5.5, -8.5), Vector3(1, 0, 0)],
	["east scrap stack, east", Vector3(9.5, 2.2, 0.0), Vector3(1, 0, 0)],
	["yard floor north-west, north", Vector3(-12.0, 0.0, -14.0), Vector3(0, 0, -1)],
	["yard floor south-east, south", Vector3(12.0, 0.0, 14.0), Vector3(0, 0, 1)],
	["derrick base, north", Vector3(-1.8, 2.2, 1.8), Vector3(0, 0, -1)],
	["entry alcove, back", Vector3(0.0, 3.5, 22.0), Vector3(0, 0, 1)],
	["entry alcove, side", Vector3(3.0, 3.5, 20.0), Vector3(1, 0, 0)],
	["exit corridor, west", Vector3(0.0, 0.0, -18.8), Vector3(-1, 0, 0)],
]
## [name, start feet, walk direction, axis (0 = x, 2 = z), furthest the walker may reach along the direction]
const WALKS: Array = [
	["scrap pile north-west", Vector3(-14.7, 0, -13.6), Vector3(0, 0, -1), 2, -15.4],
	["scrap pile north-east", Vector3(14.4, 0, -13.6), Vector3(0, 0, -1), 2, -15.4],
	["scrap pile south-west", Vector3(-15.9, 0, 13.6), Vector3(0, 0, 1), 2, 15.4],
	["scrap pile south-east", Vector3(14.7, 0, 13.6), Vector3(0, 0, 1), 2, 15.4],
	["scrap pile north, west of the gate", Vector3(-6.3, 0, -13.6), Vector3(0, 0, -1), 2, -15.4],
	["scrap pile north, east of the gate", Vector3(6.0, 0, -13.6), Vector3(0, 0, -1), 2, -15.4],
	["carbody counterweight", Vector3(1.2, 0, -5.0), Vector3(0, 0, 1), 2, -3.2],
	["carbody west track", Vector3(-4.3, 0, 1.0), Vector3(1, 0, 0), 0, -2.8],
	["carbody east track", Vector3(4.3, 0, 1.0), Vector3(-1, 0, 0), 0, 2.8],
	["carbody south face", Vector3(0.9, 0, 4.6), Vector3(0, 0, -1), 2, 2.7],
	["north-west berm face", Vector3(-10.5, 0, -11.0), Vector3(-1, 0, 0), 0, -12.2],
	["north-east berm face", Vector3(10.5, 0, -6.0), Vector3(1, 0, 0), 0, 12.2],
	["south-west berm face", Vector3(-10.5, 0, 6.0), Vector3(-1, 0, 0), 0, -12.2],
	["south-east berm face", Vector3(10.5, 0, 11.0), Vector3(1, 0, 0), 0, 12.2],
]
## The rigger's cache on the derrick base (turned 35 degrees, so a walker slides round it): centre and how close
## the feet may come.
const CACHE := Vector3(1.55, 2.2, -1.55)
const CACHE_CLEAR_M := 0.75
## Corners and hollows the player can get into: walking and jumping one of eight ways must lead 3 m away.
const TRAPS: Array = [
	["between the north-west berm and its ramps", Vector3(-11.5, 0, -6.0)],
	["under the jib landing", Vector3(-8.5, 0, -5.5)],
	["inside a west chute", Vector3(-17.8, 0, -1.5)],
	["inside a north chute", Vector3(-9.0, 0, -14.4)],
	["behind a north chute", Vector3(9.0, 0, -16.4)],
	["corner behind the north-east berm", Vector3(18.3, 0, -13.0)],
	["between the berm ramps and the wall", Vector3(-18.3, 0, -3.5)],
	["between the north-west scrap pile and the chute", Vector3(-12.0, 0, -16.4)],
	["between the north scrap pile and the exit gate", Vector3(3.5, 0, -16.4)],
	["mast head", Vector3(0.95, 9.0, -0.95)],
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_satchel_climb_leaves_the_derrick() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var player: Player = scene.get_node(^"Player") as Player
	for attempt: Array in ATTEMPTS:
		var found: String = await _climb(tree, player, attempt[1], attempt[2])
		if not found.is_empty():
			fail("%s: %s" % [attempt[0], found])
	_free(tree, scene)


func test_solid_looking_things_stop_a_walker() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var player: Player = scene.get_node(^"Player") as Player
	for walk: Array in WALKS:
		await _place(tree, player, walk[1])
		var dir: Vector3 = walk[2]
		var axis: int = walk[3]
		var sign: float = dir[axis]
		var furthest: float = -INF
		_face(player, dir)
		Input.action_press(&"move_forward")
		for i: int in 40:
			await tree.physics_frame
			furthest = maxf(furthest, player.global_position[axis] * sign)
		Input.action_release(&"move_forward")
		# the capsule's near side is 0.4 m ahead of the feet
		if furthest + 0.4 > float(walk[4]) * sign + 0.15:
			fail("%s: walked into it, feet reached %.2f on axis %d" % [walk[0], furthest * sign, axis])
	_free(tree, scene)


func test_the_riggers_cache_is_solid() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var player: Player = scene.get_node(^"Player") as Player
	await _place(tree, player, CACHE + Vector3(0.0, 0.0, 2.4))
	_face(player, Vector3.FORWARD)
	var closest: float = INF
	Input.action_press(&"move_forward")
	for i: int in 40:
		await tree.physics_frame
		closest = minf(closest, Vector2(player.global_position.x - CACHE.x, player.global_position.z - CACHE.z).length())
	Input.action_release(&"move_forward")
	if closest < CACHE_CLEAR_M:
		fail("walked through the rigger's cache: feet came %.2f m from its centre" % closest)
	_free(tree, scene)


func test_no_corner_traps_the_player() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree)
	var player: Player = scene.get_node(^"Player") as Player
	for trap: Array in TRAPS:
		var freed: bool = false
		for k: int in 8:
			await _place(tree, player, trap[1])
			var start: Vector3 = player.global_position
			_face(player, Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4.0))
			Input.action_press(&"move_forward")
			for i: int in 90:
				if i % 30 == 0:
					Input.action_press(&"jump")
				elif i % 30 == 2:
					Input.action_release(&"jump")
				await tree.physics_frame
				var moved: Vector3 = player.global_position - start
				if Vector2(moved.x, moved.z).length() > 3.0:
					freed = true
					break
			Input.action_release(&"move_forward")
			Input.action_release(&"jump")
			if freed:
				break
		if not freed:
			fail("%s: no way out from %s" % [trap[0], str(trap[1])])
	_free(tree, scene)


func _load(tree: SceneTree) -> Node3D:
	var scene: Node3D = (load(LEVEL) as PackedScene).instantiate() as Node3D
	# no waves: the walls and props are what is tested, not the fight
	var none: Array[ArenaWave] = []
	(scene.get_node(^"A2HangingDerrick/Arena") as Arena).waves = none
	tree.root.add_child(scene)
	for i: int in 6:
		await tree.physics_frame
	# the satchel arrives later in the level; a replay or a resume has it here already
	# start_with emits nothing, so no item screen pauses the tree
	(scene.get_node(^"Player/ToolUnlocks") as ToolUnlocks).start_with([&"grapple", &"satchel"] as Array[StringName])
	return scene


func _face(player: Player, dir: Vector3) -> void:
	player.rotation.y = atan2(-dir.x, -dir.z)


func _place(tree: SceneTree, player: Player, feet: Vector3) -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	player.global_position = feet + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	for i: int in 20:
		await tree.physics_frame


## Jump, then throw and set off every satchel underfoot, drifting along `drift` once high. Empty when the player
## never got out of BOX or above the wall tops, else where it got to.
func _climb(tree: SceneTree, player: Player, from: Vector3, drift: Vector3) -> String:
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	satchel.call(&"clear_live_charge")
	satchel.call(&"set_satchel_count", Tune.data.satchel_max)
	await _place(tree, player, from)
	_face(player, drift)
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
		# drift only once high, so lips on the way up are not what stops the player
		if at.y > WALL_TOP_Y - 1.7:
			Input.action_press(&"move_forward")
		if at.x < BOX.x or at.x > BOX.y or at.z < BOX.z or at.z > BOX.w or at.y > WALL_TOP_Y:
			out = at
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
	if out == Vector3.INF and top < from.y + 5.0:
		return "the satchels never fired (top %.1f): nothing was tried" % top
	if out != Vector3.INF:
		return "got out at %s (top %.1f)" % [str(out.snappedf(0.1)), top]
	return ""


func _free(tree: SceneTree, scene: Node3D) -> void:
	tree.root.remove_child(scene)
	scene.free()
