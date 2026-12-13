extends RefCounted
## #1978: the Crusher Pit as the player meets it in Level 1. The real player tries to get out (three satchel
## launches in a row from the highest spots), walks into the places that could trap them, and walks into the
## props that look solid. All positions are pit-local (the arena scene's own space).

const LEVEL := "res://levels/level1/level_1.tscn"
const BLAST_UP_MPS := 23.5  # Tune.data.satchel_max_vert_mps: the most one satchel gives
const BLASTS := 3  # Tune.data.satchel_max
const OUT_MPS := 12.0

## [name, feet start, horizontal direction out]
const ESCAPES: Array = [
	["NW stacked top, west", Vector3(-15.5, 5.2, -12), Vector3(-1, 0, 0)],
	["NW stacked top, north", Vector3(-15.5, 5.2, -12), Vector3(0, 0, -1)],
	["SE stacked top, east", Vector3(15.5, 5.2, 12), Vector3(1, 0, 0)],
	["SE stacked top, south", Vector3(15.5, 5.2, 12), Vector3(0, 0, 1)],
	["NE pouncer chute roof, east", Vector3(15.8, 5.65, -12), Vector3(1, 0, 0)],
	["SW pouncer chute roof, south", Vector3(-15.8, 5.65, 12), Vector3(0, 0, 1)],
	["Grapple NE hook, north", Vector3(10.7, 2.6, -9.5), Vector3(0, 0, -1)],
	["pit floor, west wall", Vector3(-10, 0, 0), Vector3(-1, 0, 0)],
	["SW hook, south over the alcove", Vector3(-9.2, 2.6, 9.5), Vector3(0.4, 0, 1)],
	["exit corridor, east", Vector3(0, 0, -18), Vector3(1, 0, 0)],
	["exit corridor, north", Vector3(0, 0, -18), Vector3(0, 0, -1)],
]
## [name, feet start, way out]: the player must get to the second point on foot (jumping as they go)
const TRAPS: Array = [
	["between the NW pit ramp and cover", Vector3(-10.1, 0, -8.4), Vector3(-10.1, 0, -4)],
	["between the SE pit ramp and cover", Vector3(10.1, 0, 8.4), Vector3(10.1, 0, 4)],
	["behind the NE roof screen", Vector3(14.0, 2.6, -10.1), Vector3(11.0, 2.6, -10.1)],
	["inside a claw chute", Vector3(-16.1, 0, -2.2), Vector3(-13.5, 0, -2.2)],
	["inside the SW pouncer chute", Vector3(-16.1, 2.6, 12), Vector3(-13.5, 2.6, 12)],
	["inside the NE cage", Vector3(11.4, 2.6, -13.9), Vector3(14.0, 2.6, -13.5)],
	["between the east tyre and pallet", Vector3(16.0, 0, -8.2), Vector3(13.0, 0, -8.2)],
]
## [name, feet start, walk at, axis (0 = x, 2 = z), the player must not get past this value]
const SOLIDS: Array = [
	["SW cage side bars", Vector3(-9.0, 2.6, 13.9), Vector3(-11.6, 2.6, 13.9), 0, -10.6],
	["NE cage back bars", Vector3(11.6, 2.6, -12.2), Vector3(11.6, 2.6, -15), 2, -14.4],
	["west scrap pile", Vector3(-14.0, 0, -8.3), Vector3(-17, 0, -8.3), 0, -15.6],
	["east scrap pile", Vector3(14.0, 0, 8.3), Vector3(17, 0, 8.3), 0, 15.6],
	["north-west scrap pile", Vector3(-4.6, 0, -11.5), Vector3(-4.6, 0, -15), 2, -13.4],
	["north-east scrap pile", Vector3(4.6, 0, -11.5), Vector3(4.6, 0, -15), 2, -13.4],
	["south-west scrap pile", Vector3(-14.0, 0, 5.1), Vector3(-17, 0, 5.1), 0, -15.5],
	["north-east side scrap pile", Vector3(14.2, 0, -5.0), Vector3(17, 0, -5.0), 0, 15.6],
	["west wall bay", Vector3(-14.5, 0, -4.2), Vector3(-17, 0, -4.2), 0, -16.4],
	["east wall bay", Vector3(14.5, 0, 4.2), Vector3(17, 0, 4.2), 0, 16.4],
	["west press-head ram", Vector3(-7.4, 2.2, 2.0), Vector3(-7.4, 2.2, -2.0), 2, 0.1],
	["east press-head ram", Vector3(5.0, 2.2, 2.0), Vector3(5.0, 2.2, -2.0), 2, 0.1],
]
## [name, ray from, ray to]: something drawn there must be hit
const RAYS: Array = [
	["west chute hood lip", Vector3(-14.0, 4.5, -2.2), Vector3(-14.0, 2.6, -2.2)],
	["east chute hood lip", Vector3(14.0, 4.5, 2.2), Vector3(14.0, 2.6, 2.2)],
	["NE roof chute lip", Vector3(14.0, 7.0, -12), Vector3(14.0, 5.0, -12)],
	["SW roof chute lip", Vector3(-14.0, 7.0, 12), Vector3(-14.0, 5.0, 12)],
	["north platen", Vector3(0, 8, -12), Vector3(0, 8, -14.6)],
	["west platen", Vector3(-13, 8, 0), Vector3(-16.6, 8, 0)],
	["east platen", Vector3(13, 8, 0), Vector3(16.6, 8, 0)],
	["west hanging plate", Vector3(-8.84, 8.73, -6.0), Vector3(-8.84, 8.73, -10.0)],
	["east hanging plate", Vector3(9.15, 8.73, 3.0), Vector3(9.15, 8.73, -2.0)],
	["south hanging plate", Vector3(-2.84, 8.29, 10.0), Vector3(-2.84, 8.29, 6.0)],
]
const PICKUPS: Array[String] = ["HealthSmall_RimW", "HealthSmall_RimE"]

