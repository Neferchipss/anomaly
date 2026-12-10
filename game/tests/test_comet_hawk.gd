extends RefCounted
## Headless tests for #532: the Skyline forks Comet (landing from a grapple or blast knocks down fodder
## within 4 m for 0.8 s, 4 s cooldown) and Hawk (airborne from a grapple or blast: no rifle spread,
## volley full damage out to 9.5 m instead of 8). Skills are granted by writing the real autoload's
## owned set, and cleared after each test.

const PLAYER_SCENE := "res://player/player.tscn"
const CLAW_SCENE := "res://enemies/jackal_claw/jackal_claw.tscn"
const POUNCER_SCENE := "res://enemies/jackal_pouncer/jackal_pouncer.tscn"
const BRUTE_SCENE := "res://enemies/brute/brute.tscn"
const KITE_SCENE := "res://enemies/scrap_kite/scrap_kite.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _gun: Node
var _shots: Array[Vector3] = []


func fail(msg: String) -> void:
	_failed.append(msg)


# --- Comet -----------------------------------------------------------------

func test_comet_grapple_landing_knocks_down_fodder_in_range_only() -> void:
	_own([&"comet"])
	_setup_world()
	var near_claw: Node3D = _spawn(CLAW_SCENE, Vector3(3.0, 0.0, 0.0))
	var near_pouncer: Node3D = _spawn(POUNCER_SCENE, Vector3(0.0, 0.0, 3.5))
	var far_claw: Node3D = _spawn(CLAW_SCENE, Vector3(5.0, 0.0, 0.0))
	var brute: Node3D = _spawn(BRUTE_SCENE, Vector3(2.0, 0.0, 2.0))
	var kite: Node3D = _spawn(KITE_SCENE, Vector3(-2.0, 0.0, -2.0))
	await _ticks(4)
	var hp_before: float = float(near_claw.get(&"health"))
	Events.player_landed.emit(&"grapple", Vector3.ZERO, 1.0)
	for e: Node3D in [near_claw, near_pouncer]:
		if not bool(e.call(&"is_staggered")):
			fail("%s within 4 m must be knocked down" % e.name)
		elif absf(float(e.call(&"get_stagger_remaining_s")) - Tune.data.skill_comet_knockdown_s) > 0.05:
			fail("knockdown should last %.2f s, got %s" % [Tune.data.skill_comet_knockdown_s, e.call(&"get_stagger_remaining_s")])
	if bool(far_claw.call(&"is_staggered")):
		fail("claw 5 m away must not be knocked down")
	for other: Node3D in [brute, kite]:
		if other.has_method(&"is_staggered") and bool(other.call(&"is_staggered")):
			fail("Comet must never knock down %s" % other.name)
	if float(near_claw.get(&"health")) != hp_before:
		fail("Comet must do no damage")
	await _cleanup()


func test_comet_blast_landing_works_and_other_causes_do_not() -> void:
	_own([&"comet"])
	_setup_world()
	var claw: Node3D = _spawn(CLAW_SCENE, Vector3(2.0, 0.0, 0.0))
	await _ticks(4)
	for cause: StringName in [&"jump", &"other", &"ground"]:
		Events.player_landed.emit(cause, Vector3.ZERO, 1.0)
		if bool(claw.call(&"is_staggered")):
			fail("a %s landing must not trigger Comet" % cause)
	if _comet().cooldown_left_s > 0.0:
		fail("ignored landings must not start the cooldown")
	Events.player_landed.emit(&"blast", Vector3.ZERO, 1.0)
	if not bool(claw.call(&"is_staggered")):
		fail("a blast landing must trigger Comet")
	await _cleanup()


func test_comet_real_blast_jump_landing() -> void:
	_own([&"comet"])
	_setup_world()
	var claw: Node3D = _spawn(CLAW_SCENE, Vector3(2.0, 0.0, 0.0))
	await _ticks(4)
	_player.call(&"launch", Vector3(0.0, 8.0, 0.0), &"blast")
	var guard: int = 0
	while not bool(claw.call(&"is_staggered")) and guard < 240:
		await _ticks(1)
		guard += 1
	if not bool(claw.call(&"is_staggered")):
		fail("landing from a real blast launch should knock the claw down")
	await _cleanup()


