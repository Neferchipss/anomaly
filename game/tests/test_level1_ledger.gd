extends RefCounted
## #630/#1509: Level 1 carries 19 marked Breakables (at most 3 inside arenas), 2 open padlocked Secrets that
## report to the Ledger, 3 toys (its own items plus the Rigger's Gap and Crusher Pit ones; #1517 sets totals), and its arena cover crates break.

const LEVEL := "res://levels/level1/level_1.tscn"
const LEDGER := preload("res://autoload/ledger.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level1_has_12_marked_props_one_secret_and_breakable_cover() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load_level(tree)

	var marked: Array[Node] = _marked(level)
	if marked.size() != 19:
		fail("Level 1 has %d marked Breakables, expected 19" % marked.size())
	var ids: Dictionary = {}
	var in_arenas: int = 0
	for prop: Node3D in marked:
		ids[prop.name] = true
		var z: float = prop.global_position.z
		if _in_arena(level, prop):
			in_arenas += 1
	if ids.size() != marked.size():
		fail("marked prop ids repeat: %s" % [ids.keys()])
	if in_arenas > 3:
		fail("%d marked props inside arenas, at most 3 allowed" % in_arenas)

	var pockets: Array[Node] = level.find_children("*", "SecretPocket", true, false)
	if pockets.size() != 3:
		fail("expected 3 Secrets, found %d" % pockets.size())
	var toys: Array[Node] = level.find_children("*", "StaticBody3D", true, false).filter(
			func(n: Node) -> bool: return n is ToyProp)
	if toys.size() < 2 or toys.size() > 3:
		fail("expected 2-3 toys, found %d" % toys.size())
	for toy: Node in toys:
		if toy.is_in_group(&"marked_prop"):
			fail("toy %s must not be marked" % toy.name)

	var cover: int = 0
	for n: Node in level.find_children("*", "StaticBody3D", true, false):
		if n is Breakable and (n as Breakable).kind == "cover_crate":
			cover += 1
			if (n as Breakable).arena_id == &"" or (n as Breakable).marked:
				fail("cover crate %s needs an arena_id and no mark" % n.name)
	if cover != 12:
		fail("expected 12 arena cover crates, found %d" % cover)

	_free(tree, level)


func test_breaking_the_props_and_opening_the_padlock_registers_with_the_ledger() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load_level(tree)
	var book: Node = LEDGER.new()
	book.set(&"autosave", false)
	book.set(&"save_path", "user://ledger_test_630.json")
	tree.root.add_child(book)
	book.call(&"reset")

	var pocket: Node3D = level.find_child("Pocket", true, false) as Node3D
	var lock: Node3D = level.find_child("Padlock", true, false) as Node3D
	pocket.set(&"ledger", book)
	if pocket.get(&"is_open"):
		fail("the Secret starts open")
	# a body hit does nothing, the amber weakpoint opens it
	lock.get_node("Body").call(&"hit", 10.0, null)
	if pocket.get(&"is_open"):
		fail("a body hit on the padlock opened the pocket")
	lock.get_node("Weakpoint").call(&"hit", 10.0, null)
	if not pocket.get(&"is_open"):
		fail("a weakpoint hit did not open the pocket")

	var player: CharacterBody3D = level.get_node("Player") as CharacterBody3D
	player.global_position = pocket.global_position + pocket.global_basis * Vector3(0, 0.05, -1.5)
	for i: int in 4:
		await tree.physics_frame

	for prop: Node in _marked(level):
		prop.set(&"ledger", book)
		prop.call(&"apply_damage", 100.0, null)
	await tree.process_frame

	var data: Dictionary = book.call(&"get_level", &"level_1")
	if data["salvage"] != 19:
		fail("Ledger Salvage %s, expected 19" % data["salvage"])
	if data["secrets"] != 1 or not data["marks"]["secret"]:
		fail("Ledger did not register the open Secret: %s" % data)

	_free(tree, level)
	book.queue_free()


const L1_REMNANTS: Array[StringName] = [
	&"l1_ration_tag", &"l1_boot", &"l1_wedding_wire", &"l1_work_card", &"l1_radio_battery"]


func _remnants(level: Node) -> Array[Node]:
	return level.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is RemnantPickup)


