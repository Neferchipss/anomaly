extends RefCounted
## #1976: the Level 1 onboarding street and the Dry Cistern. Drives the real player of the assembled level
## at the walls (walk, jump and satchel-strength launches) and checks each fault of the playtest pass stays
## fixed: nothing lets the player out, the route has no lip, and the props are solid, apart and grounded.

const SCENE_PATH := "res://levels/level1/level_1.tscn"
## Blast-jump speeds (m/s): one satchel at the feet (8 m apex at 28 m/s2), and two chained (about 16 m).
const ONE_SATCHEL := 21.2
const TWO_SATCHELS := 30.0

## Boundary attempts: [name, feet start, outward direction, vertical launch speed (0 = jump only),
## the coordinate the player must not pass along `outward`].
const ATTEMPTS: Array[Array] = [
	["street east, mid", Vector3(5.0, 0.1, -60.0), Vector3.RIGHT, ONE_SATCHEL, 6.0],
	["street west, mid", Vector3(-5.0, 0.1, -85.0), Vector3.LEFT, ONE_SATCHEL, 6.0],
	["behind the spawn", Vector3(0.0, 0.1, 1.5), Vector3.BACK, ONE_SATCHEL, 3.0],
	["ramp wall", Vector3(5.0, -1.4, -124.0), Vector3.RIGHT, ONE_SATCHEL, 6.0],
	["low wall by the cistern door", Vector3(-5.0, -2.9, -149.0), Vector3.LEFT, ONE_SATCHEL, 6.0],
	["open pocket roof, jump only", Vector3(4.5, 2.85, -24.0), Vector3.RIGHT, 0.0, 6.0],
	["tool pocket roof, jump only", Vector3(-4.5, 2.85, -12.0), Vector3.LEFT, 0.0, 6.0],
	["cistern west wall", Vector3(-12.0, -4.9, -181.0), Vector3.LEFT, TWO_SATCHELS, 14.0],
	["cistern east wall", Vector3(13.0, -4.9, -183.0), Vector3.RIGHT, TWO_SATCHELS, 14.0],
	["cistern south wall", Vector3(11.0, -4.9, -164.0), Vector3.BACK, TWO_SATCHELS, -161.4],
	["cistern north wall", Vector3(-9.0, -6.4, -183.0), Vector3.FORWARD, TWO_SATCHELS, 185.4],
	["survey door frame", Vector3(3.0, -2.9, -161.0), Vector3.BACK, TWO_SATCHELS, -159.5],
	["exit passage", Vector3(4.0, -6.4, -194.0), Vector3.RIGHT, TWO_SATCHELS, 6.0],
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_player_cannot_leave_the_street_or_the_cistern() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_level(tree)
	var player: CharacterBody3D = scene.get_node("Player")
	for attempt: Array in ATTEMPTS:
		var outward: Vector3 = attempt[2]
		var limit: float = attempt[4]
		var up: float = attempt[3]
		await _place(tree, player, attempt[1], outward)
		Input.action_press(&"move_forward")
		if up > 0.0:
			player.call(&"launch", outward * 8.0 + Vector3.UP * up)
		else:
			Input.action_press(&"jump")
		var furthest: float = -INF
		for i: int in 150:
			await tree.physics_frame
			furthest = maxf(furthest, player.global_position.dot(outward))
		_release()
		if furthest > limit + 0.05:
			fail("%s: the player got out (%.2f past the limit %.2f, ended at %s)" % [
					attempt[0], furthest, limit, str(player.global_position)])
	await _cleanup(tree, scene)


## Holding forward from the spawn to the Cistern's floor, jumping only the 1.1 m wall: no lip stops the player.
func test_walk_from_the_spawn_into_the_cistern() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_level(tree)
	var player: CharacterBody3D = scene.get_node("Player")
	await _place(tree, player, Vector3(0.0, 0.1, -2.0), Vector3.FORWARD)
	Input.action_press(&"move_forward")
	# Past the dummies, the drum banks and through the doors.
	var route: Array[Vector2] = [
		Vector2(1.2, -58.0), Vector2(1.2, -100.0), Vector2(0.0, -140.0), Vector2(0.0, -168.0),
	]
	var z: float = 0.0
	for i: int in 1500:
		while route.size() > 1 and player.global_position.z < route[0].y:
			route.pop_front()
		var to: Vector2 = route[0] - Vector2(player.global_position.x, player.global_position.z)
		player.rotation.y = atan2(-to.x, -to.y)
		await tree.physics_frame
		z = player.global_position.z
		if z < -34.0 and z > -35.5 and player.is_on_floor():
			Input.action_press(&"jump")
		elif z < -37.0:
			Input.action_release(&"jump")
		if z < -167.0:
			break
	_release()
	if z >= -167.0:
		fail("walking stopped at %s" % str(player.global_position))
	await _cleanup(tree, scene)


## The rubble mounds are solid now, so they must still be walked over, not stop the player like a kerb.
func test_rubble_is_walked_over() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_level(tree)
	var player: CharacterBody3D = scene.get_node("Player")
	for heap: Vector3 in [Vector3(4.9, 0.0, -13.0), Vector3(4.9, 0.0, -77.0), Vector3(-4.6, 0.0, -24.5)]:
		await _place(tree, player, heap + Vector3(0.0, 0.1, 2.5), Vector3.FORWARD)
		Input.action_press(&"move_forward")
		var top: float = 0.0
		for i: int in 40:
			await tree.physics_frame
			top = maxf(top, player.global_position.y)
		_release()
		if player.global_position.z > heap.z - 1.5 or top < 0.2:
			fail("rubble at %s: ended at %s, climbed %.2f m" % [str(heap), str(player.global_position), top])
	await _cleanup(tree, scene)


func test_props_are_solid_apart_and_grounded() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_level(tree)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	# Solid-looking things the player walked through: a ray across each must hit inside it.
	for probe: Array in [
		["street tree east", Vector3(2.0, 1.0, -27.0), Vector3(5.0, 1.0, -27.0)],
		["street tree west", Vector3(-2.0, 1.0, -72.0), Vector3(-5.1, 1.0, -72.0)],
		["street tree by the ramp", Vector3(2.0, 1.0, -107.0), Vector3(5.1, 1.0, -107.0)],
		["parry trainer pole", Vector3(0.0, 1.0, -97.0), Vector3(-2.8, 1.0, -97.0)],
		["rubble east", Vector3(4.9, 2.0, -13.0), Vector3(4.9, 0.3, -13.0)],
		["rubble west", Vector3(4.9, 2.0, -77.0), Vector3(4.9, 0.3, -77.0)],
		["rubble by the truck", Vector3(-4.6, 2.0, -24.5), Vector3(-4.6, 0.25, -24.5)],
		["overlook tree", Vector3(-1.5, -2.0, -161.0), Vector3(-3.9, -2.0, -161.0)],
		["north-east tree", Vector3(11.0, -4.0, -184.7), Vector3(13.0, -4.0, -184.7)],
		["north-west tree", Vector3(-11.0, -4.0, -184.7), Vector3(-13.0, -4.0, -184.7)],
		["cistern rubble", Vector3(-7.2, -5.0, -162.3), Vector3(-7.2, -6.2, -162.3)],
		["pump head", Vector3(11.0, -4.0, -166.0), Vector3(13.0, -4.0, -166.0)],
		["wall pipe", Vector3(12.5, -4.5, -181.5), Vector3(13.8, -4.5, -181.5)],
	]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(probe[1], probe[2])).is_empty():
			fail("%s: nothing solid there" % probe[0])
	# Props that stood inside each other.
	for pair: Array in [
		["Ledger/Props/CulvertDrumBulkhead", "Onboarding/Dressing/Truck"],
		["Ledger/Toys/CulvertShell", "Onboarding/Targets/Reload/R6"],
		["Ledger/Props/CisternCrateRim", "A1DryCistern/PropCollision/PumpHead"],
	]:
		var a: AABB = _solid_box(scene.get_node_or_null(pair[0]))
		var b: AABB = _solid_box(scene.get_node_or_null(pair[1]))
		if a.size == Vector3.ZERO or b.size == Vector3.ZERO:
			fail("missing prop: %s / %s" % pair)
		elif a.grow(-0.02).intersects(b):
			fail("%s stands inside %s" % pair)
	# The lamp hung 1.7 m up with nothing to hang from.
	var lamp: Node3D = scene.get_node("Ledger/Props/CulvertLampCable")
	var bottom: float = _solid_box(lamp).position.y
	if bottom > 0.4:
		fail("the street lamp floats %.2f m up" % bottom)
	# The north pump shelf jutted over the north-east ramp at head height.
	for part: Node in scene.get_node("A1DryCistern/Dressing/PumpShelf_North").find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		var low: float = (mesh.global_transform * mesh.get_aabb()).position.y
		if low < -3.2:
			fail("the pump shelf hangs over the ramp at y %.2f" % low)
			break
	# Rubble mounds stood inside the west and east spawn chutes.
	for heap: String in ["Rubble5", "Rubble6"]:
		if scene.get_node_or_null("A1DryCistern/Dressing/%s" % heap) != null:
			fail("%s is back inside a spawn chute" % heap)
	# The sluice gates stuck out half a metre from the south wall.
	for gate: String in ["SluiceGate_SW", "SluiceGate_SE"]:
		var z: float = (scene.get_node("A1DryCistern/Dressing/%s" % gate) as Node3D).global_position.z
		if z < -161.3:
			fail("%s stands out from the wall (z %.2f)" % [gate, z])
	await _cleanup(tree, scene)


func _solid_box(node: Node) -> AABB:
	var out := AABB()
	if node == null:
		return out
	var shapes: Array[Node] = node.find_children("*", "CollisionShape3D", true, false)
	if node is CollisionShape3D:
		shapes = [node]
	for n: Node in shapes:
		var cs := n as CollisionShape3D
		if cs.get_parent() is Area3D:
			continue
		var box: AABB = cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
		out = box if out.size == Vector3.ZERO else out.merge(box)
	return out


func _load_level(tree: SceneTree) -> Node3D:
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(scene)
	for path: String in ["A1DryCistern/Arena", "A2WindmillBasin/Arena"]:
		(scene.get_node(path) as Arena).waves.clear()
	await _ticks(tree, 4)
	return scene


## Puts the player at `feet` facing `look`, and lets streaming switch the piece there on.
func _place(tree: SceneTree, player: CharacterBody3D, feet: Vector3, look: Vector3) -> void:
	_release()
	player.velocity = Vector3.ZERO
	player.global_position = feet
	player.rotation = Vector3(0.0, atan2(-look.x, -look.z), 0.0)
	await _ticks(tree, 8)


func _release() -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")


func _ticks(tree: SceneTree, n: int) -> void:
	for i: int in n:
		await tree.physics_frame


func _cleanup(tree: SceneTree, scene: Node3D) -> void:
	_release()
	tree.root.remove_child(scene)
	scene.free()
	await tree.process_frame
