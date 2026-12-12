extends RefCounted
## DESIGN → Rage Burst (#1072): a weakpoint kill on a Burst-staggered enemy always drops small
## health. The ordinary drop chance is 0 here, so only this rule can drop anything.

const PLAYER := "res://player/player.tscn"
const CLAW := "res://enemies/jackal_claw/jackal_claw.tscn"
const CLAW_AT := Vector3(4, 0, 0)

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _drops: Node
var _chance: float


func fail(msg: String) -> void:
	_failed.append(msg)


func test_weakpoint_kill_of_a_burst_staggered_claw_drops_one() -> void:
	await _setup()
	var claw: Node3D = await _claw()
	await _burst(claw)
	await _kill(claw, true)
	_expect_drops(1, "after a weakpoint kill in the Burst stagger")
	_done()


func test_body_kill_of_a_burst_staggered_claw_drops_none() -> void:
	await _setup()
	var claw: Node3D = await _claw()
	await _burst(claw)
	await _kill(claw, false)
	_expect_drops(0, "after a body kill")
	_done()


func test_no_drop_once_the_burst_stagger_has_ended() -> void:
	await _setup()
	var claw: Node3D = await _claw()
	await _burst(claw)
	await _ticks(roundi((Tune.data.rage_burst_stagger_s + 0.2) * Engine.physics_ticks_per_second))
	if claw.call(&"is_staggered"):
		fail("the Claw is still staggered")
	# a later parry stagger must not bring the Burst's mark back
	_parry_stagger(claw)
	await _kill(claw, true)
	_expect_drops(0, "after the Burst stagger ended")
	_done()


func test_parry_stagger_keeps_the_normal_roll() -> void:
	await _setup()
	var claw: Node3D = await _claw()
	_parry_stagger(claw)
	await _kill(claw, true)
	_expect_drops(0, "after a parry stagger")
	_done()


## With the ordinary roll certain to succeed, the guaranteed drop must not come on top of it.
func test_never_two_drops_for_one_kill() -> void:
	await _setup()
	Tune.data.health_drop_weakpoint_chance = 1.0
	var claw: Node3D = await _claw()
	await _burst(claw)
	await _kill(claw, true)
	_expect_drops(1, "with the ordinary chance at 1")
	_done()


func _setup() -> void:
	_chance = Tune.data.health_drop_weakpoint_chance
	Tune.data.health_drop_weakpoint_chance = 0.0
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_drops = _player.get_node("HealthDrops")
	await _ticks(10)


func _done() -> void:
	Tune.data.health_drop_weakpoint_chance = _chance
	Events.rage_ended.emit()
	_world.get_parent().remove_child(_world)
	_world.free()


func _claw() -> Node3D:
	var claw: Node3D = (load(CLAW) as PackedScene).instantiate()
	claw.set(&"ai_enabled", false)
	claw.position = CLAW_AT
	_world.add_child(claw)
	await _ticks(5)
	return claw


func _burst(claw: Node3D) -> void:
	Events.rage_activated.emit()
	await _ticks(2)
	if not _player.get_node("Abilities/RageBurst").call(&"try_burst"):
		fail("the Burst did not fire")
	await _ticks(2)
	Engine.time_scale = 1.0
	if not claw.call(&"is_staggered"):
		fail("the Burst did not stagger the Claw")


## What a successful parry does to its target.
func _parry_stagger(claw: Node3D) -> void:
	claw.call(&"apply_stagger", Tune.data.parry_stagger_s, Tune.data.parry_weakpoint_mult)
	_player.get_node("Rage").call(&"mark_cold_read", claw)


func _kill(claw: Node3D, by_weakpoint: bool) -> void:
	claw.call(&"apply_damage", 10000.0, null, by_weakpoint)
	await _ticks(2)
	Engine.time_scale = 1.0
	if not claw.get(&"is_dead"):
		fail("the Claw survived")


func _expect_drops(count: int, why: String) -> void:
	if _drops.get_child_count() != count:
		fail("%d drops %s, expected %d" % [_drops.get_child_count(), why, count])


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
