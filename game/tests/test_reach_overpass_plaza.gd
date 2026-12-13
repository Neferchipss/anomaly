extends RefCounted
## #1999: the Overpass Plaza (in the assembled level_2) holds the player. Three chained satchel jumps never leave
## it, no standing spot is a trap, and the things that look solid are solid (wall shacks, tunnel portal, flattened
## buses, exit lamps). Coordinates are plaza-local unless said otherwise.

const LEVEL := "res://levels/level2/level_2.tscn"
const OFF := Vector3(0.0, -9.27, -106.4)  # the plaza inside level_2

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## [name, feet position, heading]
func test_three_chained_satchel_jumps_never_leave_the_plaza() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	var player := level.get_node("Player") as Player
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	var cooldown: float = Tune.data.satchel_throw_cooldown_s
	Tune.data.satchel_throw_cooldown_s = 0.0
	player.get_node(^"ToolUnlocks").call(&"start_with", [&"grapple", &"volley", &"satchel"] as Array[StringName])
	var attempts: Array = [
		["deck west", Vector3(-19.0, 6.6, 0.0), Vector3(-1, 0, 0)],
		["deck east", Vector3(19.0, 6.6, 0.0), Vector3(1, 0, 0)],
		["deck south edge", Vector3(10.0, 6.6, 1.8), Vector3(0, 0, 1)],
		["broken bridge north", Vector3(0.0, 6.6, 1.1), Vector3(0, 0, -1)],
		["north-west ledge", Vector3(-13.0, 6.1, -13.0), Vector3(-1, 0, -1)],
		["north-east ledge", Vector3(12.0, 6.1, -13.0), Vector3(1, 0, -1)],
		["floor south", Vector3(5.0, 0.1, 16.0), Vector3(0, 0, 1)],
		["floor north", Vector3(-4.0, 0.1, -14.0), Vector3(0, 0, -1)],
		["floor west", Vector3(-13.0, 0.1, -4.5), Vector3(-1, 0, 0)],
		["floor east", Vector3(13.0, 0.1, -4.5), Vector3(1, 0, 0)],
		["south-west chamfer", Vector3(-13.0, 0.1, 12.0), Vector3(-1, 0, 1)],
		["south-east chamfer", Vector3(13.0, 0.1, 12.0), Vector3(1, 0, 1)],
		["west mid terrace", Vector3(-19.0, 3.4, 9.8), Vector3(-1, 0, 0)],
		["entry alcove", Vector3(0.0, 3.6, 23.0), Vector3(1, 0, 0.3)],
		["exit stub", Vector3(8.0, 0.1, -22.0), Vector3(1, 0, -0.3)],
		["north tunnel", Vector3(0.0, 0.1, -23.0), Vector3(-1, 0, -0.3)],
	]
	var highest: float = -100.0
	for a: Array in attempts:
		var from: Vector3 = OFF + (a[1] as Vector3)
		var heading: Vector3 = (a[2] as Vector3).normalized()
		if a[0] == "north tunnel":
			level.get_node("A2OverpassPlaza/NorthTunnelShutter").call(&"unlock")
		player.global_position = from
		player.velocity = Vector3.ZERO
		player.rotation.y = atan2(-heading.x, -heading.z)
		satchel.call(&"set_satchel_count", 3)
		await tree.physics_frame
		var out: String = ""
		var top: float = -100.0
		var frames: int = 0
		var thrown: int = 0
		while frames < 360 and out == "":
			if thrown < 3 and (frames == 0 or player.velocity.y <= 0.0) and satchel.call(&"throw_charge"):
				thrown += 1
				var charge: Node3D = satchel.call(&"get_live_charge")
				charge.call(&"stick_at", player.global_position, Vector3.UP, null)
				for i: int in 12:
					await tree.physics_frame
				satchel.call(&"detonate")
				for i: int in 4:
					await tree.physics_frame
				frames += 16
			await tree.physics_frame
			frames += 1
			# Climb first: steer outward only above the lips (16.3-17.5 m), the way over the wall.
			if player.global_position.y - OFF.y > 18.0:
				Input.action_press(&"move_forward")
			var p: Vector3 = player.global_position - OFF
			top = maxf(top, p.y)
			if not _inside(p):
				out = str(p)
		Input.action_release(&"move_forward")
		highest = maxf(highest, top)
		print("    %s: top %.1f, ends %s" % [a[0], top, str(player.global_position - OFF)])
		# Landing on a lip is no trap: walking back toward the middle drops off it.
		if out == "" and player.global_position.y - OFF.y > 16.0:
			var back: Vector3 = OFF - player.global_position
			player.rotation.y = atan2(-back.x, -back.z)
			Input.action_press(&"move_forward")
			for i: int in 180:
				await tree.physics_frame
			Input.action_release(&"move_forward")
			if player.global_position.y - OFF.y > 10.0:
				fail("%s: stranded up at %s" % [a[0], str(player.global_position - OFF)])
		if thrown < 3 and out == "":
			fail("%s: only %d satchels went off, the attempt proves nothing" % [a[0], thrown])
		if out != "":
			fail("%s: got out of the plaza at %s (highest %.1f m)" % [a[0], out, top])
	Tune.data.satchel_throw_cooldown_s = cooldown
	if highest < 25.0:
		fail("the chains only reached %.1f m, too low to test the walls" % highest)
	_free(tree, level)


## A body that walks and jumps in 16 directions from every standing spot (1 m grid, every floor) gets 1.5 m away.
func test_no_standing_spot_is_a_trap() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	# The two secret pockets are shut rooms until their lock is shot: open them, so their floor can be walked out of.
	for pocket: String in ["L3Ledger/Secrets/OpenSecret/Door", "Ledger/Secrets/ToolSecret/Door"]:
		level.get_node(pocket).free()
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var body := CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	body.add_child(col)
	body.collision_layer = 0
	body.collision_mask = 1
	level.add_child(body)
	(level.get_node("Player") as CharacterBody3D).global_position = OFF + Vector3(0, 0.1, 0)
	level.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	await tree.physics_frame
	var g: float = Tune.data.player_gravity_mps2
	var jump: float = sqrt(2.0 * g * Tune.data.player_jump_height_m)
	var dt: float = 1.0 / 60.0
	var traps: Array[String] = []
	var spots: int = 0
	for ix: int in range(-22, 23):
		for iz: int in range(-20, 26):
			for spot: Vector3 in _floors(space, OFF + Vector3(ix, 0.0, iz), [(level.get_node("Player") as CharacterBody3D).get_rid(), body.get_rid()]):
				spots += 1
				var free_to_go: bool = false
				for k: int in 16:
					var dir := Vector3(sin(k * TAU / 16.0), 0.0, cos(k * TAU / 16.0))
					body.global_position = spot + Vector3(0.0, 0.02, 0.0)
					var vel := Vector3.ZERO
					for step: int in 50:
						vel.x = dir.x * Tune.data.player_run_speed
						vel.z = dir.z * Tune.data.player_run_speed
						if step % 20 == 2 and body.is_on_floor():
							vel.y = jump
						vel.y -= g * dt
						body.velocity = vel
						body.move_and_slide()
						vel.y = body.velocity.y
						var away: Vector3 = body.global_position - spot
						if Vector2(away.x, away.z).length() > 1.5:
							free_to_go = true
							break
					if free_to_go:
						break
				if not free_to_go:
					traps.append(str(spot - OFF))
	if spots < 1000:
		fail("only %d standing spots sampled" % spots)
	if not traps.is_empty():
		fail("%d trapped spots, e.g. %s" % [traps.size(), traps.slice(0, 8)])
	_free(tree, level)


