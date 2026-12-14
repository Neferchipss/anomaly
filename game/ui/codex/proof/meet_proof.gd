extends Node
## #2255 proof capture only: each enemy met in its own arena, with that arena's player and HUD, the
## intro triggered by its own first-sight scan. Run it as a movie (`clip`, `direct`); it also saves
## still frames of each stage to `proof_out/meet_<id>_<n>_<stage>.png` and quits when all are done.
## `-- --only=brute` runs one.

const SAVE := "user://meet_proof.cfg"
## id, arena, spawn marker, metres stepped from the marker toward the player's spawn, player's distance.
const CASES: Array[Array] = [
	[&"jackal_claw", "res://levels/level1/l1_a1_dry_cistern.tscn", "jackal_claw_archway_west", 3.0, 9.0],
	[&"jackal_pouncer", "res://levels/level2/l2_a1_crusher_pit.tscn", "jackal_pouncer_ne_roof", 6.0, 9.0],
	[&"scrap_kite", "res://levels/level2/l2_a2_hanging_derrick.tscn", "jackal_pouncer_ne_berm", 6.0, 11.0],
	[&"brute", "res://levels/level3/l3_a2_overpass_plaza.tscn", "brute_north_tunnel", 7.0, 11.0],
	[&"herald", "res://levels/level4/l4_a1_checkpoint_rampart.tscn", "herald_bridge_east", 0.0, 9.0],
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.remove_absolute(SAVE)
	DirAccess.make_dir_recursive_absolute("res://proof_out")
	EnemyCodex.save_path = SAVE
	EnemyCodex.load_from_disk()
	var only := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	for case: Array in CASES:
		if only == "" or only == String(case[0]):
			await _meet(case)
	get_tree().quit()


func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


func _save(id: StringName, n: int, stage: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://proof_out/meet_%s_%d_%s.png" % [id, n, stage])
	print("FRAME %s %s at movie frame %d" % [id, stage, Engine.get_process_frames()])


## Stands the player where the enemy is in clear view, as near the asked side and distance as it can.
## Returns the flat direction from the enemy to the player.
func _stand(player: Node3D, enemy: Node3D, toward: Vector3, distance: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = enemy.get_world_3d().direct_space_state
	var heart: Vector3 = enemy.global_position + Vector3.UP * 1.2
	for degrees: float in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
		var way: Vector3 = toward.rotated(Vector3.UP, deg_to_rad(degrees))
		var spot: Vector3 = enemy.global_position + way * distance
		var down := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.0, spot + Vector3.DOWN * 2.0, 1)
		var floor_hit: Dictionary = space.intersect_ray(down)
		if floor_hit.is_empty() or absf((floor_hit["position"] as Vector3).y - enemy.global_position.y) > 0.6:
			continue
		var feet: Vector3 = floor_hit["position"]
		var clear := true
		for height: float in [0.6, 1.6]:
			var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * height, heart, 1)
			var hit: Dictionary = space.intersect_ray(ray)
			if not hit.is_empty() and hit["collider"] is StaticBody3D and not enemy.is_ancestor_of(hit["collider"]):
				clear = false
		if clear:
			player.global_position = feet + Vector3.UP * 0.1
			player.rotation.y = atan2(way.x, way.z)
			return way
	print("FAIL no clear spot")
	return toward


func _meet(case: Array) -> void:
	var id: StringName = case[0]
	DirAccess.remove_absolute(SAVE)
	EnemyCodex.load_from_disk()
	for other: Dictionary in CodexEntries.ENTRIES:
		if other["id"] != id:
			EnemyCodex.mark_seen(other["id"])
	var arena: Node = (load(case[1]) as PackedScene).instantiate()
	add_child(arena)
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	await _wait(4)
	var player := arena.find_child("Player", true, false) as Node3D
	var intro := arena.find_child("EnemyIntro", true, false) as EnemyIntro
	intro.set_process(false) # until everything stands
	var marker := arena.find_child(case[2], true, false) as Node3D
	var spawn := arena.find_child("PlayerSpawn", true, false) as Node3D
	var toward: Vector3 = spawn.global_position - marker.global_position
	toward.y = 0.0
	toward = toward.normalized()
	var at: Vector3 = marker.global_position + toward * float(case[3])
	var enemy := (load(CodexEntries.find(id)["scene"]) as PackedScene).instantiate() as Node3D
	arena.add_child(enemy)
	enemy.global_position = at
	toward = _stand(player, enemy, toward, float(case[4]))
	enemy.look_at(at + toward, Vector3.UP)
	await _wait(30)
	await _save(id, 0, "gameplay")
	intro.set_process(true)
	var guard := 0
	while not intro.is_open() and guard < 90:
		await _wait(1)
		guard += 1
	if not intro.is_open():
		print("FAIL %s was never introduced" % id)
		arena.queue_free()
		return
	if not intro.has_method(&"is_shot_playing"):
		# The "before" pictures: run over an older intro, which cut away and waited on a text card.
		await _save(id, 1, "old_cut")
		while not intro.is_card_shown():
			await _wait(1)
		await _wait(30)
		await _save(id, 3, "old_card")
		intro.close()
		arena.queue_free()
		await _wait(5)
		return
	await _wait(8)
	await _save(id, 1, "travel")
	while intro.is_open() and not intro.call(&"is_shot_playing") and not intro.is_card_shown():
		await _wait(1)
	await _wait(20)
	await _save(id, 2, "entrance")
	while intro.is_open() and not intro.is_card_shown():
		await _wait(1)
	await _wait(30)
	print("CARD %s weak/parry %s" % [id, intro.call(&"callout_ends")])
	await _save(id, 3, "codex")
	while intro.is_card_shown():
		await _wait(1)
	await _wait(8)
	await _save(id, 4, "back")
	while intro.is_open():
		await _wait(1)
	await _wait(20)
	await _save(id, 5, "gameplay_after")
	arena.queue_free()
	for node: Node in get_tree().get_nodes_in_group(&"enemy"):
		node.queue_free()
	await _wait(5)
