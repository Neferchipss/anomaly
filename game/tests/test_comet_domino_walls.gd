extends RefCounted
## Headless tests for #1660: Comet and Domino do not stagger fodder through level geometry.
## Each case has one Claw behind a static wall and one in the open at the same distance.

const PLAYER_SCENE := "res://player/player.tscn"
const CLAW_SCENE := "res://enemies/jackal_claw/jackal_claw.tscn"

var _failed: Array[String] = []
var _world: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_comet_does_not_knock_down_through_a_wall() -> void:
	_own([&"comet"])
	_setup_world()
	_box(Vector3(0.4, 4.0, 6.0), Vector3(1.5, 2.0, 0.0))
	var hidden: Node3D = _spawn(Vector3(3.0, 0.0, 0.0))
	var open: Node3D = _spawn(Vector3(-3.0, 0.0, 0.0))
	await _ticks(4)
	Events.player_landed.emit(&"grapple", Vector3.ZERO, 1.0)
	if bool(hidden.call(&"is_staggered")):
		fail("a claw behind a wall must not be knocked down")
	if not bool(open.call(&"is_staggered")):
		fail("a claw in the open at 3 m must be knocked down")
	await _cleanup()


func test_comet_does_not_knock_down_under_the_floor() -> void:
	_own([&"comet"])
	_setup_world()
	var below: Node3D = _spawn(Vector3(2.0, -3.0, 0.0))
	below.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(4)
	Events.player_landed.emit(&"blast", Vector3.ZERO, 1.0)
	if bool(below.call(&"is_staggered")):
		fail("a claw under the floor must not be knocked down")
	await _cleanup()


func test_domino_does_not_stagger_through_a_wall() -> void:
	_own([&"domino"])
	_setup_world()
	_box(Vector3(0.4, 4.0, 6.0), Vector3(1.25, 2.0, -8.0))
	var victim: Node3D = _spawn(Vector3(0.0, 0.0, -8.0))
	var hidden: Node3D = _spawn(Vector3(2.5, 0.0, -8.0))
	var open: Node3D = _spawn(Vector3(-2.5, 0.0, -8.0))
	await _ticks(4)
	Events.enemy_killed.emit(victim, true)
	if bool(hidden.call(&"is_staggered")):
		fail("a claw behind a wall must not be staggered")
	if not bool(open.call(&"is_staggered")):
		fail("a claw in the open at 2.5 m must be staggered")
	await _cleanup()


func test_other_enemies_never_block_the_line() -> void:
	_own([&"comet"])
	_setup_world()
	_spawn(Vector3(1.5, 0.0, 0.0))
	var behind_claw: Node3D = _spawn(Vector3(3.0, 0.0, 0.0))
	await _ticks(4)
	Events.player_landed.emit(&"grapple", Vector3.ZERO, 1.0)
	if not bool(behind_claw.call(&"is_staggered")):
		fail("a claw behind another claw must still be knocked down")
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
	_box(Vector3(80.0, 1.0, 80.0), Vector3(0.0, -0.5, 0.0))
	tree.root.add_child(_world)
	var player: Node3D = (load(PLAYER_SCENE) as PackedScene).instantiate()
	# out of the way of the walls and the claws
	player.position = Vector3(0.0, 0.0, 20.0)
	_world.add_child(player)


func _box(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	_world.add_child(body)


func _spawn(at: Vector3) -> Node3D:
	var enemy: Node3D = (load(CLAW_SCENE) as PackedScene).instantiate()
	enemy.set("ai_enabled", false)
	enemy.set("auto_cleanup_on_death", false)
	enemy.position = at
	_world.add_child(enemy)
	return enemy


func _cleanup() -> void:
	_own([])
	if _world != null and is_instance_valid(_world):
		_world.get_parent().remove_child(_world)
		_world.free()
	_world = null


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
