extends RefCounted
## Level 3 side task (#1516): a locked grapple line back up from the Killing Yard into the Checkpoint Rampart. A
## padlock on a detour (behind a post on the north bunker ledge) opens it. The test fights nothing: it force-clears
## the arenas, shoots the padlock, grapples to the hook with the real input and walks back into the Rampart.

const SCENE_PATH := "res://levels/level3/level_3.tscn"
const ARENAS: Array[String] = ["A1CheckpointRampart/Arena", "A2KillingYard/Arena"]
## Feet on the Yard floor where the grapple starts, and the z the walk back must pass (inside the Rampart).
const START_FEET := Vector3(0.0, 5.0, -59.5)
const RAMPART_Z := -30.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## Shot during the fight, the hook stays dark until the arena is won (a locked arena has no way out).
func test_hook_stays_dark_until_the_arena_is_cleared() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	var gate: Node = scene.get_node_or_null("ShortcutYard")
	if gate == null:
		fail("no ShortcutYard")
		_cleanup(tree, scene)
		return
	(gate.get_node("Padlock/Weakpoint") as Hurtbox).hit(20.0, null)
	await _ticks(tree, 4)
	var hook: GrapplePoint = gate.get_node("Hook") as GrapplePoint
	if hook.enabled or bool(gate.get("is_open")):
		fail("the way back opened before the Yard was cleared")
	_clear(scene, 1)
	await _ticks(tree, 4)
	if not hook.enabled or not bool(gate.get("is_open")):
		fail("clearing the Yard after the shot did not open the way back")
	_cleanup(tree, scene)


func test_the_padlock_opens_the_way_back_to_the_rampart() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	var gate: Node = scene.get_node_or_null("ShortcutYard")
	if gate == null:
		fail("no ShortcutYard")
		_cleanup(tree, scene)
		return
	var player: Player = scene.get_node("Player") as Player
	var hook: GrapplePoint = gate.get_node("Hook") as GrapplePoint
	var locked: Node3D = gate.get_node("Locked") as Node3D
	var open_marks: Node3D = gate.get_node("Open") as Node3D
	var padlock: Node3D = gate.get_node("Padlock") as Node3D
	for i: int in range(ARENAS.size()):
		_clear(scene, i)
	await _ticks(tree, 90)
	if hook.enabled or not locked.visible or open_marks.visible:
		fail("the way back is not locked before the padlock is shot")
	# The padlock can be hit from where a player stands behind its post.
	var weak: Hurtbox = padlock.get_node("Weakpoint") as Hurtbox
	var eye: Vector3 = padlock.global_position + padlock.global_basis.z * 1.6 + Vector3(0, 0.6, 0)
	var query := PhysicsRayQueryParameters3D.create(eye, weak.global_position)
	var seen: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(query)
	if seen.is_empty() or seen.collider != weak:
		fail("the weakpoint is not in sight from in front of it: %s" % str(seen.get("collider")))
	weak.hit(20.0, null)
	await _ticks(tree, 6)
	if not hook.enabled or locked.visible or not open_marks.visible:
		fail("the way back did not open")
	# From the arena floor, aim at the hook and press grapple.
	var feet: Vector3 = START_FEET
	player.global_position = feet
	player.velocity = Vector3.ZERO
	await _ticks(tree, 20)
	var camera: Camera3D = player.get_node("Camera") as Camera3D
	var to: Vector3 = hook.global_position - camera.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _ticks(tree, 4)
	var grapple: Node = player.get_node("Abilities/Grapple")
	if grapple.get("current_target") != hook:
		fail("the hook cannot be aimed at from %s (target %s)" % [str(feet), str(grapple.get("current_target"))])
	Input.action_press(&"grapple")
	await _ticks(tree, 2)
	Input.action_release(&"grapple")
	await _ticks(tree, 120)
	if player.global_position.z < hook.global_position.z - 1.0 \
			or player.global_position.y < hook.global_position.y - 2.0:
		fail("the pull ended at %s, not up at the hook %s" % [str(player.global_position), str(hook.global_position)])
	# Walk back (+Z) into the earlier arena.
	player.rotation.y = PI
	camera.rotation.x = 0.0
	Input.action_press(&"move_forward")
	for i: int in range(360):
		await tree.physics_frame
		if player.global_position.z > RAMPART_Z:
			break
	Input.action_release(&"move_forward")
	if player.global_position.z <= RAMPART_Z or player.global_position.y < hook.global_position.y - 2.5:
		fail("walked back only to %s" % str(player.global_position))
	_cleanup(tree, scene)


func _clear(scene: Node3D, index: int) -> void:
	var arena: Node = scene.get_node(ARENAS[index])
	arena.call(&"start_arena", scene.get_node("Player"))
	arena.call(&"_clear_arena")


func _load_scene(tree: SceneTree) -> Node3D:
	var inst: Node3D = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(inst)
	await _ticks(tree, 6)
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	for action: StringName in [&"grapple", &"move_forward"]:
		Input.action_release(action)
	tree.paused = false
	tree.root.remove_child(node)
	node.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
