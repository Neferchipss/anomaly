extends RefCounted
## Headless tests for the Pouncer's leap (#750): it leads a moving player, homes sideways a little,
## and its parry chime lands 0.15 s before predicted contact. Prints the hit-rate table (proof).

const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const PouncerScript := preload("res://enemies/jackal_pouncer/jackal_pouncer.gd")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")

const RUN_MPS := 10.5
const SAMPLES := 20

var _failed: Array[String] = []


class MovingDummy:
	extends Node3D
	var velocity: Vector3 = Vector3.ZERO
	var damage_taken: float = 0.0

	func _physics_process(delta: float) -> void:
		position += velocity * delta

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount


func fail(msg: String) -> void:
	_failed.append(msg)


## One leap against a dummy that moves at `velocity` from the moment the crouch starts.
## Returns {hit, homing, chime_s, leap_s, predicted_s, hit_s}.
func _run_leap(start: Vector3, velocity: Vector3) -> Dictionary:
	var tune_before: float = Tune.data.pouncer_tell_s
	Tune.data.pouncer_tell_s = 0.05
	var root := _make_arena()
	var dummy := MovingDummy.new()
	root.add_child(dummy)
	var pouncer: PouncerScript = PouncerScene.instantiate()
	pouncer.position = Vector3(0.0, 0.0, -10.0)
	root.add_child(pouncer)
	dummy.position = start
	pouncer.set_target(dummy)
	await _physics_frames(3)
	var out := {"hit": false, "homing": 0.0, "chime_s": -1.0, "leap_s": -1.0, "predicted_s": 0.0, "hit_s": -1.0}
	var clock := [0.0]
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	pouncer.leap_started.connect(func(_p: Vector3) -> void:
		out["leap_s"] = clock[0]
		out["predicted_s"] = pouncer.get_predicted_contact_s()
	)
	pouncer.parry_chime.connect(func(_in: float) -> void: out["chime_s"] = clock[0])
	pouncer.leap_struck.connect(func(hit: bool) -> void:
		if hit:
			out["hit_s"] = clock[0]
	)
	var landed := [false]
	pouncer.landed.connect(func() -> void: landed[0] = true)
	dummy.velocity = velocity
	pouncer.start_crouch()
	for _i: int in 200:
		await _physics_frames(1)
		clock[0] += dt
		out["homing"] = maxf(out["homing"], pouncer.get_max_homing_mps())
		if landed[0] or out["hit_s"] >= 0.0:
			break
	out["hit"] = dummy.damage_taken > 0.0
	_cleanup(root)
	Tune.data.pouncer_tell_s = tune_before
	return out


func test_runs_straight_at_it_and_still_gets_hit() -> void:
	var result: Dictionary = await _run_leap(Vector3.ZERO, Vector3(0.0, 0.0, -RUN_MPS))
	if not result["hit"]:
		fail("a dummy running straight at the pouncer at %.1f m/s must be hit" % RUN_MPS)
	print("pouncer leap vs straight run at it: hit=%s" % result["hit"])


func test_strafing_player_mostly_dodges_but_is_sometimes_caught() -> void:
	var hits: int = 0
	var worst_homing: float = 0.0
	print("pouncer leap hit-rate table (strafe %.1f m/s for the whole flight; angle = toward(+)/away(-) the pouncer)" % RUN_MPS)
	print("| # | start dist (m) | strafe angle | result | homing (m/s) |")
	print("|---|---|---|---|---|")
	for i: int in SAMPLES:
		var t: float = float(i) / float(SAMPLES - 1)
		var dist: float = lerpf(8.0, 12.0, fposmod(t * 3.0, 1.0))
		var angle: float = deg_to_rad(lerpf(-45.0, 45.0, t))
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var dir := Vector3(cos(angle) * side, 0.0, -sin(angle))
		var result: Dictionary = await _run_leap(Vector3(0.0, 0.0, -10.0 + dist), dir * RUN_MPS)
		if result["hit"]:
			hits += 1
		worst_homing = maxf(worst_homing, result["homing"])
		print("| %d | %.1f | %+.0f deg | %s | %.2f |" % [i + 1, dist, rad_to_deg(angle), "HIT" if result["hit"] else "miss", result["homing"]])
	print("pouncer strafe table: %d hits, %d misses of %d" % [hits, SAMPLES - hits, SAMPLES])
	if SAMPLES - hits < 8:
		fail("a strafing player should make it miss at least 8 of %d, it missed %d" % [SAMPLES, SAMPLES - hits])
	if hits < 4:
		fail("it must still catch at least 4 of %d strafing starts (late sidestep is the dodge), caught %d" % [SAMPLES, hits])
	if worst_homing > Tune.data.pouncer_homing_mps + 0.01:
		fail("lateral homing reached %.2f m/s, cap is %.2f" % [worst_homing, Tune.data.pouncer_homing_mps])


func test_chime_lands_before_contact() -> void:
	var result: Dictionary = await _run_leap(Vector3.ZERO, Vector3.ZERO)
	if result["chime_s"] < 0.0 or result["leap_s"] < 0.0:
		fail("expected a chime during the leap: %s" % result)
		return
	var chime_after_leap: float = result["chime_s"] - result["leap_s"]
	var wanted: float = result["predicted_s"] - Tune.data.pouncer_chime_lead_s
	if absf(chime_after_leap - wanted) > 0.03:
		fail("chime came %.3f s into the leap, wanted %.3f (0.15 s before predicted contact)" % [chime_after_leap, wanted])
	if result["hit_s"] >= 0.0:
		var lead: float = result["hit_s"] - result["chime_s"]
		if absf(lead - Tune.data.pouncer_chime_lead_s) > 0.06:
			fail("actual contact came %.3f s after the chime, wanted about %.2f" % [lead, Tune.data.pouncer_chime_lead_s])
	else:
		fail("leap at a still dummy must hit")
	print("pouncer chime: %.3f s into the leap, predicted contact %.3f s, actual contact %.3f s" % [chime_after_leap, result["predicted_s"], result["hit_s"] - result["leap_s"]])


func test_tuning_values() -> void:
	var tune: Resource = Tune.data
	if not (is_equal_approx(tune.pouncer_lead_factor, 0.5) and is_equal_approx(tune.pouncer_homing_mps, 4.0)
			and is_equal_approx(tune.pouncer_homing_frac, 0.6) and is_equal_approx(tune.pouncer_chime_lead_s, 0.15)
			and is_equal_approx(tune.pouncer_hit_reach_m, 2.0)):
		fail("leap lead/homing/chime/reach tuning differs from the task spec")


func _make_arena() -> Node3D:
	_reset_tokens()
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	root.add_child(floor_body)
	tree.root.add_child(root)
	return root


func _reset_tokens() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for pool: Node in tree.get_nodes_in_group(PoolScript.POOL_GROUP):
		pool.call(&"clear_all")


func _cleanup(root: Node) -> void:
	_reset_tokens()
	root.get_parent().remove_child(root)
	root.free()


func _physics_frames(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
