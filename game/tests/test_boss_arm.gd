extends RefCounted
## Headless tests for the boss Piston Arm (Task #554): each attack's tell time, only the jab is
## parryable, a parry exposes the joint for 3 s at x1.5, and joint death emits `destroyed` once.
## #1570: with the arm at its real mount height (4.5 m above the hall floor), the sweep and the slam
## circle are measured from the floor.
## The arm is stepped by hand (`_physics_process(1/60)`) so the timings are exact.

const ArmScene := preload("res://enemies/boss/boss_arm.tscn")
const STEP := 1.0 / 60.0
## Where the stage mounts an arm: `boss_heart.tscn` sits on `BossAnchor` at 1.5 m and holds the arm
## at local y 3, so the arm is 4.5 m above the hall floor.
const HEART_ANCHOR_Y := 1.5
const ARM_LOCAL_Y := 3.0

var _failed: Array[String] = []


class DummyParry:
	extends Node
	## Stands in for the player's `Abilities/Parry`: parries (or not) every strike it receives.
	var parry_it: bool = true

	func receive_attack(attack: Node, target: Node, _from: Vector3) -> void:
		if parry_it:
			attack.parried.emit(target)
		else:
			attack.land(target, attack.damage, attack.attacker)


class DummyTarget:
	extends Node3D
	var hits: int = 0
	var damage_taken: float = 0.0

	func _init() -> void:
		var abilities := Node.new()
		abilities.name = "Abilities"
		var parry := DummyParry.new()
		parry.name = "Parry"
		abilities.add_child(parry)
		add_child(abilities)

	func parry() -> DummyParry:
		return get_node("Abilities/Parry") as DummyParry

	func apply_damage(amount: float, _source: Node = null) -> void:
		hits += 1
		damage_taken += amount


func fail(msg: String) -> void:
	_failed.append(msg)


func _make(target_pos := Vector3(0.0, 0.0, -9.0)) -> Array:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	tree.root.add_child(root)
	var arm: BossArm = ArmScene.instantiate()
	arm.set_physics_process(false)
	root.add_child(arm)
	var target := DummyTarget.new()
	target.position = target_pos
	root.add_child(target)
	arm.set_target(target)
	# Run alone, the file starts inside SceneTree._initialize, before the tree has processed a frame:
	# nodes added to /root are not yet inside the tree (no _ready, @onready vars null), so attack()
	# was refused. Wait a frame so the arm is live whatever ran before.
	if not arm.is_inside_tree():
		await tree.process_frame
	arm.set_active(true)
	return [root, arm, target]


## Like `_make`, with the arm mounted as the stage does (inside a heart on its anchor, 4.5 m up) over
## a hall floor whose top is y 0.
func _make_mounted(target_pos := Vector3(0.0, 0.0, -9.0)) -> Array:
	var parts: Array = await _make(target_pos)
	var root: Node3D = parts[0]
	var arm: BossArm = parts[1]
	var heart := Node3D.new()
	heart.name = "Heart"
	heart.position.y = HEART_ANCHOR_Y
	root.add_child(heart)
	arm.reparent(heart, false)
	arm.position = Vector3(0.0, ARM_LOCAL_Y, 0.0)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	await (Engine.get_main_loop() as SceneTree).physics_frame
	return parts


func _step(arm: BossArm, seconds: float) -> void:
	var n: int = int(round(seconds / STEP))
	for _i: int in n:
		arm._physics_process(STEP)


## Seconds from `attack()` until the arm leaves the tell for the strike.
func _measure_tell(arm: BossArm, kind: StringName) -> float:
	if not arm.attack(kind):
		return -1.0
	var t := 0.0
	while arm.state == BossArm.State.TELL and t < 5.0:
		arm._physics_process(STEP)
		t += STEP
	return t


func test_tell_times() -> void:
	var expect := {&"slam": 1.1, &"sweep": 1.0, &"jab": 0.475} # D-008 (c) warning steps
	for kind: StringName in expect:
		var parts: Array = await _make()
		var arm: BossArm = parts[1]
		var emitted: Array[float] = []
		arm.tell_started.connect(func(_k: StringName, s: float) -> void: emitted.append(s))
		var got: float = _measure_tell(arm, kind)
		if absf(got - float(expect[kind])) > 2.0 * STEP:
			fail("%s tell took %.3f s, want %.2f" % [kind, got, expect[kind]])
		if emitted.size() != 1 or absf(emitted[0] - float(expect[kind])) > 0.001:
			fail("%s tell_started seconds wrong: %s" % [kind, emitted])
		(parts[0] as Node).free()


