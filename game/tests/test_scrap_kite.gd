extends RefCounted
## Headless tests for the Scrap Kite (#374): orbit height and distance, ceiling clamp, the 0.9 s
## harpoon tell, the ranged attack token (max 1, never off-screen), a parried harpoon killing the
## Kite, and a core kill crashing onto enemies below (and never the player).

const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const KiteScript := preload("res://enemies/scrap_kite/scrap_kite.gd")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")
const WaveResource := preload("res://enemies/scrap_kite/kite_demo_wave.tres")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var damage_taken: float = 0.0

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount


## Stands in for the player's parry ability: every harpoon that reaches it is parried.
class DummyParry:
	extends Node
	var received: int = 0

	func receive_attack(attack: Node, _target: Node, _from: Vector3) -> void:
		received += 1
		attack.parried.emit(self)


class DummyEnemy:
	extends Node3D
	var damage_taken: float = 0.0

	func _ready() -> void:
		add_to_group(&"enemy")

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount


func fail(msg: String) -> void:
	_failed.append(msg)


func test_health_and_amber_core_weakpoint() -> void:
	var root := _make_arena()
	var kite := _spawn(root, Vector3(0.0, 8.0, -10.0), false)
	await _physics_frames(3)
	if not is_equal_approx(kite.health, Tune.data.kite_health) or Tune.data.kite_health != 150.0:
		fail("expected ~150 HP from tuning, got %s" % kite.health)
	var core: Node = kite.find_child("LiftCore", true, false)
	if core == null or kite.get_weakpoints().size() != 1 or kite.get_weakpoints()[0] != core:
		fail("the lift core must be the Kite's only weakpoint")
	elif not is_equal_approx(kite.damage_for(10.0, true), 10.0 * Tune.data.weakpoint_multiplier):
		fail("core hits should deal x%s" % Tune.data.weakpoint_multiplier)
	if kite.find_child("WingHurtboxL", true, false) == null or kite.find_child("WingHurtboxR", true, false) == null:
		fail("both wings need a hurtbox so shots don't pass through")
	if kite.get_node_or_null(^"ScrapKiteAudio") == null:
		fail("the Kite must carry a ScrapKiteAudio child")
	if kite.find_child("KiteAudio", true, false) != null:
		fail("the silent KiteAudio stand-in must be gone")
	_cleanup(root)


func test_wears_the_glb_model_with_all_ten_parts() -> void:
	var root := _make_arena()
	var kite := _spawn(root, Vector3(0.0, 8.0, -10.0), false)
	await _physics_frames(3)
	var visual: ScrapKiteVisual = kite.get_visual()
	var model: Node = visual.get_model()
	if model == null or model.get_child_count() == 0:
		fail("the Kite's visual must load scrap_kite.glb")
	else:
		for part_name: String in ScrapKiteVisual.PART_NAMES:
			if not model.find_child(part_name, true, false) is MeshInstance3D:
				fail("scrap_kite.glb is missing part %s" % part_name)
		var core: Node3D = kite.find_child("LiftCore", true, false)
		var lift_core: Node = model.find_child("lift_core", true, false)
		if core == null or core.get_parent() != lift_core:
			fail("the amber core hitbox must sit on lift_core")
		var harpoon: Node = model.find_child("harpoon", true, false)
		if visual.get_harpoon_meshes().size() != 1 or visual.get_harpoon_meshes()[0] != harpoon:
			fail("the harpoon tell must glow on the real harpoon mesh")
		if visual.get_body_meshes().is_empty() or visual.get_body_meshes().has(lift_core):
			fail("body meshes are the real parts, without the core")
	_cleanup(root)