## #1076: 5 Remnants with exactly the Level 1 ids, 2 Secrets (a padlock and a grapple one) and the Contraband
## inside the grapple pocket together with the 5th Remnant.
func test_level1_holds_five_remnants_two_secrets_and_the_contraband() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load_level(tree)
	var found: Array[StringName] = []
	for r: Node in _remnants(level):
		found.append((r as RemnantPickup).remnant_id)
		if (r as RemnantPickup).level_id != &"level_1":
			fail("Remnant %s is not level_1" % r.name)
	found.sort()
	var want: Array[StringName] = L1_REMNANTS.duplicate()
	want.sort()
	if found != want:
		fail("Level 1 Remnant ids %s, expected %s" % [found, want])

	var pockets: Array[Node] = level.find_children("*", "SecretPocket", true, false)
	var tools: Array = pockets.filter(func(p: Node) -> bool: return p.get(&"tool") != &"")
	var padlocked: Array = pockets.filter(func(p: Node) -> bool: return p.get(&"tool") == &"")
	if padlocked.size() != 2 or tools.size() != 1:
		fail("expected two padlock Secrets and one tool Secret, got %d and %d" % [padlocked.size(), tools.size()])
	elif tools[0].get(&"tool") != &"grapple" or tools[0].get(&"secret_id") != &"l1_tool":
		fail("the tool Secret must be l1_tool with tool = grapple")
	else:
		var contraband: Array = []
		for n: Node in level.find_children("*", "Area3D", true, false):
			if n is L3Contraband:
				contraband.append(n)
		if contraband.size() != 1 or contraband[0].contraband_id != &"l1_contraband" \
				or contraband[0].level_id != &"level_1":
			fail("expected exactly the l1_contraband")
		elif not tools[0].is_ancestor_of(contraband[0]):
			fail("the Contraband belongs inside the grapple pocket")
		var inside: Array = _remnants(level).filter(func(n: Node) -> bool: return tools[0].is_ancestor_of(n))
		if inside.size() != 1 or (inside[0] as RemnantPickup).remnant_id != &"l1_radio_battery":
			fail("the grapple pocket must hold exactly the l1_radio_battery Remnant")
	_free(tree, level)


## Every Remnant stands on floor with nothing around it, and (but the pocket's) can be walked to from the route.
func test_every_remnant_stands_on_ground_reachable_from_the_main_route() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load_level(tree)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var route: Array[Vector3] = []
	for z: int in range(0, -110, -5): # the onboarding path's centre line
		route.append(Vector3(0.0, 0.0, float(z)))
	route.append((level.get_node("CrusherPit") as Node3D).to_global(Vector3(0.0, 0.0, -19.0)))
	var pocket: Node = level.find_child("ToolPocket", true, false)
	for r: Node in _remnants(level):
		var p: Vector3 = (r as Node3D).global_position
		var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 1.2)
		if space.intersect_ray(down).is_empty():
			fail("%s floats: no floor under %s" % [r.name, str(p)])
		var sphere := SphereShape3D.new()
		sphere.radius = 0.3
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = sphere
		query.collision_mask = 1
		query.collide_with_areas = false
		query.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.8)
		for hit: Dictionary in space.intersect_shape(query, 8):
			if not pocket.is_ancestor_of(r) or not pocket.is_ancestor_of(hit["collider"]):
				fail("%s overlaps %s" % [r.name, (hit["collider"] as Node).get_path()])
		if pocket.is_ancestor_of(r):
			continue
		if not _walkable_from_route(space, route, p):
			fail("%s at %s cannot be walked to from the main route" % [r.name, str(p)])
	_free(tree, level)


func _walkable_from_route(space: PhysicsDirectSpaceState3D, route: Array[Vector3], target: Vector3) -> bool:
	var near: Vector3 = route[0]
	for w: Vector3 in route:
		if absf(w.y - target.y) < 2.0 and (near == route[0] or Vector2(w.x - target.x, w.z - target.z).length() \
				< Vector2(near.x - target.x, near.z - target.z).length()):
			near = w
	var pos: Vector3 = target
	var dir: Vector3 = Vector3(near.x - target.x, 0.0, near.z - target.z)
	var dist: float = dir.length()
	if dist > 30.0:
		return false
	dir = dir.normalized()
	var steps: int = int(dist / 0.5)
	for i: int in steps:
		var nxt: Vector3 = pos + dir * 0.5
		var wall := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.9, nxt + Vector3.UP * 0.9)
		wall.collision_mask = 1
		if not space.intersect_ray(wall).is_empty():
			return false
		var floor_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
				nxt + Vector3.UP * 1.0, nxt + Vector3.DOWN * 1.0))
		if floor_hit.is_empty() or absf(floor_hit["position"].y - pos.y) > 0.5:
			return false
		nxt.y = floor_hit["position"].y
		pos = nxt
	return true


## The pocket is shut on a first run; with the grapple its dead hook is in range and in sight from the route,
## hooking it opens the door, and walking in reports the Secret and the Contraband once.
func test_the_grapple_pocket_is_shut_then_opens_with_the_grapple() -> void:
	Progress.shared().reset()
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load_level(tree)
	tree.current_scene = level
	for i: int in 3:
		await tree.physics_frame
	var book: Node = LEDGER.new()
	book.set(&"autosave", false)
	book.set(&"save_path", "user://ledger_test_1076.json")
	tree.root.add_child(book)
	book.call(&"reset")
	var pocket: SecretPocket = level.find_child("ToolPocket", true, false) as SecretPocket
	pocket.ledger = book
	var contraband: L3Contraband = pocket.get_node("Contraband") as L3Contraband
	contraband.ledger = book
	var hook: Node3D = pocket.get_node("DeadHook")

	Events.grapple_started.emit(hook)
	if pocket.is_open:
		fail("the pocket opened before the grapple was owned")

	var unlocks: Node = level.get_node("Player/ToolUnlocks")
	unlocks.call(&"unlock", &"grapple")
	for i: int in 2:
		await tree.physics_frame
	var standing := Vector3(0.0, 0.0, Level1.TOOL_POCKET_NEW.z) # the street beside the pocket (#2290)
	var eye: Vector3 = standing + Vector3.UP * 1.6
	var reach: float = eye.distance_to(hook.global_position)
	if reach > float(Tune.data.grapple_range_m):
		fail("the dead hook is %.1f m from the route, past the grapple range" % reach)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var los := PhysicsRayQueryParameters3D.create(eye, hook.global_position)
	los.collision_mask = 1
	if not space.intersect_ray(los).is_empty():
		fail("the dead hook is hidden from the route")
	var up := PhysicsRayQueryParameters3D.create(hook.global_position, hook.global_position + Vector3.UP * 2.5)
	up.collision_mask = 1
	if not space.intersect_ray(up).is_empty():
		fail("the dead hook has less than 2.5 m clearance above it")
	if not bool(hook.get(&"enabled")):
		fail("the dead hook stays inert though the grapple is owned")

	Events.grapple_started.emit(hook)
	if not pocket.is_open:
		fail("hooking the dead hook did not open l1_tool")
	var player: CharacterBody3D = level.get_node("Player") as CharacterBody3D
	player.global_position = pocket.global_position + pocket.global_basis * Vector3(0, 0.05, -1.5)
	for i: int in 8:
		await tree.physics_frame
	player.global_position = pocket.global_position + pocket.global_basis * Vector3(0, 0.05, -1.6)
	for i: int in 4:
		await tree.physics_frame
	var data: Dictionary = book.call(&"get_level", &"level_1")
	if data["secrets"] != 1 or not data["items"]["secrets"].has("l1_tool"):
		fail("walking in did not report the Secret: %s" % [data])
	if data["contraband"] != 1:
		fail("walking in did not report the Contraband once: %s" % [data])
	_free(tree, level)
	tree.current_scene = null
	book.queue_free()


func _in_arena(level: Node, prop: Node3D) -> bool:
	for path: String in ["A1DryCistern", "A2WindmillBasin", "CrusherPit"]:
		var local: Vector3 = (level.get_node(path) as Node3D).to_local(prop.global_position)
		if absf(local.x) <= 18.0 and absf(local.z) <= 15.0:
			return true
	return false


func _marked(level: Node) -> Array[Node]:
	return level.find_children("*", "StaticBody3D", true, false).filter(
			func(n: Node) -> bool: return n is Breakable and n.is_in_group(&"marked_prop"))


func _load_level(tree: SceneTree) -> Node3D:
	var level: Node3D = (load(LEVEL) as PackedScene).instantiate()
	tree.root.add_child(level)
	for i: int in 3:
		await tree.physics_frame
	return level


func _free(tree: SceneTree, level: Node) -> void:
	tree.root.remove_child(level)
	level.free()
