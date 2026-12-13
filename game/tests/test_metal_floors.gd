extends RefCounted
## #1805: the real player's footsteps report metal on gantries and catwalks, not on the yard floor.

const YARD := "res://levels/level4/l4_a2_killing_yard.tscn"
const PLAZA := "res://levels/level3/l3_a2_overpass_plaza.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_killing_yard_gantry_deck_is_metal_and_the_yard_floor_is_not() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, YARD)
	# GantryDeck: 34 x 1 x 3 m, top at 7 m (a baked `CollisionShape3D` under `BakedCollision`)
	await _expect_steps(tree, scene, Vector3(6.0, 7.05, 0.0), PI * 0.5, true, "GantryDeck")
	await _expect_steps(tree, scene, Vector3(6.0, 0.05, 12.0), PI * 0.5, false, "YardFloor")
	_cleanup(tree, scene)


func test_overpass_plaza_catwalk_is_metal() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, PLAZA)
	var deck := scene.find_child("WestSpurCatwalk", true, false) as Node3D
	if deck == null:
		fail("no WestSpurCatwalk")
	else:
		# 8 m long along z, slightly sloped: start on the far end and walk along it
		await _expect_steps(tree, scene, deck.to_global(Vector3(0.0, 0.3, 2.5)), 0.0, true, "WestSpurCatwalk")
	_cleanup(tree, scene)


## Drops the real player at `at`, walks along `yaw` until the first footstep and checks its metal flag.
func _expect_steps(tree: SceneTree, scene: Node3D, at: Vector3, yaw: float, want: bool, label: String) -> void:
	var player := scene.get_node("Player") as Player
	var audio := player.get_node(^"MovementAudio") as PlayerMovementAudio
	player.global_position = at
	player.rotation = Vector3(0.0, yaw, 0.0)
	player.velocity = Vector3.ZERO
	await _ticks(tree, 30)
	var seen: Array[bool] = []
	var on_sound := func(cue: StringName, _db: float, metal: bool) -> void:
		if cue == &"step":
			seen.append(metal)
	audio.sound_played.connect(on_sound)
	Input.action_press(&"move_forward")
	for _i: int in 90:
		await tree.physics_frame
		if not seen.is_empty():
			break
	Input.action_release(&"move_forward")
	audio.sound_played.disconnect(on_sound)
	if seen.is_empty():
		fail("%s: no footstep (player at %s, on floor %s)" % [label, player.global_position, player.is_on_floor()])
	elif absf(player.global_position.y - at.y) > 0.5:
		fail("%s: walked off the surface before the step (player at %s)" % [label, player.global_position])
	elif seen[0] != want:
		fail("%s: step metal == %s, want %s (player at %s)" % [label, seen[0], want, player.global_position])


func _load(tree: SceneTree, path: String) -> Node3D:
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await _ticks(tree, 4)
	return scene


func _cleanup(tree: SceneTree, scene: Node) -> void:
	tree.root.remove_child(scene)
	scene.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in count:
		await tree.physics_frame