func test_orbit_height_and_distance_stay_in_band() -> void:
	var root := _make_arena()
	var target := _target(root)
	var pack: Array[KiteScript] = []
	for i: int in 3:
		var kite := _spawn(root, Vector3(-4.0 + 4.0 * i, 3.0 + 4.0 * i, -14.0), true)
		kite.set_target(target)
		kite.set("_cooldown_left", 1000.0)
		pack.append(kite)
	await _physics_frames(240)
	var moved: Array[Vector3] = []
	for kite: KiteScript in pack:
		moved.append(kite.global_position)
	for _step: int in 240:
		await _physics_frames(1)
		for i: int in pack.size():
			var alt: float = pack[i].get_altitude_m()
			var dist: float = Vector2(pack[i].global_position.x, pack[i].global_position.z).length()
			if alt < Tune.data.kite_altitude_min_m or alt > Tune.data.kite_altitude_max_m:
				fail("kite %d at %.2f m, outside 6-12 m" % [i, alt])
				_cleanup(root)
				return
			if dist < Tune.data.kite_orbit_min_m - 0.5 or dist > Tune.data.kite_orbit_max_m + 0.5:
				fail("kite %d is %.1f m from the player, outside 6-12 m" % [i, dist])
				_cleanup(root)
				return
	for i: int in pack.size():
		if pack[i].global_position.distance_to(moved[i]) < 2.0:
			fail("kite %d stopped circling" % i)
	_cleanup(root)


func test_orbit_clamps_under_a_ceiling() -> void:
	var root := _make_arena()
	var ceiling := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	ceiling.position.y = 9.5
	ceiling.add_child(shape)
	root.add_child(ceiling)
	var target := _target(root)
	var kite := _spawn(root, Vector3(0.0, 4.0, -10.0), true)
	kite.set_target(target)
	kite.set("_cooldown_left", 1000.0)
	kite.set("_base_altitude", 11.0)
	await _physics_frames(300)
	var limit: float = 9.0 - Tune.data.kite_ceiling_margin_m + Tune.data.kite_bob_m + 0.3
	if kite.get_altitude_m() > limit:
		fail("kite at %.2f m should stay under the ceiling (limit %.2f)" % [kite.get_altitude_m(), limit])
	_cleanup(root)


func test_kite_above_a_low_bridge_keeps_its_height() -> void:
	var root := _make_arena()
	# A thin slab at y 4 (underside 3.5 m) sits between the floor and the Kite at 9 m.
	var bridge := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 1.0, 6.0)
	shape.shape = box
	bridge.position = Vector3(0.0, 4.0, -10.0)
	bridge.add_child(shape)
	root.add_child(bridge)
	var target := _target(root)
	var kite := _spawn(root, Vector3(0.0, 9.0, -10.0), true)
	kite.set_target(target)
	kite.set("_cooldown_left", 1000.0)
	kite.set("_base_altitude", 9.0)
	var lowest: float = INF
	for _i: int in 120:
		await _physics_frames(1)
		lowest = minf(lowest, kite.get_altitude_m())
	if lowest < 6.0:
		fail("kite dropped to %.2f m under a bridge at 3.5 m; it should stay at 6 m or higher" % lowest)
	_cleanup(root)


func test_tell_lasts_about_nine_tenths_of_a_second_then_throws() -> void:
	var root := _make_arena()
	var target := _target(root)
	var kite := _spawn(root, Vector3(0.0, 8.0, -12.0), true)
	kite.set_target(target)
	kite.set("_cooldown_left", 1000.0)
	await _physics_frames(2)
	var seen := {}
	var ticks := [0]
	var tell_tick := [-1]
	var throw_tick := [-1]
	kite.tell_started.connect(func(d: float) -> void:
		tell_tick[0] = ticks[0]
		seen["tell"] = kite.is_parry_tell_active()
		seen["duration"] = d
		seen["flat"] = true
	)
	kite.harpoon_thrown.connect(func(_h: Node3D) -> void: throw_tick[0] = ticks[0])
	if not kite.start_harpoon():
		fail("an idle Kite on screen must start a harpoon")
		_cleanup(root)
		return
	for _i: int in 90:
		await _physics_frames(1)
		ticks[0] += 1
		if kite.get_visual().get_pose() == ScrapKiteVisual.Pose.SPREAD:
			seen["spread"] = true
		if throw_tick[0] >= 0:
			break
	if throw_tick[0] < 0:
		fail("the harpoon was never thrown")
		_cleanup(root)
		return
	var tell_s: float = float(throw_tick[0] - maxi(tell_tick[0], 0)) / float(Engine.physics_ticks_per_second)
	if absf(tell_s - 0.9) > 0.07:
		fail("tell lasted %.3f s, expected about 0.9" % tell_s)
	# D-008 (c): the wind-up starts uncoloured; cyan comes 0.75 s before contact (test_tell_ladder.gd)
	if seen.get("tell", true) or not seen.get("spread", false):
		fail("the flat wing spread must show, and cyan must not start the wind-up: %s" % seen)
	if kite.is_parry_tell_active():
		fail("the cyan tell must end at the throw")
	if kite.harpoon == null or not is_instance_valid(kite.harpoon):
		fail("a harpoon should be in the air")
	_cleanup(root)


