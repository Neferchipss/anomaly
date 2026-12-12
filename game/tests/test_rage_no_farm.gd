extends RefCounted
## #1581: Rage can't be farmed or banked. A secret padlock (a never-dying weakpoint) pays no Rage but
## still opens its pocket; an enemy's weakpoint still fills the bar; a snapshot taken while Rage runs
## is 0, so dying mid-Rage after an arena entry never hands back a full bar.

const PLAYER := "res://player/player.tscn"
const DUMMY := "res://weapons/dev/target_dummy.tscn"
const PocketScene := preload("res://systems/secret/secret_pocket.tscn")
const PadlockScene := preload("res://systems/secret/secret_padlock.tscn")

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _rage: Node
var _dummy: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_padlock_weakpoint_pays_no_rage_but_opens_the_pocket() -> void:
	if not await _setup():
		return
	var pocket: SecretPocket = PocketScene.instantiate()
	pocket.level_id = &"level_1"
	pocket.secret_id = &"s"
	pocket.position = Vector3(8.0, 0.0, 0.0)
	_world.add_child(pocket)
	var lock: SecretPadlock = PadlockScene.instantiate()
	lock.position = Vector3(8.0, 1.4, 3.0)
	_world.add_child(lock)
	lock.pocket = lock.get_path_to(pocket)
	await _ticks(1)
	var weak: Hurtbox = lock.get_node("Weakpoint")
	for _i: int in 20:
		weak.hit(25.0, _player)
		# what the gun announces for that hit: the target is the Damageable's owner, the padlock
		Events.hit_landed.emit(lock, weak.global_position, Vector3.FORWARD, 62.5, true, false)
	# a hit reported on one of the padlock's own parts counts as the padlock too
	Events.hit_landed.emit(weak, weak.global_position, Vector3.FORWARD, 62.5, true, false)
	if float(_rage.get(&"meter")) > 0.0:
		fail("20 padlock weakpoint hits filled the Rage bar to %.1f" % float(_rage.get(&"meter")))
	if not pocket.is_open:
		fail("the padlock's weakpoint must still open its pocket")
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	if not is_equal_approx(float(_rage.get(&"meter")), 75.0 * Tune.data.rage_gain_per_weakpoint_damage):
		fail("an enemy weakpoint hit should still fill: meter %.2f" % float(_rage.get(&"meter")))
	_done()


func test_snapshot_during_rage_is_zero() -> void:
	if not await _setup():
		return
	Events.hit_landed.emit(_dummy, Vector3.ZERO, Vector3.UP, 5000.0, true, false)
	if not is_equal_approx(float(_rage.call(&"snapshot")), Tune.data.rage_max):
		fail("a full idle bar should snapshot as full")
	if not bool(_rage.call(&"try_activate")):
		fail("setup: Rage did not activate")
		_done()
		return
	var snap: float = float(_rage.call(&"snapshot"))
	if snap != 0.0:
		fail("snapshot() during Rage should be 0, got %.1f" % snap)
	_rage.call(&"_end_rage")
	_rage.call(&"restore", snap)
	if float(_rage.get(&"meter")) != 0.0:
		fail("restoring a mid-Rage snapshot should leave the meter at 0, got %.1f" % float(_rage.get(&"meter")))
	_done()


func _setup() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	_dummy = (load(DUMMY) as PackedScene).instantiate()
	_dummy.position = Vector3(0, 0, -6)
	_world.add_child(_dummy)
	tree.root.add_child(_world)
	_rage = _player.get_node_or_null("Rage")
	if _rage == null:
		fail("Player scene is missing Rage")
		_done()
		return false
	await _ticks(4)
	_rage.call(&"set_unlocked", true)
	_rage.set_physics_process(false)
	_rage.call(&"restore", 0.0)
	return true


func _done() -> void:
	if _world != null:
		_world.free()
		_world = null


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