func test_wall_shacks_portal_and_lamps_are_solid() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var shacks: int = 0
	var hollow: Array[String] = []
	for n: Node in level.get_node("A2OverpassPlaza/Geometry/Walls").find_children("l3_stack_?", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		shacks += 1
		var box: AABB = mi.mesh.get_aabb()
		# a point inside the drawn box, 0.2 m behind its front face
		for lift: float in [-0.4, 0.0, 0.4]:
			var at: Vector3 = mi.global_transform * (box.get_center() + Vector3(0.0, lift * box.size.y, 0.0))
			if not _solid_at(space, at):
				hollow.append("%s at %s" % [mi.get_parent().get_parent().name, str(at - OFF)])
				break
	if shacks < 30:
		fail("expected the wall shacks, found %d" % shacks)
	if not hollow.is_empty():
		fail("%d of %d wall shacks can be walked through, e.g. %s" % [hollow.size(), shacks, hollow.slice(0, 4)])
	for leg: Vector3 in [Vector3(-2.3, 1.2, -18.7), Vector3(2.2, 1.2, -18.7), Vector3(-2.3, 3.2, -18.7), Vector3(2.2, 3.2, -18.7)]:
		if not _solid_at(space, OFF + leg):
			fail("north tunnel portal post at %s can be walked through" % str(leg))
	for lamp: Node in level.get_node("A2OverpassPlaza/BreadcrumbLamps").get_children():
		if lamp is OmniLight3D and not _solid_at(space, (lamp as Node3D).global_position):
			fail("%s can be walked through" % lamp.name)
	_free(tree, level)


## The flattened buses are ground you walk over: solid, and with no lip on the way up or down.
func test_flat_buses_are_solid_and_walked_over() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var player := level.get_node("Player") as Player
	for spot: Vector3 in [Vector3(0.2, 0.3, -13.0), Vector3(0.2, 0.3, -10.0), Vector3(-6.0, 0.3, -16.8), Vector3(-2.5, 0.3, -17.0)]:
		if not _solid_at(space, OFF + spot):
			fail("flattened bus at %s can be walked through" % str(spot))
	## [name, start, finish]
	var walks: Array = [
		["avenue bus, south to north", Vector3(0.2, 0.05, -7.6), Vector3(0.2, 0.05, -18.0)],
		["avenue bus, north to south", Vector3(0.2, 0.05, -18.0), Vector3(0.2, 0.05, -7.6)],
		["avenue bus, across", Vector3(-3.5, 0.05, -11.0), Vector3(4.0, 0.05, -11.0)],
		["west bus, west to east", Vector3(-10.6, 0.05, -16.6), Vector3(-2.5, 0.05, -16.6)],
		["west bus, east to west", Vector3(-2.5, 0.05, -16.6), Vector3(-10.6, 0.05, -16.6)],
	]
	for w: Array in walks:
		var from: Vector3 = OFF + (w[1] as Vector3)
		var to: Vector3 = OFF + (w[2] as Vector3)
		var heading: Vector3 = (to - from).normalized()
		player.global_position = from
		player.velocity = Vector3.ZERO
		player.rotation.y = atan2(-heading.x, -heading.z)
		await tree.physics_frame
		Input.action_press(&"move_forward")
		var best: float = 1000.0
		for i: int in 120:
			await tree.physics_frame
			var d: Vector3 = to - player.global_position
			best = minf(best, Vector2(d.x, d.z).length())
			if best < 0.6:
				break
		Input.action_release(&"move_forward")
		if best >= 0.6:
			fail("%s: stopped %.1f m short, at %s" % [w[0], best, str(player.global_position - OFF)])
	_free(tree, level)


## The street dressing's corner camps stand on the plaza floor, not behind the chamfered corner walls.
func test_street_props_stand_inside_the_walls() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree)
	var props: Array[Node] = level.get_node("StreetDressing").get_children()
	if props.size() < 11:
		fail("expected the plaza's 11 corner props, found %d" % props.size())
	for prop: Node in props:
		var p: Vector3 = (prop as Node3D).global_position - OFF
		var room: float = minf(22.0 - absf(p.x), 19.0 - absf(p.z))
		for chamfer: Node in level.get_node("A2OverpassPlaza/Geometry/Walls").find_children("?WChamfer", "", false, false) + level.get_node("A2OverpassPlaza/Geometry/Walls").find_children("?EChamfer", "", false, false):
			var wall := chamfer as Node3D
			room = minf(room, (p - wall.position).dot(wall.basis.z))
		if room < 0.3:
			fail("%s is %.2f m inside the wall or beyond it, at %s" % [prop.name, -room, str(p)])
	_free(tree, level)


## The plaza, its entry alcove, and past the north wall only under the tunnel and corridor roofs.
func _inside(p: Vector3) -> bool:
	if p.y < -1.5:
		return false
	if p.z > 19.6:
		return absf(p.x) < 3.3 and p.z < 27.5
	if p.z < -19.7:
		return p.y < 5.2 and (absf(p.x) < 4.2 or absf(p.x - 8.0) < 2.7) and p.z > -41.0
	return absf(p.x) < 22.6 and p.y < 60.0


func _floors(space: PhysicsDirectSpaceState3D, at: Vector3, skip: Array[RID]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var from: float = 9.0
	while from > -0.5:
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, from, 0), at + Vector3(0, -1.0, 0), 1, skip)
		q.hit_back_faces = false
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			break
		var p: Vector3 = hit["position"]
		if (hit["normal"] as Vector3).y > 0.7 and _inside(p - OFF) and _room(space, p, skip):
			out.append(p)
		from = p.y - at.y - 0.6
	return out


## A standing capsule fits, and the spot is not inside a closed solid (a ray to open sky hits a face from outside).
func _room(space: PhysicsDirectSpaceState3D, p: Vector3, skip: Array[RID]) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.95, 0))
	q.collision_mask = 1
	q.exclude = skip
	return space.intersect_shape(q, 1).is_empty()


func _solid_at(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = 0.05
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, at)
	q.collision_mask = 1
	return not space.intersect_shape(q, 1).is_empty()


func _load(tree: SceneTree) -> Node3D:
	var level: Node3D = (load(LEVEL) as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	# No waves: only the geometry is under test.
	for trigger: Node in level.find_children("TriggerVolume", "Area3D", true, false):
		(trigger as Area3D).monitoring = false
	var player := level.get_node("Player") as CharacterBody3D
	# In the plaza, so level streaming has it switched on.
	player.global_position = OFF + Vector3(0.0, 0.1, 4.0)
	for i: int in 8:
		await tree.physics_frame
	return level


func _free(tree: SceneTree, level: Node3D) -> void:
	tree.root.remove_child(level)
	level.free()