func test_harpoon_respects_the_ranged_token_and_the_screen() -> void:
	var root := _make_arena()
	var target := _target(root)
	var first := _spawn(root, Vector3(0.0, 8.0, -12.0), false)
	var second := _spawn(root, Vector3(4.0, 8.0, -12.0), false)
	first.set_target(target)
	second.set_target(target)
	await _physics_frames(3)
	if not first.start_harpoon():
		fail("the first Kite should get the only ranged token")
	if second.start_harpoon():
		fail("a second Kite must not throw while another holds the ranged token")
	if not first.has_attack_token(PoolScript.AttackKind.RANGED):
		fail("the harpoon should use a RANGED token")
	first.release_attack_token()
	# Off-screen: a camera looking away from both Kites blocks the attack start.
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.look_at_from_position(Vector3(0.0, 1.7, 0.0), Vector3(0.0, 1.7, 10.0))
	await _physics_frames(2)
	var off_screen_started: bool = second.start_harpoon()
	camera.look_at_from_position(Vector3(0.0, 1.7, 0.0), Vector3(0.0, 8.0, -12.0))
	await _physics_frames(2)
	var on_screen_started: bool = second.start_harpoon()
	if off_screen_started:
		fail("a Kite behind the camera must not start a harpoon")
	if not on_screen_started:
		fail("a Kite in view with a free token should start a harpoon")
	_cleanup(root)


func test_parried_harpoon_kills_the_kite() -> void:
	var root := _make_arena()
	var target := _target(root)
	var abilities := Node.new()
	abilities.name = "Abilities"
	var parry := DummyParry.new()
	parry.name = "Parry"
	abilities.add_child(parry)
	target.add_child(abilities)
	var kite := _spawn(root, Vector3(0.0, 8.0, -12.0), true)
	kite.set_target(target)
	kite.set("_cooldown_left", 1000.0)
	await _physics_frames(2)
	var dead := [false]
	var core_hit := [false]
	var by_core := [false]
	kite.died.connect(func(_s: Node, by_wp: bool) -> void:
		dead[0] = true
		by_core[0] = by_wp
	)
	kite.core_destroyed.connect(func(_s: Node) -> void: core_hit[0] = true)
	kite.start_harpoon()
	for _i: int in 600:
		await _physics_frames(1)
		if dead[0]:
			break
	if parry.received != 1:
		fail("the harpoon should reach the player once and be parried, got %d" % parry.received)
	if not core_hit[0] or not dead[0] or not by_core[0]:
		fail("a reflected harpoon must destroy the core and kill the Kite (core=%s dead=%s wp=%s)" % [core_hit[0], dead[0], by_core[0]])
	if not is_zero_approx(target.damage_taken):
		fail("a parried harpoon must do no damage to the player, did %s" % target.damage_taken)
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	_cleanup(root)


func test_unparried_harpoon_hurts_the_player() -> void:
	var root := _make_arena()
	var target := _target(root)
	var kite := _spawn(root, Vector3(0.0, 8.0, -12.0), true)
	kite.set_target(target)
	kite.set("_cooldown_left", 1000.0)
	await _physics_frames(2)
	kite.start_harpoon()
	for _i: int in 240:
		await _physics_frames(1)
		if target.damage_taken > 0.0:
			break
	if not is_equal_approx(target.damage_taken, Tune.data.kite_harpoon_damage):
		fail("an unparried harpoon should deal %s, dealt %s" % [Tune.data.kite_harpoon_damage, target.damage_taken])
	_cleanup(root)