func test_attack_started_signal_and_busy() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	var kinds: Array[StringName] = []
	arm.attack_started.connect(func(k: StringName) -> void: kinds.append(k))
	if not arm.attack(&"slam"):
		fail("attack(slam) refused on an idle active arm")
	if arm.attack(&"sweep"):
		fail("a busy arm accepted a second attack")
	if arm.attack(&"bogus"):
		fail("unknown kind accepted")
	if kinds != [&"slam"]:
		fail("attack_started emitted %s" % [kinds])
	arm.retract()
	if arm.attack(&"jab"):
		fail("a retracted arm attacked")
	(parts[0] as Node).free()


func test_only_jab_is_parryable() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	for kind: StringName in [&"slam", &"sweep", &"jab"]:
		var want: bool = kind == &"jab"
		if arm.is_parryable(kind) != want:
			fail("is_parryable(%s) should be %s" % [kind, want])
		arm.attack(kind)
		var live: bool = ParryableAttack.is_attacking(arm)
		if live != want:
			fail("%s: ParryableAttack live during tell is %s, want %s" % [kind, live, want])
		var cyan: bool = arm.parry_tell.is_active()
		if cyan != want:
			fail("%s: cyan tell active is %s, want %s" % [kind, cyan, want])
		_step(arm, 4.0)
	(parts[0] as Node).free()


func test_slam_hits_inside_circle_only() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	var target: DummyTarget = parts[2]
	arm.attack(&"slam")
	if not arm.circle.visible:
		fail("slam floor circle not shown during the tell")
	target.position += Vector3(Tune.data.boss_arm_slam_radius_m + 3.0, 0.0, 0.0) # leaves the circle
	_step(arm, 3.0)
	if target.hits != 0:
		fail("slam hit a target outside the circle")
	arm.attack(&"slam")
	_step(arm, 3.0)
	if target.hits != 1 or absf(target.damage_taken - Tune.data.boss_arm_slam_damage) > 0.01:
		fail("slam should hit a target standing in the circle once (hits %d)" % target.hits)
	if arm.circle.visible:
		fail("slam circle still visible after the punch")
	(parts[0] as Node).free()


func test_sweep_hits_on_floor_and_jump_clears() -> void:
	var parts: Array = await _make(Vector3(0.0, 0.0, -9.0))
	var arm: BossArm = parts[1]
	var target: DummyTarget = parts[2]
	arm.attack(&"sweep")
	_step(arm, 0.5)
	target.position.y = Tune.data.boss_arm_sweep_height_m + 0.5 # jumped
	_step(arm, 3.0)
	if target.hits != 0:
		fail("a jumping target was hit by the sweep")
	target.position.y = 0.0
	arm.attack(&"sweep")
	_step(arm, 3.0)
	if target.hits != 1:
		fail("sweep should hit a grounded target once (hits %d)" % target.hits)
	(parts[0] as Node).free()


func test_sweep_at_mount_height_hits_standing_and_misses_1_3m_up() -> void:
	var parts: Array = await _make_mounted()
	var arm: BossArm = parts[1]
	var target: DummyTarget = parts[2]
	target.position.y = 1.3 # feet 1.3 m above the hall floor
	arm.attack(&"sweep")
	_step(arm, 3.0)
	if target.hits != 0:
		fail("at mount height the sweep hit a target 1.3 m above the floor (hits %d)" % target.hits)
	target.position.y = 0.0
	arm.attack(&"sweep")
	_step(arm, 3.0)
	if target.hits != 1:
		fail("at mount height the sweep should hit a target standing on the floor once (hits %d)" % target.hits)
	(parts[0] as Node).free()


func test_slam_circle_on_the_floor_at_mount_height() -> void:
	var parts: Array = await _make_mounted()
	var arm: BossArm = parts[1]
	var target: DummyTarget = parts[2]
	arm.attack(&"slam")
	var circle_y: float = arm.circle.global_position.y
	if absf(circle_y) > 0.1:
		fail("at mount height the slam circle should lie on the floor (y 0), it is at y %.2f" % circle_y)
	_step(arm, 3.0)
	if target.hits != 1:
		fail("at mount height the slam should hit a target standing in the circle once (hits %d)" % target.hits)
	(parts[0] as Node).free()


func test_jab_unparried_hits() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	var target: DummyTarget = parts[2]
	target.parry().parry_it = false
	arm.attack(&"jab")
	_step(arm, 2.0)
	if target.hits != 1 or arm.is_joint_exposed():
		fail("an unparried jab should hurt once and not expose the joint")
	(parts[0] as Node).free()


func test_parry_exposes_joint_for_3s_at_x1_5() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	var target: DummyTarget = parts[2]
	var joint: BossArmJoint = arm.joint_damageable
	if absf(joint.damage_for(10.0, true) - 25.0) > 0.001:
		fail("unexposed joint should take x2.5, got %.2f" % joint.damage_for(10.0, true))
	arm.attack(&"jab")
	_step(arm, 1.0) # the strike reaches the dummy parry, which parries
	if target.hits != 0:
		fail("a parried jab dealt damage")
	if not arm.is_joint_exposed():
		fail("parry did not expose the joint")
	if arm.state != BossArm.State.RECOIL and arm.state != BossArm.State.IDLE:
		fail("arm should recoil after a parry (state %d)" % arm.state)
	if absf(joint.damage_for(10.0, true) - 37.5) > 0.001:
		fail("exposed joint should take x2.5 x1.5, got %.2f" % joint.damage_for(10.0, true))
	# exposure began ~0.6 s + half the strike in; check it ends 3 s after the parry
	var expose_start_left: float = Tune.data.boss_arm_expose_s
	_step(arm, expose_start_left - 0.5)
	if not arm.is_joint_exposed():
		fail("joint closed before the 3 s were up")
	_step(arm, 1.0)
	if arm.is_joint_exposed():
		fail("joint still exposed well past 3 s")
	if absf(joint.damage_for(10.0, true) - 25.0) > 0.001:
		fail("joint multiplier did not return to x2.5")
	(parts[0] as Node).free()


func test_joint_death_emits_destroyed_once_and_arm_goes_still() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	var count: Array[int] = [0]
	arm.destroyed.connect(func() -> void: count[0] += 1)
	var hp: float = arm.joint_damageable.health
	if absf(hp - Tune.data.boss_joint_hp) > 0.01:
		fail("joint HP %.1f is not Tune boss_joint_hp" % hp)
	arm.joint_damageable.apply_damage(hp * 0.5, null, false)
	if count[0] != 0:
		fail("destroyed emitted before the joint died")
	arm.joint_damageable.apply_damage(hp * 2.0, null, true)
	arm.joint_damageable.apply_damage(hp * 2.0, null, true)
	if count[0] != 1:
		fail("destroyed emitted %d times, want 1" % count[0])
	if not arm.is_destroyed():
		fail("arm not DEAD after its joint died")
	_step(arm, Tune.data.boss_arm_tear_fall_s + 0.5)
	var rest: Vector3 = arm.rig.position
	_step(arm, 1.0)
	if not arm.rig.position.is_equal_approx(rest):
		fail("arm kept moving after tearing loose")
	if arm.attack(&"slam") or arm.attack(&"jab"):
		fail("a destroyed arm attacked")
	arm.set_active(true)
	if arm.active:
		fail("a destroyed arm was reactivated")
	(parts[0] as Node).free()


func test_controller_api() -> void:
	var parts: Array = await _make()
	var arm: BossArm = parts[1]
	if arm.is_attacking():
		fail("idle arm reports is_attacking")
	arm.attack(&"sweep")
	if not arm.is_attacking():
		fail("is_attacking false during a sweep")
	arm.advance(1.0) # must not skew the arm's own clock
	arm.set_weakpoint_enabled(false)
	if arm.joint_hurtbox.collision_layer != 0:
		fail("set_weakpoint_enabled(false) left the joint shootable")
	arm.set_weakpoint_enabled(true)
	if arm.joint_hurtbox.collision_layer == 0:
		fail("set_weakpoint_enabled(true) did not restore the joint")
	arm.part_id = &"arm_2"
	var count: Array[int] = [0]
	arm.destroyed.connect(func() -> void: count[0] += 1)
	arm.retire()
	if not arm.is_destroyed() or count[0] != 0:
		fail("retire must mark the arm destroyed without emitting destroyed")
	(parts[0] as Node).free()
