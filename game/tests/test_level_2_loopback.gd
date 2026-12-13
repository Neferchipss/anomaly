extends RefCounted
## Level 2 side task (#1515): a release pad in the exit corridor lights a hook over the Plaza's NE ledge and
## opens the health cache up there. Uses the level's own Player: pad, walk back, grapple up, reach the cache.

const SCENE_PATH := "res://levels/level2/level_2.tscn"
## Exit corridor pad -> through the Plaza's exit doorway -> Plaza floor in front of the NE ledge.
const WALK_BACK: Array[Vector3] = [
	Vector3(9.2, -9.27, -137.0), Vector3(8.0, -9.27, -132.0), Vector3(8.0, -9.27, -125.0),
	Vector3(8.0, -9.27, -119.0), Vector3(2.0, -9.27, -118.6),
]
const LEDGE_TOP_Y := -3.27
const CACHE := Vector3(14.0, -3.27, -120.9)
const EYE := Vector3(0.0, 1.7, 0.0)

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_pad_opens_the_hook_and_the_way_back_reaches_the_cache() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await _ticks(tree, 4)
	# the pad is past the Plaza's exit, so the fight is over: its arena cleared and the exit door up
	scene.get_node("A2OverpassPlaza/Arena").set(&"_state", 2) # Arena.State.CLEARED
	scene.get_node("A2OverpassPlaza/Arena/Doors/ExitDoor").call(&"unlock", true)
	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
	var grapple: Node = player.get_node("Abilities/Grapple")
	var point: Node3D = scene.get_node_or_null("Loopback/LoopbackPoint") as Node3D
	if point == null:
		fail("no Loopback/LoopbackPoint")
		_cleanup(tree, scene)
		return
	var shutter: Node = scene.get_node("Loopback/LoopbackShutter")
	var mark: Node3D = scene.get_node("Loopback/LockedMarkW") as Node3D
	var lamp: Light3D = scene.get_node("Loopback/OpenLight") as Light3D
	if scene.get_node_or_null("A2OverpassPlaza/GrapplePoints/Grapple_NE_Ledge") != null:
		fail("the Plaza's own NE hook still gets up there without the pad")
	if bool(point.get(&"enabled")) or not shutter.call(&"is_locked") or not mark.visible or lamp.light_energy > 0.0:
		fail("should start off: hook dark, shutter locked, chevrons shown, lamp out")

	# before the pad: aimed straight at the hook from the Plaza floor, nothing catches
	await _place(tree, player, WALK_BACK.back())
	if _aim_and_grapple(player, grapple, point):
		fail("hook could be used before the pad")

	# the pad, touched by the level's own Player
	await _place(tree, player, WALK_BACK[0])
	await _ticks(tree, 4)
	if not bool(point.get(&"enabled")):
		fail("standing on the pad did not light the hook")
	await tree.create_timer(3.0).timeout
	if shutter.call(&"is_locked") or mark.visible or lamp.light_energy <= 0.0:
		fail("pad should open the shutter, hide the chevrons and light the lamp")

	# the walk back: floor underfoot and nothing in the way at chest height
	for i: int in range(WALK_BACK.size() - 1):
		for t: int in range(11):
			var p: Vector3 = WALK_BACK[i].lerp(WALK_BACK[i + 1], t / 10.0)
			if not _hits(scene, p + Vector3(0, 0.5, 0), p + Vector3(0, -0.5, 0)):
				fail("no floor under %s" % str(p))
		var h := scene.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(WALK_BACK[i] + Vector3(0, 1.0, 0), WALK_BACK[i + 1] + Vector3(0, 1.0, 0)))
		if not h.is_empty():
			print("DBG hit ", (h["collider"] as Node).get_path(), h["position"])
		if _hits(scene, WALK_BACK[i] + Vector3(0, 1.0, 0), WALK_BACK[i + 1] + Vector3(0, 1.0, 0)):
			fail("way back blocked between %s and %s" % [str(WALK_BACK[i]), str(WALK_BACK[i + 1])])

	# placement rules: clear line from the Plaza floor, 2.2 m of headroom over the ledge
	var from: Vector3 = WALK_BACK.back() + EYE
	if from.distance_to(point.global_position) > Tune.data.grapple_range_m:
		fail("hook is %.1f m from the floor, out of grapple range" % from.distance_to(point.global_position))
	if _hits(scene, from, point.global_position):
		fail("no clear line from the Plaza floor to the hook")
	var over := Vector3(point.global_position.x, LEDGE_TOP_Y + 0.05, point.global_position.z)
	if not _hits(scene, over, over + Vector3(0, -0.3, 0)):
		fail("hook is not over the ledge")
	if _hits(scene, over, over + Vector3(0, 2.2, 0)):
		fail("less than 2.2 m headroom over the ledge")

	# grapple up
	await _place(tree, player, WALK_BACK.back())
	print("DBG placed ", player.global_position)
	if not _aim_and_grapple(player, grapple, point):
		fail("could not grapple the lit hook from the Plaza floor")
	print("DBG target ", grapple.get("active_point"), " pull ", player.global_position)
	for i: int in range(12):
		await tree.create_timer(0.1).timeout
		print("DBG ", player.global_position, grapple.call("is_pulling"))
	await tree.create_timer(2.0).timeout
	if absf(player.global_position.y - LEDGE_TOP_Y) > 0.4:
		fail("did not land on the ledge: %s" % str(player.global_position))

	# the cache: walk along the ledge from the landing spot through the open shutter
	var a: Vector3 = Vector3(player.global_position.x, LEDGE_TOP_Y, player.global_position.z)
	var door := Vector3(CACHE.x, LEDGE_TOP_Y, -119.0)
	for leg: Array in [[a, door], [door, CACHE]]:
		if _hits(scene, leg[0] + Vector3(0, 1.0, 0), leg[1] + Vector3(0, 1.0, 0)):
			fail("cache unreachable between %s and %s" % [str(leg[0]), str(leg[1])])
	var cache: Node3D = scene.get_node("Loopback/HealthCache") as Node3D
	if cache.global_position.distance_to(CACHE) > 0.1:
		fail("health cache is not on the ledge")
	_cleanup(tree, scene)


func _aim_and_grapple(player: CharacterBody3D, grapple: Node, point: Node3D) -> bool:
	var camera: Camera3D = player.find_children("*", "Camera3D", true, false)[0] as Camera3D
	camera.look_at(point.global_position)
	return bool(grapple.call(&"try_grapple"))


func _place(tree: SceneTree, player: CharacterBody3D, at: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = at + Vector3(0, 0.05, 0)
	await _ticks(tree, 3)


func _hits(scene: Node3D, a: Vector3, b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a, b)
	query.exclude = [(scene.get_node("Player") as CharacterBody3D).get_rid()]
	return not scene.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _cleanup(tree: SceneTree, scene: Node3D) -> void:
	tree.root.remove_child(scene)
	scene.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
