extends RefCounted
## Headless tests for the boss siphon cable (#556): the lash is parryable (cyan tell 0.5 s, then a
## whip), a parry severs the last segment and damages the anchor, anchor HP 0 emits `cut` once and
## drops the cable, the groan takes 1.5 s, and the cable never uses physics bodies.

const CableScene := preload("res://enemies/boss/boss_cable.tscn")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var damage_taken: float = 0.0

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount


## Stands in for the player's parry ability: every strike that reaches it is parried.
class DummyParry:
	extends Node
	var received: int = 0

	func receive_attack(attack: Node, _target: Node, _from: Vector3) -> void:
		received += 1
		attack.parried.emit(self)


func fail(msg: String) -> void:
	_failed.append(msg)


func _make_cable(root: Node3D) -> BossCable:
	var cable: BossCable = CableScene.instantiate()
	cable.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(cable)
	cable.set_process(false)
	cable.set_core_point(Vector3(0.0, 3.0, 0.0))
	return cable


func _make_target(root: Node3D, parries: bool) -> DummyTarget:
	var target := DummyTarget.new()
	target.add_to_group(&"player")
	target.position = Vector3(0.0, 0.0, 6.0)
	if parries:
		var abilities := Node.new()
		abilities.name = "Abilities"
		var parry := DummyParry.new()
		parry.name = "Parry"
		abilities.add_child(parry)
		target.add_child(abilities)
	root.add_child(target)
	return target


func _make_root() -> Node3D:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	return root


func _step(cable: BossCable, seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		cable.advance(0.02)
		t += 0.02


func _free(root: Node3D) -> void:
	root.get_parent().remove_child(root)
	root.free()


func test_lash_is_parryable_and_parry_damages_anchor() -> void:
	var root := _make_root()
	var cable := _make_cable(root)
	var target := _make_target(root, true)
	var attack: ParryableAttack = cable.get_node("Attack")
	var parried: Array[int] = [0]
	cable.lash_parried.connect(func() -> void: parried[0] += 1)
	var hp_before: float = cable.get_anchor_health()

	cable.lash(target)
	if cable.state != BossCable.State.TELL:
		fail("lash() should start the tell, state is %d" % cable.state)
	# D-008 (c): the wind-up starts uncoloured, the cyan comes 0.55 s before contact
	if attack.is_live() or (cable.get_node("ParryTell") as ParryTell).is_active():
		fail("the lash must not be cyan yet")
	_step(cable, Tune.data.boss_cable_lash_tell_s - 0.1)
	if not attack.is_live():
		fail("the cue must arm the ParryableAttack (group parryable_attack)")
	if not (cable.get_node("ParryTell") as ParryTell).is_active():
		fail("the cyan ParryTell must be playing late in the tell")
	if cable.state != BossCable.State.TELL:
		fail("still in the tell 0.1 s before 0.5 s")
	_step(cable, 0.2)
	if cable.state == BossCable.State.TELL:
		fail("the whip should start after the 0.5 s tell")
	_step(cable, Tune.data.boss_cable_lash_swing_s + Tune.data.boss_cable_lash_whip_s)

	if parried[0] != 1:
		fail("the whip through the player should be parried once, got %d" % parried[0])
	if target.damage_taken > 0.0:
		fail("a parried lash must not damage the player")
	if cable.get_severed_count() != 1:
		fail("a parry severs the last segment, severed=%d" % cable.get_severed_count())
	var expected: float = hp_before - Tune.data.boss_cable_parry_anchor_damage
	if not is_equal_approx(cable.get_anchor_health(), expected):
		fail("anchor HP after parry %.1f, expected %.1f" % [cable.get_anchor_health(), expected])
	if attack.is_live():
		fail("the attack must be disarmed after the parry")
	_free(root)


func test_unparried_lash_hits_player_and_jump_clears_it() -> void:
	var root := _make_root()
	var cable := _make_cable(root)
	var target := _make_target(root, false)
	cable.lash(target)
	_step(cable, 2.5)
	if not is_equal_approx(target.damage_taken, Tune.data.boss_cable_lash_damage):
		fail("an unparried lash should deal %.1f, dealt %.1f" % [Tune.data.boss_cable_lash_damage, target.damage_taken])
	if cable.get_severed_count() != 0:
		fail("an unparried lash must not sever anything")
	if cable.state != BossCable.State.HANG:
		fail("the cable should be back up after the lash, state %d" % cable.state)

	target.damage_taken = 0.0
	target.position.y = Tune.data.boss_cable_lash_clear_height_m + 0.5
	cable.lash(target)
	_step(cable, 2.5)
	if target.damage_taken > 0.0:
		fail("a player in the air must clear the whip")
	_free(root)


func test_anchor_death_emits_cut_once_and_drops_cable() -> void:
	var root := _make_root()
	var cable := _make_cable(root)
	var cuts: Array[int] = [0]
	cable.cut.connect(func() -> void: cuts[0] += 1)
	var anchor: Hurtbox = cable.get_node("Anchor")
	if not anchor.is_weakpoint:
		fail("Anchor must be a weakpoint hurtbox")

	var guard: int = 0
	while cuts[0] == 0 and guard < 200:
		anchor.hit(100.0, null)
		guard += 1
	# keep hitting a dead anchor: still exactly one cut
	anchor.hit(100.0, null)
	cable.get_node("Damageable").apply_damage(500.0, null, true)
	if cuts[0] != 1:
		fail("cut must be emitted exactly once, got %d" % cuts[0])
	if not cable.is_cut():
		fail("is_cut() should be true")
	if absf(cable.get_cut_stagger_s() - 1.5) > 0.001:
		fail("the core stagger on cut is 1.5 s, got %.2f" % cable.get_cut_stagger_s())
	cable.lash(null)
	if cable.state == BossCable.State.TELL:
		fail("a cut cable cannot lash")

	_step(cable, Tune.data.boss_cable_fall_s + 0.2)
	if cable.state != BossCable.State.SLACK:
		fail("the cut cable should end up slack, state %d" % cable.state)
	var tip: Vector3 = cable.get_tip_position()
	if tip.y > cable.floor_y + 0.5:
		fail("a slack cable lies on the floor, tip y=%.2f" % tip.y)
	for mesh: MeshInstance3D in cable.get_segment_meshes():
		if mesh.global_position.y > cable.floor_y + 0.5:
			fail("segment %s still off the floor after the fall" % mesh.name)
			break
	_free(root)


func test_groan_takes_one_and_a_half_seconds() -> void:
	var root := _make_root()
	var cable := _make_cable(root)
	var ready_count: Array[int] = [0]
	cable.taut_ready.connect(func() -> void: ready_count[0] += 1)
	cable.set_taut(true)
	_step(cable, Tune.data.boss_cable_groan_s * 0.5)
	if cable.get_taut_amount() < 0.4 or cable.get_taut_amount() > 0.6 or ready_count[0] != 0:
		fail("half way through the groan the cable is half taut, got %.2f" % cable.get_taut_amount())
	_step(cable, Tune.data.boss_cable_groan_s * 0.5 + 0.05)
	if cable.get_taut_amount() < 0.999 or ready_count[0] != 1:
		fail("after 1.5 s the cable is taut and taut_ready fired once")
	cable.set_taut(false)
	_step(cable, Tune.data.boss_cable_groan_s + 0.05)
	if cable.get_taut_amount() > 0.001:
		fail("set_taut(false) should loosen the cable")
	_free(root)


func test_no_physics_bodies() -> void:
	var root := _make_root()
	var cable := _make_cable(root)
	var bad: Array[String] = []
	_scan(cable, bad)
	_scan(cable.get_node("Segments"), bad)
	if not bad.is_empty():
		fail("cable must be rigid segments with no physics bodies: %s" % ", ".join(bad))
	if cable.get_segment_meshes().size() != Tune.data.boss_cable_segments:
		fail("expected %d rigid segments" % Tune.data.boss_cable_segments)
	_free(root)


func _scan(node: Node, bad: Array[String]) -> void:
	if node is PhysicsBody3D or node is SoftBody3D or node is Joint3D:
		bad.append(str(node.name))
	for child: Node in node.get_children():
		_scan(child, bad)


func test_retire_and_reset() -> void:
	var root := _make_root()
	var cable := _make_cable(root)
	var cuts: Array[int] = [0]
	cable.cut.connect(func() -> void: cuts[0] += 1)
	cable.retire()
	_step(cable, Tune.data.boss_cable_fall_s + 0.2)
	if not cable.is_cut() or cuts[0] != 0:
		fail("retire() should drop the cable without emitting cut()")
	cable.reset()
	if cable.is_cut() or cable.get_severed_count() != 0:
		fail("reset() should bring the cable back intact")
	if absf(cable.get_anchor_health() - Tune.data.boss_anchor_hp) > 0.01:
		fail("reset() should restore anchor health")
	cable.lash(null)
	if not cable.is_lashing():
		fail("a reset cable should be able to lash again")
	_free(root)
