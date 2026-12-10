extends RefCounted
## #651: a padlock opens only on a weakpoint hit, a tool pocket only with its tool, and walking into
## an open pocket reports the Secret once with the right `is_tool_secret`.

const PLAYER := "res://player/player.tscn"
const PocketScene := preload("res://systems/secret/secret_pocket.tscn")
const PadlockScene := preload("res://systems/secret/secret_padlock.tscn")

const STUB_SOURCE := """extends Node
var calls: Array = []
func report_secret(level_id: StringName, secret_id: StringName, is_tool_secret: bool) -> bool:
	calls.append([level_id, secret_id, is_tool_secret])
	return true
"""

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_weakpoint_hit_opens_and_body_hit_does_not() -> void:
	await _setup(false)
	var pocket: SecretPocket = _pocket(&"")
	var lock: SecretPadlock = _padlock(pocket)
	await _ticks(2)
	(lock.get_node("Body") as Hurtbox).hit(20.0, null)
	await _real_seconds(0.1)
	if pocket.is_open:
		fail("a body hit opened the pocket")
	var weak: Hurtbox = lock.get_node("Weakpoint")
	if not weak.is_weakpoint:
		fail("the padlock's keyhole is not a weakpoint")
	weak.hit(20.0, null)
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.1)
	if not pocket.is_open:
		fail("a weakpoint hit did not open the pocket")
	_done()


func test_a_blast_does_not_open_a_padlock() -> void:
	await _setup(false)
	var pocket: SecretPocket = _pocket(&"")
	var lock: SecretPadlock = _padlock(pocket)
	await _ticks(2)
	Events.explosion.emit(lock.global_position, 6.0, 10.0, null)
	# what a satchel does to a Damageable: damage that is never a weakpoint
	(lock.get_node("Damageable") as Damageable).apply_damage(80.0, null, false)
	await _ticks(2)
	if pocket.is_open:
		fail("a blast opened a padlock")
	_done()


func test_grapple_pocket_stays_shut_without_the_tool_and_opens_with_it() -> void:
	await _setup(true)
	var unlocks: ToolUnlocks = _player.get_node("ToolUnlocks")
	unlocks.start_with([] as Array[StringName])
	var pocket: SecretPocket = _pocket(&"grapple")
	await _ticks(3)
	var hook: Node3D = pocket.get_node("DeadHook")
	if bool(hook.get(&"enabled")):
		fail("the hook works before the player owns the grapple")
	Events.grapple_started.emit(hook)
	if pocket.is_open:
		fail("a grapple pocket opened without the grapple")
	unlocks.start_with([&"grapple"] as Array[StringName])
	await _ticks(3)
	if not bool(hook.get(&"enabled")):
		fail("the hook stays dead after the grapple is owned")
	Events.grapple_started.emit(hook)
	if not pocket.is_open:
		fail("a grapple pocket did not open with the grapple")
	_done()


func test_satchel_pocket_stays_shut_without_the_tool_and_opens_with_it() -> void:
	await _setup(true)
	var unlocks: ToolUnlocks = _player.get_node("ToolUnlocks")
	unlocks.start_with([] as Array[StringName])
	var pocket: SecretPocket = _pocket(&"satchel")
	await _ticks(3)
	var vent: Node3D = pocket.get_node("Door/VentPlate")
	Events.explosion.emit(vent.global_position, 4.0, 10.0, null)
	if pocket.is_open:
		fail("a satchel pocket opened without the satchel")
	unlocks.start_with([&"satchel"] as Array[StringName])
	Events.explosion.emit(vent.global_position + Vector3(0, 0, 40), 4.0, 10.0, null)
	if pocket.is_open:
		fail("a blast 40 m away opened the pocket")
	Events.explosion.emit(vent.global_position + Vector3(0, 0, 2), 4.0, 10.0, null)
	if not pocket.is_open:
		fail("a satchel pocket did not open with the satchel")
	_done()


