extends RefCounted
## Headless tests for #530: the Marksman forks Deadeye (pistol weakpoint streak loads a piercing shot)
## and Domino (a fodder weakpoint kill staggers other fodder within 3 m for 0.6 s).
## Skills are granted by writing the real autoload's owned set, and cleared after each test.

const PLAYER_SCENE := "res://player/player.tscn"
const CLAW_SCENE := "res://enemies/jackal_claw/jackal_claw.tscn"
const POUNCER_SCENE := "res://enemies/jackal_pouncer/jackal_pouncer.tscn"
const BRUTE_SCENE := "res://enemies/brute/brute.tscn"
const KITE_SCENE := "res://enemies/scrap_kite/scrap_kite.tscn"
const HERALD_SCENE := "res://enemies/herald/herald.tscn"
const DamageableScript := preload("res://combat/damageable.gd")
const BIG_HEALTH := 100000.0

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _gun: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_deadeye_three_weak_hits_load_a_shot_that_pierces_exactly_three() -> void:
	_own([&"deadeye"])
	_setup_world()
	var claws: Array[Node3D] = _claw_line([6.0, 9.0, 12.0, 15.0])
	await _ticks(4)
	_buff(claws)
	_aim_at_mask(claws[0])
	for i: int in 3:
		await _shoot()
		if int(_gun.get(&"_deadeye_streak")) != i + 1:
			fail("streak should be %d after weakpoint hit %d, got %s" % [i + 1, i + 1, _gun.get(&"_deadeye_streak")])
	if _damage_taken(claws[1]) > 0.0:
		fail("the unloaded shots must not pierce: second claw already hurt")
	var before: Array[float] = _healths(claws)
	await _shoot()
	var pierced: int = 0
	for i: int in claws.size():
		if _health(claws[i]) < before[i]:
			pierced += 1
	if pierced != 3:
		fail("loaded shot should pierce exactly 3 enemies, hit %d (before %s after %s)" % [pierced, before, _healths(claws)])
	if int(_gun.get(&"_deadeye_streak")) != 0:
		fail("streak should reset after the piercing shot, got %s" % _gun.get(&"_deadeye_streak"))
	# the next shot is a normal one again
	var before2: Array[float] = _healths(claws)
	await _shoot()
	if _health(claws[1]) < before2[1]:
		fail("the shot after the pierce must not pierce")
	await _cleanup()


func test_deadeye_streak_resets_on_miss_and_on_body_hit() -> void:
	_own([&"deadeye"])
	_setup_world()
	var claws: Array[Node3D] = _claw_line([6.0])
	await _ticks(4)
	_buff(claws)
	_aim_at_mask(claws[0])
	await _shoot()
	await _shoot()
	if int(_gun.get(&"_deadeye_streak")) != 2:
		fail("expected streak 2, got %s" % _gun.get(&"_deadeye_streak"))
	# miss: look at the sky
	_player.call(&"look", Vector2(0.0, 60.0))
	await _ticks(2)
	await _shoot()
	if int(_gun.get(&"_deadeye_streak")) != 0:
		fail("a miss must reset the streak, got %s" % _gun.get(&"_deadeye_streak"))
	# two more weak hits, then a body hit
	_aim_at_mask(claws[0])
	await _ticks(2)
	await _shoot()
	await _shoot()
	if int(_gun.get(&"_deadeye_streak")) != 2:
		fail("expected streak 2 again, got %s" % _gun.get(&"_deadeye_streak"))
	_aim_at(claws[0].global_position + Vector3(0.0, 0.55, 0.0))
	await _ticks(2)
	await _shoot()
	if int(_gun.get(&"_deadeye_streak")) != 0:
		fail("a body hit must reset the streak, got %s" % _gun.get(&"_deadeye_streak"))
	await _cleanup()


func test_deadeye_not_owned_changes_nothing() -> void:
	_own([])
	_setup_world()
	var claws: Array[Node3D] = _claw_line([6.0, 9.0, 12.0])
	await _ticks(4)
	_aim_at_mask(claws[0])
	_buff(claws)
	for _i: int in 4:
		await _shoot()
	if int(_gun.get(&"_deadeye_streak")) != 0:
		fail("without Deadeye the streak must stay 0, got %s" % _gun.get(&"_deadeye_streak"))
	if _damage_taken(claws[1]) > 0.0 or _damage_taken(claws[2]) > 0.0:
		fail("without Deadeye no shot pierces %s" % [_healths(claws)])
	await _cleanup()


func test_domino_staggers_nearby_fodder_only() -> void:
	_own([&"domino"])
	_setup_world()
	var victim: Node3D = _spawn(CLAW_SCENE, Vector3(0.0, 0.0, -6.0))
	var near_claw: Node3D = _spawn(CLAW_SCENE, Vector3(1.5, 0.0, -6.0))
	var near_pouncer: Node3D = _spawn(POUNCER_SCENE, Vector3(-1.5, 0.0, -7.0))
	var far_claw: Node3D = _spawn(CLAW_SCENE, Vector3(7.0, 0.0, -6.0))
	var others: Array[Node3D] = [
		_spawn(BRUTE_SCENE, Vector3(0.0, 0.0, -8.0)),
		_spawn(KITE_SCENE, Vector3(2.0, 0.0, -7.5)),
		_spawn(HERALD_SCENE, Vector3(-2.5, 0.0, -7.5)),
	]
	await _ticks(4)
	_wound(victim)
	_aim_at_mask(victim)
	await _shoot()
	await _ticks(3)
	if not bool(victim.get(&"is_dead")):
		fail("the weakpoint shot should kill the first claw")
	if not bool(near_claw.call(&"is_staggered")):
		fail("claw within 3 m must be staggered")
	elif absf(float(near_claw.call(&"get_stagger_remaining_s")) - Tune.data.skill_domino_stagger_s) > 0.05:
		fail("stagger should last %.2f s, got %s" % [Tune.data.skill_domino_stagger_s, near_claw.call(&"get_stagger_remaining_s")])
	if not bool(near_pouncer.call(&"is_staggered")):
		fail("pouncer within 3 m must be staggered")
	if bool(far_claw.call(&"is_staggered")):
		fail("claw 7 m away must not be staggered")
	for other: Node3D in others:
		if other.has_method(&"is_staggered") and bool(other.call(&"is_staggered")):
			fail("Domino must never stagger %s" % other.name)
	await _cleanup()


