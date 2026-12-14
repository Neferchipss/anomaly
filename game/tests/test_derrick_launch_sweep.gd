extends RefCounted
## #2292: from every ring of the Hanging Derrick, at full grapple speed (and 1.4 x it) in odd directions, with
## the player steering in flight, the player stays inside the arena and comes down in it. The rings themselves
## are also pulled to from odd angles by test_grapple_stays_in_arena.gd.

const LEVEL := "res://levels/level2/level_2.tscn"
const DT := 1.0 / 60.0
const STEPS := 480
## [x min, z min, x max, z max]: the yard, the entry alcove, the exit corridor (arena = level space).
const RECTS: Array = [[-19.0, -17.0, 19.0, 17.0], [-4.6, 17.0, 4.6, 24.0], [-3.0, -24.3, 3.0, -17.0]]
## The invisible lid sits at 16.5; nothing may be above it.
const CEILING_Y := 16.6
const ELEVATIONS_DEG: Array[float] = [8.0, 33.0, 57.0, 81.0]
const AZIMUTH_STEPS := 11
const STEER: Array[StringName] = [&"", &"move_forward", &"move_left", &"move_back"]
## Extra starts beyond the rings: high over the alcove doorway and the exit gate, where the side walls stop.
const EXTRA_STARTS: Array[Vector3] = [Vector3(0.0, 13.0, 15.5), Vector3(0.0, 13.0, -15.0), Vector3(3.0, 12.0, 20.0)]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_full_speed_launch_leaves_the_derrick() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = (load(LEVEL) as PackedScene).instantiate() as Node3D
	var none: Array[ArenaWave] = []
	(level.get_node(^"A2HangingDerrick/Arena") as Arena).waves = none
	tree.root.add_child(level)
	for i: int in 8:
		await tree.physics_frame
	var arena: Node3D = level.get_node(^"A2HangingDerrick") as Node3D
	for door: Node in arena.find_children("*", "Node3D", true, false):
		if door is ArenaDoor:
			(door as ArenaDoor).lock(true)
	var player: Player = level.get_node(^"Player") as Player
	player.set_physics_process(false)
	var starts: Array[Vector3] = EXTRA_STARTS.duplicate()
	for n: Node in tree.get_nodes_in_group(&"grapple_point"):
		if arena.is_ancestor_of(n):
			starts.append((n as Node3D).global_position + Vector3(0.0, 0.3, 0.0))
	if starts.size() < EXTRA_STARTS.size() + 5:
		fail("expected at least 5 rings, found %d" % (starts.size() - EXTRA_STARTS.size()))
	await tree.physics_frame # all of it in one physics tick, so move_and_slide uses DT
	var top: float = Player.top_grapple_exit_speed(Tune.data)
	var cases := 0
	for s: int in starts.size():
		var escapes := 0
		var first := ""
		for a: int in AZIMUTH_STEPS:
			var azimuth: float = TAU * (a + 0.37) / AZIMUTH_STEPS
			for e: int in ELEVATIONS_DEG.size():
				var elevation: float = deg_to_rad(ELEVATIONS_DEG[e])
				var speed: float = top * (1.0 if (a + e) % 2 == 0 else 1.4)
				var velocity := Vector3(cos(azimuth) * cos(elevation), sin(elevation),
						sin(azimuth) * cos(elevation)) * speed
				cases += 1
				var out: String = _fly(player, starts[s], velocity, STEER[(a + e + s) % STEER.size()])
				if not out.is_empty():
					escapes += 1
					if first.is_empty():
						first = "velocity %s: %s" % [velocity.snappedf(0.1), out]
		if escapes > 0:
			fail("from %s: %d launches leave the arena, first %s" % [starts[s].snappedf(0.1), escapes, first])
	print("LAUNCH SWEEP %d launches from %d starts at %.1f m/s and 1.4 x" % [cases, starts.size(), top])
	tree.root.remove_child(level)
	level.free()


## One flight. Returns "" (stayed in and landed or still inside) or how it got out.
func _fly(player: Player, start: Vector3, velocity: Vector3, steer: StringName) -> String:
	player.get_node(^"Health").set("is_dead", false)
	player.input_enabled = true
	player.motion_locked = false
	player.global_position = start
	player.velocity = Vector3.ZERO
	player.call(&"_clear_air")
	player.set("_last_floor_y", start.y)
	player.rotation.y = atan2(-velocity.x, -velocity.z)
	player.launch(velocity, &"grapple")
	if not steer.is_empty():
		Input.action_press(steer)
	var out := ""
	for step: int in STEPS:
		player.call(&"_physics_process", DT)
		var at: Vector3 = player.global_position
		if at.y > CEILING_Y or at.y < -5.0 or not _inside(at):
			out = "out at %s" % at.snappedf(0.1)
			break
		if step > 10 and player.is_on_floor():
			break
	if not steer.is_empty():
		Input.action_release(steer)
	return out


func _inside(at: Vector3) -> bool:
	for r: Array in RECTS:
		if at.x >= r[0] and at.z >= r[1] and at.x <= r[2] and at.z <= r[3]:
			return true
	return false
