extends RefCounted
## Headless tests for the Brute's death (#749): a 1.4 s collapse instead of the base 0.25 s squash.
## After the kill the Brute still exists at 1.0 s, has toppled 18 degrees by 0.7 s, is freed by 1.5 s;
## `died` and `enemy_killed` fire exactly once, collision is off from the moment of death, and the
## gatling's attack token goes back to the pool.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []
var _kills: int = 0


class DummyTarget:
	extends Node3D

	func apply_damage(_amount: float, _source: Node = null) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


func _on_killed(_enemy: Node, _wp: bool) -> void:
	_kills += 1


func test_collapse_lasts_1_4_s_and_cleans_up() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var pool := AttackTokenPoolScript.new()
	pool.name = "AttackTokenPool"
	pool.allow_when_no_camera = true
	root.add_child(pool)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	floor_shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	var target := DummyTarget.new()
	target.position = Vector3(0.0, 0.0, -15.0)
	root.add_child(target)
	tree.root.add_child(root)
	var brute: CharacterBody3D = BruteScene.instantiate()
	root.add_child(brute)
	brute.call(&"set_target", target)
	await tree.process_frame
	await tree.process_frame

	# Hold the ranged token (the gatling spin-up) so a leak would show.
	brute.call(&"start_gatling_now")
	if not pool.has_token(brute):
		fail("setup: the Brute should hold the ranged token while spinning up")
	var died: Array[int] = [0]
	brute.connect(&"died", func(_s: Node, _wp: bool) -> void: died[0] += 1)
	_kills = 0
	Events.enemy_killed.connect(_on_killed)
	var visual: Node3D = brute.call(&"get_visual")
	var tilt0: float = visual.rotation.z

	brute.get(&"damageable").call(&"force_kill", null, false)
	if brute.collision_layer != 0 or brute.collision_mask != 0:
		fail("collision should be off from the moment of death (layer %d, mask %d)" % [brute.collision_layer, brute.collision_mask])
	if pool.has_token(brute) or pool.active_count(AttackTokenPoolScript.AttackKind.RANGED) != 0:
		fail("the attack token should go back to the pool on death")

	# Game-time timers: the same clock as the collapse tween and the free timer.
	await tree.create_timer(0.75).timeout
	var tilt_deg: float = rad_to_deg(absf(visual.rotation.z - tilt0)) if is_instance_valid(visual) else 0.0
	if tilt_deg < 17.5:
		fail("the Brute should have toppled 18 degrees by 0.7 s, tilt %.1f" % tilt_deg)
	await tree.create_timer(0.25).timeout # 1.0 s after the kill
	if not is_instance_valid(brute):
		fail("the Brute should still exist 1.0 s after the kill")
	await tree.create_timer(0.55).timeout # 1.55 s
	if is_instance_valid(brute):
		fail("the Brute should be freed by 1.5 s after the kill")
	if died[0] != 1:
		fail("died should fire exactly once, got %d" % died[0])
	if _kills != 1:
		fail("enemy_killed should fire exactly once, got %d" % _kills)
	Events.enemy_killed.disconnect(_on_killed)
	if pool.active_count(AttackTokenPoolScript.AttackKind.RANGED) != 0:
		fail("no ranged token may be left after the Brute is freed")
	root.get_parent().remove_child(root)
	root.free()
