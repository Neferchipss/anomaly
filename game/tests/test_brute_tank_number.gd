extends RefCounted
## Blowing the Brute's rear tank shows its damage number (#1725): the blast emits
## Events.hit_landed once, on the Brute, with the amount dealt, at the tank, and not as a weakpoint.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []
var _hits: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_tank_blast_shows_one_number() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var root := Node3D.new()
	var pool := AttackTokenPoolScript.new()
	pool.name = "AttackTokenPool"
	pool.allow_when_no_camera = true
	root.add_child(pool)
	tree.root.add_child(root)
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	for i in 2:
		await tree.process_frame
	var tank: Node = brute.call(&"get_tank_hitbox")
	var blasts: Array[float] = []
	brute.connect(&"tank_detonated", func(d: float) -> void: blasts.append(d))
	Events.hit_landed.connect(_on_hit_landed)
	for _i: int in 5: # as many shots as the tank takes; its health is a balance number
		if blasts.is_empty():
			tank.call(&"hit", 60.0, null)
	if blasts.size() != 1:
		fail("the tank should have detonated once, got %s" % blasts.size())
	elif _hits.size() != 1:
		fail("the blast should emit hit_landed once, got %s" % _hits.size())
	else:
		var h: Array = _hits[0]
		if h[0] != brute:
			fail("the number's target should be the Brute")
		if not is_equal_approx(float(h[3]), blasts[0]) or float(h[3]) <= 0.0:
			fail("the number should show the %s dealt, got %s" % [blasts[0], h[3]])
		if bool(h[4]) or bool(h[5]):
			fail("the blast must not count as a weakpoint or Rage hit")
		if (h[1] as Vector3).distance_to((tank as Node3D).global_position) > 0.01:
			fail("the number should pop at the rear tank")
	# A second break, and more hits on the stump, show no second blast number.
	var before: int = _hits.size()
	tank.emit_signal(&"weakpoint_broken", &"rear_tank")
	tank.call(&"hit", 10.0, null)
	if _hits.size() != before:
		fail("a second break must not show another blast number (%s more)" % (_hits.size() - before))
	Events.hit_landed.disconnect(_on_hit_landed)
	root.queue_free()
	await tree.process_frame


func _on_hit_landed(target: Node, point: Vector3, normal: Vector3, damage: float, weak: bool, rage: bool) -> void:
	_hits.append([target, point, normal, damage, weak, rage])