func test_any_pocket_opens_to_either_tool() -> void:
	await _setup(true)
	var unlocks: ToolUnlocks = _player.get_node("ToolUnlocks")
	unlocks.start_with([&"satchel"] as Array[StringName])
	var by_blast: SecretPocket = _pocket(&"any")
	await _ticks(3)
	Events.explosion.emit(by_blast.get_node("Door/VentPlate").global_position, 4.0, 10.0, null)
	if not by_blast.is_open:
		fail("an any-pocket did not open to the satchel")
	unlocks.start_with([&"grapple"] as Array[StringName])
	var by_hook: SecretPocket = _pocket(&"any", Vector3(20, 0, 0))
	await _ticks(3)
	Events.grapple_started.emit(by_hook.get_node("DeadHook"))
	if not by_hook.is_open:
		fail("an any-pocket did not open to the grapple")
	_done()


func test_entry_reports_once_with_the_tool_flag() -> void:
	await _setup(true)
	var padlock_pocket: SecretPocket = _pocket(&"", Vector3(0, 0, 0), &"s_open")
	var tool_pocket: SecretPocket = _pocket(&"grapple", Vector3(20, 0, 0), &"s_tool")
	var stubs: Array = []
	for p: SecretPocket in [padlock_pocket, tool_pocket]:
		var script := GDScript.new()
		script.source_code = STUB_SOURCE
		script.reload()
		var stub: Node = Node.new()
		stub.set_script(script)
		p.ledger = stub
		stubs.append(stub)
	await _ticks(3)
	padlock_pocket.open()
	tool_pocket.open()
	await _ticks(3)
	for stub: Node in stubs:
		if not (stub.get(&"calls") as Array).is_empty():
			fail("reported before the player was inside")
	_player.global_position = Vector3(0, 0.1, -1.5)
	await _ticks(6)
	_player.global_position = Vector3(0, 0.1, 6)
	await _ticks(6)
	_player.global_position = Vector3(0, 0.1, -1.5)
	await _ticks(6)
	var calls: Array = stubs[0].get(&"calls")
	if calls.size() != 1:
		fail("padlock pocket reported %d times, expected 1" % calls.size())
	elif calls[0] != [&"level_1", &"s_open", false]:
		fail("padlock pocket reported %s" % [calls[0]])
	if not (stubs[1].get(&"calls") as Array).is_empty():
		fail("the other pocket reported without the player inside")
	_player.global_position = Vector3(20, 0.1, -1.5)
	await _ticks(6)
	calls = stubs[1].get(&"calls")
	if calls.size() != 1 or calls[0] != [&"level_1", &"s_tool", true]:
		fail("tool pocket reported %s, expected one call with is_tool_secret true" % [calls])
	for stub: Node in stubs:
		stub.free()
	_done()


func test_nothing_is_reported_while_shut() -> void:
	await _setup(true)
	var pocket: SecretPocket = _pocket(&"", Vector3.ZERO, &"s_shut")
	var script := GDScript.new()
	script.source_code = STUB_SOURCE
	script.reload()
	var stub: Node = Node.new()
	stub.set_script(script)
	pocket.ledger = stub
	await _ticks(3)
	_player.global_position = Vector3(0, 0.1, -1.5) # inside the walls while the door is shut
	await _ticks(6)
	if not (stub.get(&"calls") as Array).is_empty():
		fail("a shut pocket reported a secret")
	stub.free()
	_done()


# --- helpers -----------------------------------------------------------------

func _setup(with_player: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.name = "level_1"
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	if with_player:
		_player = (load(PLAYER) as PackedScene).instantiate()
		_player.position = Vector3(0, 0, 30)
		_player.add_to_group(&"player")
		_world.add_child(_player)
	tree.root.add_child(_world)
	await _ticks(3)


func _pocket(tool: StringName, at := Vector3.ZERO, secret: StringName = &"s") -> SecretPocket:
	var pocket: SecretPocket = PocketScene.instantiate()
	pocket.level_id = &"level_1"
	pocket.secret_id = secret
	pocket.tool = tool
	pocket.position = at
	_world.add_child(pocket)
	return pocket


func _padlock(pocket: SecretPocket) -> SecretPadlock:
	var lock: SecretPadlock = PadlockScene.instantiate()
	lock.position = Vector3(0, 1.4, 3)
	_world.add_child(lock)
	lock.pocket = lock.get_path_to(pocket)
	return lock


func _done() -> void:
	if _player != null:
		_player.remove_from_group(&"player")
	_world.get_parent().remove_child(_world)
	_world.free()
	_player = null


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
		await tree.process_frame


func _real_seconds(seconds: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.create_timer(seconds, true, false, true).timeout
