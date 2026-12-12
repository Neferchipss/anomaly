extends RefCounted
## Fairness rules of the final boss (#1255, DESIGN.md -> Final boss), against the real boss scenes:
## 1. one arm attacks at a time in Phase 1, a second only after `boss_second_arm_after_s`;
## 2. no arm attack reaches the outer 2 m of the catwalk (the refuge);
## 3. each phase sends the adds the design lists (never a Herald, never two Brutes at once).

const HeartScene := preload("res://enemies/boss/boss_heart.tscn")
const ArmScene := preload("res://enemies/boss/boss_arm.tscn")
const STAGE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const GALLERY_Y := 6.5
const CATWALK_OUTER_R := 28.0
const SAFE_BAND_M := 2.0
const SIM_S := 120.0
const STEP := 1.0 / 30.0

var _failed: Array[String] = []


class DummyParry:
	extends Node

	func receive_attack(attack: Node, target: Node, _from: Vector3) -> void:
		attack.land(target, attack.damage, attack.attacker)


class DummyTarget:
	extends Node3D
	var damage_taken: float = 0.0

	func _init() -> void:
		var abilities := Node.new()
		abilities.name = "Abilities"
		var parry := DummyParry.new()
		parry.name = "Parry"
		abilities.add_child(parry)
		add_child(abilities)

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount


func fail(msg: String) -> void:
	_failed.append(msg)


# --- 1. arms -----------------------------------------------------------------------------------

func test_one_arm_at_a_time_until_the_late_point() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var heart: BossController = HeartScene.instantiate()
	heart.auto_advance = false
	tree.root.add_child(heart)
	heart.begin()
	var late_s: float = Tune.data.boss_second_arm_after_s # the "late" point
	var max_early: int = 0
	var max_late: int = 0
	var t: float = 0.0
	while t < SIM_S and heart.current_phase() == 1:
		heart.advance(0.05)
		t += 0.05
		var n: int = heart.arms_attacking()
		if t < late_s:
			max_early = maxi(max_early, n)
		else:
			max_late = maxi(max_late, n)
	print("ARM OVERLAP TABLE (Phase 1, %.0f s simulated; late point boss_second_arm_after_s = %.0f s)" % [t, late_s])
	print("  before late point: max arms attacking = %d (allowed 1)" % max_early)
	print("  after late point:  max arms attacking = %d (allowed 2)" % max_late)
	if max_early > 1:
		fail("%d arms attacked at once before the late point (%.0f s)" % [max_early, late_s])
	if max_late > 2:
		fail("%d arms attacked at once after the late point" % max_late)
	if max_early < 1:
		fail("no arm attacked in Phase 1 (the check is vacuous)")
	heart.get_parent().remove_child(heart)
	heart.free()


# --- 2. reach ----------------------------------------------------------------------------------

func test_arms_cannot_hit_the_outer_catwalk() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: Node = (load(STAGE_PATH) as PackedScene).instantiate()
	tree.root.add_child(stage)
	await tree.physics_frame
	var sockets: Array[Marker3D] = (stage as BossHeartStage).get_wall_sockets()
	print("REACH TABLE (arm at wall socket, catwalk outer edge r=%.0f, safe band r>=%.0f)" % [CATWALK_OUTER_R, CATWALK_OUTER_R - SAFE_BAND_M])
	print("  kind   catwalk points tried  hits  floor-ring control")
	for kind: StringName in BossArm.KINDS:
		var tried: int = 0
		var hits: int = 0
		var control: int = 0
		for s: Marker3D in sockets:
			var bearing: float = atan2(s.global_position.z, s.global_position.x)
			for da: float in [-40.0, -20.0, 0.0, 20.0, 40.0]:
				for r: float in [CATWALK_OUTER_R - SAFE_BAND_M, CATWALK_OUTER_R - 1.0, CATWALK_OUTER_R]:
					var a: float = bearing + deg_to_rad(da)
					var p := Vector3(cos(a) * r, GALLERY_Y + 0.1, sin(a) * r)
					tried += 1
					if _attack_hits(tree, s, kind, p):
						hits += 1
						fail("%s from %s hits a player on the catwalk at r=%.0f (%.0f deg off its socket)" % [kind, s.name, r, da])
			var floor_p := Vector3(cos(bearing) * 9.0, 0.05, sin(bearing) * 9.0)
			if _attack_hits(tree, s, kind, floor_p):
				control += 1
		print("  %-6s %-21d %-5d %d/%d" % [kind, tried, hits, control, sockets.size()])
		if control == 0:
			fail("%s never hit the floor ring (the catwalk check is vacuous)" % kind)
	tree.root.remove_child(stage)
	stage.free()


