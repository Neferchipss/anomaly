extends RefCounted
## Headless tests for the Herald's death (Task #478): body and crown kills topple the model, the
## horns drop, `enemy_killed` fires once at the moment of death, everything is freed within 4 s,
## and with gore off no ink is spawned.

const HeraldScene := preload("res://enemies/herald/herald.tscn")

var _failed: Array[String] = []
var _kills: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func _on_killed(_e: Node, _wp: bool) -> void:
	_kills += 1


func _run_kill(by_weakpoint: bool, gore: bool) -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var old_gore: bool = Tune.data.gore_enabled
	Tune.data.gore_enabled = gore
	var root := Node3D.new()
	var floor_body := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	fs.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(fs)
	root.add_child(floor_body)
	tree.root.add_child(root)
	var herald: Node3D = HeraldScene.instantiate()
	herald.set("ai_enabled", false)
	herald.set("apply_gravity", false)
	root.add_child(herald)
	await tree.process_frame
	_kills = 0
	Events.enemy_killed.connect(_on_killed)
	var visual: Node3D = herald.call(&"get_visual")
	var tilt0: float = visual.rotation.x
	herald.get(&"damageable").call(&"force_kill", null, by_weakpoint)
	var out: Dictionary = {"kills_at_death": _kills}
	# Game-time timers, the same clock as the topple tween. Timers that ignore time scale count wall time, so one
	# long frame (sounds loading after another test file) ended them before the fall was over (#1527).
	await tree.create_timer(0.1).timeout
	out["dying"] = bool(visual.call(&"is_dying"))
	out["ink"] = tree.get_nodes_in_group(&"herald_death_ink").size()
	out["sparks"] = tree.get_nodes_in_group(&"herald_death_sparks").size()
	await tree.create_timer(1.4).timeout
	out["tilt"] = visual.rotation.x - tilt0
	await tree.create_timer(2.8).timeout # ~4.3 s after death
	out["herald_freed"] = not is_instance_valid(herald)
	out["pieces_left"] = tree.get_nodes_in_group(&"herald_death_ink").size() \
			+ tree.get_nodes_in_group(&"herald_death_sparks").size()
	var rigid: int = 0
	for c: Node in tree.root.get_children():
		if c is RigidBody3D:
			rigid += 1
	out["rigid_left"] = rigid
	out["kills"] = _kills
	Events.enemy_killed.disconnect(_on_killed)
	root.queue_free()
	Tune.data.gore_enabled = old_gore
	return out


func test_body_kill_topples_and_frees() -> void:
	var r: Dictionary = await _run_kill(false, true)
	if int(r["kills_at_death"]) != 1:
		fail("enemy_killed must fire at the moment of death, got %d" % int(r["kills_at_death"]))
	if int(r["kills"]) != 1:
		fail("enemy_killed must fire exactly once, got %d" % int(r["kills"]))
	if not bool(r["dying"]):
		fail("the visual should be dying")
	if float(r["tilt"]) > -1.4:
		fail("the Herald should have toppled forward, tilt %.2f" % float(r["tilt"]))
	if not bool(r["herald_freed"]) or int(r["rigid_left"]) != 0 or int(r["pieces_left"]) != 0:
		fail("everything must be freed within 4 s: %s" % str(r))
	if int(r["ink"]) != 0:
		fail("a body kill has no horn-burst ink")


func test_crown_kill_bursts_ink_and_sparks() -> void:
	var r: Dictionary = await _run_kill(true, true)
	if int(r["ink"]) < 1 or int(r["sparks"]) < 1:
		fail("a crown kill with gore on must spray ink and sparks: %s" % str(r))
	if float(r["tilt"]) > -1.4:
		fail("the crown kill should still topple, tilt %.2f" % float(r["tilt"]))
	if not bool(r["herald_freed"]) or int(r["pieces_left"]) != 0 or int(r["rigid_left"]) != 0:
		fail("everything must be freed within 4 s: %s" % str(r))
	if int(r["kills"]) != 1:
		fail("enemy_killed must fire once, got %d" % int(r["kills"]))


func test_gore_off_spawns_no_ink() -> void:
	var r: Dictionary = await _run_kill(true, false)
	if int(r["ink"]) != 0:
		fail("gore off must spawn no ink, got %d" % int(r["ink"]))
	if float(r["tilt"]) > -1.4:
		fail("the topple still plays with gore off, tilt %.2f" % float(r["tilt"]))