func test_domino_needs_a_weakpoint_kill_and_ownership() -> void:
	# not owned: a weakpoint kill staggers nobody
	_own([])
	_setup_world()
	var victim: Node3D = _spawn(CLAW_SCENE, Vector3(0.0, 0.0, -6.0))
	var near_claw: Node3D = _spawn(CLAW_SCENE, Vector3(1.5, 0.0, -6.0))
	await _ticks(4)
	_wound(victim)
	_aim_at_mask(victim)
	await _shoot()
	await _ticks(3)
	if not bool(victim.get(&"is_dead")):
		fail("the weakpoint shot should kill the claw")
	if bool(near_claw.call(&"is_staggered")):
		fail("without Domino nothing is staggered")
	await _cleanup()
	# owned, but the kill is by a body hit: nothing either
	_own([&"domino"])
	_setup_world()
	victim = _spawn(CLAW_SCENE, Vector3(0.0, 0.0, -6.0))
	near_claw = _spawn(CLAW_SCENE, Vector3(1.5, 0.0, -6.0))
	await _ticks(4)
	_wound(victim)
	_aim_at(victim.global_position + Vector3(0.0, 0.55, 0.0))
	await _shoot()
	await _shoot()
	await _ticks(3)
	if not bool(victim.get(&"is_dead")):
		fail("two body shots should kill the claw")
	if bool(near_claw.call(&"is_staggered")):
		fail("a body-hit kill must not trigger Domino")
	await _cleanup()


# --- helpers ---------------------------------------------------------------

func _own(ids: Array) -> void:
	var owned: Dictionary = {}
	for id: Variant in ids:
		owned[id] = true
	Skills.set(&"_owned", owned)


func _setup_world() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)
	tree.root.add_child(_world)
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate()
	_world.add_child(_player)
	_gun = null
	for n: Node in _player.find_children("*", "Node3D", true, false):
		if n.has_method(&"cycle_mode"):
			_gun = n
			break


func _cleanup() -> void:
	Input.action_release(&"fire")
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	_own([])
	if _world != null and is_instance_valid(_world):
		_world.get_parent().remove_child(_world)
		_world.free()
	_world = null


## Leaves the Claw on 60 HP: one pistol mask shot or two body shots finish it.
func _wound(claw: Node3D) -> void:
	DamageableScript.find_on(claw).health = 60.0


## Claws in a straight line behind the first one; high health so weakpoint shots don't kill.
## `distances` are metres from the player.
## Re-applies the high health once the claws have run `_ready` (the first spawn in a process resets it).
func _buff(claws: Array[Node3D]) -> void:
	for claw: Node3D in claws:
		var dmg: DamageableScript = DamageableScript.find_on(claw)
		dmg.max_health = BIG_HEALTH
		dmg.health = BIG_HEALTH


func _claw_line(distances: Array) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for d: Variant in distances:
		var claw: Node3D = _spawn(CLAW_SCENE, Vector3(0.0, 0.0, -float(d)))
		var dmg: DamageableScript = DamageableScript.find_on(claw)
		dmg.max_health = BIG_HEALTH
		dmg.health = BIG_HEALTH
		out.append(claw)
	return out


func _spawn(path: String, at: Vector3) -> Node3D:
	var enemy: Node3D = (load(path) as PackedScene).instantiate()
	enemy.set("ai_enabled", false)
	enemy.set("auto_cleanup_on_death", false)
	enemy.position = at
	enemy.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_world.add_child(enemy)
	return enemy


func _health(enemy: Node) -> float:
	return float(enemy.get(&"health"))


func _healths(enemies: Array[Node3D]) -> Array[float]:
	var out: Array[float] = []
	for e: Node3D in enemies:
		out.append(_health(e))
	return out


func _damage_taken(enemy: Node) -> float:
	return BIG_HEALTH - _health(enemy)


func _aim_at_mask(claw: Node3D) -> void:
	_aim_at((claw.get_node(^"MaskHitbox") as Node3D).global_position)


func _aim_at(target: Vector3) -> void:
	var cam := _player.find_children("*", "Camera3D", true, false)[0] as Camera3D
	var to_target: Vector3 = target - cam.global_position
	var flat: float = Vector2(to_target.x, to_target.z).length()
	var d_yaw: float = rad_to_deg(wrapf(_player.rotation.y - atan2(-to_target.x, -to_target.z), -PI, PI))
	var d_pitch: float = rad_to_deg(atan2(to_target.y, flat) - cam.rotation.x)
	_player.call(&"look", Vector2(d_yaw, d_pitch))


func _shoot() -> void:
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	await _ticks(25)
	Input.action_press(&"fire")
	await _ticks(1)
	Input.action_release(&"fire")
	await _ticks(1)


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout
