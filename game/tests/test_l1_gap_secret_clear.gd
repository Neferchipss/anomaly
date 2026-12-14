extends RefCounted
## #2310: the padlocked pocket in Level 1's Rigger's Gap (`L2Ledger/Secrets/OpenSecret`) is clear: a player
## capsule fits through its doorway once open, and no scrap container cuts into the alcove or the door swing.

const POCKET := "L2Ledger/Secrets/OpenSecret"
const SCRAP := ["Dressing/ScrapStacks", "Dressing/ScrapPiles"]

var _failed: Array[String] = []


## Stands in for the `Ledger` autoload, so the walk writes nothing.
class FakeLedger:
	extends Node
	var found: int = 0

	func report_secret(_level_id: StringName, _secret_id: StringName, _by_tool: bool) -> void:
		found += 1


func fail(msg: String) -> void:
	_failed.append(msg)


func test_pocket_is_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var lvl: Node = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	tree.root.add_child(lvl)
	await _ticks(tree, 3)
	var pocket: SecretPocket = lvl.get_node_or_null(POCKET) as SecretPocket
	if pocket == null:
		fail("no pocket at %s" % POCKET)
	else:
		_shoot_padlock(pocket)
		await _ticks(tree, 240)
		if not pocket.is_open:
			fail("a weakpoint hit on the padlock did not open the pocket")
		_check_capsule(pocket)
		await _walk_in(tree, lvl.get_node("Player") as Player, pocket)
		_check_meshes(lvl, pocket)
	tree.root.remove_child(lvl)
	lvl.free()
	await _ticks(tree, 2)


func _shoot_padlock(pocket: SecretPocket) -> void:
	var damageable: Node = pocket.get_node("Padlock/Damageable")
	damageable.call(&"apply_damage", 100.0, null, true)


## The level's own Player walks from the yard through the doorway to the supplies at the back.
func _walk_in(tree: SceneTree, player: Player, pocket: SecretPocket) -> void:
	var book := FakeLedger.new()
	pocket.ledger = book
	var from: Vector3 = pocket.to_global(Vector3(0, 0.15, 2.5))
	var to: Vector3 = pocket.to_global(Vector3(0, 0.0, -2.2))
	var dir: Vector3 = (to - from).slide(Vector3.UP).normalized()
	player.velocity = Vector3.ZERO
	player.global_position = from
	player.global_rotation = Vector3(0.0, atan2(-dir.x, -dir.z), 0.0)
	await _ticks(tree, 8)
	Input.action_press(&"move_forward")
	var frames: int = 0
	while frames < 180 and pocket.to_local(player.global_position).z > -1.8:
		await tree.physics_frame
		frames += 1
	Input.action_release(&"move_forward")
	var at: Vector3 = pocket.to_local(player.global_position)
	if at.z > -1.8 or absf(at.x) > 1.3:
		fail("the player stopped at pocket %s, not inside the room" % at)
	if not pocket.reported or book.found != 1:
		fail("walking in did not count the secret")
	book.free()


func _check_capsule(pocket: SecretPocket) -> void:
	var space: PhysicsDirectSpaceState3D = pocket.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	for z: float in [0.6, 0.1, -1.2]:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = capsule
		q.transform = Transform3D(Basis.IDENTITY, pocket.to_global(Vector3(0, 0.95, z)))
		for hit: Dictionary in space.intersect_shape(q, 4):
			fail("capsule at z=%.1f hits %s" % [z, (hit["collider"] as Node).get_path()])


## The alcove with its walls and roof, plus the door's 100 degree swing in front of it, in pocket space.
func _check_meshes(lvl: Node, pocket: SecretPocket) -> void:
	var s: Vector3 = Tune.data.secret_kit_pocket_size
	var half: float = s.x / 2.0 + 0.2
	var alcove := AABB(Vector3(-half, 0.1, -s.z - 0.2), Vector3(half * 2.0, s.y + 0.08, s.z + 0.2))
	var swing := AABB(Vector3(-half - 0.3, 0.1, 0.0), Vector3(half * 2.0 + 0.3, s.y - 0.1, s.x + 0.2))
	var found: int = 0
	for group: String in SCRAP:
		var holder: Node = lvl.get_node_or_null("RiggersGap/" + group)
		if holder == null:
			fail("no RiggersGap/%s" % group)
			continue
		for prop: Node in holder.get_children():
			var bounds: AABB = _bounds(prop as Node3D, pocket)
			if bounds.size == Vector3.ZERO:
				continue
			found += 1
			if bounds.intersects(alcove) or bounds.intersects(swing):
				fail("%s overlaps the pocket: %s" % [prop.name, bounds])
	if found < 10:
		fail("only %d scrap props measured" % found)


## Bounds of a piece in pocket space. A batched piece has no meshes of its own, so its glb is measured.
func _bounds(prop: Node3D, pocket: SecretPocket) -> AABB:
	var out := AABB()
	var glb: String = prop.get_meta(&"batched_glb", prop.get("glb_path"))
	var root: Node = prop
	var base: Transform3D = prop.global_transform
	var loose: Node = null
	if prop.find_children("*", "MeshInstance3D", true, false).is_empty() and not glb.is_empty():
		loose = (load(glb) as PackedScene).instantiate()
		root = loose
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for n: Node in meshes:
		var mi := n as MeshInstance3D
		var t := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != root:
			t = (cur as Node3D).transform * t
			cur = cur.get_parent()
		if loose != null and root is Node3D:
			t = (root as Node3D).transform * t
		var world: Transform3D = base * t
		var box: AABB = pocket.global_transform.affine_inverse() * world * mi.mesh.get_aabb()
		out = box if out.size == Vector3.ZERO else out.merge(box)
	if loose != null:
		loose.free()
	return out


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame
