extends RefCounted
## #1562: a satchel blast on a Herald-cabled enemy does 25% body damage, not 6.25%. The cut lives in
## the enemy's own `Damageable` (`body_damage_scale`), so the satchel must not apply it a second time.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const SatchelScript := preload("res://player/abilities/satchel.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_cabled_enemy_takes_a_quarter_of_the_satchel_damage() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	tree.root.add_child(root)
	var cabled: Node3D = ClawScene.instantiate()
	cabled.set(&"ai_enabled", false)
	cabled.position = Vector3(-4.0, 0.0, 0.0)
	root.add_child(cabled)
	var plain: Node3D = ClawScene.instantiate()
	plain.set(&"ai_enabled", false)
	plain.position = Vector3(4.0, 0.0, 0.0)
	root.add_child(plain)
	await tree.physics_frame
	cabled.set(&"body_damage_scale", 0.25)
	var satchel: Node = SatchelScript.new() # not in the tree: only the damage math is used
	var start_cabled: float = _health(cabled)
	var start_plain: float = _health(plain)
	if not is_equal_approx(start_cabled, 60.0) or not is_equal_approx(start_plain, 60.0):
		fail("setup: Claws should start at 60 HP (%.1f, %.1f)" % [start_cabled, start_plain])
	# 4 m away: halfway from the 3 m full-damage core to the 5 m edge, so 80 peak gives 40 raw damage
	satchel.call(&"_damage_target_with_falloff", cabled, cabled.global_position, cabled.global_position, 4.0, 5.0, 80.0)
	satchel.call(&"_damage_target_with_falloff", plain, plain.global_position, plain.global_position, 4.0, 5.0, 80.0)
	var lost_cabled: float = start_cabled - _health(cabled)
	var lost_plain: float = start_plain - _health(plain)
	if not is_equal_approx(_health(cabled), 50.0):
		fail("cabled Claw should drop 60 -> 50, got %.2f (lost %.2f)" % [_health(cabled), lost_cabled])
	if not is_equal_approx(_health(plain), 20.0):
		fail("uncabled Claw should drop 60 -> 20, got %.2f" % _health(plain))
	if lost_plain > 0.0 and not is_equal_approx(lost_cabled / lost_plain, 0.25):
		fail("cabled share should be 25%%, got %.2f%%" % (100.0 * lost_cabled / lost_plain))
	satchel.free()
	tree.root.remove_child(root)
	root.free()


func _health(enemy: Node) -> float:
	return float(enemy.get(&"health"))
