extends RefCounted
## #1658: a wall protects you from a Jackal Claw's swipe and a Pouncer's leap. With a static wall
## between them, neither deals damage; with no wall, both deal their Tune.data damage. Another
## character standing in between never counts as cover, and a leap blocked by a wall can still hit
## once you are in the open.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var damage: Array[float] = []

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage.append(amount)


func fail(msg: String) -> void:
	_failed.append(msg)


func test_claw_swipe_hits_in_the_open_and_misses_behind_a_wall() -> void:
	var expected: float = Tune.data.jackal_claw_swipe_damage
	var open: Array[float] = await _swipe(&"none")
	if open != [expected]:
		fail("with no wall the swipe should deal %.0f once, got %s" % [expected, open])
	var walled: Array[float] = await _swipe(&"wall")
	if not walled.is_empty():
		fail("a wall between them must stop the swipe, got %s" % [walled])
	var body: Array[float] = await _swipe(&"character")
	if body != [expected]:
		fail("a character in between is not cover: the swipe should still deal %.0f, got %s" % [expected, body])


func test_pouncer_leap_hits_in_the_open_and_misses_behind_a_wall() -> void:
	var expected: float = Tune.data.pouncer_leap_damage
	var open: Array[float] = await _leap(false)
	if open != [expected]:
		fail("with no wall the leap should deal %.0f once, got %s" % [expected, open])
	var walled: Array[float] = await _leap(true)
	# _leap(true) checks behind the wall first, then takes the wall away and checks again.
	if walled != [expected]:
		fail("a wall must stop the leap, which can still hit once the wall is gone: expected [%.0f], got %s" % [expected, walled])


## Returns the damage one swipe deals to a target 1.6 m in front of the Claw.
func _swipe(cover: StringName) -> Array[float]:
	var root := _make_root()
	var target := DummyTarget.new()
	target.position = Vector3(0.0, 0.0, -1.6)
	root.add_child(target)
	var blocker: Node3D = null
	if cover == &"wall":
		blocker = _add_wall(root, -0.8)
	elif cover == &"character":
		blocker = _add_character(root, -0.8)
	var claw: Node3D = ClawScene.instantiate()
	root.add_child(claw)
	claw.set_physics_process(false)
	claw.call(&"set_target", target)
	await _physics_frames(2)
	var hit: bool = bool(claw.call(&"_try_hit_target"))
	if hit != not target.damage.is_empty():
		fail("the swipe's reported hit (%s) must match the damage dealt (%s, %s)" % [hit, target.damage, cover])
	var out: Array[float] = target.damage.duplicate()
	_cleanup(root)
	return out


## Returns the damage a leap deals to a target 1.4 m in front of the Pouncer. With `walled`, checks
## once behind a wall, then removes the wall and checks again in the same leap.
func _leap(walled: bool) -> Array[float]:
	var root := _make_root()
	var target := DummyTarget.new()
	target.position = Vector3(0.0, 0.0, -1.4)
	root.add_child(target)
	var wall: Node3D = _add_wall(root, -0.7) if walled else null
	var pouncer: Node3D = PouncerScene.instantiate()
	root.add_child(pouncer)
	pouncer.set_physics_process(false)
	pouncer.call(&"set_target", target)
	await _physics_frames(2)
	pouncer.call(&"_try_leap_hit")
	if walled:
		if not target.damage.is_empty():
			fail("a wall between them must stop the leap, got %s" % [target.damage])
		if bool(pouncer.get("_leap_has_hit")):
			fail("a blocked leap must not count as a hit, so it can still land in the open")
		root.remove_child(wall)
		wall.free()
		await _physics_frames(2)
		pouncer.call(&"_try_leap_hit")
	var out: Array[float] = target.damage.duplicate()
	_cleanup(root)
	return out


func _make_root() -> Node3D:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	return root


## A 3 m tall, 0.3 m thick static wall across the line between them, at z.
func _add_wall(root: Node3D, z: float) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 0.3)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0.0, 1.5, z)
	root.add_child(wall)
	return wall


## Another character (a capsule CharacterBody3D) standing on the line between them, at z.
func _add_character(root: Node3D, z: float) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	body.add_child(shape)
	body.position = Vector3(0.0, 0.9, z)
	root.add_child(body)
	return body


func _physics_frames(n: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in n:
		await tree.physics_frame


func _cleanup(root: Node3D) -> void:
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()