var _failed: Array[String] = []
var _pit: Node3D
var _player: CharacterBody3D
var _tree: SceneTree


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_way_out() -> void:
	var scene: Node3D = await _load()
	for case: Array in ESCAPES:
		await _place(case[1])
		var out: Vector3 = (_pit.global_transform.basis * (case[2] as Vector3)).normalized()
		_player.rotation.y = atan2(-out.x, -out.z)
		var used: int = 0
		var highest: float = 0.0
		var worst: Vector3 = Vector3.ZERO
		for i: int in 420:
			if used < BLASTS and (used == 0 or _player.velocity.y <= 0.0):
				_player.call(&"launch", out * OUT_MPS + Vector3.UP * BLAST_UP_MPS, &"blast")
				used += 1
			await _tree.physics_frame
			var at: Vector3 = _local()
			highest = maxf(highest, at.y)
			if not _inside(at):
				worst = at
				break
		if worst != Vector3.ZERO:
			fail("%s: got out of bounds at %s (highest %.1f)" % [case[0], str(worst.snappedf(0.1)), highest])
	_unload(scene)


func test_no_traps() -> void:
	var scene: Node3D = await _load()
	for case: Array in TRAPS:
		await _place(case[1])
		var want: Vector3 = case[2]
		var got: Vector3 = await _walk(want, 240, true)
		if Vector2(got.x - want.x, got.z - want.z).length() > 0.8:
			fail("%s: stuck at %s, wanted %s" % [case[0], str(got.snappedf(0.1)), str(want)])
	_unload(scene)


