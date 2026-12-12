extends RefCounted
## Task #1379: the boss hall's eight crane hooks stay enabled through every phase, the damage
## windows and a death/checkpoint restore, and one satchel is always out (DESIGN: Final boss ->
## Arena, "Hooks stay enabled all fight ... one satchel station always on"). Without the hooks the
## player cannot reach the valves or anchors and the fight soft-locks.

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const HeartScene := preload("res://enemies/boss/boss_heart.tscn")
const HOOK_COUNT := 8
const HOOK_HEIGHT_M := 10.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_hooks_and_satchel_stay_on_all_fight() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var pools_before: Array[Node] = tree.get_nodes_in_group(AttackTokenPool.POOL_GROUP)
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var stage := packed.instantiate() as BossHeartStage
	if stage == null:
		fail("root is not a BossHeartStage")
		return
	tree.root.add_child(stage)
	var heart: BossController = HeartScene.instantiate()
	heart.auto_advance = false
	tree.root.add_child(heart)
	stage.set_process(false)
	await _ticks(tree, 4)

	var hooks: Array[GrapplePoint] = []
	_collect_hooks(stage, hooks)
	if hooks.size() != HOOK_COUNT:
		fail("expected %d GrapplePoints in the boss hall, got %d" % [HOOK_COUNT, hooks.size()])
	for h: GrapplePoint in hooks:
		if absf(h.global_position.y - HOOK_HEIGHT_M) > 0.5:
			fail("%s is at %.2f m, want %.1f +/- 0.5" % [h.name, h.global_position.y, HOOK_HEIGHT_M])
	_check(stage, hooks, "before the fight")

	stage.begin_fight()
	heart.begin()
	_check(stage, hooks, "Phase 1 (Strip) start")
	for i: int in range(20):
		heart.advance(0.1)
	for arm: BossArm in heart.arms:
		arm.kill_weakpoint()
	_check(stage, hooks, "Strip -> Climb damage window")
	for i: int in range(60):
		heart.advance(0.1)
		stage.step(0.1)
	_check(stage, hooks, "end of the Climb window / Phase 2 start (slag)")
	for i: int in range(3):
		heart.core.kill_valve(i)
	_check(stage, hooks, "Climb -> Cut damage window")
	for i: int in range(60):
		heart.advance(0.1)
		stage.step(0.1)
	_check(stage, hooks, "Phase 3 (Cut) start")
	for cable: BossCable in heart.cables:
		cable.kill_weakpoint()
	_check(stage, hooks, "Phase 3 iris stage")

	# Death and checkpoint restore.
	heart.start_phase(2)
	_check(stage, hooks, "checkpoint restore to Phase 2")
	# Call the two handlers directly: emitting the global Events would also wake every autoload
	# and leak state into the tests that run after this one.
	heart._on_restart_requested()
	stage.reset_fight()
	_check(stage, hooks, "after player death / respawn")
	stage.begin_fight()
	_check(stage, hooks, "fight re-begun after respawn")

	for p: int in range(1, 4):
		stage.start_phase(p)
		_check(stage, hooks, "stage start_phase(%d)" % p)
	stage.end_fight()
	_check(stage, hooks, "fight over")

	for n: Node in [heart, stage]:
		tree.root.remove_child(n)
		n.free()
	# Enemies spawned in the hall create a shared token pool on the root; leaving it would hand
	# later tests (brute, attack tokens) a pool with stale leases.
	for pool: Node in tree.get_nodes_in_group(AttackTokenPool.POOL_GROUP):
		if not pools_before.has(pool):
			pool.get_parent().remove_child(pool)
			pool.free()
	await _ticks(tree, 2)


## Every hook enabled, and a satchel out and not in its respawn wait.
func _check(stage: BossHeartStage, hooks: Array[GrapplePoint], when: String) -> void:
	for h: GrapplePoint in hooks:
		if not h.enabled:
			fail("%s is disabled at: %s" % [h.name, when])
	if _count_satchels(stage) < 1:
		fail("no satchel pickup is available at: %s" % when)
	var st: SupplyStation = stage.get_satchel_station()
	if st == null or not st.has_pickup():
		fail("the always-on satchel station is empty at: %s" % when)


func _count_satchels(n: Node) -> int:
	var c: int = 0
	if n.get("pickup_kind") == &"satchel" and not n.is_queued_for_deletion():
		c = 1
	for ch: Node in n.get_children():
		c += _count_satchels(ch)
	return c


func _collect_hooks(n: Node, out: Array[GrapplePoint]) -> void:
	if n is GrapplePoint:
		out.append(n)
	for ch: Node in n.get_children():
		_collect_hooks(ch, out)


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.physics_frame