func test_comet_plain_launch_ignored() -> void:
	_own([&"comet"])
	_setup_world()
	var claw: Node3D = _spawn(CLAW_SCENE, Vector3(2.0, 0.0, 0.0))
	await _ticks(4)
	_player.call(&"launch", Vector3(0.0, 8.0, 0.0), &"other")
	await _ticks(120)
	if bool(claw.call(&"is_staggered")):
		fail("landing from a plain launch must not trigger Comet")
	await _cleanup()


func test_comet_cooldown() -> void:
	_own([&"comet"])
	_setup_world()
	var claw: Node3D = _spawn(CLAW_SCENE, Vector3(2.0, 0.0, 0.0))
	await _ticks(4)
	Events.player_landed.emit(&"grapple", Vector3.ZERO, 1.0)
	if absf(_comet().cooldown_left_s - Tune.data.skill_comet_cooldown_s) > 0.01:
		fail("cooldown should start at %.1f s, got %.2f" % [Tune.data.skill_comet_cooldown_s, _comet().cooldown_left_s])
	await _ticks(int(Tune.data.skill_comet_knockdown_s * 60.0) + 30)  # let the knockdown run out, well inside the cooldown
	if bool(claw.call(&"is_staggered")):
		fail("test set-up: stagger should have ended")
	Events.player_landed.emit(&"grapple", Vector3.ZERO, 1.0)
	if bool(claw.call(&"is_staggered")):
		fail("a second landing inside the cooldown must do nothing")
	_comet().cooldown_left_s = 0.0
	Events.player_landed.emit(&"blast", Vector3.ZERO, 1.0)
	if not bool(claw.call(&"is_staggered")):
		fail("after the cooldown Comet triggers again")
	await _cleanup()


func test_comet_not_owned_changes_nothing() -> void:
	_own([])
	_setup_world()
	var claw: Node3D = _spawn(CLAW_SCENE, Vector3(2.0, 0.0, 0.0))
	await _ticks(4)
	Events.player_landed.emit(&"grapple", Vector3.ZERO, 1.0)
	if bool(claw.call(&"is_staggered")):
		fail("without Comet nothing is knocked down")
	if _comet().cooldown_left_s > 0.0:
		fail("without Comet no cooldown starts")
	await _cleanup()


# --- Hawk ------------------------------------------------------------------

func test_hawk_rifle_has_no_spread_while_airborne_from_blast_or_grapple() -> void:
	for cause: StringName in [&"blast", &"grapple"]:
		_own([&"hawk"])
		_setup_world()
		_gun.call(&"set_mode", &"rifle")
		await _ticks(40)
		_player.call(&"launch", Vector3(0.0, 14.0, 0.0), cause)
		await _ticks(3)
		var forward: Vector3 = -(_gun.get_parent() as Node3D).global_basis.orthonormalized().z
		var spread_seen: bool = await _hold_fire_and_check(forward)
		if _shots.is_empty():
			fail("%s: the rifle never fired mid-air" % cause)
		if spread_seen:
			fail("%s: rifle must be dead-steady in mid-air with Hawk" % cause)
		await _cleanup()


