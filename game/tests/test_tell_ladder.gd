extends RefCounted
## D-008 (c), #2042: every enemy attack sits on one of three warning steps, measured from cue onset to
## contact (fast cyan 0.55 s, committed cyan 0.75 s, heavy without cyan 0.9 to 1.2 s), and every cyan
## warning ends with the same 0.2 s build-up.

const TellLadder := "res://enemies/base/tell_ladder.gd"
const CableScene := preload("res://enemies/boss/boss_cable.tscn")
const HarpoonScene := preload("res://enemies/scrap_kite/kite_harpoon.tscn")
const BoltScene := preload("res://enemies/boss/boss_plasma_bolt.tscn")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")

const DT := 1.0 / 60.0

var _failed: Array[String] = []


class Dummy:
	extends Node3D
	var velocity := Vector3.ZERO
	var damage_taken: float = 0.0

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount


func fail(msg: String) -> void:
	_failed.append(msg)


func _root() -> Node3D:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	return root


func _free(root: Node3D) -> void:
	root.get_parent().remove_child(root)
	root.free()


func _dummy(root: Node3D, at: Vector3) -> Dummy:
	var dummy := Dummy.new()
	root.add_child(dummy)
	dummy.position = at
	return dummy


func test_every_attack_belongs_to_one_step() -> void:
	if not ResourceLoader.exists(TellLadder):
		fail("no tell ladder table")
		return
	var table: Array = load(TellLadder).call(&"table")
	var want := {
		&"claw_swipe": &"fast", &"brute_backhand": &"fast", &"boss_jab": &"fast", &"cable_lash": &"fast",
		&"generic_lead": &"fast",
		&"pouncer_leap": &"committed", &"kite_harpoon": &"committed", &"boss_plasma": &"committed",
		&"brute_stomp": &"heavy", &"brute_charge": &"heavy", &"herald_blast": &"heavy",
		&"brute_gatling": &"heavy", &"boss_slam": &"heavy", &"boss_breath": &"heavy",
		&"boss_sweep": &"heavy", &"boss_swing": &"heavy",
	}
	var seen := {}
	for row: Dictionary in table:
		var id: StringName = row["id"]
		if seen.has(id):
			fail("%s is listed twice" % id)
		seen[id] = true
		if not want.has(id) or want[id] != row["step"]:
			fail("%s is on step %s, wanted %s" % [id, row["step"], want.get(id)])
		var s: float = row["contact_s"]
		var ok := false
		match row["step"]:
			&"fast": ok = absf(s - 0.55) <= 0.005
			&"committed": ok = absf(s - 0.75) <= 0.005
			&"heavy": ok = s >= 0.9 - 0.001 and s <= 1.2 + 0.001
		if not ok:
			fail("%s takes %.3f s from cue to contact, outside step %s" % [id, s, row["step"]])
	for id: StringName in want:
		if not seen.has(id):
			fail("%s is missing from the table" % id)


func test_every_cyan_warning_ends_with_the_same_build_up() -> void:
	var root := _root()
	var tell := ParryTell.new()
	root.add_child(tell)
	tell.set_process(false)
	tell.start_tell(0.55)
	tell._process(0.33)
	if not tell.has_method(&"is_crescendo") or tell.call(&"is_crescendo"):
		fail("no build-up yet with 0.22 s to go")
	tell._process(0.03)
	if not tell.has_method(&"is_crescendo") or not tell.call(&"is_crescendo"):
		fail("the build-up runs in the last 0.2 s")
	_free(root)


func test_cable_lash_warns_0_55s_before_it_reaches_you() -> void:
	var root := _root()
	var cable: BossCable = CableScene.instantiate()
	root.add_child(cable)
	cable.set_process(false)
	cable.set_core_point(Vector3(0.0, 3.0, 0.0))
	var target := _dummy(root, Vector3(0.0, 0.0, 6.0))
	cable.lash(target)
	var tell := cable.get_node("ParryTell") as ParryTell
	tell.set_process(false)
	var t := 0.0
	var cue := -1.0
	var hit := -1.0
	while t < 2.0 and hit < 0.0:
		cable.advance(DT)
		t += DT
		if cue < 0.0 and tell.is_active():
			cue = t - DT
		if target.damage_taken > 0.0:
			hit = t
	_check("cable lash", cue, hit, 0.55)
	_free(root)


func test_harpoon_warns_0_75s_before_contact() -> void:
	await _check_shot("kite harpoon", HarpoonScene, 18.0, 18.0)


func test_plasma_bolt_warns_0_75s_before_contact() -> void:
	await _check_shot("plasma bolt", BoltScene, 20.0, 9.0)


func _check_shot(label: String, scene: PackedScene, dist: float, speed: float) -> void:
	var root := _root()
	var target := _dummy(root, Vector3(0.0, 0.0, dist))
	var shooter := Node3D.new()
	root.add_child(shooter)
	var shot: ParryableProjectile = scene.instantiate()
	root.add_child(shot)
	shot.set_physics_process(false)
	shot.fire(shooter, Vector3(0.0, 1.2, 0.0), target, speed)
	var t := 0.0
	var cue := -1.0
	var hit := -1.0
	while t < 4.0 and hit < 0.0:
		var tell: ParryTell = shot.get_node_or_null("ParryTell") as ParryTell
		if cue < 0.0 and tell != null and tell.is_active():
			cue = t
		shot._physics_process(DT)
		t += DT
		if target.damage_taken > 0.0:
			hit = t
	_check(label, cue, hit, 0.75)
	_free(root)
	await (Engine.get_main_loop() as SceneTree).process_frame


func test_pouncer_leap_warns_0_75s_before_contact() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for node: Node in tree.get_nodes_in_group(&"enemy_attack_token_pool"):
		node.remove_from_group(&"enemy_attack_token_pool")
	var root := _root()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var pool := AttackTokenPool.new()
	root.add_child(pool)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 1.7, 6.0)
	root.add_child(camera)
	camera.current = true
	var target := _dummy(root, Vector3.ZERO)
	var pouncer: JackalPouncer = PouncerScene.instantiate()
	pouncer.position = Vector3(0.0, 0.0, -10.0)
	root.add_child(pouncer)
	pouncer.ai_enabled = false
	pouncer.set_target(target)
	for _i: int in 3:
		await tree.physics_frame
	pouncer.ai_enabled = true
	var out := {"t": 0.0, "cue": -1.0, "hit": -1.0}
	pouncer.leap_struck.connect(func(hit: bool) -> void:
		if hit:
			out["hit"] = out["t"])
	if not pouncer.start_crouch():
		fail("the Pouncer must be able to crouch")
	if pouncer.is_parry_tell_active():
		fail("the Pouncer's wind-up before the cyan is not cyan")
	for _i: int in 200:
		await tree.physics_frame
		out["t"] += DT
		if out["cue"] < 0.0 and pouncer.is_parry_tell_active():
			out["cue"] = out["t"]
		if out["hit"] >= 0.0:
			break
	_check("pouncer leap", out["cue"], out["hit"], 0.75)
	_free(root)


func _check(label: String, cue: float, hit: float, want: float) -> void:
	if cue < 0.0 or hit < 0.0:
		fail("%s: no cue or no contact (cue %.3f, hit %.3f)" % [label, cue, hit])
		return
	print("%s: cue to contact %.3f s" % [label, hit - cue])
	if absf(hit - cue - want) > 0.05:
		fail("%s: %.3f s from cue to contact, wanted %.2f" % [label, hit - cue, want])
