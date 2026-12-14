extends RefCounted
## #2258: no grapple in an arena may end outside it. In the assembled level the real player and grapple pull
## to every hook from 8 directions, 3 distances and every floor height under the start (plus a jumping start),
## letting go early, halfway or at the end, with and without the landing jump. A case fails when the player
## leaves the arena's walls (crossing a wall face means being over or through it) or falls out of the floor.
## Killing Yard (l4_a2) belongs to another task: its escapes are printed, not failed.

const DT := 1.0 / 60.0
const STEPS := 360
const DISTANCES: Array[float] = [5.0, 11.0, 19.0]
## Seconds after the pull starts that `jump` lets go; -1 = ride to the end.
const RELEASES: Array[float] = [-1.0, 0.16, 0.6]

## Arenas in their own local space: `inside` = floor rectangles [x_min, z_min, x_max, z_max] within the walls.
## `octagon` = [nx, nz, max]: in the main rectangle also nx*|x| + nz*|z| <= max (chamfered corners).
const ARENAS: Dictionary = {
	"crusher_pit": {"level": "res://levels/level1/level_1.tscn", "node": "CrusherPit",
		"inside": [[-17.0, -15.0, 17.0, 15.0], [-4.6, 15.0, 4.6, 22.0], [-3.0, -22.0, 3.0, -15.0]]},
	"hanging_derrick": {"level": "res://levels/level2/level_2.tscn", "node": "A2HangingDerrick",
		"inside": [[-19.0, -17.0, 19.0, 17.0], [-4.6, 17.0, 4.6, 24.0], [-3.0, -24.0, 3.0, -17.0]]},
	"slanted_bazaar": {"level": "res://levels/level2/level_2.tscn", "node": "A1SlantedBazaar",
		# the second box is the entry ledge: up to the shut entrance door's face, and you can walk back down (#2274)
		"inside": [[-13.0, -23.0, 13.0, 23.5], [-2.25, 22.0, 2.25, 24.0]]},
	"overpass_plaza": {"level": "res://levels/level2/level_2.tscn", "node": "A2OverpassPlaza",
		"inside": [[-22.0, -19.0, 22.0, 19.0], [-2.8, 19.0, 2.8, 26.2], [-3.1, -27.4, 3.1, -19.0],
			[6.0, -26.1, 10.0, -19.0]], "octagon": [0.588, 0.809, 22.3]},
	"checkpoint_rampart": {"level": "res://levels/level3/level_3.tscn", "node": "A1CheckpointRampart",
		"inside": [[-16.0, -13.0, 16.0, 13.0], [-2.5, 13.0, 2.5, 20.3], [-2.3, -20.3, 2.3, -13.0]]},
	"killing_yard": {"level": "res://levels/level3/level_3.tscn", "node": "A2KillingYard", "report_only": true,
		"inside": [[-29.0, -24.0, 29.0, 24.0], [28.9, -12.0, 44.0, 12.0], [-3.0, 24.0, 3.0, 31.6],
			[-8.0, -31.1, -4.0, -24.0]]},
	"furnace_foundry": {"level": "res://levels/level3/level_3.tscn", "node": "A1Foundry",
		"inside": [[-21.0, -18.0, 21.0, 18.0], [-2.2, 18.0, 2.2, 31.2], [-17.2, -26.0, -12.8, -18.0]]},
	# the boss hall is a dome that widens upward: past this radius or height is outside it
	"boss_heart": {"level": "res://levels/level5/l5_boss_heart.tscn", "node": ".", "radius": 35.0, "top": 40.0},
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_grapples_keep_you_in_the_arena() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var levels: Dictionary = {}
	for arena_id: String in ARENAS:
		var path: String = ARENAS[arena_id]["level"]
		if not levels.has(path):
			levels[path] = []
		levels[path].append(arena_id)
	for path: String in levels:
		var level: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(level)
		for i: int in 8:
			await tree.physics_frame
		for arena_id: String in levels[path]:
			await _check_arena(tree, level, arena_id)
		tree.root.remove_child(level)
		level.free()
		await tree.physics_frame


func _check_arena(tree: SceneTree, level: Node3D, arena_id: String) -> void:
	var cfg: Dictionary = ARENAS[arena_id]
	var arena: Node3D = level.get_node(String(cfg["node"])) as Node3D
	var player: Player = level.find_children("Player", "CharacterBody3D", true, false)[0] as Player
	var grapple: Node = player.get_node("Abilities/Grapple")
	for trigger: Node in arena.find_children("TriggerVolume", "Area3D", true, false):
		(trigger as Area3D).monitoring = false
	for door: Node in arena.find_children("*", "Node3D", true, false):
		if door is ArenaDoor:
			(door as ArenaDoor).lock(true)
	# stand in the arena so level streaming has it awake
	player.set_physics_process(true)
	grapple.set_physics_process(false)
	player.global_position = arena.to_global(Vector3(0.0, 1.0, 8.0))
	player.velocity = Vector3.ZERO
	for i: int in 30:
		await tree.physics_frame
	player.set_physics_process(false)
	(player.get_node("ToolUnlocks") as ToolUnlocks).start_with(ToolUnlocks.ALL)

	var hooks: Array[Node3D] = []
	for n: Node in tree.get_nodes_in_group(&"grapple_point"):
		if arena.is_ancestor_of(n):
			hooks.append(n as Node3D)
	if hooks.is_empty():
		fail("%s: no grapple points found" % arena_id)
		return
	await tree.physics_frame # everything below runs inside one physics tick, so move_and_slide uses DT
	for hook: Node3D in hooks:
		var cases := 0
		var escapes := 0
		var first := ""
		var at: Vector3 = arena.to_local(hook.global_position)
		for angle: int in 8:
			for distance: float in DISTANCES:
				var xz := Vector2(at.x, at.z) + Vector2.from_angle(TAU * angle / 8.0) * distance
				if not _inside(cfg, Vector3(xz.x, 0.0, xz.y), 0.6):
					continue
				for start: Vector3 in _starts(player, arena, xz):
					for release: float in RELEASES:
						for hop: bool in [false, true]:
							var result: String = _run(player, grapple, arena, cfg, hook, start, release, hop)
							if result == "skip":
								continue
							cases += 1
							if not result.is_empty():
								escapes += 1
								if first.is_empty():
									first = "from %s release %.2f hop %s: %s" % [start.snappedf(0.1), release, hop, result]
		print("GRAPPLE %s %s %s: %d pulls, %d outside %s" % [arena_id, hook.name, at.snappedf(0.1), cases, escapes, first])
		if escapes > 0 and not cfg.get("report_only", false):
			fail("%s %s: %d of %d pulls end outside, first %s" % [arena_id, hook.name, escapes, cases, first])


## Feet positions on every floor under `xz` (arena space) with room to stand, plus the top of a jump over the lowest.
func _starts(player: Player, arena: Node3D, xz: Vector2) -> Array[Vector3]:
	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	var found: Array[Vector3] = []
	var from_y := 12.0
	for i: int in 4:
		var query := PhysicsRayQueryParameters3D.create(arena.to_global(Vector3(xz.x, from_y, xz.y)),
				arena.to_global(Vector3(xz.x, -4.0, xz.y)))
		query.exclude = [player.get_rid()]
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			break
		var y: float = arena.to_local(hit["position"]).y
		from_y = y - 0.6
		if (hit["normal"] as Vector3).y < 0.7:
			continue
		var stand := Vector3(xz.x, y + 0.05, xz.y)
		var t: Transform3D = player.global_transform
		t.origin = arena.to_global(stand)
		if not player.test_move(t, Vector3.UP * 0.05):
			found.append(stand)
	if not found.is_empty():
		found.append(found[found.size() - 1] + Vector3.UP * 1.3)
	return found


## One pull. Returns "" (stayed in), "skip" (no such pull: out of sight or range) or how it got out.
func _run(player: Player, grapple: Node, arena: Node3D, cfg: Dictionary, hook: Node3D, start: Vector3,
		release: float, hop: bool) -> String:
	Input.action_release(&"move_forward")
	grapple.call(&"reset")
	player.get_node("Health").set("is_dead", false)
	player.input_enabled = true
	player.motion_locked = false
	player.global_position = arena.to_global(start)
	player.velocity = Vector3.ZERO
	player.call(&"_clear_air")
	player.set("_last_floor_y", player.global_position.y)
	var to: Vector3 = hook.global_position - player.global_position
	var camera: Camera3D = player.get_node("Camera") as Camera3D
	player.global_rotation.y = atan2(-to.x, -to.z)
	camera.rotation.x = 0.0
	var eye: Vector3 = camera.global_position
	var distance: float = eye.distance_to(hook.global_position)
	if distance > Tune.data.grapple_range_m or distance < Tune.data.grapple_min_range_m \
			or not grapple.call(&"_has_line_of_sight", eye, hook):
		return "skip"
	grapple.call(&"_start_pull", hook)
	Input.action_press(&"move_forward")
	var hopped := false
	var still := 0
	var out := ""
	for step: int in STEPS:
		if grapple.call(&"is_pulling"):
			if release >= 0.0 and step * DT >= release and bool(grapple.call(&"release_early")):
				pass
			else:
				grapple.call(&"step", DT)
		if not grapple.call(&"is_pulling"):
			player.call(&"_physics_process", DT)
			if player.is_on_floor():
				if hop and not hopped:
					hopped = true
					var v: Vector3 = player.velocity
					v.y = sqrt(2.0 * Tune.data.player_gravity_mps2 * Tune.data.player_jump_height_m)
					player.velocity = v
					player.call(&"_apply_hop", Tune.data)
					player.launch(player.velocity, &"grapple")
				else:
					still += 1
					if still > 45:
						break
		var here: Vector3 = arena.to_local(player.global_position)
		if not _inside(cfg, here, 0.0):
			out = "out at %s" % here.snappedf(0.1)
			break
		if here.y < -5.0:
			out = "fell out at %s" % here.snappedf(0.1)
			break
	Input.action_release(&"move_forward")
	return out


func _inside(cfg: Dictionary, at: Vector3, margin: float) -> bool:
	if cfg.has("radius"):
		return Vector2(at.x, at.z).length() <= cfg["radius"] - margin and at.y <= cfg["top"]
	var rects: Array = cfg["inside"]
	for i: int in rects.size():
		var r: Array = rects[i]
		if at.x < r[0] + margin or at.z < r[1] + margin or at.x > r[2] - margin or at.z > r[3] - margin:
			continue
		if i == 0 and cfg.has("octagon"):
			var o: Array = cfg["octagon"]
			if o[0] * absf(at.x) + o[1] * absf(at.z) > o[2] - margin:
				continue
		return true
	return false