func test_hawk_rifle_still_spreads_on_ground_jump_and_unowned() -> void:
	# on the ground
	_own([&"hawk"])
	_setup_world()
	_gun.call(&"set_mode", &"rifle")
	await _ticks(40)
	var forward: Vector3 = -(_gun.get_parent() as Node3D).global_basis.orthonormalized().z
	if not await _hold_fire_and_check(forward, 40):
		fail("Hawk must not remove spread on the ground")
	await _cleanup()
	# airborne from a jump
	_own([&"hawk"])
	_setup_world()
	_gun.call(&"set_mode", &"rifle")
	await _ticks(40)
	_player.call(&"launch", Vector3(0.0, 14.0, 0.0), &"jump")
	await _ticks(3)
	forward = -(_gun.get_parent() as Node3D).global_basis.orthonormalized().z
	if not await _hold_fire_and_check(forward, 30):
		fail("Hawk must not remove spread airborne from a jump")
	await _cleanup()
	# not owned, blast
	_own([])
	_setup_world()
	_gun.call(&"set_mode", &"rifle")
	await _ticks(40)
	_player.call(&"launch", Vector3(0.0, 14.0, 0.0), &"blast")
	await _ticks(3)
	forward = -(_gun.get_parent() as Node3D).global_basis.orthonormalized().z
	if not await _hold_fire_and_check(forward, 30):
		fail("without Hawk the rifle keeps its spread in mid-air")
	await _cleanup()


func test_hawk_volley_full_damage_to_9_5_m_only_airborne_from_grapple_or_blast() -> void:
	_own([&"hawk"])
	_setup_world()
	_gun.call(&"set_mode", &"volley")
	await _ticks(40)
	var base: float = Tune.data.volley_damage
	var at_9: float = _volley_damage(9.0)
	if at_9 >= base:
		fail("on the ground 9 m should already be falling off, got %.2f" % at_9)
	_player.call(&"launch", Vector3(0.0, 14.0, 0.0), &"grapple")
	await _ticks(3)
	if absf(_volley_damage(9.5) - base) > 0.001:
		fail("airborne from a grapple: full damage at 9.5 m, got %.2f" % _volley_damage(9.5))
	if _volley_damage(10.5) >= base:
		fail("airborne: damage must fall off past 9.5 m")
	if _volley_damage(10.5) <= _volley_damage(14.0):
		fail("falloff should keep falling out to the end distance")
	if absf(_volley_damage(Tune.data.volley_falloff_end_m) - base * Tune.data.volley_falloff_min) > 0.001:
		fail("the far end of the falloff is unchanged")
	await _cleanup()
	# jump: no effect
	_own([&"hawk"])
	_setup_world()
	_gun.call(&"set_mode", &"volley")
	await _ticks(40)
	_player.call(&"launch", Vector3(0.0, 14.0, 0.0), &"jump")
	await _ticks(3)
	if _volley_damage(9.0) >= base:
		fail("a jump must not extend the volley range")
	await _cleanup()
	# not owned, blast
	_own([])
	_setup_world()
	_gun.call(&"set_mode", &"volley")
	await _ticks(40)
	_player.call(&"launch", Vector3(0.0, 14.0, 0.0), &"blast")
	await _ticks(3)
	if _volley_damage(9.0) >= base:
		fail("without Hawk the volley range is unchanged")
	await _cleanup()


# --- helpers ---------------------------------------------------------------

func _volley_damage(distance_m: float) -> float:
	return float(_gun.call(&"_damage_at_distance", Tune.data.volley_damage, distance_m, false))


## Holds fire for `ticks` ticks recording every shot's direction; true when any shot strayed off `forward`.
func _hold_fire_and_check(forward: Vector3, ticks: int = 20) -> bool:
	_shots.clear()
	var cb := func(_mode: StringName, _origin: Vector3, dir: Vector3) -> void: _shots.append(dir)
	Events.weapon_fired.connect(cb)
	Input.action_press(&"fire")
	await _ticks(ticks)
	Input.action_release(&"fire")
	await _ticks(1)
	Events.weapon_fired.disconnect(cb)
	for dir: Vector3 in _shots:
		if dir.angle_to(forward) > 0.0005:
			return true
	return false


func _comet() -> Node:
	return _player.get_node(^"Comet")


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
	_own([])
	if _world != null and is_instance_valid(_world):
		_world.get_parent().remove_child(_world)
		_world.free()
	_world = null


func _spawn(path: String, at: Vector3) -> Node3D:
	var enemy: Node3D = (load(path) as PackedScene).instantiate()
	enemy.set("ai_enabled", false)
	enemy.set("auto_cleanup_on_death", false)
	enemy.position = at
	_world.add_child(enemy)
	return enemy


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
