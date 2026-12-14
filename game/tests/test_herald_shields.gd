extends RefCounted
## Tests for #2254: the player can see what the Tannoy does. About twice the health, horns that take
## 5 pistol shots, a violet shield on every cabled ally, a shield mark instead of the normal hit on a
## body shot, a shatter when the cable goes, and cabled allies a little faster.

const HeraldScene := preload("res://enemies/herald/herald.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const CrosshairScene := preload("res://ui/crosshair/crosshair.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_pistol_takes_five_shots_to_break_the_horns_and_he_survives() -> void:
	if Tune.data.herald_max_health < 440.0:
		fail("about twice the old 220 health, got %s" % Tune.data.herald_max_health)
	var root := _make_root()
	var herald: Node3D = _add_herald(root)
	await _frames(2)
	var crown: Node = herald.call(&"get_crown_hitbox")
	var shots: int = 0
	while not bool(herald.call(&"is_crown_broken")) and shots < 10:
		crown.call(&"hit", Tune.data.pistol_damage, null)
		shots += 1
		await _real_seconds(0.08)
	if shots < 5 or shots > 6:
		fail("the horns should take 5 or 6 pistol shots, took %d" % shots)
	if not bool(herald.call(&"is_alive")):
		fail("the Herald should still be alive when the horns break")
	_cleanup(root)


func test_cabled_ally_wears_a_violet_shield_that_shatters() -> void:
	var root := _make_root()
	var herald: Node3D = _add_herald(root)
	var near: Node3D = _add_claw(root, Vector3(0.0, 0.0, 6.0))
	var far: Node3D = _add_claw(root, Vector3(0.0, 0.0, -40.0))
	await _frames(2)
	herald.call(&"refresh_cables_now")
	await _frames(2)
	if near.get_node_or_null(^"HeraldShield") == null:
		fail("a cabled Claw should wear a shield")
	if far.get_node_or_null(^"HeraldShield") != null:
		fail("an uncabled Claw must not wear a shield")
	var fx: Node = herald.call(&"get_shield_fx")
	if fx == null:
		fail("the Herald has no shield effects")
	elif fx.call(&"current_line") != "HIS CABLES SHIELD THEM":
		fail("first cable should say HIS CABLES SHIELD THEM, says '%s'" % fx.call(&"current_line"))
	var crown: Node = herald.call(&"get_crown_hitbox")
	for shot: int in 5:
		crown.call(&"hit", Tune.data.pistol_damage, null)
		await _real_seconds(0.08)
	await _frames(2)
	if near.get_node_or_null(^"HeraldShield") != null:
		fail("breaking the horns should shatter the shield")
	if fx != null and int(fx.get(&"shatters")) != 1:
		fail("expected 1 visible shatter, got %s" % fx.get(&"shatters"))
	_cleanup(root)


func test_every_shield_shatters_where_its_wearer_stands() -> void:
	var root := _make_root()
	var herald: Node3D = _add_herald(root)
	var claws: Array[Node3D] = []
	for x: float in [-4.0, 0.0, 4.0]:
		claws.append(_add_claw(root, Vector3(x, 0.0, 6.0)))
	await _frames(2)
	herald.call(&"refresh_cables_now")
	for shot: int in 5:
		herald.call(&"get_crown_hitbox").call(&"hit", Tune.data.pistol_damage, null)
		await _real_seconds(0.08)
	var bursts: Array[Node] = (Engine.get_main_loop() as SceneTree).get_nodes_in_group(&"herald_shield_shards")
	for claw: Node3D in claws:
		var near: int = 0
		for burst: Node in bursts:
			var at: Vector3 = (burst as Node3D).global_position
			if Vector2(at.x - claw.global_position.x, at.z - claw.global_position.z).length() < 1.0:
				near += 1
		if near != 1:
			fail("expected 1 burst of shards on the Claw at x=%.1f, found %d of %d" % [
					claw.position.x, near, bursts.size()])
	_cleanup(root)


func test_body_shot_on_a_shield_swaps_the_hit_mark() -> void:
	var root := _make_root()
	var crosshair: Node = CrosshairScene.instantiate()
	crosshair.add_to_group(&"hud")
	root.add_child(crosshair)
	var herald: Node3D = _add_herald(root)
	var claw: Node3D = _add_claw(root, Vector3(0.0, 0.0, 6.0))
	await _frames(2)
	herald.call(&"refresh_cables_now")
	var fx: Node = herald.call(&"get_shield_fx")
	Events.hit_landed.emit(claw, claw.global_position + Vector3.UP, Vector3.BACK, 7.5, false, false)
	await _frames(2)
	if int(fx.get(&"body_bounces")) != 1 or not bool(fx.call(&"mark_showing")):
		fail("a body shot on a cabled ally should spark and show the shield mark")
	if int(crosshair.get(&"hit_marker_kind")) != 0:
		fail("the normal body hit mark should give way to the shield mark")
	# A weakpoint hit is full damage: it keeps the normal mark.
	Events.hit_landed.emit(claw, claw.global_position + Vector3.UP, Vector3.BACK, 75.0, true, false)
	await _frames(2)
	if int(fx.get(&"body_bounces")) != 1 or int(crosshair.get(&"hit_marker_kind")) == 0:
		fail("a weakpoint hit on a cabled ally should look like any weakpoint hit")
	_cleanup(root)


func test_cabled_ally_attacks_come_back_sooner() -> void:
	var root := _make_root()
	var herald: Node3D = _add_herald(root)
	var cabled: Node3D = _add_claw(root, Vector3(0.0, 0.0, 6.0))
	var plain: Node3D = _add_claw(root, Vector3(0.0, 0.0, -40.0))
	await _frames(2)
	herald.call(&"refresh_cables_now")
	cabled.set(&"_attack_cooldown", 10.0)
	plain.set(&"_attack_cooldown", 10.0)
	await _real_seconds(1.0)
	var c: float = float(cabled.get(&"_attack_cooldown"))
	var p: float = float(plain.get(&"_attack_cooldown"))
	if c >= p - 0.1:
		fail("a cabled Claw should cool down faster: cabled %.2f, plain %.2f" % [c, p])
	_cleanup(root)


## #2286: a pause during the callout takes the line off the screen; resuming brings the same line back.
func test_pausing_hides_the_callout_and_resuming_brings_it_back() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var root := _make_root()
	var herald: Node3D = _add_herald(root)
	var near: Node3D = _add_claw(root, Vector3(0.0, 0.0, 6.0))
	await _frames(2)
	herald.call(&"refresh_cables_now")
	await _frames(2)
	var fx: Node = herald.call(&"get_shield_fx")
	var line: String = fx.call(&"current_line") if fx != null else ""
	if near.get_node_or_null(^"HeraldShield") == null or line == "":
		fail("the test needs a cabled Claw and a callout on screen, got '%s'" % line)
	else:
		var left: float = float(fx.get(&"_line_left"))
		tree.paused = true
		await _frames(3)
		if fx.call(&"current_line") != "":
			fail("paused, the callout should be off the screen, shows '%s'" % fx.call(&"current_line"))
		if not is_equal_approx(float(fx.get(&"_line_left")), left):
			fail("the line lost time while paused: %.3f -> %.3f s" % [left, float(fx.get(&"_line_left"))])
		tree.paused = false
		await _frames(1)
		if fx.call(&"current_line") != line:
			fail("after resuming the same line should be back, shows '%s'" % fx.call(&"current_line"))
	tree.paused = false
	_cleanup(root)


func _add_herald(root: Node3D) -> Node3D:
	var herald: Node3D = HeraldScene.instantiate()
	herald.set("ai_enabled", false)
	herald.set("apply_gravity", false)
	root.add_child(herald)
	return herald


func _add_claw(root: Node3D, pos: Vector3) -> Node3D:
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", true)
	claw.set("apply_gravity", false)
	claw.position = pos
	root.add_child(claw)
	return claw


func _make_root() -> Node3D:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	return root


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()


func _frames(count: int) -> void:
	for _i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout
