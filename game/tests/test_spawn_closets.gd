extends RefCounted
## #2221: the player cannot walk into the dark closet behind a spawn chute; enemies, shots and the grapple can.

const ARENAS: Array[String] = [
	"res://levels/level1/l1_a1_dry_cistern.tscn",
	"res://levels/level1/l1_a2_windmill_basin.tscn",
	"res://levels/level2/l2_a1_crusher_pit.tscn",
	"res://levels/level3/l3_a2_overpass_plaza.tscn",
	"res://levels/level4/l4_a1_checkpoint_rampart.tscn",
	"res://levels/level4/l4_a2_killing_yard.tscn",
	"res://levels/level5/l5_a1_furnace_foundry.tscn",
	"res://levels/level5/l5_boss_heart.tscn",
]
const CHUTE := "res://levels/props/spawn_chute.tscn"
const PLAYER := "res://player/player.tscn"
const CLAW := "res://enemies/jackal_claw/jackal_claw.tscn"
## The deepest a player's centre may sit, in chute space (the mouth is at -0.08).
const OUT_Z := -0.3

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_player_pushed_into_each_closet_stays_out() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in ARENAS:
		var arena: Node3D = (load(path) as PackedScene).instantiate()
		tree.root.add_child(arena)
		for area: Node in arena.find_children("*", "Area3D", true, false):
			# no waves: only the closets are under test (pickups read their own overlaps, leave them on)
			if not area is Pickup:
				(area as Area3D).monitoring = false
		var player: CharacterBody3D = null
		for body: Node in arena.find_children("*", "CharacterBody3D", true, false):
			if body.has_method(&"launch"):
				player = body
		if player == null:
			player = (load(PLAYER) as PackedScene).instantiate()
			arena.add_child(player)
		var chutes: Array[Node] = arena.find_children("*", "Marker3D", true, false).filter(
			func(n: Node) -> bool: return n is SpawnChute)
		if chutes.is_empty():
			fail("%s: no spawn chute found" % path)
		for chute: SpawnChute in chutes:
			var label: String = "%s %s" % [path.get_file(), chute.name]
			var back: Vector3 = chute.global_basis.z.normalized()
			# walked in from the front
			player.global_position = chute.to_global(Vector3(0, 0.05, -1.2))
			player.rotation.y = atan2(-back.x, -back.z)
			player.velocity = Vector3.ZERO
			Input.action_press(&"move_forward")
			var deepest: float = -INF
			for i: int in 40:
				await tree.physics_frame
				deepest = maxf(deepest, chute.to_local(player.global_position).z)
			Input.action_release(&"move_forward")
			# one tick of lag: the check runs after the player's own step
			if deepest > 0.0:
				fail("%s: walked in to local z %.2f" % [label, deepest])
			# thrown right in (dash, satchel, grapple)
			player.global_position = chute.to_global(Vector3(0.3, 0.05, 0.9))
			player.velocity = back * 20.0
			for i: int in 3:
				await tree.physics_frame
			var at: Vector3 = chute.to_local(player.global_position)
			if at.z > OUT_Z:
				fail("%s: pushed in, stayed in at %s" % [label, at.snappedf(0.01)])
		arena.queue_free()
		await tree.physics_frame


func test_an_enemy_walks_out_and_shots_reach_the_back_wall() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 1, 30)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var chute: SpawnChute = (load(CHUTE) as PackedScene).instantiate()
	world.add_child(chute)
	var player: CharacterBody3D = (load(PLAYER) as PackedScene).instantiate()
	world.add_child(player)
	player.global_position = Vector3(0, 0.05, -8)
	var claw: CharacterBody3D = (load(CLAW) as PackedScene).instantiate()
	world.add_child(claw)
	claw.global_position = Vector3(0, 0.1, 0.9)
	claw.call(&"set_target", player)
	for i: int in 2:
		await tree.physics_frame
	var query := PhysicsRayQueryParameters3D.create(Vector3(0.6, 1.5, -4), Vector3(0.6, 1.5, 4), 0xFFFFFFFF,
		[claw.get_rid(), player.get_rid()])
	var hit: Dictionary = chute.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit.position as Vector3).z < 1.4:
		fail("a ray into the closet stopped at %s, expected the back wall" % [hit.get("position", "nothing")])
	var best: float = claw.global_position.z
	for i: int in 180:
		await tree.physics_frame
		best = minf(best, claw.global_position.z)
	if best > -1.5:
		fail("the claw did not walk out of the closet (best z %.2f)" % best)
	world.queue_free()
	await tree.physics_frame


func get_failures() -> Array[String]:
	return _failed