func test_core_kill_crashes_onto_enemies_below_not_the_player() -> void:
	var root := _make_arena()
	var player := _target(root)
	player.position = Vector3(2.0, 0.0, 0.0)
	var below := DummyEnemy.new()
	below.position = Vector3(0.5, 0.0, 0.0)
	root.add_child(below)
	var far := DummyEnemy.new()
	far.position = Vector3(8.0, 0.0, 0.0)
	root.add_child(far)
	var kite := _spawn(root, Vector3(0.0, 8.0, 0.0), false)
	kite.set_target(player)
	await _physics_frames(3)
	var crash := {}
	kite.crashed.connect(func(at: Vector3, hurts: bool) -> void:
		crash["at"] = at
		crash["hurts"] = hurts
		# The Kite's own simulated fall time (sum of the physics deltas it was given). Counting
		# physics frames is not enough: Engine.time_scale scales each tick's delta, so with a scale
		# above 1 a full fall takes fewer frames and frames x tick length reads short (#824).
		crash["fall_s"] = float(kite.get("_fall_time"))
	)
	var core: Node = kite.find_child("LiftCore", true, false)
	core.call(&"hit", 75.0, null)
	await _physics_frames(2)
	if kite.is_dead:
		fail("a core kill must drop the Kite first, not kill it in the air")
	for _i: int in 400:
		await _physics_frames(1)
		if not crash.is_empty():
			break
	if crash.is_empty() or not crash["hurts"]:
		fail("a core kill must crash and hurt enemies: %s" % crash)
		_cleanup(root)
		return
	var fall_s: float = float(crash.get("fall_s", 0.0))
	if fall_s < 0.8:
		fail("the fall must be visible for at least 0.8 s, lasted %.2f" % fall_s)
	if not kite.is_dead:
		fail("the Kite should be dead after landing")
	if not is_equal_approx(below.damage_taken, Tune.data.kite_crash_damage):
		fail("the enemy under the crash should take %s, took %s" % [Tune.data.kite_crash_damage, below.damage_taken])
	if far.damage_taken > 0.0:
		fail("an enemy 8 m away must not be hurt")
	if player.damage_taken > 0.0:
		fail("the crash must never hurt the player")
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	_cleanup(root)


func test_body_kill_drops_without_crash_damage() -> void:
	var root := _make_arena()
	var player := _target(root)
	var below := DummyEnemy.new()
	below.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(below)
	var kite := _spawn(root, Vector3(0.0, 8.0, 0.0), false)
	kite.set_target(player)
	await _physics_frames(3)
	var crash := {}
	kite.crashed.connect(func(at: Vector3, hurts: bool) -> void:
		crash["at"] = at
		crash["hurts"] = hurts
	)
	kite.apply_damage(500.0, null, false)
	for _i: int in 400:
		await _physics_frames(1)
		if not crash.is_empty():
			break
	if crash.is_empty() or crash["hurts"]:
		fail("a body kill should drop with no crash damage: %s" % crash)
	if below.damage_taken > 0.0:
		fail("a body kill must not damage enemies below")
	_cleanup(root)


func test_demo_wave_spawns_kites() -> void:
	if WaveResource.total_count() != 2:
		fail("the demo wave should hold 2 Kites, has %d" % WaveResource.total_count())
		return
	var entry: Resource = WaveResource.spawns[0]
	var kite: Node = (entry.get(&"enemy_scene") as PackedScene).instantiate()
	if not kite is KiteScript:
		fail("the wave spawn should instantiate a ScrapKite")
	kite.free()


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


func _target(root: Node3D) -> DummyTarget:
	var target := DummyTarget.new()
	root.add_child(target)
	return target


func _spawn(root: Node3D, at: Vector3, ai: bool) -> KiteScript:
	var kite: KiteScript = KiteScene.instantiate()
	kite.ai_enabled = ai
	kite.position = at
	root.add_child(kite)
	return kite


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


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout
