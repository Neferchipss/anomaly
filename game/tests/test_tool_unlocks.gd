extends RefCounted

const PLAYER := "res://player/player.tscn"
const TOOL_PICKUP := "res://pickups/tool_pickup.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _unlocks: ToolUnlocks
var _gun: Node
var _events: Array[StringName] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_default_all_unlocked() -> void:
	await _setup()
	for id: StringName in ToolUnlocks.ALL:
		if not _unlocks.is_unlocked(id):
			fail("%s should be unlocked by default" % id)
	_done()


func test_start_with_empty_locks_all_three_and_emits_nothing() -> void:
	await _setup()
	_unlocks.start_with([])
	for id: StringName in ToolUnlocks.ALL:
		if _unlocks.is_unlocked(id):
			fail("%s should be locked after start_with([])" % id)
	if not _events.is_empty():
		fail("start_with must not emit tool_unlocked, got %s" % str(_events))
	_unlocks.start_with([&"grapple"])
	if not _unlocks.is_unlocked(&"grapple") or _unlocks.is_unlocked(&"volley"):
		fail("start_with([grapple]) should set exactly that set")
	_done()


func test_unlock_emits_once() -> void:
	await _setup()
	_unlocks.start_with([])
	_unlocks.unlock(&"volley")
	_unlocks.unlock(&"volley")
	if _events != [&"volley"]:
		fail("expected one tool_unlocked(volley), got %s" % str(_events))
	_done()


func test_locked_volley_is_refused_everywhere() -> void:
	await _setup()
	_unlocks.start_with([])
	_gun.call(&"set_mode", &"volley")
	if _gun.call(&"current_mode") == &"volley":
		fail("set_mode(volley) should be refused while locked")
	_gun.call(&"switch_mode", &"volley")
	if _gun.call(&"current_mode") == &"volley":
		fail("switch_mode(volley) should be refused while locked")
	for i: int in 6:
		_gun.call(&"cycle_mode", 1)
		if _gun.call(&"current_mode") == &"volley":
			fail("cycle_mode(+1) landed on volley while locked")
	for i: int in 6:
		_gun.call(&"cycle_mode", -1)
		if _gun.call(&"current_mode") == &"volley":
			fail("cycle_mode(-1) landed on volley while locked")
	_unlocks.unlock(&"volley")
	_gun.call(&"set_mode", &"volley")
	if _gun.call(&"current_mode") != &"volley":
		fail("set_mode(volley) should work once unlocked")
	_done()


func test_locked_satchel_throw_does_nothing() -> void:
	await _setup()
	var satchel: Node = _player.get_node(^"Abilities/Satchel")
	_unlocks.start_with([])
	var before: int = satchel.call(&"get_satchel_count")
	if satchel.call(&"throw_charge") or satchel.call(&"press"):
		fail("satchel throw should do nothing while locked")
	if satchel.call(&"has_live_charge") or satchel.call(&"get_satchel_count") != before:
		fail("locked satchel spawned a charge or spent ammo")
	_unlocks.unlock(&"satchel")
	if before > 0 and not satchel.call(&"throw_charge"):
		fail("satchel throw should work once unlocked")
	_done()


func test_locked_grapple_has_no_target_and_no_fire() -> void:
	await _setup()
	var grapple: Node = _player.get_node(^"Abilities/Grapple")
	_unlocks.start_with([])
	if grapple.call(&"try_grapple"):
		fail("grapple fired while locked")
	if grapple.call(&"refresh_target") != null:
		fail("locked grapple should have no target (no prompt)")
	_done()


func test_touching_pickup_unlocks_and_emits_once() -> void:
	await _setup()
	_unlocks.start_with([])
	var pickup: Node3D = (load(TOOL_PICKUP) as PackedScene).instantiate()
	pickup.set(&"tool", &"grapple")
	_world.add_child(pickup)
	await _ticks(10)
	if not _unlocks.is_unlocked(&"grapple"):
		fail("touching the pickup should unlock grapple")
	if _events != [&"grapple"]:
		fail("expected one tool_unlocked(grapple), got %s" % str(_events))
	if is_instance_valid(pickup) and not pickup.is_queued_for_deletion():
		fail("pickup should free itself")
	if _unlocks.is_unlocked(&"volley"):
		fail("grapple pickup must not unlock volley")
	_done()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_unlocks = _player.get_node(^"ToolUnlocks") as ToolUnlocks
	_gun = _player.get_node(^"Camera/MultiF")
	_events.clear()
	Events.tool_unlocked.connect(_on_tool_unlocked)
	await _ticks(10)


func _done() -> void:
	if Events.tool_unlocked.is_connected(_on_tool_unlocked):
		Events.tool_unlocked.disconnect(_on_tool_unlocked)
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _on_tool_unlocked(tool: StringName) -> void:
	_events.append(tool)
