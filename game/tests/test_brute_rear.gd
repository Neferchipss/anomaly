extends RefCounted
## #1956: a player who stays behind the Brute within 5 m for 1.5 s gets a told stomp that reaches him;
## one who keeps circling at run speed does not; the rear tank is unchanged.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")
const TICK_S := 1.0 / 60.0

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var hits: int = 0

	func apply_damage(_amount: float, _source: Node = null) -> void:
		hits += 1

	func launch(_v: Vector3) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


## Mid-sweep the Brute's body does not turn, so a player who runs behind him and stands there is "behind".
func test_standing_behind_is_answered_within_a_few_seconds() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, -12.0))
	var brute: Brute = BruteScene.instantiate()
	root.add_child(brute)
	brute.set_target(target)
	brute.set("_charge_cooldown_left", 999.0) # the gun alone: no opening charge (#2253)
	await _physics_frames(2)
	brute.start_gatling_now()
	var guard: int = 0
	while not brute.is_sweeping() and guard < 120:
		await _physics_frames(1)
		guard += 1
	target.position = brute.global_position + brute.global_basis.z * 4.9
	var told: Array[float] = []
	brute.stomp_tell_started.connect(func(d: float) -> void: told.append(d))
	var hits_before: int = target.hits
	var frames: int = 0
	while target.hits == hits_before and frames < 60 * 4:
		await _physics_frames(1)
		frames += 1
	if target.hits == hits_before:
		fail("a player standing 4.9 m behind was not hit in 4 s")
	if told.is_empty():
		fail("the answer must be told (stomp tell)")
	elif told[0] < 0.6:
		fail("the tell is too short to react to: %s s" % told[0])
	if frames * TICK_S < 1.5:
		fail("answered after %s s, before the 1.5 s the player is allowed" % (frames * TICK_S))
	_cleanup(root)


## A player who keeps pace behind him as he turns, 4 m off, is still behind.
func test_keeping_behind_as_he_turns_is_answered() -> void:
	var result: Dictionary = await _run_shadow(4.6, 5.0)
	if int(result["answers"]) < 1:
		fail("a player shadowing his back was never answered")
	if int(result["hits"]) < 1:
		fail("a player shadowing his back was never hit in 5 s")


func test_out_of_reach_behind_is_not_answered() -> void:
	var result: Dictionary = await _run_shadow(7.0, 4.0)
	if int(result["answers"]) != 0:
		fail("a player 7 m behind must not draw the rear stomp, got %s" % result["answers"])


func test_circling_at_run_speed_is_not_hit_every_time() -> void:
	var radius := 4.5
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, radius))
	var brute: Brute = BruteScene.instantiate()
	root.add_child(brute)
	brute.set_target(target)
	await _physics_frames(1)
	var angle := 0.0
	for _i: int in 60 * 8:
		angle += Tune.data.player_run_speed / radius * TICK_S
		target.position = brute.global_position + Vector3(sin(angle), 0.0, cos(angle)) * radius
		await _physics_frames(1)
	if brute.get_rear_answers_started() != 0:
		fail("circling at run speed drew %s rear stomps" % brute.get_rear_answers_started())
	_cleanup(root)


func test_rear_tank_weak_point_is_unchanged() -> void:
	if not is_equal_approx(Tune.data.brute_tank_break_damage, 300.0):
		fail("rear tank health changed: %s" % Tune.data.brute_tank_break_damage)


## A player glued `distance` metres behind the Brute's back for `seconds`.
func _run_shadow(distance: float, seconds: float) -> Dictionary:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, distance))
	var brute: Brute = BruteScene.instantiate()
	root.add_child(brute)
	brute.set_target(target)
	for _i: int in int(seconds / TICK_S):
		target.position = brute.global_position + brute.global_basis.z * distance
		await _physics_frames(1)
	var out := {"answers": brute.get_rear_answers_started(), "hits": target.hits}
	_cleanup(root)
	return out


func _add_target(root: Node3D, pos: Vector3) -> DummyTarget:
	var target := DummyTarget.new()
	target.position = pos
	root.add_child(target)
	return target


func _make_arena_root() -> Node3D:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var pool := AttackTokenPoolScript.new()
	pool.name = "AttackTokenPool"
	pool.allow_when_no_camera = true
	root.add_child(pool)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 120.0)
	floor_shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	tree.root.add_child(root)
	return root


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()


func _physics_frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