## Builds the arm at the socket, puts the player at `p`, runs one `kind` attack to the end and
## returns whether the player took damage.
func _attack_hits(tree: SceneTree, socket: Marker3D, kind: StringName, p: Vector3) -> bool:
	var root := Node3D.new()
	tree.root.add_child(root)
	var arm: BossArm = ArmScene.instantiate()
	arm.set_physics_process(false)
	root.add_child(arm)
	arm.global_transform = socket.global_transform
	var target := DummyTarget.new()
	root.add_child(target)
	target.global_position = p
	arm.set_target(target)
	arm.set_active(true)
	arm.attack(kind)
	var t: float = 0.0
	while t < 8.0 and (arm.is_attacking() or t < 0.1):
		arm._physics_process(STEP)
		t += STEP
	var hit: bool = target.damage_taken > 0.0
	tree.root.remove_child(root)
	root.free()
	return hit


# --- 3. adds -----------------------------------------------------------------------------------

func _kind_of(scene: PackedScene) -> String:
	var path: String = scene.resource_path
	for kind: String in ["herald", "brute", "kite", "pouncer", "claw"]:
		if path.contains(kind):
			return kind
	return path.get_file()


func _table(wave: ArenaWave) -> Dictionary:
	var out: Dictionary = {}
	if wave == null:
		return out
	for e in wave.spawns:
		if e != null and e.is_valid():
			var k: String = _kind_of(e.enemy_scene)
			out[k] = int(out.get(k, 0)) + e.count
	return out


func test_each_phase_sends_the_listed_adds() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage := (load(STAGE_PATH) as PackedScene).instantiate() as BossHeartStage
	tree.root.add_child(stage)
	await tree.physics_frame
	var p1: Dictionary = _table(stage.phase_waves[1] if stage.phase_waves.size() > 1 else null)
	var p2: Dictionary = _table(stage.phase_waves[2] if stage.phase_waves.size() > 2 else null)
	var p3: Dictionary = _table(stage.phase_waves[3] if stage.phase_waves.size() > 3 else null)
	var late: Dictionary = _table(stage.late_wave_phase3)
	print("ADDS TABLE (stage wave data; %d chutes, late wave %.0f s into Phase 3)" % [stage.get_spawn_chutes().size(), stage.late_wave_delay_s])
	print("  Phase 1      : %s" % str(p1))
	print("  Phase 2      : %s" % str(p2))
	print("  Phase 3      : %s" % str(p3))
	print("  Phase 3 late : %s" % str(late))
	for k: String in p1:
		if k != "claw" and k != "pouncer":
			fail("Phase 1 adds must be Claws and Pouncers, found %s" % k)
	if p1.is_empty():
		fail("Phase 1 sends no adds")
	if int(p2.get("brute", 0)) != 1:
		fail("Phase 2 must send exactly 1 Brute, got %s" % str(p2))
	if int(p2.get("kite", 0)) < 1:
		fail("Phase 2 must send ceiling Kites, got %s" % str(p2))
	for k: String in p2:
		if k != "brute" and k != "kite":
			fail("Phase 2 adds must be 1 Brute and Kites, found %s" % k)
	for k: String in p3:
		if k != "claw" and k != "pouncer":
			fail("Phase 3 opens with Claws and Pouncers only, found %s" % k)
	if p3.is_empty():
		fail("Phase 3 sends no opening adds")
	if late != {"brute": 1}:
		fail("Phase 3 late wave must be exactly 1 Brute, got %s" % str(late))
	for wave: Dictionary in [p1, p2, p3, late]:
		if wave.has("herald"):
			fail("a boss phase sends a Herald")
		var total: int = 0
		for k: String in wave:
			total += int(wave[k])
		if total > stage.get_spawn_chutes().size():
			fail("a wave of %d adds exceeds the %d chutes" % [total, stage.get_spawn_chutes().size()])
	# Simulated: Brutes alive together across Phase 2 -> Phase 3 -> late wave.
	stage.set_process(false)
	stage.late_wave_delay_s = 2.0
	stage.begin_fight(stage.get_node("Player"))
	var heart: BossController = HeartScene.instantiate()
	heart.auto_advance = false
	tree.root.add_child(heart)
	heart.start_phase(2) # the controller tells the stage (group boss_stage)
	for _i: int in 90:
		await tree.physics_frame
	var peak: int = _brutes_alive(stage)
	heart.start_phase(3)
	for _i: int in 90:
		await tree.physics_frame
	stage.step(3.0)
	for _i: int in 90:
		await tree.physics_frame
	peak = maxi(peak, _brutes_alive(stage))
	print("  Brutes alive at once across Phase 2 -> Phase 3 late wave: %d" % peak)
	if peak > 1:
		fail("%d Brutes alive at once (the Phase 2 Brute is still there when the Phase 3 late Brute comes)" % peak)
	tree.root.remove_child(heart)
	heart.free()
	tree.root.remove_child(stage)
	stage.free()


func _brutes_alive(stage: Node) -> int:
	var n: int = 0
	for e: Node in stage.get_node("Enemies").get_children():
		if e.scene_file_path.contains("brute") and not e.is_queued_for_deletion():
			n += 1
	return n
