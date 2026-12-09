extends RefCounted
## Headless tests for the Furnace Exhaust Vent prop (#447): cycle timings, instant burn-up of a
## knocked-back Claw, damage-over-time for a walking Claw, and the player's lift / light damage /
## unimpeded movement. The vent is driven by hand (`step`) so timing is exact.

const VentScene := preload("res://levels/props/furnace_vent.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PlayerScene := preload("res://player/player.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _make_vent(root: Node3D) -> FurnaceVent:
	var vent: FurnaceVent = VentScene.instantiate()
	root.add_child(vent)
	vent.set_physics_process(false)
	return vent


func _make_root() -> Node3D:
	var root := Node3D.new()
	_tree().root.add_child(root)
	return root


func _spawn_claw(root: Node3D, pos: Vector3) -> Node3D:
	var claw: Node3D = ClawScene.instantiate()
	root.add_child(claw)
	claw.global_position = pos
	claw.set_physics_process(false)
	return claw


func _run(vent: FurnaceVent, seconds: float, dt: float = 0.05) -> void:
	var t: float = 0.0
	while t < seconds - 0.0001:
		vent.step(dt)
		t += dt


func test_cycle_timings() -> void:
	var root := _make_root()
	var vent := _make_vent(root)
	if not is_equal_approx(vent.tell_s, 1.5):
		fail("tell must default to 1.5 s, got %s" % vent.tell_s)
	if not is_equal_approx(vent.active_s, 2.0):
		fail("active must default to 2.0 s, got %s" % vent.active_s)
	vent.idle_s = 1.0
	vent.cooldown_s = 1.0
	vent.set_phase(FurnaceVent.Phase.IDLE, 0.0)
	var seen: Array[int] = []
	var entered_at: Dictionary = {}
	var clock := [0.0]
	vent.phase_changed.connect(func(p: int) -> void:
		seen.append(p)
		entered_at[p] = clock[0])
	var dt: float = 0.01
	while clock[0] < 5.6:
		vent.step(dt)
		clock[0] += dt
	var expected: Array[int] = [FurnaceVent.Phase.TELL, FurnaceVent.Phase.ACTIVE, FurnaceVent.Phase.COOLDOWN, FurnaceVent.Phase.IDLE]
	if seen.slice(0, 4) != expected:
		fail("phase order wrong: %s" % [seen])
	# idle 1.0 -> tell at 1.0 -> active at 2.5 -> cooldown at 4.5 -> idle at 5.5
	var want: Dictionary = {FurnaceVent.Phase.TELL: 1.0, FurnaceVent.Phase.ACTIVE: 2.5, FurnaceVent.Phase.COOLDOWN: 4.5, FurnaceVent.Phase.IDLE: 5.5}
	for p: int in want:
		if not entered_at.has(p) or absf(float(entered_at[p]) - float(want[p])) > 0.03:
			fail("phase %d entered at %s, expected ~%s" % [p, entered_at.get(p, -1.0), want[p]])
	if not is_equal_approx(vent.cycle_length_s(), 1.0 + 1.5 + 2.0 + 1.0):
		fail("cycle length wrong: %s" % vent.cycle_length_s())
	root.queue_free()


func test_exports_change_timing() -> void:
	var root := _make_root()
	var vent := _make_vent(root)
	vent.tell_s = 0.5
	vent.idle_s = 0.0
	vent.set_phase(FurnaceVent.Phase.IDLE, 0.0)
	vent.step(0.01) # idle 0 -> tell
	if vent.phase != FurnaceVent.Phase.TELL:
		fail("with idle_s 0 the vent must go straight to its tell, phase=%d" % vent.phase)
	_run(vent, 0.52)
	if vent.phase != FurnaceVent.Phase.ACTIVE:
		fail("a 0.5 s tell must be over after 0.52 s, phase=%d" % vent.phase)
	root.queue_free()


func test_knocked_back_claw_dies_in_active_column() -> void:
	var root := _make_root()
	var vent := _make_vent(root)
	vent.auto_cycle = false
	var claw := _spawn_claw(root, Vector3(0.0, 0.5, 0.0))
	await _tree().physics_frame
	claw.apply_knockback(Vector3(0.0, 6.0, -8.0), null) # a satchel-sized launch
	var kills := [0]
	vent.burned_up.connect(func(_e: Node) -> void: kills[0] += 1)

	vent.set_phase(FurnaceVent.Phase.TELL, 0.5)
	vent.step(0.05)
	if not claw.is_alive():
		fail("a claw must be safe while the vent is only telling")
	vent.set_phase(FurnaceVent.Phase.ACTIVE, 0.2)
	vent.step(0.05)
	if claw.is_alive() or claw.health > 0.0:
		fail("a knocked-back Claw must die at once in the active column (health %s)" % claw.health)
	if kills[0] != 1:
		fail("burned_up must fire once, fired %d" % kills[0])
	root.queue_free()


func test_knockback_outside_column_is_safe() -> void:
	var root := _make_root()
	var vent := _make_vent(root)
	vent.auto_cycle = false
	var claw := _spawn_claw(root, Vector3(4.0, 0.5, 0.0))
	await _tree().physics_frame
	claw.apply_knockback(Vector3(0.0, 6.0, -8.0), null)
	vent.set_phase(FurnaceVent.Phase.ACTIVE, 0.2)
	vent.step(0.1)
	if not claw.is_alive() or not is_equal_approx(claw.health, claw.get_effective_max_health()):
		fail("a Claw outside the column must be untouched, health %s" % claw.health)
	root.queue_free()


func test_walking_claw_takes_damage_but_not_instant_death() -> void:
	var root := _make_root()
	var vent := _make_vent(root)
	vent.auto_cycle = false
	var claw := _spawn_claw(root, Vector3(0.2, 0.5, 0.0))
	await _tree().physics_frame
	var full: float = claw.health
	vent.set_phase(FurnaceVent.Phase.ACTIVE, 0.2)
	vent.step(0.05)
	if not claw.is_alive():
		fail("a walking Claw must not die on the first tick")
	_run(vent, 0.45)
	if not claw.is_alive():
		fail("a walking Claw must survive half a second of steam, health %s" % claw.health)
	if claw.health >= full - 5.0:
		fail("a walking Claw must take heavy damage, health %s of %s" % [claw.health, full])
	_run(vent, 1.5)
	if claw.is_alive():
		fail("a Claw that stays in the steam for 2 s must burn to death, health %s" % claw.health)
	root.queue_free()


func test_player_pushed_up_light_damage_and_free_to_move() -> void:
	var root := _make_root()
	var vent := _make_vent(root)
	vent.auto_cycle = false
	var player: Player = PlayerScene.instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	player.add_to_group(&"player")
	await _tree().physics_frame
	player.global_position = Vector3(0.0, 0.1, 0.0)
	player.velocity = Vector3(3.0, 0.0, 0.0)
	var health: Node = player.get_node(^"Health")
	var start_health: float = float(health.get("health"))

	vent.set_phase(FurnaceVent.Phase.TELL, 1.0)
	vent.step(0.1)
	if player.velocity.y != 0.0 or float(health.get("health")) != start_health:
		fail("the vent must not touch the player during its tell")

	vent.set_phase(FurnaceVent.Phase.ACTIVE, 0.2)
	_run(vent, 0.5)
	if player.velocity.y < 5.0:
		fail("the player must be pushed up, velocity.y = %s" % player.velocity.y)
	var lost: float = start_health - float(health.get("health"))
	if lost <= 0.0 or lost > 10.0:
		fail("the player must take light damage (0..10), lost %s" % lost)
	if player.motion_locked or not player.input_enabled:
		fail("the vent must never lock the player's motion or input")
	if not is_equal_approx(player.velocity.x, 3.0):
		fail("horizontal velocity must be untouched, x = %s" % player.velocity.x)

	# step out sideways: the vent lets go at once and does nothing more
	player.global_position = Vector3(5.0, 0.1, 0.0)
	player.velocity = Vector3(4.0, 2.0, 0.0)
	var hp_out: float = float(health.get("health"))
	_run(vent, 0.5)
	if player.velocity != Vector3(4.0, 2.0, 0.0) or float(health.get("health")) != hp_out:
		fail("outside the column nothing may touch the player: v=%s" % player.velocity)
	root.queue_free()