func test_props_that_look_solid_are_solid() -> void:
	var scene: Node3D = await _load()
	for case: Array in SOLIDS:
		await _place(case[1])
		var axis: int = case[3]
		var start: float = (case[1] as Vector3)[axis]
		var limit: float = case[4]
		var got: Vector3 = await _walk(case[2], 90, false)
		var passed: bool = got[axis] < limit if start > limit else got[axis] > limit
		if passed:
			fail("%s: walked through it to %s (limit %.1f)" % [case[0], str(got.snappedf(0.1)), limit])
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for case: Array in RAYS:
		var q := PhysicsRayQueryParameters3D.create(_pit.to_global(case[1]), _pit.to_global(case[2]))
		q.exclude = [_player.get_rid()]
		if space.intersect_ray(q).is_empty():
			fail("%s: nothing to hit" % case[0])
	_unload(scene)


func test_props_stand_clear() -> void:
	var scene: Node3D = await _load()
	for pile: Node in _pit.get_node("Dressing/ScrapPiles").get_children():
		var box: AABB = _visual_box(pile as Node3D)
		for pickup: String in PICKUPS:
			var at: Vector3 = (_pit.get_node("PickupSpots/" + pickup) as Node3D).position
			if box.grow(0.15).has_point(at + Vector3.UP * 0.5):
				fail("%s is buried in %s (%s .. %s)" % [pickup, pile.name, str(box.position), str(box.end)])
		var tyre: Node3D = scene.get_node_or_null("JunkDressing/A1/TyreE") as Node3D
		if tyre != null and box.grow(-0.02).intersects(_visual_box(tyre)):
			fail("%s is inside the tyre stack" % pile.name)
	for lamp: Node in _pit.get_node("BreadcrumbLamps").get_children():
		if lamp is OmniLight3D:
			var bottom: float = (lamp as Node3D).position.y - 0.13  # half the housing's height
			if bottom > 0.05:
				fail("%s hangs %.2f m above the floor" % [lamp.name, bottom])
	_unload(scene)


func _visual_box(root: Node3D) -> AABB:
	var inv: Transform3D = _pit.global_transform.affine_inverse()
	var out := AABB()
	var first: bool = true
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or "InkHull" in str(root.get_path_to(mi)):
			continue
		var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _inside(at: Vector3) -> bool:
	if at.y < -0.6 or absf(at.x) > 17.0 or at.z < -22.0 or at.z > 22.4:
		return false
	# behind the north wall only the exit corridor is playable; beside the alcove, nothing
	if at.z < -16.0 and absf(at.x) > 3.0:
		return false
	return not (at.z > 16.0 and absf(at.x) > 4.6)


func _load() -> Node3D:
	_tree = Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(LEVEL) as PackedScene).instantiate() as Node3D
	_tree.root.add_child(scene)
	for i: int in 4:
		await _tree.physics_frame
	_pit = scene.get_node("CrusherPit") as Node3D
	_player = scene.find_child("Player", true, false) as CharacterBody3D
	# keep the fight out of it
	(_pit.get_node("Arena/TriggerVolume") as Area3D).monitoring = false
	return scene


func _unload(scene: Node3D) -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	_tree.root.remove_child(scene)
	scene.free()


func _local() -> Vector3:
	return _pit.to_local(_player.global_position)


func _place(feet: Vector3) -> void:
	_player.global_position = _pit.to_global(feet + Vector3(0, 0.1, 0))
	_player.velocity = Vector3.ZERO
	for i: int in 20:
		await _tree.physics_frame


## Walks (and hops, when `hop`) towards a pit-local point; returns where the player ended, pit-local.
func _walk(to: Vector3, frames: int, hop: bool) -> Vector3:
	var goal: Vector3 = _pit.to_global(to)
	var d: Vector3 = goal - _player.global_position
	_player.rotation.y = atan2(-d.x, -d.z)
	Input.action_press(&"move_forward")
	for i: int in frames:
		if hop and i % 40 == 20:
			Input.action_press(&"jump")
		await _tree.physics_frame
		Input.action_release(&"jump")
		if Vector2(goal.x - _player.global_position.x, goal.z - _player.global_position.z).length() < 0.5:
			break
	Input.action_release(&"move_forward")
	return _local()
