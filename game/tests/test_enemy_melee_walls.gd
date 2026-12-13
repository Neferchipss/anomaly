extends RefCounted
## #1632: cover protects from the Brute's stomp and backhand and the Herald's horn blast. With a wall
## between the attacker and the player, each attack lands with no damage and no knockback; with no
## wall, each still hits as before. A low kerb on the floor does not cancel a hit.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const HeraldScene := preload("res://enemies/herald/herald.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var hits: int = 0
	var launches: int = 0

	func apply_damage(_amount: float, _source: Node = null) -> void:
		hits += 1

	func launch(_v: Vector3) -> void:
		launches += 1


func fail(msg: String) -> void:
	_failed.append(msg)


func test_backhand_hits_in_the_open_and_misses_behind_a_wall() -> void:
	var open: Array[int] = await _backhand(&"none")
	if open[0] != 1:
		fail("with no wall the backhand should hit once, hits=%d" % open[0])
	var walled: Array[int] = await _backhand(&"wall")
	if walled[0] != 0 or walled[1] != 0:
		fail("a wall between them must stop the backhand (hits %d, launches %d)" % walled)
	var kerb: Array[int] = await _backhand(&"kerb")
	if kerb[0] != 1:
		fail("a 0.3 m kerb must not cancel the backhand, hits=%d" % kerb[0])


func test_stomp_hits_in_the_open_and_misses_behind_a_wall() -> void:
	var open: Array[int] = await _stomp(&"none")
	if open[0] != 1 or open[1] < 1:
		fail("with no wall the stomp should hit and knock back (hits %d, launches %d)" % open)
	var walled: Array[int] = await _stomp(&"wall")
	if walled[0] != 0 or walled[1] != 0:
		fail("a wall between them must stop the stomp (hits %d, launches %d)" % walled)
	var kerb: Array[int] = await _stomp(&"kerb")
	if kerb[0] != 1 or kerb[1] < 1:
		fail("a 0.3 m kerb must not cancel the stomp (hits %d, launches %d)" % kerb)


func test_horn_blast_hits_in_the_open_and_misses_behind_a_wall() -> void:
	var open: Array[int] = await _blast(&"none")
	if open[0] != 1 or open[1] < 1:
		fail("with no wall the horn blast should hit and launch (hits %d, launches %d)" % open)
	var walled: Array[int] = await _blast(&"wall")
	if walled[0] != 0 or walled[1] != 0:
		fail("a wall between them must stop the horn blast (hits %d, launches %d)" % walled)
	var kerb: Array[int] = await _blast(&"kerb")
	if kerb[0] != 1 or kerb[1] < 1:
		fail("a 0.3 m kerb must not cancel the horn blast (hits %d, launches %d)" % kerb)


## Returns [hits, launches] for one backhand at a player 2.4 m in front of the Brute.
func _backhand(cover: StringName) -> Array[int]:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, -2.4))
	_add_cover(root, cover, -1.65)
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	if not bool(brute.call(&"start_backhand_now")):
		fail("setup: the backhand should start (%s)" % cover)
		_cleanup(root)
		return [-1, -1]
	brute.set("ai_enabled", true)
	var swung: Array[bool] = [false]
	brute.connect(&"backhand_swung", func() -> void: swung[0] = true)
	var guard: int = 0
	while not swung[0] and guard < 60 * 3:
		await _physics_frames(1)
		guard += 1
	if not swung[0]:
		fail("setup: the backhand never swung (%s)" % cover)
	await _physics_frames(2)
	var out: Array[int] = [target.hits, target.launches]
	_cleanup(root)
	return out


## Returns [hits, launches] for one stomp at a player 2.5 m behind the Brute.
func _stomp(cover: StringName) -> Array[int]:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, 2.5))
	_add_cover(root, cover, 1.65)
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	brute.call(&"set_target", target)
	await _frames(2)
	var landed: Array[bool] = [false]
	brute.connect(&"stomp_landed", func(_hit: bool) -> void: landed[0] = true)
	if not bool(brute.call(&"start_stomp_now")):
		fail("setup: the stomp should start (%s)" % cover)
		_cleanup(root)
		return [-1, -1]
	brute.set("ai_enabled", true)
	var guard: int = 0
	while not landed[0] and guard < 60 * 3:
		await _physics_frames(1)
		guard += 1
	if not landed[0]:
		fail("setup: the stomp never landed (%s)" % cover)
	var out: Array[int] = [target.hits, target.launches]
	_cleanup(root)
	return out


## Returns [hits, launches] for one horn blast at a player 3 m from the Herald. The cover goes up
## after the tell starts, as when the player ducks behind a wall during the tell.
func _blast(cover: StringName) -> Array[int]:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, 3.0))
	var herald: Node3D = HeraldScene.instantiate()
	herald.set("ai_enabled", true)
	herald.set("apply_gravity", false)
	root.add_child(herald)
	herald.call(&"set_target", target)
	await _frames(2)
	var guard: int = 0
	while int(herald.call(&"get_blast_tells_started")) == 0 and guard < 60:
		await _physics_frames(1)
		guard += 1
	if int(herald.call(&"get_blast_tells_started")) != 1:
		fail("setup: the blast tell should start within 4 m (%s)" % cover)
		_cleanup(root)
		return [-1, -1]
	_add_cover(root, cover, 1.6)
	guard = 0
	while int(herald.call(&"get_blasts_fired")) == 0 and guard < 60 * 2:
		await _physics_frames(1)
		guard += 1
	if int(herald.call(&"get_blasts_fired")) != 1:
		fail("setup: the blast should fire once (%s)" % cover)
	var out: Array[int] = [target.hits, target.launches]
	_cleanup(root)
	return out


## `wall`: a 2.2 m wall across the line at z. `kerb`: a 0.3 m kerb there. `none`: nothing.
func _add_cover(root: Node3D, cover: StringName, z: float) -> void:
	if cover == &"wall":
		_add_box(root, Vector3(0.0, 1.1, z), Vector3(5.0, 2.2, 0.3))
	elif cover == &"kerb":
		_add_box(root, Vector3(0.0, 0.15, z), Vector3(5.0, 0.3, 0.3))


func _add_box(root: Node3D, pos: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.position = pos
	wall.add_child(shape)
	root.add_child(wall)


func _add_target(root: Node3D, pos: Vector3) -> DummyTarget:
	var target := DummyTarget.new()
	target.position = pos
	root.add_child(target)
	return target


func _make_arena_root() -> Node3D:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var pool := AttackTokenPoolScript.new()
	pool.name = "AttackTokenPool"
	pool.allow_when_no_camera = true
	root.add_child(pool)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 120.0)
	floor_shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	tree.root.add_child(root)
	return root


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.free()


func _frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.process_frame


func _physics_frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
