extends RefCounted
## #1948: every ramp in Level 3 and the boss hall carries the real player from its low floor to its high floor and
## back, down the middle and along both edges.

const LEVEL := "res://levels/level3/level_3.tscn"
const BOSS := "res://levels/boss/boss_stage.tscn"
## [name, foot, top] of the walking surface, in level space.
const LEVEL_RAMPS: Array = [
	["Yard west", Vector3(-24, 5, -67.5), Vector3(-24, 8.25, -57.5), 2.5],
	["Yard east", Vector3(24, 5, -67.5), Vector3(24, 8.25, -57.5), 2.5],
	# the slag pit's ramps climb out to the pit's rim, not into the air over the middle
	["Foundry pit west", Vector3(-9, -3, -133), Vector3(-15, 0, -133), 1.0],
	["Foundry pit east", Vector3(-3, -3, -133), Vector3(3, 0, -133), 1.0],
	["Foundry ring west", Vector3(-22.75, 0, -130), Vector3(-22.75, 6, -118), 0.75],
	["Foundry ring east", Vector3(10.75, 0, -136), Vector3(10.75, 6, -148), 0.75],
]
const BOSS_RAMPS: Array = [
	["Hall NE", Vector3(6.72, 0, 6.72), Vector3(15.56, 6.5, 15.56), 1.3],
	["Hall SE", Vector3(-6.72, 0, 6.72), Vector3(-15.56, 6.5, 15.56), 1.3],
	["Hall SW", Vector3(-6.72, 0, -6.72), Vector3(-15.56, 6.5, -15.56), 1.3],
	["Hall NW", Vector3(6.72, 0, -6.72), Vector3(15.56, 6.5, -15.56), 1.3],
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level_3_ramps() -> void:
	await _walk_all(LEVEL, LEVEL_RAMPS)


func test_boss_hall_ramps() -> void:
	await _walk_all(BOSS, BOSS_RAMPS)


func _walk_all(path: String, ramps: Array) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	# The fights stay asleep: since #2295 an arena starts for a player who is simply inside it, and its enemies
	# shove the walker off the ramp this test is measuring.
	for node: Node in scene.find_children("*", "Node3D", true, false):
		if node is Arena:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	tree.root.add_child(scene)
	for node: Node in scene.find_children("*", "Node3D", true, false):
		if node is BossHeartStage:
			node.set_process(false)  # same for the boss since #2331: its arms knock the walker about
	for i: int in 4:
		await tree.physics_frame
	var player: CharacterBody3D = scene.find_child("Player", true, false) as CharacterBody3D
	for ramp: Array in ramps:
		var foot: Vector3 = ramp[1]
		var top: Vector3 = ramp[2]
		var dir: Vector3 = Vector3(top.x - foot.x, 0.0, top.z - foot.z).normalized()
		var side: Vector3 = dir.cross(Vector3.UP) * float(ramp[3])
		var gap: String = _first_gap(scene.get_world_3d().direct_space_state, foot, top, dir)
		if not gap.is_empty():
			fail("%s: %s" % [ramp[0], gap])
		for off: float in [0.0, 1.0, -1.0]:
			# Start on the low floor just short of the foot, finish just past the top edge.
			var up: String = await _walk(tree, player, foot - dir * 0.8 + side * off, top + dir * 0.7 + side * off)
			if not up.is_empty():
				fail("%s, side %d, going up: %s" % [ramp[0], int(off), up])
			var down: String = await _walk(tree, player, top + dir * 0.7 + side * off, foot - dir * 0.8 + side * off)
			if not down.is_empty():
				fail("%s, side %d, going down: %s" % [ramp[0], int(off), down])
	tree.root.remove_child(scene)
	scene.free()


## A running player hops a metre of missing floor, so walking alone does not see it: the surface from foot to top
## (and on past the top edge) is sampled every 10 cm. Empty when it is unbroken.
func _first_gap(space: PhysicsDirectSpaceState3D, foot: Vector3, top: Vector3, dir: Vector3) -> String:
	var run: float = Vector2(top.x - foot.x, top.z - foot.z).length()
	var along: float = 0.0
	while along <= run + 0.7:
		var at: Vector3 = foot + dir * along
		var want: float = foot.y + (top.y - foot.y) * minf(along / run, 1.0)
		var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, want + 0.6, at.z), Vector3(at.x, want - 0.6, at.z))
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty() or absf((hit["position"] as Vector3).y - want) > 0.25:
			return "floor broken %.1f m along from the foot, at %s" % [along, str(Vector3(at.x, want, at.z).snappedf(0.1))]
		along += 0.1
	return ""


## Empty when the player walks from `from` to `to` and ends standing on `to`'s floor; else what happened instead.
func _walk(tree: SceneTree, p: CharacterBody3D, from: Vector3, to: Vector3) -> String:
	p.global_position = from + Vector3(0, 0.3, 0)
	p.velocity = Vector3.ZERO
	for i: int in 20:
		await tree.physics_frame
	var start_y: float = p.global_position.y
	if absf(start_y - from.y) > 0.4:
		return "no floor to start from at %s (stood at y %.2f)" % [str(from), start_y]
	p.rotation.y = atan2(-(to.x - p.global_position.x), -(to.z - p.global_position.z))
	Input.action_press(&"move_forward")
	var there: bool = false
	for i: int in 200:
		await tree.physics_frame
		if Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() < 0.5:
			there = true
			break
	Input.action_release(&"move_forward")
	var end: Vector3 = p.global_position
	for i: int in 10:
		await tree.physics_frame
	if not there or absf(end.y - to.y) > 0.5:
		return "wanted %s, got to %s" % [str(to), str(end.snappedf(0.1))]
	return ""
