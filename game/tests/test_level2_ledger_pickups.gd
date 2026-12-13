extends RefCounted
## #1926: Level 2's full Ledger (12 Salvage, 5 Remnants, 2 Secrets, the Contraband in the tool Secret) can be
## collected: the player is stood next to every find (on solid floor, not inside anything), takes it, and both
## Secrets open.

const SCENE_PATH := "res://levels/level2/level_2.tscn"
const L2 := &"level_2"
const SALVAGE: Array[String] = [
	"l2_m06", "l2_m07", "l2_m08", "l2_m09", "l2_m10",
	"l3_m01", "l3_m02", "l3_m04", "l3_m09", "l3_m10", "l3_m11", "l3_m12",
]
const REMNANTS: Array[String] = ["l2_tin_cup", "l2_spectacles", "l2_key_ring", "l2_spoon", "l2_dog_tag"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int) -> void:
	for i: int in n:
		await _tree().physics_frame


func _walk(n: Node, out: Array) -> void:
	out.append(n)
	for c: Node in n.get_children():
		_walk(c, out)


## Stands the player 1.2 m from `at` on whichever side has floor and room. False if no side works.
func _stand_next_to(player: CharacterBody3D, at: Vector3) -> bool:
	var toward_middle := Vector3(-signf(at.x), 0.0, 0.0)
	for dir: Vector3 in [toward_middle, Vector3.BACK, Vector3.FORWARD, -toward_middle]:
		var spot: Vector3 = at + dir * 1.2 + Vector3.UP * 0.15
		player.global_position = spot
		player.velocity = Vector3.ZERO
		await _frames(12)
		var moved: Vector3 = player.global_position - spot
		if player.is_on_floor() and Vector2(moved.x, moved.z).length() < 0.3 and absf(player.global_position.y - at.y) < 0.6:
			return true
	return false


func test_every_find_can_be_collected_and_both_secrets_open() -> void:
	var tree := _tree()
	var book: Node = tree.root.get_node(^"Ledger")
	var autosave: bool = book.autosave
	book.autosave = false
	var saved: Variant = book._levels.get(String(L2))
	book._levels.erase(String(L2))
	var level: Node3D = (load(SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(level)
	tree.current_scene = level
	await _frames(6)
	var player := level.get_node(^"Player") as CharacterBody3D
	var health: Node = player.get_node_or_null(^"Damageable")
	var all: Array = []
	_walk(level, all)

	# taken before anything breaks or is picked up: freed nodes cannot be filtered afterwards
	var props: Array = all.filter(func(n: Node) -> bool: return n is Breakable and (n as Breakable).marked)
	var remnants: Array = all.filter(func(n: Node) -> bool: return n is RemnantPickup and not n.get_parent() is SecretPocket)
	var pockets: Array = all.filter(func(n: Node) -> bool: return n is SecretPocket)
	for prop: Breakable in props:
		if prop.get_parent().get_parent() is SecretPocket or prop.get_parent() is SecretPocket:
			continue # behind a shut door until the Secret is opened below
		if not await _stand_next_to(player, prop.global_position):
			fail("no solid floor next to %s at %s" % [prop.prop_id, prop.global_position])
		prop.apply_damage(1000.0, player)

	for remnant: RemnantPickup in remnants:
		var at: Vector3 = remnant.global_position
		if not await _stand_next_to(player, at):
			fail("no solid floor next to %s at %s" % [remnant.remnant_id, at])
		player.global_position = at + Vector3.UP * 0.1
		await _frames(8)

	for pocket: SecretPocket in pockets:
		var front: Vector3 = pocket.global_transform * Vector3(0.0, 0.0, 1.8)
		if not await _stand_next_to(player, front):
			fail("no solid floor in front of %s at %s" % [pocket.secret_id, front])
		if pocket.is_open:
			fail("%s starts open" % pocket.secret_id)
		if pocket.tool == &"":
			var lock: Node = pocket.get_node(^"Padlock")
			lock.get_node(^"Weakpoint").call(&"hit", 10.0, player)
		else:
			Events.grapple_started.emit(pocket.get_node(^"DeadHook"))
		await _frames(60)
		if not pocket.is_open:
			fail("%s does not open" % pocket.secret_id)
		var inside: Array = []
		_walk(pocket, inside)
		for prop: Node in inside:
			if prop is Breakable and (prop as Breakable).marked:
				(prop as Breakable).apply_damage(1000.0, player)
		# walk to the back of the pocket, then over each thing lying in it
		player.global_position = pocket.global_transform * Vector3(0.0, 0.15, -1.2)
		await _frames(12)
		for thing: Node in pocket.get_children():
			if thing is RemnantPickup or thing is L3Contraband:
				player.global_position = (thing as Node3D).global_position + Vector3.UP * 0.1
				await _frames(8)

	var got: Dictionary = book.get_level(L2)["items"]
	for id: String in SALVAGE:
		if not (got["salvage"] as Array).has(id):
			fail("Salvage %s was not collected" % id)
	for id: String in REMNANTS:
		if not (got["remnants"] as Array).has(id):
			fail("Remnant %s was not collected" % id)
	if (got["salvage"] as Array).size() != 12 or (got["remnants"] as Array).size() != 5:
		fail("expected 12 Salvage and 5 Remnants, got %d and %d" % [got["salvage"].size(), got["remnants"].size()])
	if pockets.size() != 2 or (got["secrets"] as Dictionary).size() != 2:
		fail("expected 2 Secrets reported, got %d from %d pockets" % [got["secrets"].size(), pockets.size()])
	if not (got["contraband"] as Array).has("l2_contraband"):
		fail("the Contraband was not collected")

	tree.root.remove_child(level)
	tree.current_scene = null
	level.free()
	await _frames(3)
	if saved == null:
		book._levels.erase(String(L2))
	else:
		book._levels[String(L2)] = saved
	book.autosave = autosave
